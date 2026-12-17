// Created by Jobs on 2026年12月16日，星期三.
package localreset

import (
	"database/sql"
	"encoding/json"
	"net/url"
	"path/filepath"

	_ "modernc.org/sqlite"
)

// A pre-registration CLI may have used a temporary tunnel that no longer
// appears in the deployment receipts. Read only the namespace in a closed DB.
// immutable prevents SQLite from creating sidecars in unrelated profiles.
func (p *plan) legacy() error {
	profiles, err := p.dirs(".")
	if err != nil {
		return err
	}
	for _, key := range profiles {
		if _, known := p.profiles[key]; known {
			continue
		}
		accounts, err := p.dirs(key)
		if err != nil {
			return err
		}
		for _, account := range accounts {
			dir := filepath.Join(key, account)
			if !p.ownedNamespace(dir, account, key) {
				continue
			}
			// Early versions grouped multiple deployments by origin alone.
			if p.profiles[key] {
				break
			}
			if err := p.collect(dir, "client.sqlite"); err != nil {
				return err
			}
		}
	}
	return nil
}

func (p *plan) ownedNamespace(dir, account, key string) bool {
	path := filepath.Join(dir, "client.sqlite")
	info, err := p.root.Lstat(path)
	if err != nil || !info.Mode().IsRegular() {
		return false
	}
	uri := url.URL{Scheme: "file", Path: filepath.ToSlash(filepath.Join(p.root.Name(), path))}
	db, err := sql.Open("sqlite", uri.String()+"?mode=ro&immutable=1")
	if err != nil {
		return false
	}
	defer db.Close()
	var raw string
	var id struct{ DeploymentID, Origin, ConnectionProfile string }
	if db.QueryRow("SELECT value FROM metadata WHERE key='identity'").Scan(&raw) != nil ||
		hash([]byte(raw)) != account || json.Unmarshal([]byte(raw), &id) != nil || id.DeploymentID != p.deployment {
		return false
	}
	if id.ConnectionProfile == key {
		p.profiles[key] = true
		return true
	}
	return id.ConnectionProfile == "" && id.Origin != "" && hash([]byte(id.Origin)) == key
}
