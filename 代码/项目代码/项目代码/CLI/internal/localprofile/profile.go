// Created by Jobs on 2026年12月16日，星期三.
package localprofile

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"net/url"
	"os"
	"regexp"
	"strings"
)

// Connection records only the public inputs needed to identify a profile after an address change.
type Connection struct {
	Origin       string `json:"origin"`
	Trust        string `json:"trust"`
	DeploymentID string `json:"deploymentId"`
}

var (
	deploymentID = regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`)
	trustDigest  = regexp.MustCompile(`^[0-9a-f]{64}$`)
	errProfile   = errors.New("invalid or conflicting CLI connection profile")
)

func (c Connection) Valid() bool {
	u, err := url.Parse(c.Origin)
	return err == nil && u.Scheme == "https" && u.Hostname() != "" && u.User == nil &&
		u.Path == "" && !strings.ContainsAny(c.Origin, "?#") && deploymentID.MatchString(c.DeploymentID) &&
		(c.Trust == "system" || trustDigest.MatchString(c.Trust))
}

func Key(origin, trust, deployment string) string {
	hash := sha256.Sum256([]byte(strings.TrimRight(origin, "/") + ":" + trust + ":" + deployment))
	return hex.EncodeToString(hash[:])
}

// Register runs before the first authentication attempt, even if no account is created.
func Register(root, origin, trust, deployment string) error {
	connection := Connection{Origin: strings.TrimRight(origin, "/"), Trust: trust, DeploymentID: deployment}
	if !connection.Valid() {
		return errProfile
	}
	if err := os.MkdirAll(root, 0700); err != nil {
		return err
	}
	if info, err := os.Lstat(root); err != nil || !info.IsDir() || !SafeEntry(info) {
		return errProfile
	}
	dir, err := os.OpenRoot(root)
	if err != nil {
		return err
	}
	defer dir.Close()
	for _, name := range []string{"JobsIM", "CLI", "Authentication", Key(origin, trust, deployment)} {
		if err = dir.Mkdir(name, 0700); err != nil && !os.IsExist(err) {
			return err
		}
		if info, err := dir.Lstat(name); err != nil || !info.IsDir() || !SafeEntry(info) {
			return errProfile
		}
		dir, err = dir.OpenRoot(name)
		if err != nil {
			return err
		}
		defer dir.Close()
	}
	const name = "connection.json"
	info, err := dir.Lstat(name)
	if os.IsNotExist(err) {
		if err = publish(dir, name, connection); err == nil || !os.IsExist(err) {
			return err
		}
		info, err = dir.Lstat(name)
	}
	if err != nil || !info.Mode().IsRegular() || !SafeEntry(info) || info.Size() > 4096 {
		return errProfile
	}
	raw, err := dir.ReadFile(name)
	var existing Connection
	if err != nil || json.Unmarshal(raw, &existing) != nil || existing != connection {
		return errProfile
	}
	return nil
}

func publish(dir *os.Root, name string, connection Connection) error {
	raw, err := json.Marshal(connection)
	if err != nil {
		return err
	}
	staged := ".connection-" + rand.Text()
	file, err := dir.OpenFile(staged, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0600)
	if err != nil {
		return err
	}
	defer dir.Remove(staged)
	if _, err = file.Write(raw); err == nil {
		err = file.Sync()
	}
	if closeErr := file.Close(); err == nil {
		err = closeErr
	}
	if err != nil {
		return err
	}
	// Never overwrite another receipt or briefly expose a multiply linked file to reset.
	return publishExclusive(dir, staged, name)
}
