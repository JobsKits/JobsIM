// Created by Jobs on 2026年12月16日，星期三.
package main

import (
	"database/sql"
	"encoding/json"
	"os"
	"path/filepath"
	"runtime"
	"testing"

	"jobsim/cli/internal/localprofile"
	"jobsim/cli/internal/localreset"
)

const resetDeployment = "12345678-1234-4234-8234-000000000001"
const anotherDeployment = "12345678-1234-4234-8234-000000000002"
const resetOrigin = "https://fixture.invalid:9443"

type resetFixture struct {
	t                            *testing.T
	state, config, root, profile string
}

func (f resetFixture) file(name, body string) string {
	f.t.Helper()
	if err := os.MkdirAll(filepath.Dir(name), 0700); err != nil {
		f.t.Fatal(err)
	}
	if err := os.WriteFile(name, []byte(body), 0600); err != nil {
		f.t.Fatal(err)
	}
	return name
}

func newResetFixture(t *testing.T) resetFixture {
	home := t.TempDir()
	for _, key := range []string{"HOME", "XDG_CONFIG_HOME", "APPDATA"} {
		t.Setenv(key, home)
	}
	config, err := os.UserConfigDir()
	if err != nil || (config != home && config != filepath.Join(home, "Library", "Application Support")) {
		t.Fatal("default CLI test directory not isolated")
	}
	f := resetFixture{t, filepath.Join(home, "调试 实例"), config, filepath.Join(config, "JobsIM", "CLI"), fingerprint(resetOrigin + ":" + fingerprint("test PEM\n") + ":" + resetDeployment)}
	f.file(filepath.Join(f.state, "Application", "instance.json"), "{\"deploymentId\":\""+resetDeployment+"\"}")
	f.file(filepath.Join(f.state, "TLS", "ca.crt"), "test PEM\n")
	f.file(filepath.Join(f.state, "connection.json"), "{\"deploymentId\":\""+resetDeployment+"\",\"url\":\""+resetOrigin+"/\"}")
	return f
}

func (f resetFixture) pending(deployment string) {
	f.file(filepath.Join(f.state, "Application", "database-reset.pending"), deployment+"\n")
}
func (f resetFixture) auth(key, user string) string {
	return filepath.Join(f.root, "Authentication", key, fingerprint(user), "authentication.sqlite")
}
func (f resetFixture) run(phase string, want int) {
	f.t.Helper()
	count, err := localreset.Run(phase, f.state, resetDeployment)
	if want < 0 && err != nil {
		return
	}
	if err != nil || count != want {
		f.t.Fatalf("%s got %d, %v; want %d", phase, count, err, want)
	}
}
func (f resetFixture) present(names ...string) {
	f.t.Helper()
	for _, name := range names {
		if _, err := os.Stat(name); err != nil {
			f.t.Fatal(err)
		}
	}
}

func TestDeploymentResetLocalSQLite(t *testing.T) {
	f := newResetFixture(t)
	f.run("check", 0)
	f.run("apply", -1)
	old := "https://previous-tunnel.invalid"
	for _, id := range []string{resetDeployment, anotherDeployment} {
		if err := localprofile.Register(f.config, old, "system", id); err != nil {
			t.Fatal(err)
		}
	}
	past := localprofile.Key(old, "system", resetDeployment)
	other := localprofile.Key(old, "system", anotherDeployment)
	current := f.auth(f.profile, "same_name")
	var files []string
	for _, name := range []string{current, f.auth(f.profile, "second_name"), f.auth(past, "same_name"), filepath.Join(f.root, past, fingerprint("namespace"), "client.sqlite")} {
		for _, suffix := range []string{"", "-wal", "-shm", "-journal"} {
			files = append(files, f.file(name+suffix, "fixture"))
		}
	}
	retained := []string{
		f.file(f.auth(other, "same_name"), "other"),
		f.file(filepath.Join(f.root, other, fingerprint("namespace"), "client.sqlite"), "other"),
		f.file(filepath.Join(t.TempDir(), "JobsIM", "CLI", f.profile, fingerprint("name"), "client.sqlite"), "custom"),
		f.file(current+".backup", "backup"),
		f.file(f.auth(fingerprint("unknown"), "same_name"), "unproven"),
	}
	f.run("check", len(files))
	f.pending(anotherDeployment)
	f.run("apply", -1)
	f.present(files...)
	f.pending(resetDeployment)
	f.run("apply", len(files))
	for _, name := range files {
		if _, err := os.Lstat(name); !os.IsNotExist(err) {
			t.Errorf("expected file absent: %s", name)
		}
	}
	f.run("apply", 0)
	f.present(retained...)
}

func TestDeploymentResetChecksBeforeRemoving(t *testing.T) {
	f := newResetFixture(t)
	f.pending(resetDeployment)
	name := f.file(f.auth(f.profile, "same_name"), "fixture")
	unlock, err := localprofile.LockAuthDirectory(filepath.Dir(name))
	if err != nil {
		t.Fatal(err)
	}
	defer unlock()
	f.run("check", -1)
	f.run("apply", -1)
	f.present(name)
	unlock()
	if runtime.GOOS != "windows" {
		outside := f.file(filepath.Join(t.TempDir(), "private"), "untouched")
		for _, link := range []func(string, string) error{os.Symlink, os.Link} {
			if err := link(outside, name+"-wal"); err != nil {
				t.Fatal(err)
			}
			f.run("check", -1)
			f.run("apply", -1)
			f.present(name, outside)
			if err := os.Remove(name + "-wal"); err != nil {
				t.Fatal(err)
			}
		}
	}
	f.run("apply", 1)
}

func TestDeploymentResetHistoricalNamespace(t *testing.T) {
	f := newResetFixture(t)
	f.pending(resetDeployment)
	origin := "https://old.invalid"
	key := localprofile.Key(origin, "system", resetDeployment)
	auth := f.file(f.auth(key, "former_user"), "pending")
	legacy := func(id, profile, bucket string) string {
		identity := localIdentity{Origin: origin, DeploymentID: id, ConnectionProfile: profile, UserID: "u", DeviceID: "d", Space: "personal"}
		raw, _ := json.Marshal(identity)
		name := f.file(filepath.Join(f.root, bucket, fingerprint(string(raw)), "client.sqlite"), "")
		db, err := sql.Open("sqlite", name)
		if err != nil {
			t.Fatal(err)
		}
		defer db.Close()
		if _, err = db.Exec("CREATE TABLE metadata(key TEXT PRIMARY KEY,value TEXT)"); err != nil {
			t.Fatal(err)
		}
		if _, err = db.Exec("INSERT INTO metadata VALUES('identity',?)", string(raw)); err != nil {
			t.Fatal(err)
		}
		return name
	}
	known := legacy(resetDeployment, key, key)
	shared := legacy(resetDeployment, "", fingerprint(origin))
	keep := legacy(anotherDeployment, "", fingerprint(origin))
	f.run("check", 3)
	f.present(known, shared, auth, keep)
	f.run("apply", 3)
	f.present(keep)
	f.run("apply", 0)
}
