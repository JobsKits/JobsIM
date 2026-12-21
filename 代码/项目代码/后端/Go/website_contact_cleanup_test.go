// Created by Jobs on 2026年12月11日，星期五.

package jobsim

import (
	"context"
	"net/url"
	"os"
	"testing"
	"time"
)

func TestWebsiteContactCleanupPostgres(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_WEBSITE_CONTACT_CLEANUP_DATABASE_URL")
	if dsn == "" {
		t.Skip("Requires a new disposable PostgreSQL database via JOBS_IM_TEST_WEBSITE_CONTACT_CLEANUP_DATABASE_URL")
	}
	address, err := url.Parse(dsn)
	if err != nil || !websiteContactTestDatabase(address) {
		t.Fatal("website contact cleanup test requires a dedicated loopback jobsim_contact_test_* database")
	}
	ctx, cancel := context.WithTimeout(t.Context(), 20*time.Second)
	defer cancel()
	config, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	if err != nil {
		t.Fatal(err)
	}
	control, err := NewApp(ctx, config, "control")
	if err != nil {
		t.Fatal(err)
	}
	defer control.Close()

	var existing int
	if err := control.DB.QueryRow(ctx, `SELECT count(*) FROM control.website_contact_threads`).Scan(&existing); err != nil || existing != 0 {
		t.Fatalf("cleanup fixture requires empty consultation tables: %d (%v)", existing, err)
	}
	exec := func(query string, args ...any) {
		t.Helper()
		if _, err := control.DB.Exec(ctx, query, args...); err != nil {
			t.Fatal(err)
		}
	}
	exec(`UPDATE control.instance SET restore_epoch=2 WHERE singleton`)
	addThread := func(expiresInHours, restoreEpoch int) string {
		t.Helper()
		id := newID()
		exec(`INSERT INTO control.website_contact_threads (id,token_digest,rate_key,expires_at,restore_epoch)
			VALUES ($1,convert_to($1::uuid::text,'UTF8'),'fixture-peer',now()+make_interval(hours=>$2),$3)`, id, expiresInHours, restoreEpoch)
		return id
	}
	addMessage := func(threadID string) string {
		t.Helper()
		id := newID()
		exec(`INSERT INTO control.website_contact_messages (id,thread_id,position,staff,client_id,body,body_digest)
			VALUES ($1,$2,1,false,$3,'fixture-body','fixture-digest')`, id, threadID, newID())
		return id
	}
	addAttachment := func(threadID, messageID string, ageInHours int) string {
		t.Helper()
		id := newID()
		exec(`INSERT INTO control.website_contact_attachments
			(id,thread_id,staff,message_id,position,source_key,filename,size_bytes,uploaded_bytes,updated_at)
			VALUES ($1,$2,false,NULLIF($3,'')::uuid,CASE WHEN $3<>'' THEN 1 END,decode(repeat('11',32),'hex'),
			'fixture.bin',1,1,now()-make_interval(hours=>$4))`, id, threadID, messageID, ageInHours)
		exec(`INSERT INTO control.website_contact_attachment_chunks (attachment_id,chunk_index,data)
			VALUES ($1,0,decode(repeat('00',32),'hex'))`, id)
		return id
	}
	assertRecord := func(table, column, id string, want bool) {
		t.Helper()
		var present bool
		err := control.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM control.website_contact_`+table+` WHERE `+column+`=$1)`, id).Scan(&present)
		if err != nil || present != want {
			t.Fatalf("%s record present=%v, want %v (%v)", table, present, want, err)
		}
	}
	assertAttachment := func(id string, want bool) {
		t.Helper()
		assertRecord("attachments", "id", id, want)
		assertRecord("attachment_chunks", "attachment_id", id, want)
	}

	expired, lockedExpired := addThread(-3, 2), addThread(-4, 2)
	stale, live := addThread(4, 1), addThread(6, 2)
	expiredMessage, liveMessage := addMessage(expired), addMessage(live)
	expiredAttachment := addAttachment(expired, expiredMessage, 4)
	linkedAttachment := addAttachment(live, liveMessage, 4)
	oldStaged := addAttachment(live, "", 2)
	lockedStaged := addAttachment(live, "", 3)
	recentStaged := addAttachment(live, "", 0)

	tx, err := control.DB.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = tx.Rollback(context.Background()) }()
	if _, err := tx.Exec(ctx, `SELECT id FROM control.website_contact_threads WHERE id=$1 FOR UPDATE`, lockedExpired); err != nil {
		t.Fatal(err)
	}
	if _, err := tx.Exec(ctx, `SELECT id FROM control.website_contact_attachments WHERE id=$1 FOR UPDATE`, lockedStaged); err != nil {
		t.Fatal(err)
	}
	if err := control.cleanupWebsiteContact(ctx, 1, 1); err != nil {
		t.Fatal(err)
	}
	assertRecord("threads", "id", expired, false)
	assertRecord("messages", "id", expiredMessage, false)
	assertAttachment(expiredAttachment, false)
	assertAttachment(oldStaged, false)
	assertRecord("threads", "id", lockedExpired, true)
	assertRecord("threads", "id", stale, true)
	assertAttachment(lockedStaged, true)

	if err := tx.Rollback(ctx); err != nil {
		t.Fatal(err)
	}
	if err := control.cleanupWebsiteContact(ctx, 1, 1); err != nil {
		t.Fatal(err)
	}
	assertRecord("threads", "id", lockedExpired, false)
	assertRecord("threads", "id", stale, true)
	assertAttachment(lockedStaged, false)

	worker, stop := context.WithCancel(ctx)
	defer stop()
	control.StartWebsiteContactCleanup(worker)
	deadline := time.Now().Add(3 * time.Second)
	for {
		var present bool
		if err := control.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM control.website_contact_threads WHERE id=$1)`, stale).Scan(&present); err != nil {
			t.Fatal(err)
		}
		if !present {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("control worker did not clean a stale restore generation on startup")
		}
		time.Sleep(10 * time.Millisecond)
	}
	assertRecord("threads", "id", live, true)
	assertRecord("messages", "id", liveMessage, true)
	assertAttachment(linkedAttachment, true)
	assertAttachment(recentStaged, true)
}
