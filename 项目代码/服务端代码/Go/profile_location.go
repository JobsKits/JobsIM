package jobsim

import (
	"net/http"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const ownLocationPath = "/api/me/location"
const peerLocationPath = "/api/conversations/{id}/location"

func init() {
	migrations["directory"] += `
CREATE TABLE IF NOT EXISTS directory.profile_locations (
	user_id uuid PRIMARY KEY,
	restore_epoch bigint NOT NULL,
	region text NOT NULL,
	latitude_tenths smallint NOT NULL CHECK(latitude_tenths BETWEEN -900 AND 900),
	longitude_tenths smallint NOT NULL CHECK(longitude_tenths BETWEEN -1800 AND 1800)
);`
}

func (a *App) profileLocationRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("GET "+ownLocationPath, a.ownProfileLocation)
	handle("PUT "+ownLocationPath, a.shareProfileLocation)
	handle("DELETE "+ownLocationPath, a.revokeProfileLocation)
	handle("GET "+peerLocationPath, a.peerProfileLocation)
}

func validProfileRegion(region string) bool {
	if !utf8.ValidString(region) || utf8.RuneCountInString(region) < 1 || utf8.RuneCountInString(region) > 80 {
		return false
	}
	letter := false
	for _, r := range region {
		if unicode.IsLetter(r) {
			letter = true
			continue
		}
		if !unicode.IsMark(r) && !strings.ContainsRune(" .,’'·-‐–()＆", r) {
			return false
		}
	}
	return letter
}

func (a *App) ownProfileLocation(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	return a.respondProfileLocation(w, r, u.ID, u.ID)
}

func (a *App) shareProfileLocation(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var body struct {
		Region    string `json:"region"`
		Latitude  *int   `json:"latitudeTenths"`
		Longitude *int   `json:"longitudeTenths"`
	}
	if err = decode(r, &body); err != nil {
		return err
	}
	region := strings.TrimSpace(body.Region)
	if !validProfileRegion(region) || body.Latitude == nil || body.Longitude == nil ||
		*body.Latitude < -900 || *body.Latitude > 900 || *body.Longitude < -1800 || *body.Longitude > 1800 {
		return fail(400, "LOCATION_REGION_REQUIRED", "Approximate city or county required")
	}
	tag, err := a.DB.Exec(r.Context(), `INSERT INTO directory.profile_locations(user_id,restore_epoch,region,latitude_tenths,longitude_tenths)
		SELECT $1,i.restore_epoch,$2,$3,$4 FROM directory.instance i WHERE i.singleton
		AND NOT EXISTS(SELECT 1 FROM directory.account_erasure_floors WHERE user_id=$1)
		ON CONFLICT(user_id) DO UPDATE SET restore_epoch=EXCLUDED.restore_epoch,region=EXCLUDED.region,
		latitude_tenths=EXCLUDED.latitude_tenths,longitude_tenths=EXCLUDED.longitude_tenths`, u.ID, region, *body.Latitude, *body.Longitude)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return fail(403, "LOCATION_UNAVAILABLE", "Location sharing unavailable")
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]any{"enabled": true, "region": region})
	return nil
}

func (a *App) revokeProfileLocation(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	if _, err = a.DB.Exec(r.Context(), `DELETE FROM directory.profile_locations WHERE user_id=$1`, u.ID); err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]bool{"enabled": false})
	return nil
}

func (a *App) peerProfileLocation(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	if !validAssetID(id) {
		return fail(404, "LOCATION_UNAVAILABLE", "Location sharing unavailable")
	}
	meta, err := a.member(r.Context(), u.ID, id)
	if err != nil {
		return err
	}
	peer := stringValue(meta, "peerId")
	if stringValue(meta, "kind") != "direct" || stringValue(meta, "state") != "active" || !validAssetID(peer) || peer == u.ID {
		return fail(404, "LOCATION_UNAVAILABLE", "Location sharing unavailable")
	}
	return a.respondProfileLocation(w, r, peer, u.ID)
}

func (a *App) respondProfileLocation(w http.ResponseWriter, r *http.Request, owner, viewer string) error {
	var region string
	err := a.DB.QueryRow(r.Context(), `SELECT l.region FROM directory.profile_locations l
		JOIN directory.instance i ON i.singleton AND l.restore_epoch=i.restore_epoch
		WHERE l.user_id=$1 AND NOT EXISTS(SELECT 1 FROM directory.account_erasure_floors WHERE user_id IN ($1,$2))
		AND ($1=$2 OR (EXISTS(SELECT 1 FROM directory.contacts WHERE owner_id=$1 AND peer_id=$2 AND state='friend')
		AND NOT EXISTS(SELECT 1 FROM directory.blocks WHERE (owner_id=$1 AND peer_id=$2) OR (owner_id=$2 AND peer_id=$1))))`, owner, viewer).Scan(&region)
	w.Header().Set("Cache-Control", "no-store")
	if err == pgx.ErrNoRows {
		respond(w, 200, map[string]bool{"enabled": false})
		return nil
	}
	if err != nil {
		return err
	}
	respond(w, 200, map[string]any{"enabled": true, "region": region})
	return nil
}
