// support_log_capture.go
// JobsIM
// Created by Jobs on 2026年12月28日，星期一.

package jobsim

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httputil"
	"slices"
	"strconv"
	"strings"
	"sync/atomic"
	"time"

	"github.com/jackc/pgx/v5"
)

const (
	supportLogIngest   = "/internal/monitor/support-logs"
	supportTraceHeader = "X-JobsIM-Trace-ID"
	supportCodeHeader  = "X-JobsIM-Diagnostic"
	supportBatchSize   = 128
)

type supportEvent struct {
	At         time.Time     `json:"at"`
	Service    string        `json:"service"`
	Status     int           `json:"status"`
	Code       string        `json:"code"`
	TraceID    string        `json:"traceId"`
	DurationMS int64         `json:"durationMs"`
	ActorID    string        `json:"userId,omitempty"`
	Client     string        `json:"client,omitempty"`
	Version    string        `json:"version,omitempty"`
	Action     string        `json:"action,omitempty"`
	Spans      []supportSpan `json:"spans,omitempty"`
}

type supportCollector struct {
	queue chan supportEvent
	gap   atomic.Bool
}

var supportLogServices = []string{"identity", "directory", "conversation", "message", "media", "control", "governance", "sync"}

func supportLogService(service string) bool {
	return slices.Contains(supportLogServices, service)
}

// Only fixed error categories cross the support boundary. Unknown errors
// retain their HTTP classification, never the original text or resource ID.
func supportDiagnostic(status int, code string) string {
	if status == 0 && code == "NETWORK_ERROR" {
		return code
	}
	switch code {
	case "UNAUTHORIZED", "ACCESS_EXPIRED", "RATE_LIMITED", "DEPENDENCY_UNAVAILABLE",
		"DATABASE_UNAVAILABLE", "RESTORE_GATE_CLOSED", "INVALID_JSON", "NOT_A_MEMBER",
		"HISTORY_NOT_ALLOWED", "IDEMPOTENCY_CONFLICT", "CAPTCHA_INVALID", "INTERNAL":
		return code
	}
	return "HTTP_" + strconv.Itoa(status)
}

func (a *App) observeSupportErrors(proxy *httputil.ReverseProxy, role string, r *http.Request) {
	path := r.URL.Path
	r.Header.Del(supportTraceHeader)
	r.Header.Del(supportDetailHeader)
	if a.supportLogs.queue == nil || !supportLogService(role) || !strings.HasPrefix(path, "/api/") ||
		strings.HasPrefix(path, "/api/admin/") || strings.HasPrefix(path, "/api/support/") ||
		strings.HasPrefix(path, "/api/host") || websiteAdminContactAPI(path) {
		return
	}
	start := time.Now()
	trace := newID()
	r.Header.Set(supportTraceHeader, trace)
	client, version := supportClientMetadata(r)
	action := supportAction(role, r.Method, path)
	capture := func(header http.Header, status int, code string) {
		if status < 400 || status > 599 {
			return
		}
		event := supportEvent{At: time.Now().UTC(), Service: role, Status: status, Code: supportDiagnostic(status, code),
			TraceID: trace, DurationMS: time.Since(start).Milliseconds(), Action: action, Client: client, Version: version}
		a.readSupportDetails(&event, header)
		header.Set(supportTraceHeader, event.TraceID)
		select {
		case a.supportLogs.queue <- event:
		default:
			a.supportLogs.gap.Store(true)
			a.monitorLastFailure.Store(time.Now().UnixMilli())
		}
	}
	proxy.ModifyResponse = func(response *http.Response) error {
		// Anonymous browser startup probes normally return 401.
		if path != "/api/auth/context" || response.StatusCode != http.StatusUnauthorized {
			capture(response.Header, response.StatusCode, response.Header.Get(supportCodeHeader))
		}
		response.Header.Del(supportCodeHeader)
		response.Header.Del(supportDetailHeader)
		return nil
	}
	failed := proxy.ErrorHandler
	proxy.ErrorHandler = func(w http.ResponseWriter, r *http.Request, err error) {
		if r.Context().Err() == nil {
			capture(w.Header(), 503, "DEPENDENCY_UNAVAILABLE")
		}
		failed(w, r, err)
	}
}

type supportBatch struct {
	Events []supportEvent `json:"events"`
	Gap    bool           `json:"gap"`
}

// One bounded queue and one writer per gateway. An unavailable log sink
// must not delay chat, uploads or streaming responses.
func (a *App) StartSupportLogWorker(ctx context.Context) {
	if a.Role == "gateway" {
		a.startRuntimeWorker(ctx, a.flushSupportLogs)
	}
}

func (a *App) flushSupportLogs(ctx context.Context) {
	flush := time.NewTicker(250 * time.Millisecond)
	defer flush.Stop()
	heartbeat := time.NewTicker(20 * time.Second)
	defer heartbeat.Stop()
	batch := supportBatch{Events: make([]supportEvent, 0, supportBatchSize)}
	for ctx.Err() == nil {
		select {
		case <-ctx.Done():
			return
		case event := <-a.supportLogs.queue:
			batch.Events = append(batch.Events, event)
			if len(batch.Events) < supportBatchSize {
				continue
			}
		case <-flush.C:
			if len(batch.Events) == 0 {
				continue
			}
		case <-heartbeat.C:
		}
		batch.Gap = a.supportLogs.gap.Swap(false)
		writeCtx, cancel := context.WithTimeout(ctx, 2*time.Second)
		err := a.rpc(writeCtx, "identity", supportLogIngest, batch, nil)
		cancel()
		if err != nil && ctx.Err() == nil {
			a.monitorLastFailure.Store(time.Now().UnixMilli())
			a.supportLogs.gap.Store(true)
			select {
			case <-ctx.Done():
				return
			case <-time.After(time.Second):
			}
		}
		batch.Events = batch.Events[:0]
	}
}

func init() {
	migrations["identity"] += `
CREATE TABLE IF NOT EXISTS auth.support_events (
 seq bigserial PRIMARY KEY, at timestamptz NOT NULL, service text NOT NULL,
 status smallint NOT NULL CHECK(status BETWEEN 400 AND 599), code text NOT NULL,
 trace_id uuid UNIQUE NOT NULL, duration_ms bigint NOT NULL CHECK (duration_ms >= 0)
);
ALTER TABLE auth.support_events
 ADD COLUMN IF NOT EXISTS actor_id uuid,
 ADD COLUMN IF NOT EXISTS client text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS version text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS action text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS spans jsonb NOT NULL DEFAULT '[]';
CREATE INDEX IF NOT EXISTS support_by_actor ON auth.support_events(actor_id,at) WHERE actor_id IS NOT NULL;
CREATE TABLE IF NOT EXISTS auth.support_client_events (
 seq bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
 client text NOT NULL DEFAULT '', version text NOT NULL DEFAULT '',
 trace_id uuid NOT NULL, actor_id uuid NOT NULL, at timestamptz NOT NULL,
 service text NOT NULL, action text NOT NULL, duration_ms int NOT NULL CHECK(duration_ms BETWEEN 0 AND 300000),
 PRIMARY KEY(trace_id,actor_id)
);
CREATE INDEX IF NOT EXISTS support_clients_time ON auth.support_client_events(at,seq) WHERE service<>'';
CREATE INDEX IF NOT EXISTS support_clients_by_actor ON auth.support_client_events(actor_id,at);
CREATE INDEX IF NOT EXISTS support_by_time ON auth.support_events(at,seq);
CREATE TABLE IF NOT EXISTS auth.support_health (
 singleton boolean PRIMARY KEY CHECK(singleton), started_at timestamptz NOT NULL,
 seen_at timestamptz NOT NULL, gap_at timestamptz, cleaned_at timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS auth.support_queries (
 actor_id uuid NOT NULL, at timestamptz NOT NULL DEFAULT now(), view_id text NOT NULL,
 outcome text NOT NULL, window_start timestamptz, window_end timestamptz,
 filters text NOT NULL, returned integer NOT NULL
);
CREATE INDEX IF NOT EXISTS support_queries_by_time ON auth.support_queries(at);
`
}

func (a *App) ingestSupportLogs(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "gateway" {
		return fail(403, "GATEWAY_REQUIRED", "Gateway required")
	}
	var batch supportBatch
	if err := decode(r, &batch); err != nil {
		return err
	}
	if len(batch.Events) > supportBatchSize {
		return fail(400, "INVALID_BATCH", "Invalid event count")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	now := time.Now().UTC()
	records := make([][]any, 0, len(batch.Events))
	alertServices := map[string]bool{}
	for _, event := range batch.Events {
		if !supportLogService(event.Service) || event.Status < 400 || event.Status > 599 || event.DurationMS < 0 ||
			!validAssetID(event.TraceID) || event.At.Before(now.Add(-time.Minute)) || event.At.After(now.Add(time.Second)) {
			return fail(400, "INVALID_EVENT", "Invalid diagnostic event")
		}

		if (event.ActorID != "" && !validAssetID(event.ActorID)) || supportClient(event.Client) != event.Client ||
			(event.Version != "" && !supportVersion.MatchString(event.Version)) || (event.Action != "" && !validSupportAction(event.Action)) || len(event.Spans) > maxSupportSpans+1 {
			return fail(400, "INVALID_EVENT", "Invalid diagnostics")
		}
		for _, s := range event.Spans {
			if !supportLogService(s.Service) || (!validSupportAction(s.Action) && s.Action != "authorize" && s.Action != "rpc") || s.Status < 100 || s.Status > 599 || s.DurationMS < 0 || s.At.IsZero() {
				return fail(400, "INVALID_EVENT", "Invalid span")
			}
		}
		var actor any
		if event.ActorID != "" {
			actor = event.ActorID
		}
		spans, err := json.Marshal(event.Spans)
		if err != nil {
			return err
		}
		if event.Status >= 500 {
			alertServices[event.Service] = true
		}
		records = append(records, []any{event.At, event.Service, event.Status, supportDiagnostic(event.Status, event.Code), event.TraceID, event.DurationMS, actor, event.Client, event.Version, event.Action, spans})
	}
	start := now
	if len(batch.Events) > 0 && batch.Events[0].At.Before(now) {
		start = batch.Events[0].At
	}
	var cleanup bool
	err = tx.QueryRow(ctx, `INSERT INTO auth.support_health AS h VALUES(true,$2,now(),CASE WHEN $1 THEN now() END,now())
		ON CONFLICT(singleton) DO UPDATE SET seen_at=now(),
		gap_at=CASE WHEN $1 OR h.seen_at < now()-interval '60 seconds' THEN now() ELSE h.gap_at END,
		cleaned_at=CASE WHEN h.cleaned_at < now()-interval '1 minute' THEN now() ELSE h.cleaned_at END
		RETURNING cleaned_at=now()`, batch.Gap, start).Scan(&cleanup)
	if err != nil {
		return err
	}
	if len(records) > 0 {
		_, err = tx.CopyFrom(ctx, pgx.Identifier{"auth", "support_events"}, []string{"at", "service", "status", "code", "trace_id", "duration_ms", "actor_id", "client", "version", "action", "spans"}, pgx.CopyFromRows(records))
		if err != nil {
			return err
		}
	}
	for _, service := range supportLogServices {
		if alertServices[service] {
			if err = recordSupportAlert(ctx, tx, service, now); err != nil {
				return err
			}
		}
	}
	if cleanup {
		_, err = tx.Exec(ctx, `WITH removed AS (
			DELETE FROM auth.support_events WHERE at<now()-interval '24 hours'
			OR seq<=(SELECT max(seq)-100000 FROM auth.support_events) RETURNING at
		) UPDATE auth.support_health SET
			started_at=greatest(started_at,(SELECT max(at) FROM removed)),
			gap_at=CASE WHEN (SELECT max(at) FROM removed)>=now()-interval '24 hours' THEN now() ELSE gap_at END;
		DELETE FROM auth.support_client_events c WHERE c.at<now()-interval '24 hours'
            OR seq<=(SELECT max(seq)-100000 FROM auth.support_client_events)
            OR (c.service='' AND c.at<now()-interval '2 minutes' AND NOT EXISTS (
                SELECT 1 FROM auth.support_events e WHERE e.trace_id=c.trace_id AND e.actor_id=c.actor_id));
		DELETE FROM auth.support_queries WHERE at<now()-interval '30 days';
		DELETE FROM auth.rate_windows WHERE subject LIKE 'support-logs:%' AND window_start < now()-interval '1 day'`+supportOpsCleanup)
		if err != nil {
			return err
		}
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, http.StatusNoContent, nil)
	return nil
}
