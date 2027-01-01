// support_log_views.go
// JobsIM
// Created by Jobs on 2026年12月28日，星期一.

package jobsim

import (
	"context"
	"fmt"
	"regexp"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["identity"] += `
CREATE TABLE IF NOT EXISTS auth.support_log_views(
	id text PRIMARY KEY, name text NOT NULL, services text[] NOT NULL CHECK(cardinality(services)>0)
);
CREATE TABLE IF NOT EXISTS auth.support_log_grants(
	user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
	view_id text NOT NULL REFERENCES auth.support_log_views(id) ON DELETE CASCADE,
	restore_epoch bigint NOT NULL, security_version bigint NOT NULL,
	PRIMARY KEY(user_id,view_id)
);
CREATE TABLE IF NOT EXISTS auth.support_log_changes(
	operation_id text PRIMARY KEY, action text NOT NULL, view_id text NOT NULL,
	view_name text NOT NULL, services text[] NOT NULL, user_id uuid, restore_epoch bigint NOT NULL,
	operated_by name NOT NULL DEFAULT session_user, created_at timestamptz NOT NULL DEFAULT now()
);` + supportOpsSchema
}

type supportLogView struct {
	ID       string   `json:"id"`
	Name     string   `json:"name"`
	Services []string `json:"services"`
}

var (
	logViewIDPattern    = regexp.MustCompile(`^[a-z][a-z0-9_-]{0,47}$`)
	logOperationPattern = regexp.MustCompile(`^[a-zA-Z0-9][a-zA-Z0-9_.-]{7,127}$`)
)

func validSupportLogViewID(id string) bool { return logViewIDPattern.MatchString(id) }

func validSupportLogView(v supportLogView) bool {
	if !validSupportLogViewID(v.ID) || v.Name == "" || strings.TrimSpace(v.Name) != v.Name ||
		!utf8.ValidString(v.Name) || utf8.RuneCountInString(v.Name) > 64 || len(v.Services) == 0 {
		return false
	}
	for _, r := range v.Name {
		if !unicode.IsPrint(r) {
			return false
		}
	}
	seen := map[string]bool{}
	for _, service := range v.Services {
		if !supportLogService(service) || seen[service] {
			return false
		}
		seen[service] = true
	}
	return true
}

const logReaderActive = `u.state='active' AND u.recovery_state='normal' AND u.deletion_state='none' AND u.pending_operation_id IS NULL`

// The operator's view IDs cannot start with @. This view cannot be assigned to support staff.
const instanceLogViewID = "@instance"

func (a *App) supportLogViews(ctx context.Context, tx pgx.Tx, user User) ([]supportLogView, error) {
	// Recheck the reader in the same snapshot. Removing the last configured view must not expand access.
	rows, err := tx.Query(ctx, `WITH reader AS (
			SELECT u.id,u.admin,u.security_version,i.restore_epoch
			FROM auth.instance i JOIN auth.users u ON u.id=$1
			WHERE i.singleton AND i.deployment_id=$2 AND i.restore_epoch::text=$3 AND u.admin=$4
			AND `+logReaderActive+`
		)
		SELECT v.id,v.name,v.services
		FROM reader r JOIN auth.support_log_views v ON r.admin OR EXISTS (
			SELECT 1 FROM auth.support_log_grants g WHERE g.user_id=r.id AND g.view_id=v.id
			AND g.restore_epoch=r.restore_epoch AND g.security_version=r.security_version
		)
		UNION ALL
		SELECT $5::text,'JobsIM · HTTP 4xx / 5xx',$6::text[] FROM reader
		WHERE admin AND NOT EXISTS (SELECT FROM auth.support_log_views)
		AND NOT EXISTS (SELECT FROM auth.support_log_changes WHERE action='set-log-view')
		ORDER BY id`, user.ID, a.Config.DeploymentID, user.RestoreEpoch, user.Admin, instanceLogViewID, supportLogServices)
	if err != nil {
		return nil, err
	}
	views, err := pgx.CollectRows(rows, pgx.RowToStructByPos[supportLogView])
	if err != nil {
		return nil, err
	}
	for _, v := range views {
		if v.ID != instanceLogViewID && !validSupportLogView(v) {
			return nil, fmt.Errorf("invalid internal log view configuration")
		}
	}
	return views, nil
}

// ApplySupportLogView is local to jobsimops. Never provision an instance or grant admin rights here.
func ApplySupportLogView(ctx context.Context, c Config, mode, operation, id, name, services, user string) error {
	if !validSupportLogViewID(id) || !logOperationPattern.MatchString(operation) {
		return fmt.Errorf("valid --view-id and stable --operation-id required")
	}
	scope := []string{}
	switch mode {
	case "set-log-view":
		scope = strings.Split(services, ",")
		if user != "" || !validSupportLogView(supportLogView{id, name, scope}) {
			return fmt.Errorf("provide a printable --view-name and distinct supported --services without --user-id")
		}
	case "delete-log-view":
		if name != "" || services != "" || user != "" {
			return fmt.Errorf("only --view-id identifies a log view for deletion")
		}
	case "grant-log-view", "revoke-log-view":
		if !validObjectID(user) || name != "" || services != "" {
			return fmt.Errorf("provide --user-id and --view-id without a name or services")
		}
	default:
		return fmt.Errorf("unknown log view operation")
	}
	if strings.TrimSpace(c.DatabaseURL) == "" {
		return fmt.Errorf("JOBS_IM_DATABASE_URL is required")
	}
	c, err := ReadDeploymentAdminConfig(c)
	if err != nil {
		return fmt.Errorf("existing private instance required: %w", err)
	}
	lock, err := maintenanceAdmissionGuard(ctx, c.StateDir)
	if err != nil {
		return err
	}
	defer closeExportFence(lock)
	db, err := operatorConnect(ctx, c.DatabaseURL)
	if err != nil {
		return fmt.Errorf("identity database unavailable")
	}
	defer db.Close(ctx)
	tx, err := db.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var epoch int64
	if err = tx.QueryRow(ctx, `SELECT restore_epoch FROM auth.instance
		WHERE singleton AND deployment_id=$1 FOR SHARE`, c.DeploymentID).Scan(&epoch); err != nil {
		return fmt.Errorf("identity database does not match this instance")
	}

	// Record and apply atomically. Replaying an old grant must never undo a later revocation.
	change, err := tx.Exec(ctx, `INSERT INTO auth.support_log_changes
		(operation_id,action,view_id,view_name,services,user_id,restore_epoch)
		VALUES ($1,$2,$3,$4,$5,NULLIF($6,'')::uuid,$7) ON CONFLICT DO NOTHING`,
		operation, mode, id, name, scope, user, epoch)
	if err != nil {
		return err
	}
	if change.RowsAffected() == 0 {
		var match bool
		err = tx.QueryRow(ctx, `SELECT action=$2 AND view_id=$3 AND view_name=$4 AND services=$5
			AND user_id IS NOT DISTINCT FROM NULLIF($6,'')::uuid AND restore_epoch=$7
			FROM auth.support_log_changes WHERE operation_id=$1`, operation, mode, id, name, scope, user, epoch).Scan(&match)
		if err != nil || !match {
			return fmt.Errorf("log view operation identity already used with different arguments or restore epoch")
		}
		return nil
	}

	switch mode {
	case "set-log-view", "delete-log-view":
		// Replacing a scope invalidates all grants, even when the ID is reused.
		deleted, err := tx.Exec(ctx, `DELETE FROM auth.support_log_views WHERE id=$1`, id)
		if err != nil {
			return err
		}
		if mode == "set-log-view" {
			if _, err = tx.Exec(ctx, `INSERT INTO auth.support_log_views(id,name,services) VALUES ($1,$2,$3)`, id, name, scope); err != nil {
				return err
			}
		} else if deleted.RowsAffected() == 0 {
			return fmt.Errorf("unknown log view")
		}
	case "grant-log-view":
		granted, err := tx.Exec(ctx, `INSERT INTO auth.support_log_grants(user_id,view_id,restore_epoch,security_version)
			SELECT u.id,v.id,$3,u.security_version FROM auth.users u CROSS JOIN auth.support_log_views v
			WHERE u.id=$1 AND v.id=$2 AND NOT u.admin AND `+logReaderActive+` FOR SHARE OF u,v
			ON CONFLICT (user_id,view_id) DO UPDATE SET restore_epoch=excluded.restore_epoch,security_version=excluded.security_version`,
			user, id, epoch)
		if err != nil {
			return err
		}
		if granted.RowsAffected() == 0 {
			return fmt.Errorf("existing view and active non-admin account required")
		}
	case "revoke-log-view":
		if _, err = tx.Exec(ctx, `DELETE FROM auth.support_log_grants WHERE user_id=$1 AND view_id=$2`, user, id); err != nil {
			return err
		}
	}
	return tx.Commit(ctx)
}
