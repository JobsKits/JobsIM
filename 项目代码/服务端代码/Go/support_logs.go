// support_logs.go
// JobsIM
// Created by Jobs on 2026年12月28日，星期一.

package jobsim

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

type supportSearch struct {
	ViewID  string    `json:"viewId"`
	Minutes int       `json:"minutes"`
	From    time.Time `json:"from"`
	To      time.Time `json:"to"`
	Query   string    `json:"query"`
	Before  int64     `json:"before"`
	Scene   string    `json:"scene"`
	User    string    `json:"user"`
	Client  string    `json:"client"`
	Version string    `json:"version"`
}

type supportFilter struct {
	service, level, code, traceID string
	status                        int
	fields                        []string
}

var supportCode = regexp.MustCompile(`^[A-Z][A-Z0-9_]{0,63}$`)

// Parse a small, explicit grammar. No query fragment becomes SQL or a column name.
func (f *supportFilter) parse(input string) bool {
	if len(input) > 512 {
		return false
	}
	words := strings.Fields(input)
	and := false
	for i, word := range words {
		if strings.EqualFold(word, "AND") {
			if i == 0 || and || i == len(words)-1 {
				return false
			}
			and = true
			continue
		}
		and = false
		field, value, ok := strings.Cut(strings.ToLower(word), ":")
		if !ok {
			if len(words) != 1 {
				return false
			}
			value = field
			switch {
			case validAssetID(value):
				field = "traceid"
			case len(value) == 3 && value[0] >= '0' && value[0] <= '9':
				field = "status"
			default:
				field = "code"
			}
		}
		if len(value) > 1 && value[0] == '"' && value[len(value)-1] == '"' {
			value = value[1 : len(value)-1]
		}
		if value == "" || slices.Contains(f.fields, field) {
			return false
		}
		switch field {
		case "service":
			if !supportLogService(value) {
				return false
			}
			f.service = value
		case "level":
			if value != "error" && value != "warn" {
				return false
			}
			f.level = value
		case "traceid":
			if !validAssetID(value) {
				return false
			}
			f.traceID = value
		case "status":
			status, err := strconv.Atoi(value)
			if err != nil || len(value) != 3 || status < 400 || status > 599 {
				return false
			}
			f.status = status
		case "code":
			f.code = strings.ToUpper(value)
			if !supportCode.MatchString(f.code) {
				return false
			}
		default:
			return false
		}
		f.fields = append(f.fields, field)
	}
	return true
}

func (q *supportSearch) window(now time.Time) bool {
	if q.Before < 0 || q.Before > 1<<53-1 || (q.ViewID != instanceLogViewID && !validSupportLogViewID(q.ViewID)) {
		return false
	}
	// Later pages keep the first page's end point, even if new errors arrive.
	switch q.Minutes {
	case 5, 15, 30, 60, 360, 1440:
		span := time.Duration(q.Minutes) * time.Minute
		if q.From.IsZero() && q.To.IsZero() {
			q.From, q.To = now.Add(-span), now
		} else if q.Before == 0 || q.To.Sub(q.From) > span {
			return false
		}
	case 0:
	default:
		return false
	}
	cutoff := now.Add(-24 * time.Hour)
	if q.Before > 0 && q.From.Before(cutoff) && !q.From.IsZero() {
		q.From = cutoff
	}
	return !q.From.Before(cutoff) && !q.To.After(now) && q.To.Sub(q.From) >= time.Millisecond
}

type supportItem struct {
	supportEvent
	Level string `json:"level"`
}

type supportResult struct {
	Stats      supportStats  `json:"stats"`
	From       time.Time     `json:"from"`
	To         time.Time     `json:"to"`
	OldestAt   time.Time     `json:"oldestAt"`
	Limited    bool          `json:"limited"`
	Items      []supportItem `json:"items"`
	Buckets    [12]int       `json:"buckets"`
	Total      int           `json:"total"`
	NextBefore int64         `json:"nextBefore"`
}

func (a *App) supportLogAccess(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	views, err := a.supportLogViews(ctx, tx, user)
	if err != nil {
		return err
	}
	respond(w, 200, map[string]any{"allowed": user.Admin || len(views) > 0, "views": views, "admin": user.Admin, "aiEnabled": supportAIEnabled(), "advanced": true})
	return nil
}

func (a *App) querySupportLogs(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	if err = a.rate(ctx, "support-logs:"+user.ID, 30); err != nil {
		return err
	}
	var q supportSearch
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096))
	decoder.DisallowUnknownFields()
	valid := decoder.Decode(&q) == nil && decoder.Decode(new(any)) == io.EOF
	tx, err := a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead})
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	views, err := a.supportLogViews(ctx, tx, user)
	if err != nil {
		return err
	}
	var filter supportFilter
	// Commit the audit before releasing data. Only approved field names,
	// not the search text or arbitrary user-supplied IDs, enter the audit.
	audit := func(view, outcome string, result *supportResult, reject error) error {
		var from, to *time.Time
		count := 0
		if result != nil {
			from, to, count = &result.From, &result.To, len(result.Items)
		}
		_, err := tx.Exec(ctx, `INSERT INTO auth.support_queries(actor_id,view_id,outcome,window_start,window_end,filters,returned)
			VALUES($1,$2,$3,$4,$5,$6,$7)`, user.ID, view, outcome, from, to, strings.Join(filter.fields, ","), count)
		if err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		if reject != nil {
			return reject
		}
		respond(w, 200, result)
		return nil
	}
	denied := fail(403, "LOG_VIEW_REQUIRED", "Log view permission required")
	if len(views) == 0 {
		return audit("", "denied", nil, denied)
	}
	if !valid || !q.window(time.Now().UTC()) || !filter.parse(q.Query) || !filter.additional(q) {
		return audit("", "invalid", nil, fail(400, "INVALID_LOG_QUERY", "Check the search fields and time range"))
	}
	idx := slices.IndexFunc(views, func(v supportLogView) bool { return v.ID == q.ViewID })
	if (q.User != "" && !user.Admin) || idx < 0 || filter.service != "" && !slices.Contains(views[idx].Services, filter.service) {
		return audit("", "denied", nil, denied)
	}
	services := views[idx].Services
	if filter.service != "" {
		services = []string{filter.service}
	}
	result, err := a.searchSupportEvents(ctx, tx, q, services, filter, user.Admin)
	if err != nil {
		return err
	}
	return audit(q.ViewID, "allowed", result, nil)
}

func (f *supportFilter) additional(q supportSearch) bool {
	switch q.Scene {
	case "":
	case "login", "send", "upload", "sync", "account", "rate", "server", "network":
		f.fields = append(f.fields, "scene")
	default:
		return false
	}
	if q.Client != "" {
		if supportClient(q.Client) != q.Client {
			return false
		}
		f.fields = append(f.fields, "client")
	}
	if q.Version != "" {
		if !supportVersion.MatchString(q.Version) {
			return false
		}
		f.fields = append(f.fields, "version")
	}
	if q.User != "" {
		if strings.TrimSpace(q.User) == "" || len(q.User) > 256 || strings.ContainsRune(q.User, 0) {
			return false
		}
		f.fields = append(f.fields, "user")
	}
	return true
}

type supportStats struct {
	Warn     int                 `json:"warn"`
	Error    int                 `json:"error"`
	Users    int                 `json:"users"`
	Services int                 `json:"services"`
	Previous *int                `json:"previous,omitempty"`
	SeenAt   *time.Time          `json:"seenAt,omitempty"`
	Groups   []supportIssueGroup `json:"groups"`
	Rankings []supportRanking    `json:"rankings"`
}

type supportIssueGroup struct {
	Service string    `json:"service"`
	Status  int       `json:"status"`
	Code    string    `json:"code"`
	Count   int       `json:"count"`
	LastAt  time.Time `json:"lastAt"`
	TraceID string    `json:"traceId"`
}

type supportRanking struct {
	Service string `json:"service"`
	Count   int    `json:"count"`
}

// 三个查询共用视图、时间和筛选条件。账号匹配仅对管理员开放，不返回姓名、手机号或绑定摘要。
// 客户端离线自报单独查询，不进入网关统计、上一周期和服务告警。
const supportSource = `(
    SELECT seq,at,service,status,code,trace_id,duration_ms,actor_id,client,version,action
    FROM auth.support_events WHERE $8::text<>'network'
    UNION ALL
    SELECT seq,at,service,0,'NETWORK_ERROR',trace_id,duration_ms,actor_id,client,version,action
    FROM auth.support_client_events WHERE $8::text='network' AND service<>''
) AS events`

const supportWhere = ` FROM ` + supportSource + ` WHERE service=ANY($1::text[]) AND at >= $2 AND at < $3
    AND ($4::text='' OR code=$4) AND ($5::int=0 OR status=$5)
    AND ($6::text='' OR (status>=500)=($6='error'))
    AND ($7::uuid IS NULL OR trace_id=$7)
    AND ($8::text IN ('','network') OR action=$8 OR ($8='rate' AND status=429) OR ($8='server' AND status>=500))
    AND ($9::text='' OR client=$9) AND ($10::text='' OR version=$10)
    AND ($11::uuid[] IS NULL OR actor_id=ANY($11))`

// 总量、去重和分组取自同一快照，分页游标仅作用于明细。
const supportSummary = `WITH matched AS MATERIALIZED (
    SELECT seq,at,service,status,code,trace_id,actor_id,
        width_bucket(extract(epoch FROM at),extract(epoch FROM $2::timestamptz),
          extract(epoch FROM $3::timestamptz),12) AS bucket ` + supportWhere + `
), groups AS (
    SELECT service,status,code,count(*) AS count,max(at) AS "lastAt",
        (array_agg(trace_id ORDER BY at DESC,seq DESC))[1] AS "traceId"
    FROM matched GROUP BY service,status,code ORDER BY count DESC,"lastAt" DESC,service,status,code LIMIT 50
), rankings AS (
    SELECT service,count(*) AS count FROM matched GROUP BY service ORDER BY count DESC,service
), histogram AS (
    SELECT bucket,count(*) AS n FROM matched GROUP BY bucket
)
SELECT count(*) FILTER (WHERE status<500),count(*) FILTER (WHERE status>=500),count(DISTINCT actor_id),
    (SELECT coalesce(jsonb_agg(groups),'[]') FROM groups),
    (SELECT coalesce(jsonb_agg(rankings),'[]') FROM rankings),
    ARRAY(SELECT coalesce(n,0)::int FROM generate_series(1,12) b LEFT JOIN histogram ON b=bucket ORDER BY b)
FROM matched`

// 昵称归通讯录服务所有。仅对当前视图、筛选和比较时段内出现的账号批量核对现用昵称。
// nil 表示未按人查询，空切片表示查无此人，不能退回全量。
func (a *App) supportUserIDs(ctx context.Context, tx pgx.Tx, name string, args []any) ([]string, error) {
	name = strings.TrimSpace(name)
	if name == "" {
		return nil, nil
	}
	if validAssetID(name) {
		return []string{strings.ToLower(name)}, nil
	}
	if phone, ok := normalizeContactBinding("phone", name); ok {
		rows, err := tx.Query(ctx, `SELECT user_id::text FROM auth.contact_binding_claims WHERE kind='phone' AND value_digest=$1`, a.contactBindingDigest("phone", phone))
		if err != nil {
			return nil, err
		}
		return pgx.CollectRows(rows, pgx.RowTo[string])
	}
	if handle, ok := strings.CutPrefix(name, "@"); ok {
		rows, err := tx.Query(ctx, `SELECT id::text FROM auth.users WHERE username=$1 AND state<>'tombstoned'`, handle)
		if err != nil {
			return nil, err
		}
		return pgx.CollectRows(rows, pgx.RowTo[string])
	}
	rows, err := tx.Query(ctx, `SELECT u.id::text,u.username,u.display_name FROM auth.users u
        JOIN (SELECT DISTINCT actor_id`+supportWhere+`) e ON u.id=e.actor_id WHERE u.state<>'tombstoned'`, args...)
	if err != nil {
		return nil, err
	}
	candidates, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (User, error) {
		var u User
		err := r.Scan(&u.ID, &u.Username, &u.DisplayName)
		return u, err
	})
	if err != nil {
		return nil, err
	}
	ids := []string{}
	for batch := range slices.Chunk(candidates, 200) {
		if err = a.hydrateProfiles(ctx, batch); err != nil {
			return nil, err
		}
		for _, u := range batch {
			if u.Username == name || u.DisplayName == name {
				ids = append(ids, u.ID)
			}
		}
	}
	return ids, nil
}

func (a *App) searchSupportEvents(ctx context.Context, tx pgx.Tx, q supportSearch, services []string, f supportFilter, admin bool) (*supportResult, error) {
	result := &supportResult{From: q.From, To: q.To, Items: []supportItem{}, OldestAt: q.To, Limited: true}
	stats := &result.Stats
	var gap *time.Time
	err := tx.QueryRow(ctx, `SELECT started_at,seen_at,gap_at,seen_at<now()-interval '60 seconds' OR coalesce(gap_at >= $1,false)
        FROM auth.support_health WHERE singleton`, q.From).Scan(&result.OldestAt, &stats.SeenAt, &gap, &result.Limited)
	if err != nil && err != pgx.ErrNoRows {
		return nil, err
	}
	if q.Scene == "network" {
		stats.SeenAt = nil
		result.Limited = true
		result.OldestAt = q.From
	}
	var trace any
	if f.traceID != "" {
		trace = f.traceID
	}
	args := []any{services, q.From, q.To, f.code, f.status, f.level, trace, q.Scene, q.Client, q.Version, nil}
	previous := q.From.Add(-q.To.Sub(q.From))
	compare := q.Scene != "network" && !result.Limited && !previous.Before(time.Now().Add(-24*time.Hour)) && !previous.Before(result.OldestAt) && (gap == nil || gap.Before(previous))
	if q.User != "" {
		scope := slices.Clone(args)
		if compare {
			scope[1] = previous
		}
		ids, err := a.supportUserIDs(ctx, tx, q.User, scope)
		if err != nil {
			return nil, err
		}
		if ids == nil {
			ids = []string{}
		}
		args[10] = ids
	}
	err = tx.QueryRow(ctx, supportSummary, args...).Scan(&stats.Warn, &stats.Error, &stats.Users, &stats.Groups, &stats.Rankings, &result.Buckets)
	if err != nil {
		return nil, err
	}
	result.Total = stats.Warn + stats.Error
	stats.Services = len(stats.Rankings)
	for i, g := range stats.Groups {
		stats.Groups[i].Code = supportDiagnostic(g.Status, g.Code)
	}
	if compare {
		prior := slices.Clone(args)
		prior[1], prior[2] = previous, q.From
		stats.Previous = new(int)
		if err = tx.QueryRow(ctx, "SELECT count(*)"+supportWhere, prior...).Scan(stats.Previous); err != nil {
			return nil, err
		}
	}
	rows, err := tx.Query(ctx, `SELECT seq,at,service,status,code,trace_id::text,duration_ms,client,version,action,
        CASE WHEN $13::boolean THEN coalesce(actor_id::text,'') ELSE '' END`+supportWhere+
		` AND ($12::bigint=0 OR (at,seq) < (SELECT at,seq FROM `+supportSource+`
        WHERE seq=$12 AND service=ANY($1::text[]) AND at >= $2 AND at < $3))
        ORDER BY at DESC,seq DESC LIMIT 31`, append(args, q.Before, admin)...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var seq int64
	for rows.Next() {
		if len(result.Items) == 30 {
			result.NextBefore = seq
			break
		}
		var row supportItem
		if err = rows.Scan(&seq, &row.At, &row.Service, &row.Status, &row.Code, &row.TraceID, &row.DurationMS, &row.Client, &row.Version, &row.Action, &row.ActorID); err != nil {
			return nil, err
		}
		row.Level = "warn"
		if row.Status >= 500 {
			row.Level = "error"
		}
		row.Code = supportDiagnostic(row.Status, row.Code)
		result.Items = append(result.Items, row)
	}
	return result, rows.Err()
}
