// Created by Jobs on 2026年12月11日，星期五.

package jobsim

import (
	"context"
	"errors"
	"log/slog"
	"time"
)

const (
	websiteContactCleanupInterval        = time.Minute
	websiteContactCleanupTimeout         = 5 * time.Second
	websiteContactCleanupThreadLimit     = 32
	websiteContactCleanupAttachmentLimit = 128
)

func (a *App) StartWebsiteContactCleanup(ctx context.Context) {
	if a.Role != "control" {
		return
	}
	a.startRuntimeWorker(ctx, func(ctx context.Context) {
		ticker := time.NewTicker(websiteContactCleanupInterval)
		defer ticker.Stop()
		for ctx.Err() == nil {
			err := a.cleanupWebsiteContact(ctx, websiteContactCleanupThreadLimit, websiteContactCleanupAttachmentLimit)
			if err != nil && ctx.Err() == nil {
				slog.Warn("website contact cleanup failed", "error", err)
			}
			select {
			case <-ctx.Done():
				return
			case <-ticker.C:
			}
		}
	})
}

func (a *App) cleanupWebsiteContact(ctx context.Context, threadLimit, attachmentLimit int) error {
	// Leave rows locked by a concurrent send or upload for the next cycle.
	threads, cancelThreads := context.WithTimeout(ctx, websiteContactCleanupTimeout)
	_, threadErr := a.DB.Exec(threads, `WITH due AS (
		SELECT id FROM control.website_contact_threads
		WHERE expires_at<=now() OR restore_epoch<>(SELECT restore_epoch FROM control.instance WHERE singleton)
		ORDER BY expires_at,id LIMIT $1 FOR UPDATE SKIP LOCKED
	)
	DELETE FROM control.website_contact_threads t USING due WHERE t.id=due.id`, threadLimit)
	cancelThreads()

	attachments, cancelAttachments := context.WithTimeout(ctx, websiteContactCleanupTimeout)
	_, attachmentErr := a.DB.Exec(attachments, `WITH due AS (
		SELECT id FROM control.website_contact_attachments
		WHERE message_id IS NULL AND updated_at<=now()-interval '1 hour'
		ORDER BY updated_at,id LIMIT $1 FOR UPDATE SKIP LOCKED
	)
	DELETE FROM control.website_contact_attachments f USING due WHERE f.id=due.id`, attachmentLimit)
	cancelAttachments()
	return errors.Join(threadErr, attachmentErr)
}
