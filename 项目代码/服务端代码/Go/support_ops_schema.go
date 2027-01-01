// support_ops_schema.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"context"
	"time"

	"github.com/jackc/pgx/v5"
)

// A ticket preserves only the approved diagnostic snapshot, independent of the event retention window.
// Replacing a configured view invalidates its alert policy together with its grants.
const supportOpsSchema = `
CREATE TABLE IF NOT EXISTS auth.support_tickets (
    id uuid PRIMARY KEY, trace_id uuid UNIQUE NOT NULL, service text NOT NULL,
    status smallint NOT NULL CHECK(status BETWEEN 400 AND 599), code text NOT NULL, at timestamptz NOT NULL,
    created_by uuid NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
    resolved_by uuid, resolved_at timestamptz
);
CREATE INDEX IF NOT EXISTS support_tickets_queue ON auth.support_tickets
    (service,(resolved_at IS NOT NULL),created_at DESC);
CREATE TABLE IF NOT EXISTS auth.support_alert_policy (
    view_id text PRIMARY KEY, custom_view text REFERENCES auth.support_log_views(id) ON DELETE CASCADE,
    threshold integer NOT NULL CHECK(threshold BETWEEN 0 AND 10000),
    updated_by uuid NOT NULL, updated_at timestamptz NOT NULL DEFAULT now(),
    CHECK(custom_view IS NOT DISTINCT FROM nullif(view_id,'@instance'))
);
CREATE TABLE IF NOT EXISTS auth.support_alerts (
    id uuid PRIMARY KEY, view_id text NOT NULL REFERENCES auth.support_alert_policy(view_id) ON DELETE CASCADE,
    service text NOT NULL, failures integer NOT NULL CHECK(failures>0), at timestamptz NOT NULL,
    acknowledged_by uuid, acknowledged_at timestamptz
);
CREATE INDEX IF NOT EXISTS support_alerts_latest ON auth.support_alerts(view_id,service,at DESC);
CREATE INDEX IF NOT EXISTS support_failures_by_service ON auth.support_events(service,at) WHERE status>=500;
`

const supportOpsCleanup = `;
    DELETE FROM auth.support_tickets WHERE resolved_at<now()-interval '30 days';
    DELETE FROM auth.support_alerts WHERE at<now()-interval '30 days';`

// Ingestion owns the support_health row while recording a batch. Each service is evaluated
// once per batch, without relying on a browser polling the workbench.
func recordSupportAlert(ctx context.Context, tx pgx.Tx, service string, now time.Time) error {
	return evaluateSupportAlert(ctx, tx, service, now, "")
}

func evaluateSupportAlert(ctx context.Context, tx pgx.Tx, service string, now time.Time, onlyView string) error {
	_, err := tx.Exec(ctx, `WITH policies AS MATERIALIZED (
        SELECT p.view_id,p.threshold FROM auth.support_alert_policy p
        LEFT JOIN auth.support_log_views v ON v.id=p.custom_view
        WHERE p.threshold>0 AND ($3::text='' OR p.view_id=$3)
        AND ($1=ANY(v.services) OR (p.view_id='@instance'
            AND NOT EXISTS(SELECT FROM auth.support_log_views)
            AND NOT EXISTS(SELECT FROM auth.support_log_changes WHERE action='set-log-view')))
        FOR SHARE OF p
    ), recent AS (
        SELECT count(*)::integer AS total FROM auth.support_events
        WHERE EXISTS(SELECT FROM policies) AND service=$1 AND status>=500
        AND at>$2::timestamptz-interval '5 minutes' AND at<=$2+interval '1 second'
    ), triggered AS (
        SELECT view_id,total FROM policies JOIN recent ON total>=threshold
    ), ongoing AS (
        UPDATE auth.support_alerts a SET failures=greatest(a.failures,t.total)
        FROM triggered t WHERE a.view_id=t.view_id AND a.service=$1 AND a.at>$2-interval '5 minutes'
        RETURNING a.view_id
    )
    INSERT INTO auth.support_alerts(id,view_id,service,failures,at)
    SELECT gen_random_uuid(),view_id,$1,total,$2 FROM triggered t
    WHERE NOT EXISTS(SELECT FROM ongoing o WHERE o.view_id=t.view_id)`, service, now, onlyView)
	return err
}
