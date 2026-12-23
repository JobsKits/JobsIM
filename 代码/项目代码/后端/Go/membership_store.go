// membership_store.go
// JobsIM
// Created by Jobs on 2026年12月23日，星期三.

package jobsim

import (
	"context"
	"strconv"
	"time"

	"github.com/jackc/pgx/v5"
)

func init() {
	// Each control database belongs to one deployment. A restore must not silently reactivate old grants.
	migrations["control"] += `
CREATE TABLE IF NOT EXISTS control.membership_policies (
    policy_version bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    restore_epoch bigint NOT NULL, actor_id uuid NOT NULL, activated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    request_id text UNIQUE NOT NULL, request_digest bytea NOT NULL,
    max_level int NOT NULL CHECK (max_level BETWEEN 1 AND 100)
);
CREATE TABLE IF NOT EXISTS control.membership_current (
    singleton boolean PRIMARY KEY CHECK(singleton),
    policy_version bigint NOT NULL REFERENCES control.membership_policies
);
CREATE TABLE IF NOT EXISTS control.membership_levels (
    policy_version bigint NOT NULL REFERENCES control.membership_policies,
    level int NOT NULL CHECK(level BETWEEN 0 AND 100), name text NOT NULL,
    PRIMARY KEY(policy_version,level)
);
CREATE TABLE IF NOT EXISTS control.level_feature_grants (
    policy_version bigint NOT NULL, level int NOT NULL,
    capability text NOT NULL CHECK(capability IN ('search','favorites')),
    page_limit int NOT NULL CHECK(page_limit BETWEEN 101 AND 200),
    PRIMARY KEY(policy_version,level,capability),
    FOREIGN KEY(policy_version,level) REFERENCES control.membership_levels
);
CREATE TABLE IF NOT EXISTS control.user_levels (
    policy_version bigint NOT NULL, user_id uuid NOT NULL, level int NOT NULL CHECK(level>0),
    expires_at timestamptz, PRIMARY KEY(policy_version,user_id),
    FOREIGN KEY(policy_version,level) REFERENCES control.membership_levels
);`
}

type membershipRevision struct {
	Version     string    `json:"version"`
	ActorID     string    `json:"actorId"`
	ActivatedAt time.Time `json:"activatedAt"`
}

type membershipSnapshot struct {
	membershipPolicy
	Version string               `json:"version"`
	Enabled membershipEnabled    `json:"enabled"`
	History []membershipRevision `json:"history"`
}

func membershipState(ctx context.Context, tx pgx.Tx, epoch, requested string, writing bool) (membershipSnapshot, error) {
	state := membershipSnapshot{membershipPolicy: defaultMembership(), History: []membershipRevision{}}
	lock := ""
	if writing {
		lock = " FOR UPDATE"
	}
	var actual string
	if err := tx.QueryRow(ctx, "SELECT restore_epoch::text FROM control.instance WHERE singleton"+lock).Scan(&actual); err != nil {
		return state, err
	}
	if actual != epoch {
		return state, fail(409, "VERSION_CONFLICT", "Instance changed")
	}
	// Serialize publication with the existing capability switches, including the first activation.
	if writing {
		if _, err := tx.Exec(ctx, "SELECT name FROM control.capabilities WHERE name IN ('search','favorites') ORDER BY name FOR SHARE"); err != nil {
			return state, err
		}
	}
	if err := tx.QueryRow(ctx, `SELECT
        EXISTS(SELECT 1 FROM control.capabilities WHERE name='search' AND enabled),
        EXISTS(SELECT 1 FROM control.capabilities WHERE name='favorites' AND enabled),
        COALESCE((SELECT policy_version FROM control.membership_current JOIN control.membership_policies USING(policy_version) WHERE restore_epoch=$1::bigint),0)::text`, epoch).
		Scan(&state.Enabled.Search, &state.Enabled.Favorites, &state.Version); err != nil {
		return state, err
	}
	if requested != "" {
		if v, err := strconv.ParseInt(requested, 10, 64); err != nil || v < 0 || str(v) != requested {
			return state, invalidMembership()
		}
		state.Version = requested
	}
	if state.Version != "0" {
		var found bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM control.membership_policies WHERE policy_version=$1 AND restore_epoch=$2)`, state.Version, epoch).Scan(&found); err != nil {
			return state, err
		}
		if !found {
			return state, fail(404, "MEMBERSHIP_NOT_FOUND", "Unknown policy")
		}
		rows, err := tx.Query(ctx, `SELECT l.name,COALESCE(MAX(g.page_limit) FILTER(WHERE capability='search'),0),
            COALESCE(MAX(g.page_limit) FILTER(WHERE capability='favorites'),0)
            FROM control.membership_levels l LEFT JOIN control.level_feature_grants g USING(policy_version,level)
            WHERE l.policy_version=$1 GROUP BY l.level,l.name ORDER BY l.level`, state.Version)
		if err != nil {
			return state, err
		}
		state.Levels, err = pgx.CollectRows(rows, pgx.RowToStructByPos[membershipLevel])
		if err != nil {
			return state, err
		}
		state.MaxLevel = len(state.Levels) - 1
		rows, err = tx.Query(ctx, `SELECT user_id::text,level,expires_at FROM control.user_levels WHERE policy_version=$1 ORDER BY user_id`, state.Version)
		if err != nil {
			return state, err
		}
		state.Assignments, err = pgx.CollectRows(rows, pgx.RowToStructByPos[membershipAssignment])
		if err != nil {
			return state, err
		}
	}
	return state, nil
}

func activateMembership(ctx context.Context, tx pgx.Tx, actor User, draft membershipDraft, digest []byte) (string, error) {
	var version string
	err := tx.QueryRow(ctx, `INSERT INTO control.membership_policies(restore_epoch,actor_id,request_id,request_digest,max_level)
        VALUES($1,$2,$3,$4,$5) RETURNING policy_version::text`, actor.RestoreEpoch, actor.ID, draft.RequestID, digest, draft.MaxLevel).Scan(&version)
	if err != nil {
		return "", err
	}
	batch := &pgx.Batch{}
	for i, level := range draft.Levels {
		batch.Queue("INSERT INTO control.membership_levels VALUES($1,$2,$3)", version, i, level.Name)
		for name, value := range map[string]int{"search": level.Search, "favorites": level.Favorites} {
			if value > 0 {
				batch.Queue("INSERT INTO control.level_feature_grants VALUES($1,$2,$3,$4)", version, i, name, value)
			}
		}
	}
	for _, user := range draft.Assignments {
		if user.Level > 0 {
			batch.Queue("INSERT INTO control.user_levels VALUES($1,$2,$3,$4)", version, user.UserID, user.Level, user.ExpiresAt)
		}
	}
	batch.Queue(`INSERT INTO control.membership_current VALUES(true,$1)
        ON CONFLICT(singleton) DO UPDATE SET policy_version=EXCLUDED.policy_version`, version)
	if err = tx.SendBatch(ctx, batch).Close(); err != nil {
		return "", err
	}
	return version, nil
}

type membershipStatus struct {
	Version string `json:"version"`
	Level   int    `json:"level"`
	membershipLevel
}

// Resolve one user in one statement. An expired assignment falls back to level 0 immediately.
func (a *App) membershipFor(ctx context.Context, id, epoch string) (membershipStatus, error) {
	var status membershipStatus
	err := a.DB.QueryRow(ctx, `WITH current_user_level AS (
        SELECT p.policy_version,COALESCE(u.level,0) AS level
        FROM control.instance i
        LEFT JOIN control.membership_current c ON c.singleton
        LEFT JOIN control.membership_policies p ON p.policy_version=c.policy_version AND p.restore_epoch=i.restore_epoch
        LEFT JOIN control.user_levels u ON u.policy_version=p.policy_version AND u.user_id=$1
            AND (u.expires_at IS NULL OR u.expires_at>statement_timestamp())
        WHERE i.singleton AND i.restore_epoch=$2)
        SELECT COALESCE(v.policy_version,0)::text,v.level,COALESCE(l.name,'0'),
        CASE WHEN (SELECT enabled FROM control.capabilities WHERE name='search')
             THEN COALESCE(MAX(page_limit) FILTER(WHERE capability='search'),100) ELSE 0 END,
        CASE WHEN (SELECT enabled FROM control.capabilities WHERE name='favorites')
             THEN COALESCE(MAX(page_limit) FILTER(WHERE capability='favorites'),100) ELSE 0 END
        FROM current_user_level v LEFT JOIN control.membership_levels l USING(policy_version,level)
        LEFT JOIN control.level_feature_grants g ON g.policy_version=v.policy_version AND g.level<=v.level
        GROUP BY v.policy_version,v.level,l.name`, id, epoch).Scan(&status.Version, &status.Level, &status.Name, &status.Search, &status.Favorites)
	return status, err
}
