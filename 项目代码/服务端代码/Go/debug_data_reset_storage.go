package jobsim

import (
	"context"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/nats-io/nats.go"
)

// The preserve list mirrors the standalone reset's deployment and recovery scope.
const debugResetTables = `
SELECT n.nspname,c.relname,pg_get_userbyid(c.relowner)=current_user
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname=ANY($1) AND c.relkind IN ('r','p')
AND c.relname NOT IN (
  'instance','capabilities','sync_clock','sync_publication','owner_import',
  'lifecycle_clock','retention_activation','identity_reservations',
  'account_erasure_floors','retention_floors','draft_floors'
)
ORDER BY n.nspname,c.relname
`

func (d *debugDataReset) apply(ctx context.Context, gateway *App) error {
	fence, err := gateway.admissionFence(ctx, true)
	if err != nil {
		return err
	}
	defer closeExportFence(fence)

	plans := []struct {
		role    string
		schemas []string
	}{
		{"identity", []string{"auth", "governance"}},
		{"directory", []string{"directory"}},
		{"conversation", []string{"conversation"}},
		{"message", []string{"message"}},
		{"media", []string{"media"}},
		{"control", []string{"control"}},
		{"sync", []string{"sync"}},
	}
	journal := d.roles["journal"]
	identity, governance := d.roles["identity"], d.roles["governance"]
	if journal == nil || journal.DB == nil || identity == nil || governance == nil ||
		identity.Config.DatabaseURL != governance.Config.DatabaseURL {
		return fmt.Errorf("debug reset requires the local all-role database layout")
	}
	if err = journal.journalHandoffAllowed(ctx); err != nil {
		return err
	}
	for _, plan := range plans {
		if !debugResetLocalDatabase(d.roles[plan.role]) {
			return fmt.Errorf("non-local or missing debug reset database role %s", plan.role)
		}
	}
	if !debugResetLocalDatabase(journal) {
		return fmt.Errorf("non-local debug reset journal")
	}

	root, err := os.OpenRoot(gateway.Config.StateDir)
	if err != nil {
		return err
	}
	defer root.Close()
	paths := []string{"Media", "Migrations", filepath.Join("Exports", "Artifacts"), filepath.Join("Admission", "Pending")}
	for _, path := range paths {
		if err = validateDebugResetDirectory(root, path); err != nil {
			return err
		}
	}
	// Prepare every domain before changing any persisted user data. The checkpoint
	// keeps the instance closed if the process or a later commit is interrupted.
	transactions := make([]pgx.Tx, 0, len(plans)+1)
	defer func() {
		for _, tx := range transactions {
			syncNATSRollback(tx)
		}
	}()
	for _, plan := range plans {
		tx, txErr := d.roles[plan.role].DB.Begin(ctx)
		if txErr != nil {
			return txErr
		}
		transactions = append(transactions, tx)
		if err = d.prepareDomain(ctx, tx, plan.schemas); err != nil {
			return err
		}
	}
	tx, err := journal.DB.Begin(ctx)
	if err != nil {
		return err
	}
	transactions = append(transactions, tx)
	tag, err := tx.Exec(ctx, `UPDATE journal.restore_epochs SET restore_epoch=$1::bigint WHERE singleton AND restore_epoch IN ($1::bigint,$1::bigint-1)`, d.record.RestoreEpoch)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return fmt.Errorf("debug reset journal epoch changed")
	}

	if gateway.Config.NATSURL != "" {
		nc, js, stream, e := gateway.syncNATSConnect(ctx)
		if e != nil {
			return e
		}
		defer nc.Close()
		if e = js.PurgeStream(stream, nats.Context(ctx)); e != nil {
			return e
		}
	}
	for _, path := range paths {
		if err = clearDebugResetDirectory(root, path); err != nil {
			return err
		}
	}
	for _, prepared := range transactions {
		if err = prepared.Commit(ctx); err != nil {
			return err
		}
	}
	activity := &d.roles["conversation"].chatActivity
	activity.mu.Lock()
	clear(activity.rooms)
	activity.mu.Unlock()
	return nil
}

func debugResetLocalDatabase(app *App) bool {
	if app == nil || app.DB == nil {
		return false
	}
	cfg := app.DB.Config().ConnConfig
	local := func(host string) bool {
		ip := net.ParseIP(host)
		return filepath.IsAbs(host) || strings.EqualFold(host, "localhost") || (ip != nil && ip.IsLoopback())
	}
	if !local(cfg.Host) {
		return false
	}
	for _, fallback := range cfg.Fallbacks {
		if !local(fallback.Host) {
			return false
		}
	}
	return true
}

func (d *debugDataReset) prepareDomain(ctx context.Context, tx pgx.Tx, schemas []string) error {
	for _, schema := range schemas {
		instance := pgx.Identifier{schema, "instance"}.Sanitize()
		var deployment string
		var epoch int64
		err := tx.QueryRow(ctx, "SELECT deployment_id,restore_epoch FROM "+instance+" WHERE singleton FOR UPDATE").Scan(&deployment, &epoch)
		if err != nil || deployment != d.record.DeploymentID || (epoch != d.record.RestoreEpoch && epoch != d.record.RestoreEpoch-1) {
			return fmt.Errorf("debug reset owner or epoch mismatch in %s", schema)
		}
		if _, err = tx.Exec(ctx, "UPDATE "+instance+" SET restore_epoch=$1 WHERE singleton", d.record.RestoreEpoch); err != nil {
			return err
		}
	}
	rows, err := tx.Query(ctx, debugResetTables, schemas)
	if err != nil {
		return err
	}
	defer rows.Close()
	var tables []string
	for rows.Next() {
		var schema, table string
		var owner bool
		if err = rows.Scan(&schema, &table, &owner); err != nil {
			return err
		}
		if !owner {
			return fmt.Errorf("debug reset tables must belong to the configured deployment database role")
		}
		tables = append(tables, "ONLY "+pgx.Identifier{schema, table}.Sanitize())
	}
	if err = rows.Err(); err != nil {
		return err
	}
	if len(tables) == 0 {
		return fmt.Errorf("debug reset business tables are not available")
	}
	if _, err = tx.Exec(ctx, "TRUNCATE TABLE "+strings.Join(tables, ", ")+" RESTART IDENTITY RESTRICT"); err != nil {
		return err
	}
	// The removed prefix and publication checkpoint must commit with the empty outbox.
	for _, schema := range schemas {
		if !syncNATSOwner(schema) {
			continue
		}
		owner := pgx.Identifier{schema}.Sanitize()
		tag, err := tx.Exec(ctx, `WITH boundary AS (
			UPDATE `+owner+`.sync_clock SET reset_revision=revision WHERE singleton RETURNING revision
		) INSERT INTO `+owner+`.sync_publication(singleton,revision) SELECT true,revision FROM boundary
		  ON CONFLICT(singleton) DO UPDATE SET revision=EXCLUDED.revision`)
		if err != nil {
			return err
		}
		if tag.RowsAffected() != 1 {
			return fmt.Errorf("debug reset sync clock unavailable in %s", schema)
		}
	}
	return nil
}

func validateDebugResetDirectory(root *os.Root, path string) error {
	current := path
	for current != "." {
		info, err := root.Lstat(current)
		if err != nil && !os.IsNotExist(err) {
			return err
		}
		if err == nil && !info.IsDir() {
			return fmt.Errorf("debug reset data root %s must be a private directory", current)
		}
		current = filepath.Dir(current)
	}
	return nil
}

func clearDebugResetDirectory(root *os.Root, path string) error {
	if err := root.RemoveAll(path); err != nil {
		return err
	}
	if err := root.MkdirAll(path, 0700); err != nil {
		return err
	}
	for _, directory := range []string{path, filepath.Dir(path), "."} {
		file, err := root.Open(directory)
		if err != nil {
			return err
		}
		err = file.Sync()
		_ = file.Close()
		if err != nil {
			return err
		}
	}
	return nil
}
