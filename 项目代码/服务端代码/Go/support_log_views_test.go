// support_log_views_test.go
// JobsIM
// Created by Jobs on 2026年12月28日，星期一.

package jobsim

import (
	"net"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"
)

func TestSupportLogViewValidation(t *testing.T) {
	if !validSupportLogView(supportLogView{"chat-1", "聊天与上传", []string{"message", "media"}}) {
		t.Fatal("valid view rejected")
	}
	for _, v := range []supportLogView{
		{instanceLogViewID, "Custom", []string{"message"}},
		{"../other", "Chat", []string{"message"}},
		{strings.Repeat("a", 49), "Chat", []string{"message"}},
		{"chat", " ", []string{"message"}},
		{"chat", "Chat\nMedia", []string{"message"}},
		{"chat", strings.Repeat("长", 65), []string{"message"}},
		{"chat", "Chat", nil},
		{"chat", "Chat", []string{"message", "message"}},
		{"chat", "Chat", []string{"message", "journal"}},
		{"chat", "Chat", []string{"*"}},
	} {
		if validSupportLogView(v) {
			t.Errorf("accepted invalid view %v", v)
		}
	}

	root := filepath.Join(t.TempDir(), "absent")
	err := ApplySupportLogView(t.Context(), Config{DatabaseURL: "invalid", StateDir: root},
		"set-log-view", newID(), "chat", "Chat", "message", "")
	if _, statErr := os.Stat(root); err == nil || !os.IsNotExist(statErr) {
		t.Fatal("operator must never create a missing deployment")
	}
}

func TestSupportLogViewsPostgres(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_SUPPORT_VIEWS_DATABASE_URL")
	if dsn == "" {
		t.Skip("requires a fresh private local jobsim_views_test_* database")
	}
	cfg, err := pgx.ParseConfig(dsn)
	if err != nil || !(net.ParseIP(cfg.Host).IsLoopback() || filepath.IsAbs(cfg.Host)) ||
		!strings.HasPrefix(cfg.Database, "jobsim_views_test_") || len(cfg.Fallbacks) > 0 {
		t.Fatal("expected dedicated loopback or local socket test database without failover")
	}
	ctx := t.Context()
	check := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	db, err := pgx.ConnectConfig(ctx, cfg)
	check(err)
	var empty bool
	err = db.QueryRow(ctx, `SELECT to_regnamespace('auth') IS NULL`).Scan(&empty)
	db.Close(ctx)
	if err != nil || !empty {
		t.Fatal("expected a fresh identity database")
	}
	c, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	check(err)
	a, err := NewApp(ctx, c, "identity")
	check(err)
	defer a.Close()
	reader := User{ID: newID(), RestoreEpoch: "1"}
	root := User{ID: newID(), Admin: true, RestoreEpoch: "1"}
	_, err = a.DB.Exec(ctx, `INSERT INTO auth.users(id,username,display_name,password_hash,admin)
		VALUES ($1,'reader','Reader','fixture',false),($2,'root','Admin','fixture',true)`, reader.ID, root.ID)
	check(err)
	views := func(who User, expected ...string) {
		t.Helper()
		tx, err := a.DB.Begin(ctx)
		check(err)
		defer tx.Rollback(ctx)
		list, err := a.supportLogViews(ctx, tx, who)
		check(err)
		if list == nil || len(list) != len(expected) {
			t.Fatalf("views = %#v, want %v", list, expected)
		}
		for i, v := range list {
			if v.ID != expected[i] || !slices.Equal(v.Services, []string{v.ID}) {
				t.Fatalf("unexpected scope: %v", v)
			}
		}
	}
	update := func(action, op, user string) error {
		return ApplySupportLogView(ctx, c, action+"-log-view", op, "message", "", "", user)
	}
	views(reader)
	views(User{ID: reader.ID, Admin: true, RestoreEpoch: "1"})
	views(User{ID: root.ID, Admin: true, RestoreEpoch: "2"})
	_, err = a.DB.Exec(ctx, `UPDATE auth.users SET state='banned' WHERE id=$1`, root.ID)
	check(err)
	views(root)
	_, err = a.DB.Exec(ctx, `UPDATE auth.users SET state='active' WHERE id=$1`, root.ID)
	check(err)
	for _, id := range []string{"message", "media"} {
		check(ApplySupportLogView(ctx, c, "set-log-view", newID(), id, id, id, ""))
	}
	views(root, "media", "message")
	views(reader)
	views(User{ID: reader.ID, Admin: true, RestoreEpoch: "1"})
	if update("grant", newID(), root.ID) == nil {
		t.Fatal("cannot grant a reader role to an administrator")
	}
	other, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	check(err)
	if ApplySupportLogView(ctx, other, "grant-log-view", newID(), "message", "", "", reader.ID) == nil {
		t.Fatal("mismatched deployment authorized")
	}
	op := newID()
	check(update("grant", op, reader.ID))
	views(reader, "message")
	_, err = a.DB.Exec(ctx, `UPDATE auth.users SET state='banned' WHERE id=$1`, reader.ID)
	check(err)
	views(reader)
	if update("grant", newID(), reader.ID) == nil {
		t.Fatal("banned account received a grant")
	}
	_, err = a.DB.Exec(ctx, `UPDATE auth.users SET state='active' WHERE id=$1`, reader.ID)
	check(err)
	if update("revoke", op, reader.ID) == nil {
		t.Fatal("conflicting operation ID accepted")
	}
	check(update("revoke", newID(), reader.ID))
	check(update("grant", op, reader.ID))
	views(reader)
	check(update("grant", newID(), reader.ID))
	check(ApplySupportLogView(ctx, c, "set-log-view", newID(), "message", "消息", "message", ""))
	views(reader)
	check(update("grant", newID(), reader.ID))
	_, err = a.DB.Exec(ctx, `UPDATE auth.users SET security_version=security_version+1 WHERE id=$1`, reader.ID)
	check(err)
	views(reader)
	check(update("grant", newID(), reader.ID))
	views(reader, "message")
	_, err = a.DB.Exec(ctx, `UPDATE auth.instance SET restore_epoch=2 WHERE singleton`)
	check(err)
	views(root)
	reader.RestoreEpoch, root.RestoreEpoch = "2", "2"
	views(reader)
	if update("grant", op, reader.ID) == nil {
		t.Fatal("replayed old operation after restore")
	}
	check(update("grant", newID(), reader.ID))
	views(reader, "message")
	check(update("delete", newID(), ""))
	views(reader)
	views(root, "media")
	check(ApplySupportLogView(ctx, c, "delete-log-view", newID(), "media", "", "", ""))
	views(root)
	views(reader)
	var changes int
	check(a.DB.QueryRow(ctx, `SELECT count(*) FROM auth.support_log_changes`).Scan(&changes))
	if changes != 11 {
		t.Fatalf("expected eleven distinct committed changes, got %d", changes)
	}
}
