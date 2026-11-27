// profile_discovery.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.

package jobsim

import (
	"context"
	"errors"
	"net/http"

	"github.com/jackc/pgx/v5"
)

const profileDiscoveryPath = "/api/me/profile-discovery"

type profileExtras struct {
	Birthday string `json:"birthday,omitempty"`
	Address  string `json:"address,omitempty"`
}

func init() {
	migrations["directory"] += `
CREATE TABLE IF NOT EXISTS directory.profile_extras (
	user_id uuid PRIMARY KEY, birthday date, address text NOT NULL DEFAULT '',
	username_search_allowed boolean NOT NULL DEFAULT true
);`
}

type profileQueryer interface {
	QueryRow(context.Context, string, ...any) pgx.Row
}

func profileDiscoveryAllowed(ctx context.Context, q profileQueryer, id string) (bool, error) {
	var value bool
	err := q.QueryRow(ctx, `SELECT COALESCE((SELECT username_search_allowed FROM directory.profile_extras WHERE user_id=$1),true)`, id).Scan(&value)
	return value, err
}

func (a *App) directoryExtras(ctx context.Context, user string) (profileExtras, error) {
	var value profileExtras
	err := a.DB.QueryRow(ctx, `SELECT COALESCE(birthday::text,''),address FROM directory.profile_extras WHERE user_id=$1`, user).Scan(&value.Birthday, &value.Address)
	if errors.Is(err, pgx.ErrNoRows) {
		err = nil
	}
	return value, err
}

func (a *App) readProfileExtras(ctx context.Context, viewer, target string) (profileExtras, error) {
	var value profileExtras
	err := a.rpc(ctx, "directory", "/internal/profile/extras", map[string]string{"ownerId": target, "viewerId": viewer}, &value)
	return value, err
}

func (a *App) lookupUsernamePermission(ctx context.Context, user string) (bool, error) {
	var value struct {
		Allowed bool `json:"allowed"`
	}
	err := a.rpc(ctx, "directory", "/internal/profile/username-search", map[string]string{"userId": user}, &value)
	return value.Allowed, err
}

func (a *App) profileDiscoveryRoutes(h func(string, func(http.ResponseWriter, *http.Request) error), internal func(func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error) {
	h("GET "+profileDiscoveryPath, a.ownProfileDiscovery)
	h("PUT "+profileDiscoveryPath, a.ownProfileDiscovery)
	h("POST /internal/profile/extras", internal(func(w http.ResponseWriter, r *http.Request) error {
		if r.Header.Get("X-JobsIM-Caller") != "identity" {
			return fail(403, "PROFILE_OWNER_REQUIRED", "Identity owner required")
		}
		var q struct {
			Owner  string `json:"ownerId"`
			Viewer string `json:"viewerId"`
		}
		if err := decode(r, &q); err != nil {
			return err
		}
		if q.Owner != q.Viewer {
			var allowed bool
			err := a.DB.QueryRow(r.Context(), `
SELECT EXISTS(SELECT 1 FROM directory.contacts WHERE owner_id=$1 AND peer_id=$2 AND state='friend')
AND EXISTS(SELECT 1 FROM directory.contacts WHERE owner_id=$2 AND peer_id=$1 AND state='friend')
AND NOT EXISTS(SELECT 1 FROM directory.blocks WHERE(owner_id=$1 AND peer_id=$2)OR(owner_id=$2 AND peer_id=$1))`, q.Owner, q.Viewer).Scan(&allowed)
			if err != nil {
				return err
			}
			if !allowed {
				respond(w, 200, profileExtras{})
				return nil
			}
		}
		extras, err := a.directoryExtras(r.Context(), q.Owner)
		if err != nil {
			return err
		}
		respond(w, 200, extras)
		return nil
	}))
	h("POST /internal/profile/username-search", internal(func(w http.ResponseWriter, r *http.Request) error {
		caller := r.Header.Get("X-JobsIM-Caller")
		if caller != "identity" && caller != "conversation" {
			return fail(403, "PROFILE_OWNER_REQUIRED", "Identity or conversation owner required")
		}
		var q struct {
			ID string `json:"userId"`
		}
		if err := decode(r, &q); err != nil {
			return err
		}
		allowed, err := profileDiscoveryAllowed(r.Context(), a.DB, q.ID)
		if err != nil {
			return err
		}
		respond(w, 200, map[string]bool{"allowed": allowed})
		return nil
	}))
}

func (a *App) ownProfileDiscovery(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var allowed bool
	if r.Method == http.MethodPut {
		var q struct {
			Allowed *bool `json:"allowed"`
		}
		if err = decode(r, &q); err != nil {
			return err
		}
		if q.Allowed == nil {
			return fail(400, "DISCOVERY_CONSENT_REQUIRED", "Explicit discovery preference required")
		}
		allowed = *q.Allowed
		_, err = a.DB.Exec(r.Context(), `INSERT INTO directory.profile_extras(user_id,username_search_allowed) VALUES($1,$2)
			ON CONFLICT(user_id) DO UPDATE SET username_search_allowed=EXCLUDED.username_search_allowed`, u.ID, allowed)
	} else {
		allowed, err = profileDiscoveryAllowed(r.Context(), a.DB, u.ID)
	}
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]bool{"allowed": allowed})
	return nil
}

func usernameDiscoveryDenied() error {
	return fail(403, "USERNAME_DISCOVERY_DISABLED", "This person does not want to be disturbed")
}
