// support_log_timeline.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"slices"
	"sort"
	"time"

	"github.com/jackc/pgx/v5"
)

func decodeSupportRequest(w http.ResponseWriter, r *http.Request, target any) bool {
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048))
	decoder.DisallowUnknownFields()
	return decoder.Decode(target) == nil && decoder.Decode(new(any)) == io.EOF
}

func (a *App) supportClientReport(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	if err = a.rate(ctx, "support-logs:client:"+user.ID, 30); err != nil {
		return err
	}
	var q struct {
		TraceID    string    `json:"traceId"`
		DurationMS *int      `json:"durationMs"`
		At         time.Time `json:"at"`
		Service    string    `json:"service"`
		Action     string    `json:"action"`
	}
	invalid := fail(400, "INVALID_CLIENT_EVENT", "Invalid client diagnostics")
	if !decodeSupportRequest(w, r, &q) || q.DurationMS == nil || *q.DurationMS < 0 || *q.DurationMS > 300000 {
		return invalid
	}
	now := time.Now().UTC()
	if q.TraceID != "" {
		if !validAssetID(q.TraceID) || !q.At.IsZero() || q.Service != "" || q.Action != "" {
			return invalid
		}
		q.At = now
	} else {
		if !supportLogService(q.Service) || !validSupportAction(q.Action) || q.At.Before(now.Add(-time.Hour)) || q.At.After(now.Add(time.Second)) {
			return invalid
		}
		q.TraceID = newID()
	}
	// 避免暴露排查码是否存在。先于网关批次到达时，后续按账号和排查码同时匹配。
	client, version := supportClientMetadata(r)
	_, err = a.DB.Exec(ctx, `INSERT INTO auth.support_client_events(trace_id,actor_id,at,service,action,duration_ms,client,version)
        VALUES($1,$2,$3,$4,$5,$6,$7,$8) ON CONFLICT DO NOTHING`, q.TraceID, user.ID, q.At, q.Service, q.Action, *q.DurationMS, client, version)
	if err != nil {
		return err
	}
	respond(w, http.StatusAccepted, map[string]bool{"accepted": true})
	return nil
}

type supportStep struct {
	supportSpan
	TraceID string `json:"traceId"`
	Source  string `json:"source"`
	Code    string `json:"code,omitempty"`
}

func (a *App) supportTimeline(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	if err = a.rate(ctx, "support-logs:timeline:"+user.ID, 30); err != nil {
		return err
	}
	var q struct {
		ViewID  string `json:"viewId"`
		TraceID string `json:"traceId"`
	}
	valid := decodeSupportRequest(w, r, &q) && validAssetID(q.TraceID) && (q.ViewID == instanceLogViewID || validSupportLogViewID(q.ViewID))
	tx, err := a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead})
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	views, err := a.supportLogViews(ctx, tx, user)
	if err != nil {
		return err
	}
	var events []supportStep
	audit := func(id, outcome string, reject error) error {
		_, err := tx.Exec(ctx, `INSERT INTO auth.support_queries(actor_id,view_id,outcome,filters,returned)
            VALUES($1,$2,$3,'timeline',$4)`, user.ID, id, outcome, len(events))
		if err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		if reject != nil {
			return reject
		}
		respond(w, 200, map[string]any{"events": events})
		return nil
	}
	if !valid {
		return audit("", "invalid", fail(400, "INVALID_LOG_QUERY", "Invalid timeline request"))
	}
	idx := slices.IndexFunc(views, func(v supportLogView) bool { return v.ID == q.ViewID })
	if idx < 0 {
		return audit("", "denied", fail(403, "LOG_VIEW_REQUIRED", "Log view permission required"))
	}
	events, err = supportTimelineEvents(ctx, tx, q.TraceID, views[idx].Services, user.Admin)
	if err != nil {
		return err
	}
	if len(events) == 0 {
		return audit(q.ViewID, "missing", fail(404, "LOG_TRACE_NOT_FOUND", "Trace unavailable"))
	}
	return audit(q.ViewID, "allowed", nil)
}

func supportTimelineEvents(ctx context.Context, tx pgx.Tx, trace string, services []string, admin bool) ([]supportStep, error) {
	var at time.Time
	var actor *string
	err := tx.QueryRow(ctx, `SELECT at,actor_id::text FROM auth.support_events
        WHERE trace_id=$1 AND service=ANY($2::text[]) AND at>=now()-interval '24 hours'
        UNION ALL SELECT at,actor_id::text FROM auth.support_client_events
        WHERE trace_id=$1 AND service=ANY($2::text[]) AND at>=now()-interval '24 hours'`, trace, services).Scan(&at, &actor)
	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	if !admin {
		actor = nil
	}

	// 技术客服仅见本次请求。管理员可同时查看本视图内同一账号前后五分钟的异常。
	rows, err := tx.Query(ctx, `SELECT e.trace_id::text,e.at,e.service,e.action,e.status,e.code,e.duration_ms,e.spans,c.at,c.duration_ms
        FROM auth.support_events e LEFT JOIN auth.support_client_events c
        ON c.actor_id=e.actor_id AND c.trace_id=e.trace_id AND c.service='' AND c.at BETWEEN e.at-interval '1 minute' AND e.at+interval '5 minutes'
        WHERE e.at>=now()-interval '24 hours' AND e.service=ANY($1::text[])
        AND (e.trace_id=$2 OR (e.actor_id=$3 AND e.at BETWEEN $4::timestamptz-interval '5 minutes' AND $4+interval '5 minutes'))
        ORDER BY (e.trace_id=$2) DESC,abs(extract(epoch FROM e.at-$4)),e.seq DESC LIMIT 30`, services, trace, actor, at)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var events []supportStep
	for rows.Next() {
		var step supportStep
		var spans []supportSpan
		var clientAt *time.Time
		var duration *int64
		if err = rows.Scan(&step.TraceID, &step.At, &step.Service, &step.Action, &step.Status, &step.Code, &step.DurationMS, &spans, &clientAt, &duration); err != nil {
			return nil, err
		}
		if step.Action == "" {
			step.Action = "request"
		}
		step.Source = "gateway"
		step.Code = supportDiagnostic(step.Status, step.Code)
		for _, span := range spans {
			if slices.Contains(services, span.Service) {
				events = append(events, supportStep{supportSpan: span, Source: "service", TraceID: step.TraceID})
			}
		}
		events = append(events, step)
		if clientAt != nil && duration != nil {
			step.Source = "client"
			step.At = *clientAt
			step.DurationMS = *duration
			events = append(events, step)
		}
	}
	if err = rows.Err(); err != nil {
		return nil, err
	}
	rows, err = tx.Query(ctx, `SELECT trace_id::text,at,service,action,duration_ms FROM auth.support_client_events
            WHERE service=ANY($2::text[]) AND at>=now()-interval '24 hours'
            AND (trace_id=$4 OR (actor_id=$1 AND at BETWEEN $3::timestamptz-interval '5 minutes' AND $3+interval '5 minutes'))
            ORDER BY (trace_id=$4) DESC,abs(extract(epoch FROM at-$3)),seq DESC LIMIT 30`, actor, services, at, trace)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		step := supportStep{Source: "client", Code: "NETWORK_ERROR"}
		if err = rows.Scan(&step.TraceID, &step.At, &step.Service, &step.Action, &step.DurationMS); err != nil {
			return nil, err
		}
		events = append(events, step)
	}
	if err = rows.Err(); err != nil {
		return nil, err
	}
	sort.SliceStable(events, func(i, j int) bool { return events[i].At.Before(events[j].At) })
	return events, nil
}
