// monitor.go
// JobsIM
// Created by Jobs on 2026年12月18日，星期五.

package jobsim

import (
	"context"
	"crypto/hmac"
	"errors"
	"net/http"
	"sync"
	"time"
)

const (
	monitorProbePath     = "/internal/monitor/probe"
	monitorUsersPath     = "/internal/monitor/users"
	monitorTimeout       = 2 * time.Second
	monitorSlow          = 500 * time.Millisecond
	monitorFailureWindow = 15 * time.Second
)

type monitorReading struct {
	Role      string `json:"role"`
	Status    string `json:"status"`
	Stage     string `json:"stage"`
	LatencyMS int64  `json:"latencyMs"`
}

type monitorSnapshot struct {
	CheckedAt time.Time        `json:"checkedAt"`
	Status    string           `json:"status"`
	Services  []monitorReading `json:"services"`
}

type monitorCounts struct {
	Registered int64 `json:"registered"`
	Online     int64 `json:"online"`
	Offline    int64 `json:"offline"`
}

// Observe the existing error path without wrapping streaming writers or
// retaining request paths, identities, response bodies or error messages.
func (a *App) writeServiceError(w http.ResponseWriter, r *http.Request, err error) {
	switch r.URL.Path {
	case monitorProbePath, monitorUsersPath, "/api/admin/monitor", "/api/host/monitor":
	default:
		var api *apiError
		if !errors.Is(r.Context().Err(), context.Canceled) && !errors.Is(err, context.Canceled) &&
			(!errors.As(err, &api) || api.Status >= 500) {
			a.monitorLastFailure.Store(time.Now().UnixMilli())
		}
	}
	writeError(w, r, err)
}

func (a *App) monitorHTTPStage() string {
	if last := a.monitorLastFailure.Load(); last > 0 && time.Since(time.UnixMilli(last)) < monitorFailureWindow {
		return "http"
	}
	return "ok"
}

func loadMonitorToken(path string, chat *HostChatConfig) (string, error) {
	if path == "" {
		return "", nil
	}
	// Reuse the opened-file owner, permissions and bounded ASCII checks.
	token, err := syncNATSToken(path)
	if err != nil || len(token) < 32 || len(token) > 256 || chat != nil && hmac.Equal([]byte(token), []byte(chat.Bearer)) {
		return "", errors.New("invalid or reused private JobsIM monitor token")
	}
	return token, nil
}

func (a *App) hostMonitor(w http.ResponseWriter, r *http.Request) error {
	start := time.Now()
	chat := a.Config.HostChat
	if a.monitorToken == "" && (chat == nil || chat.Bearer == "") {
		return fail(404, "NOT_FOUND", "Host monitoring is disabled")
	}
	header := []byte(r.Header.Get("Authorization"))
	readOnly := a.monitorToken != "" && hmac.Equal(header, []byte("Bearer "+a.monitorToken))
	trustedHost := chat != nil && chat.Bearer != "" && hmac.Equal(header, []byte("Bearer "+chat.Bearer))
	if r.TLS == nil || len(r.Header.Values("Origin")) != 0 || len(r.Header.Values("Authorization")) != 1 || !(readOnly || trustedHost) {
		return fail(403, "HOST_MONITOR_AUTH_REQUIRED", "Trusted server request required")
	}
	// Never ask identity for account statistics on the host path.
	respond(w, http.StatusOK, a.monitorServices(r.Context(), time.Since(start)))
	return nil
}

func (a *App) adminMonitor(w http.ResponseWriter, r *http.Request) error {
	start := time.Now()
	user, err := a.current(r)
	if err != nil {
		return err
	}
	if !user.Admin {
		return fail(403, "ADMIN_REQUIRED", "Administrator required")
	}
	ctx, cancel := context.WithTimeout(r.Context(), monitorTimeout)
	defer cancel()
	var result struct {
		monitorSnapshot
		Users *monitorCounts `json:"users"`
	}
	var group sync.WaitGroup
	group.Go(func() {
		// Missing fields must not silently decode into a zero population.
		counts := monitorCounts{Registered: -1, Online: -1, Offline: -1}
		if err := a.rpc(ctx, "identity", monitorUsersPath, nil, &counts); err == nil &&
			counts.Online >= 0 && counts.Offline >= 0 && counts.Registered >= counts.Online && counts.Registered-counts.Online == counts.Offline {
			result.Users = &counts
		}
	})
	result.monitorSnapshot = a.monitorServices(ctx, time.Since(start))
	group.Wait()
	respond(w, http.StatusOK, result)
	return nil
}

// Measure ingress on the authenticated request itself. Never follow a
// client-supplied Host or probe a tunnel by calling the public URL.
func (a *App) monitorServices(parent context.Context, ingress time.Duration) monitorSnapshot {
	ctx, cancel := context.WithTimeout(parent, monitorTimeout)
	defer cancel()
	snapshot := monitorSnapshot{Status: "healthy", Services: make([]monitorReading, len(internalRoleNames)+1)}
	snapshot.Services[0] = monitorResult("gateway", a.monitorHTTPStage(), ingress)
	var group sync.WaitGroup
	for i, role := range internalRoleNames {
		group.Go(func() {
			start := time.Now()
			var reply struct {
				Role  string `json:"role"`
				Stage string `json:"stage"`
			}
			err := a.rpc(ctx, role, monitorProbePath, nil, &reply)
			if ctx.Err() != nil {
				reply.Stage = "timeout"
			} else if err != nil || reply.Role != role {
				reply.Stage = "http"
			}
			snapshot.Services[i+1] = monitorResult(role, reply.Stage, time.Since(start))
		})
	}
	group.Wait()
	for _, service := range snapshot.Services {
		if service.Status == "failed" {
			snapshot.Status = "failed"
			break
		}
		if service.Status == "overloaded" {
			snapshot.Status = "overloaded"
		}
	}
	snapshot.CheckedAt = time.Now().UTC()
	return snapshot
}

// Only the fixed vocabulary crosses the gateway, even on malformed replies.
func monitorResult(role, stage string, duration time.Duration) monitorReading {
	status := "failed"
	switch stage {
	case "ok":
		status = "healthy"
		if duration >= monitorTimeout {
			status, stage = "failed", "timeout"
		} else if duration >= monitorSlow {
			status, stage = "overloaded", "latency"
		}
	case "pool":
		status = "overloaded"
	case "database", "jetstream", "timeout":
	default:
		stage = "http"
	}
	return monitorReading{Role: role, Status: status, Stage: stage, LatencyMS: duration.Milliseconds()}
}

func (a *App) monitorProbe(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "gateway" {
		return fail(403, "GATEWAY_REQUIRED", "Gateway required")
	}
	ctx, cancel := context.WithTimeout(r.Context(), monitorTimeout)
	defer cancel()
	stage := a.monitorStage(ctx)
	respond(w, http.StatusOK, map[string]string{"role": a.Role, "stage": stage})
	return nil
}

func (a *App) monitorStage(ctx context.Context) string {
	if a.DB == nil {
		return "database"
	}
	pool := a.DB.Stat()
	saturated := int64(pool.AcquiredConns())*10 >= int64(pool.MaxConns())*9
	// Do not queue more probes behind a fully occupied application pool.
	if pool.AcquiredConns() < pool.MaxConns() {
		if err := a.DB.Ping(ctx); err != nil {
			if ctx.Err() != nil {
				return "timeout"
			}
			return "database"
		}
	}
	if (a.Role == "sync" || a.Config.NATSURL != "" && syncOwnerSchema(a.Role) != "") && !a.syncTransportConnected.Load() {
		return "jetstream"
	}
	if stage := a.monitorHTTPStage(); stage != "ok" {
		return stage
	}
	if saturated {
		return "pool"
	}
	return "ok"
}

// Keep the chart and its administrator-only drill-down on the same population.
const registeredMonitorUser = `u.state NOT IN ('pending','tombstoned') AND u.deletion_state <> 'completed'`
const onlineMonitorUser = `p.expires_at > statement_timestamp() AND ` + availablePresenceUser + " AND " + validPresenceSession

func (a *App) monitorUsers(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "gateway" {
		return fail(403, "GATEWAY_REQUIRED", "Gateway required")
	}
	ctx, cancel := context.WithTimeout(r.Context(), monitorTimeout)
	defer cancel()
	// Both counts use one statement snapshot. Work from live leases so a
	// second device cannot inflate the online population.
	const query = `SELECT
	(SELECT count(*) FROM auth.users u WHERE ` + registeredMonitorUser + `),
	(SELECT count(DISTINCT u.id) FROM auth.presence_leases p
	JOIN auth.sessions s ON s.id = p.session_id
	JOIN auth.users u ON u.id = s.user_id
	WHERE ` + onlineMonitorUser + `)
	FROM auth.instance i WHERE i.singleton`
	var counts monitorCounts
	if err := a.DB.QueryRow(ctx, query).Scan(&counts.Registered, &counts.Online); err != nil {
		return fail(503, "MONITOR_COUNTS_UNAVAILABLE", "Account statistics unavailable")
	}
	counts.Offline = counts.Registered - counts.Online
	respond(w, http.StatusOK, counts)
	return nil
}
