// support_ops.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"context"
	"errors"
	"net/http"
	"slices"
	"time"

	"github.com/jackc/pgx/v5"
)

type supportOperation struct {
	ViewID    string `json:"viewId"`
	Action    string `json:"action"`
	TraceID   string `json:"traceId"`
	ID        string `json:"id"`
	Threshold *int   `json:"threshold"`
	Language  string `json:"language"`
}

func (q supportOperation) valid() bool {
	if q.ViewID != instanceLogViewID && !validSupportLogViewID(q.ViewID) {
		return false
	}
	if !slices.Contains([]string{"", "zh-CN", "zh-TW", "en", "ja", "ko", "de", "fr", "es", "ru", "bo"}, q.Language) {
		return false
	}
	switch q.Action {
	case "list":
		return q.TraceID == "" && q.ID == "" && q.Threshold == nil
	case "create", "analyze":
		return validAssetID(q.TraceID) && q.ID == "" && q.Threshold == nil
	case "resolve", "ack":
		return validAssetID(q.ID) && q.TraceID == "" && q.Threshold == nil
	case "configure":
		return q.ID == "" && q.TraceID == "" && q.Threshold != nil && *q.Threshold >= 0 && *q.Threshold <= 10000
	}
	return false
}

type supportTicket struct {
	ID       string    `json:"id"`
	TraceID  string    `json:"traceId"`
	Service  string    `json:"service"`
	Status   int       `json:"status"`
	Code     string    `json:"code"`
	At       time.Time `json:"at"`
	Resolved bool      `json:"resolved"`
}

type supportAlert struct {
	ID           string    `json:"id"`
	Service      string    `json:"service"`
	Count        int       `json:"count"`
	At           time.Time `json:"at"`
	Acknowledged bool      `json:"acknowledged"`
}

type supportOperationsResult struct {
	Admin     bool            `json:"admin"`
	AIEnabled bool            `json:"aiEnabled"`
	Threshold int             `json:"threshold"`
	Tickets   []supportTicket `json:"tickets"`
	Alerts    []supportAlert  `json:"alerts"`
	Analysis  string          `json:"analysis,omitempty"`
	Source    string          `json:"source,omitempty"`
}

func (a *App) supportOperations(w http.ResponseWriter, r *http.Request) error {
	ctx, cancel := context.WithTimeout(r.Context(), 7*time.Second)
	defer cancel()
	r = r.WithContext(ctx)
	user, err := a.current(r)
	if err != nil {
		return err
	}
	if err = a.rate(ctx, "support-logs:ops:"+user.ID, 30); err != nil {
		return err
	}

	var q supportOperation
	valid := decodeSupportRequest(w, r, &q) && q.valid()
	if valid && q.Action == "analyze" {
		if err = a.rate(ctx, "support-logs:analysis:"+user.ID, 5); err != nil {
			return err
		}
	}
	tx, err := a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead})
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	views, err := a.supportLogViews(ctx, tx, user)
	if err != nil {
		return err
	}

	// Only a validated action and an authorized view may enter the audit.
	viewID, action := "", "invalid"
	if valid {
		action = q.Action
	}
	result := supportOperationsResult{Admin: user.Admin, AIEnabled: supportAIEnabled()}
	audit := func(tx pgx.Tx, outcome string, reject error) error {
		_, err := tx.Exec(ctx, `INSERT INTO auth.support_queries(actor_id,view_id,outcome,filters,returned)
            VALUES($1,$2,$3,$4,$5)`, user.ID, viewID, outcome, "ops:"+action, len(result.Tickets)+len(result.Alerts))
		if err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		return reject
	}
	denied := fail(403, "LOG_VIEW_REQUIRED", "Log view permission required")
	if len(views) == 0 {
		return audit(tx, "denied", denied)
	}
	if !valid {
		return audit(tx, "invalid", fail(400, "INVALID_LOG_OPERATION", "Check the operation and fields"))
	}
	index := slices.IndexFunc(views, func(v supportLogView) bool { return v.ID == q.ViewID })
	if index < 0 {
		return audit(tx, "denied", denied)
	}
	viewID = q.ViewID
	if !user.Admin && (q.Action == "resolve" || q.Action == "ack" || q.Action == "configure") {
		return audit(tx, "denied", fail(403, "LOG_ADMIN_REQUIRED", "Administrator permission required"))
	}
	services := views[index].Services
	event, err := q.apply(ctx, tx, user.ID, services)
	if errors.Is(err, pgx.ErrNoRows) {
		return audit(tx, "missing", fail(404, "LOG_ITEM_NOT_FOUND", "Item unavailable"))
	}
	if err != nil {
		return err
	}
	// Audit the model call before releasing the connection. Recheck the session and scope
	// after inference so a revoked request cannot receive data or be logged as successful.
	if q.Action == "analyze" {
		if result.AIEnabled {
			if err = audit(tx, "started", nil); err != nil {
				return err
			}
		}
		result.Analysis, result.Source = supportAnalysis(ctx, event, q.Language)
		if result.AIEnabled {
			current, authErr := a.current(r)
			tx, err = a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead})
			if err != nil {
				return err
			}
			defer tx.Rollback(ctx)
			if authErr != nil {
				return audit(tx, "denied", authErr)
			}
			if current.ID != user.ID || current.Admin != user.Admin || current.RestoreEpoch != user.RestoreEpoch {
				return audit(tx, "denied", denied)
			}
			active, err := a.supportLogViews(ctx, tx, current)
			if err != nil {
				return err
			}
			if !slices.ContainsFunc(active, func(v supportLogView) bool {
				return v.ID == viewID && slices.Equal(v.Services, services)
			}) {
				return audit(tx, "denied", denied)
			}
		}
	}
	if err = result.list(ctx, tx, viewID, services); err != nil {
		return err
	}
	if err = audit(tx, "allowed", nil); err != nil {
		return err
	}
	respond(w, http.StatusOK, result)
	return nil
}

func (q supportOperation) apply(ctx context.Context, tx pgx.Tx, actor string, services []string) (supportTicket, error) {
	var event supportTicket
	var err error
	switch q.Action {
	case "create", "analyze":
		err = tx.QueryRow(ctx, `SELECT trace_id::text,service,status,code,at FROM auth.support_events
            WHERE trace_id=$1 AND service=ANY($2::text[]) AND at>=now()-interval '24 hours' AND at<=now()`,
			q.TraceID, services).Scan(&event.TraceID, &event.Service, &event.Status, &event.Code, &event.At)
		if err != nil {
			return event, err
		}
		event.Code = supportDiagnostic(event.Status, event.Code)
		if q.Action == "create" {
			_, err = tx.Exec(ctx, `INSERT INTO auth.support_tickets(id,trace_id,service,status,code,at,created_by)
                VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(trace_id) DO NOTHING`,
				newID(), event.TraceID, event.Service, event.Status, event.Code, event.At, actor)
		}
	case "resolve":
		err = tx.QueryRow(ctx, `UPDATE auth.support_tickets SET resolved_by=coalesce(resolved_by,$1),resolved_at=coalesce(resolved_at,now())
            WHERE id=$2 AND service=ANY($3::text[]) RETURNING id::text`, actor, q.ID, services).Scan(&event.ID)
	case "ack":
		err = tx.QueryRow(ctx, `UPDATE auth.support_alerts SET acknowledged_by=coalesce(acknowledged_by,$1),
            acknowledged_at=coalesce(acknowledged_at,now()) WHERE id=$2 AND service=ANY($3::text[]) AND view_id=$4
            RETURNING id::text`, actor, q.ID, services, q.ViewID).Scan(&event.ID)
	case "configure":
		_, err = tx.Exec(ctx, `INSERT INTO auth.support_alert_policy(view_id,custom_view,threshold,updated_by)
            VALUES($1,nullif($1,'@instance'),$2,$3)
            ON CONFLICT(view_id) DO UPDATE SET threshold=excluded.threshold,updated_by=excluded.updated_by,updated_at=now()`,
			q.ViewID, *q.Threshold, actor)
		if err == nil && *q.Threshold > 0 {
			now := time.Now().UTC()
			for _, service := range services {
				if err = evaluateSupportAlert(ctx, tx, service, now, q.ViewID); err != nil {
					break
				}
			}
		}
	}
	return event, err
}

func (result *supportOperationsResult) list(ctx context.Context, tx pgx.Tx, viewID string, services []string) error {
	err := tx.QueryRow(ctx, `SELECT coalesce((SELECT threshold FROM auth.support_alert_policy WHERE view_id=$1),0)`, viewID).Scan(&result.Threshold)
	if err != nil {
		return err
	}
	rows, err := tx.Query(ctx, `SELECT id::text,trace_id::text,service,status,code,at,resolved_at IS NOT NULL
        FROM auth.support_tickets WHERE service=ANY($1::text[])
        ORDER BY resolved_at IS NOT NULL,created_at DESC,id LIMIT 50`, services)
	if err != nil {
		return err
	}
	result.Tickets, err = pgx.CollectRows(rows, pgx.RowToStructByPos[supportTicket])
	if err != nil {
		return err
	}
	for i, ticket := range result.Tickets {
		result.Tickets[i].Code = supportDiagnostic(ticket.Status, ticket.Code)
	}
	rows, err = tx.Query(ctx, `SELECT id::text,service,failures,at,acknowledged_at IS NOT NULL
        FROM auth.support_alerts WHERE view_id=$1 AND service=ANY($2::text[])
        ORDER BY acknowledged_at IS NOT NULL,at DESC,id LIMIT 50`, viewID, services)
	if err != nil {
		return err
	}
	result.Alerts, err = pgx.CollectRows(rows, pgx.RowToStructByPos[supportAlert])
	return err
}
