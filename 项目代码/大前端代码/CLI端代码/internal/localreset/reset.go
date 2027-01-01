// Created by Jobs on 2026年12月16日，星期三.
// Package localreset limits deployment resets to the current user's default CLI storage.
package localreset

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"strings"

	"jobsim/cli/internal/localprofile"
)

var (
	digest        = regexp.MustCompile("^[a-f0-9]{64}$")
	uuid          = regexp.MustCompile("^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$")
	unsafePath    = errors.New("数据文件或目录异常，已停止清理")
	wrongInstance = errors.New("无法核对调试实例、连接归属或归零断点")
)

type target struct {
	path string
	info os.FileInfo
}

type plan struct {
	root       *os.Root
	deployment string
	profiles   map[string]bool
	files      []target
	release    []func()
}

func hash(b []byte) string {
	sum := sha256.Sum256(b)
	return hex.EncodeToString(sum[:])
}

func read(root *os.Root, name string) ([]byte, error) {
	info, err := root.Lstat(name)
	if err != nil {
		return nil, err
	}
	if !info.Mode().IsRegular() || info.Size() > 1<<20 {
		return nil, unsafePath
	}
	return root.ReadFile(name)
}

// Older failed logins only have an opaque profile hash. Recompute it from the
// deployment receipt using the original CA bytes, not its DER fingerprint.
func (p *plan) receipts(state *os.Root, apply bool) error {
	raw, err := read(state, "Application/instance.json")
	var instance struct{ DeploymentID string }
	if err != nil || json.Unmarshal(raw, &instance) != nil || instance.DeploymentID != p.deployment {
		return wrongInstance
	}
	if apply {
		pending, err := read(state, "Application/database-reset.pending")
		if err != nil || strings.TrimSpace(string(pending)) != p.deployment {
			return wrongInstance
		}
	}
	trusts := []string{"system"}
	if ca, err := read(state, "TLS/ca.crt"); err == nil {
		trusts = append(trusts, hash(ca))
	} else if !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	for _, name := range []string{"frontend-build.json", "connection.json"} {
		raw, err := read(state, name)
		if errors.Is(err, fs.ErrNotExist) {
			continue
		}
		var receipt struct{ DeploymentID, URL, OriginURL, Mode, Status string }
		if err != nil || json.Unmarshal(raw, &receipt) != nil {
			return wrongInstance
		}
		if receipt.Status == "unavailable" {
			continue
		}
		if receipt.Mode != "" && receipt.Mode != "debug" || receipt.DeploymentID != p.deployment {
			return wrongInstance
		}
		for _, url := range []string{receipt.URL, receipt.OriginURL} {
			if url == "" {
				continue
			}
			for _, trust := range trusts {
				p.profiles[localprofile.Key(url, trust, p.deployment)] = true
			}
		}
	}
	return nil
}

func (p *plan) dirs(name string) ([]string, error) {
	info, err := p.root.Lstat(name)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil
	}
	if err != nil || !info.IsDir() || !localprofile.SafeEntry(info) {
		return nil, unsafePath
	}
	entries, err := fs.ReadDir(p.root.FS(), filepath.ToSlash(name))
	if err != nil {
		return nil, err
	}
	var names []string
	for _, entry := range entries {
		if !digest.MatchString(entry.Name()) {
			continue
		}
		if !entry.IsDir() {
			return nil, unsafePath
		}
		names = append(names, entry.Name())
	}
	return names, nil
}

func (p *plan) registered() error {
	profiles, err := p.dirs("Authentication")
	if err != nil {
		return err
	}
	for _, key := range profiles {
		name := filepath.Join("Authentication", key, "connection.json")
		raw, err := read(p.root, name)
		if errors.Is(err, fs.ErrNotExist) {
			continue
		}
		var c localprofile.Connection
		if err != nil || json.Unmarshal(raw, &c) != nil || !c.Valid() || localprofile.Key(c.Origin, c.Trust, c.DeploymentID) != key {
			return wrongInstance
		}
		p.profiles[key] = c.DeploymentID == p.deployment
	}
	return nil
}

// Only fixed filenames inside private account directories can become targets.
// Keep locks, connection receipts, installation identifiers and user files.
func (p *plan) collect(dir, db string) error {
	info, err := p.root.Lstat(dir)
	if err != nil || !info.IsDir() || !localprofile.SafeEntry(info) {
		return unsafePath
	}
	if db == "authentication.sqlite" {
		if _, err := p.root.Lstat(filepath.Join(dir, ".auth.lock")); err == nil {
			unlock, err := localprofile.LockAuthDirectory(filepath.Join(p.root.Name(), dir))
			if err != nil {
				return errors.New("账号正在使用或锁文件异常，请先退出本实例的 CLI")
			}
			p.release = append(p.release, unlock)
		} else if !errors.Is(err, fs.ErrNotExist) {
			return err
		}
	}
	for _, suffix := range []string{"-shm", "-journal", "-wal", ""} {
		name := filepath.Join(dir, db+suffix)
		info, err := p.root.Lstat(name)
		if errors.Is(err, fs.ErrNotExist) {
			continue
		}
		if err != nil || !info.Mode().IsRegular() || !localprofile.SafeEntry(info) {
			return unsafePath
		}
		p.files = append(p.files, target{name, info})
	}
	return nil
}

func (p *plan) prepare() error {
	if err := p.registered(); err != nil {
		return err
	}
	if err := p.legacy(); err != nil {
		return err
	}
	for key, owned := range p.profiles {
		if !owned {
			continue
		}
		for _, store := range []struct{ path, db string }{
			{filepath.Join("Authentication", key), "authentication.sqlite"},
			{key, "client.sqlite"},
		} {
			accounts, err := p.dirs(store.path)
			if err != nil {
				return err
			}
			for _, account := range accounts {
				if err := p.collect(filepath.Join(store.path, account), store.db); err != nil {
					return err
				}
			}
		}
	}
	return nil
}

func Run(phase, state, deployment string) (int, error) {
	if (phase != "check" && phase != "apply") || !filepath.IsAbs(state) || !uuid.MatchString(deployment) {
		return 0, wrongInstance
	}
	instance, err := os.OpenRoot(state)
	if err != nil {
		return 0, err
	}
	defer instance.Close()
	p := plan{deployment: deployment, profiles: make(map[string]bool)}
	if err := p.receipts(instance, phase == "apply"); err != nil {
		return 0, err
	}
	config, err := os.UserConfigDir()
	if err != nil || !filepath.IsAbs(config) {
		return 0, unsafePath
	}
	base := config
	for _, part := range []string{"JobsIM", "CLI"} {
		base = filepath.Join(base, part)
		info, err := os.Lstat(base)
		if errors.Is(err, fs.ErrNotExist) {
			return 0, nil
		}
		if err != nil || !info.IsDir() || !localprofile.SafeEntry(info) {
			return 0, unsafePath
		}
	}
	p.root, err = os.OpenRoot(base)
	if err != nil {
		return 0, err
	}
	defer p.root.Close()
	defer func() {
		for _, unlock := range p.release {
			unlock()
		}
	}()
	if err := p.prepare(); err != nil {
		return 0, err
	}
	if phase == "apply" {
		for _, f := range p.files {
			info, err := p.root.Lstat(f.path)
			if err != nil || !os.SameFile(info, f.info) || !localprofile.SafeEntry(info) {
				return 0, unsafePath
			}
			if err := p.root.Remove(f.path); err != nil {
				return 0, err
			}
		}
	}
	return len(p.files), nil
}
