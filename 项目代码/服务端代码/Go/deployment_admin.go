// Created by Jobs on 2026年12月6日，星期日.

package jobsim

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"encoding/base32"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type DeploymentAdminReceipt struct {
	Status       string `json:"status"`
	Username     string `json:"username,omitempty"`
	Password     string `json:"password,omitempty"`
	PrefillToken string `json:"prefillToken,omitempty"`
}

type deploymentAdminSecret struct {
	DeploymentID string `json:"deploymentId"`
	Username     string `json:"username"`
	Password     string `json:"password"`
	TOTPSecret   string `json:"totpSecret"`
	OperationID  string `json:"operationId"`
}

const deploymentAdminPasswordLength = 6
const deploymentAdminPasswordHashPrefix = "deployment-admin-v1"

var deploymentAdminPasswordPattern = regexp.MustCompile(`^[A-Za-z0-9_-]{6}$`)
var legacyDeploymentAdminPasswordPattern = regexp.MustCompile(`^[0-9a-f]{48}$`)

type deploymentAdminIdentity struct {
	userID, passwordHash string
	generation, security int64
	pending              bool
}

func (a *App) deploymentAdminIdentity(ctx context.Context, candidate deploymentAdminSecret) (deploymentAdminIdentity, error) {
	var account deploymentAdminIdentity
	var factorID string
	var sealed []byte
	err := a.DB.QueryRow(ctx, `SELECT u.id::text,f.id::text,u.password_hash,f.secret_ciphertext,u.credential_generation,u.security_version,u.pending_operation_id IS NOT NULL
		FROM auth.users u
		JOIN auth.mfa_factors f ON f.user_id=u.id AND f.revoked_at IS NULL
		JOIN auth.admin_operations o ON o.actor_id=u.id AND o.action='bootstrap' AND o.state='completed' AND o.request_id=$2
		WHERE u.username=$1 AND u.admin AND u.state='active' AND u.deletion_state='none' AND u.recovery_state='normal'`,
		candidate.Username, candidate.OperationID).Scan(&account.userID, &factorID, &account.passwordHash, &sealed, &account.generation, &account.security, &account.pending)
	if err != nil {
		return account, err
	}
	totp, err := a.unseal(sealed, "mfa:"+factorID+":"+account.userID)
	if err != nil || !hmac.Equal([]byte(totp), []byte(candidate.TOTPSecret)) {
		return account, pgx.ErrNoRows
	}
	return account, nil
}

func createDeploymentAdminSecret(path, deployment, username string) error {
	secret := make([]byte, 25)
	if _, err := rand.Read(secret); err != nil {
		return err
	}
	candidate := deploymentAdminSecret{
		DeploymentID: deployment,
		Username:     username,
		Password:     generatedDeploymentAdminPassword(secret[:5]),
		TOTPSecret:   base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(secret[5:]),
		OperationID:  newID(),
	}
	file, err := os.CreateTemp(filepath.Dir(path), ".admin-bootstrap-*")
	if err != nil {
		return err
	}
	defer os.Remove(file.Name())
	err = json.NewEncoder(file).Encode(candidate)
	if err == nil {
		err = file.Sync()
	}
	closeErr := file.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	// A concurrent deployment keeps the first complete receipt.
	return os.Link(file.Name(), path)
}

func generatedDeploymentAdminPassword(entropy []byte) string {
	password := base64.RawURLEncoding.EncodeToString(entropy)[:deploymentAdminPasswordLength]
	if password == debugDeploymentAdminPassword {
		return "A" + password[1:]
	}
	return password
}

func validateDeploymentAdminPath(c Config, path string) error {
	dir := filepath.Dir(path)
	if !filepath.IsAbs(c.StateDir) || !filepath.IsAbs(path) || c.DeploymentID == "" ||
		path != filepath.Join(filepath.Dir(c.StateDir), "Secrets", "admin-bootstrap.json") || !deploymentAdminPrefillDirPrivate(dir) {
		return fmt.Errorf("administrator verification requires the private deployment Secrets directory")
	}
	return nil
}

func readDeploymentAdminSecret(c Config, path string) (deploymentAdminSecret, error) {
	var candidate deploymentAdminSecret
	payload, err := readPrivateHostChatDebugFile(path, 4096)
	if err != nil {
		return candidate, err
	}
	if json.Unmarshal(payload, &candidate) != nil || candidate.DeploymentID != c.DeploymentID ||
		!usernamePattern.MatchString(candidate.Username) || candidate.OperationID == "" ||
		(!deploymentAdminPasswordPattern.MatchString(candidate.Password) && len(candidate.Password) != 48) {
		return deploymentAdminSecret{}, fmt.Errorf("deployment administrator receipt is invalid")
	}
	return candidate, nil
}

// ReadDeploymentAdminConfig loads an existing instance for local credential
// verification without creating a state directory, identity, or migration.
func ReadDeploymentAdminConfig(c Config) (Config, error) {
	if !filepath.IsAbs(c.StateDir) {
		return c, fmt.Errorf("administrator verification requires an existing deployment state")
	}
	if _, err := os.Lstat(filepath.Join(c.StateDir, "restore.pending")); !errors.Is(err, fs.ErrNotExist) {
		return c, fmt.Errorf("administrator verification requires a completed instance restore")
	}
	payload, err := readPrivateHostChatDebugFile(filepath.Join(c.StateDir, "instance.json"), 4096)
	if err != nil {
		return c, err
	}
	var identity struct {
		DeploymentID string `json:"deploymentId"`
		Key          string `json:"key"`
	}
	if json.Unmarshal(payload, &identity) != nil || !validObjectID(identity.DeploymentID) {
		return c, fmt.Errorf("invalid deployment administrator instance identity")
	}
	key, err := base64.RawURLEncoding.DecodeString(identity.Key)
	if err != nil || len(key) != 32 {
		return c, fmt.Errorf("invalid instance secret")
	}
	c.DeploymentID, c.Key = identity.DeploymentID, key
	return c, nil
}

// VerifyDeploymentAdministrator checks the existing account with a read-only
// database connection. An optional prefill only emits a short-lived local ticket.
func VerifyDeploymentAdministrator(ctx context.Context, c Config, path, prefillOrigin string) (DeploymentAdminReceipt, error) {
	var result DeploymentAdminReceipt
	if err := validateDeploymentAdminPath(c, path); err != nil {
		return result, err
	}
	candidate, err := readDeploymentAdminSecret(c, path)
	if errors.Is(err, fs.ErrNotExist) {
		result.Status = "managed-elsewhere"
		return result, nil
	}
	if err != nil {
		return result, err
	}
	conf, err := pgxpool.ParseConfig(c.DatabaseURL)
	if err != nil || c.DatabaseURL == "" {
		return result, fmt.Errorf("invalid database configuration for administrator verification")
	}
	conf.MaxConns = 1
	conf.ConnConfig.RuntimeParams["default_transaction_read_only"] = "on"
	db, err := pgxpool.NewWithConfig(ctx, conf)
	if err != nil {
		return result, err
	}
	defer db.Close()
	app := &App{Config: c, DB: db}
	result, err = app.verifiedDeploymentAdminReceipt(ctx, candidate)
	if err == nil && result.Status == "ready" && prefillOrigin != "" {
		result.PrefillToken, err = IssueDeploymentAdminPrefill(c.StateDir, prefillOrigin, result.Username, result.Password)
	}
	return result, err
}

// EnsureDeploymentAdministrator enrolls a missing deployment administrator and
// upgrades eligible legacy passwords without consuming a TOTP code.
func EnsureDeploymentAdministrator(ctx context.Context, c Config, path, prefillOrigin string) (DeploymentAdminReceipt, error) {
	if prefillOrigin != "" {
		return VerifyDeploymentAdministrator(ctx, c, path, prefillOrigin)
	}
	var result DeploymentAdminReceipt
	if err := validateDeploymentAdminPath(c, path); err != nil {
		return result, err
	}
	app, err := NewApp(ctx, c, "identity")
	if err != nil {
		return result, err
	}
	defer app.Close()

	candidate, err := readDeploymentAdminSecret(c, path)
	if errors.Is(err, fs.ErrNotExist) {
		var existingAdmin, reserved bool
		err = app.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM auth.users WHERE admin),
			EXISTS(SELECT 1 FROM auth.users WHERE username='admin')
			OR EXISTS(SELECT 1 FROM auth.identity_reservations WHERE username='admin')`).Scan(&existingAdmin, &reserved)
		if err != nil {
			return result, err
		}
		if existingAdmin {
			result.Status = "managed-elsewhere"
			return result, nil
		}
		username := "admin"
		if reserved {
			username = "admin_" + newID()[:8]
		}
		if err = createDeploymentAdminSecret(path, c.DeploymentID, username); err != nil && !errors.Is(err, fs.ErrExist) {
			return result, err
		}
		candidate, err = readDeploymentAdminSecret(c, path)
	}
	if err != nil {
		return result, err
	}
	var opState string
	err = app.DB.QueryRow(ctx, `SELECT state FROM auth.admin_operations WHERE request_id=$1 AND action='bootstrap'`, candidate.OperationID).Scan(&opState)
	if err != nil && err != pgx.ErrNoRows {
		return result, err
	}
	if opState != "completed" {
		var otherAdmin bool
		if err = app.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM auth.users WHERE admin)
			AND NOT EXISTS(SELECT 1 FROM auth.admin_operations WHERE request_id=$1 AND action='bootstrap')`, candidate.OperationID).Scan(&otherAdmin); err != nil {
			return result, err
		}
		if otherAdmin {
			result.Status = "managed-elsewhere"
			return result, nil
		}
		if err = bootstrapAdministratorWithSecret(ctx, c, candidate.Username, candidate.Password, []byte(candidate.TOTPSecret), candidate.OperationID, true); err != nil {
			return result, err
		}
	}

	legacyPassword := legacyDeploymentAdminPasswordPattern.MatchString(candidate.Password)
	fixedBackingPassword := c.DeploymentMode == "debug" && candidate.Username == debugDeploymentAdminUsername &&
		candidate.Password == debugDeploymentAdminPassword
	if (legacyPassword || fixedBackingPassword) && validObjectID(candidate.OperationID) {
		candidate, err = app.rotateDeploymentAdminPassword(ctx, path, candidate, legacyPassword)
		if err != nil {
			return result, err
		}
	}
	return app.verifiedDeploymentAdminReceipt(ctx, candidate)
}

// An offline business reset preserves the deployment receipt and independent
// journal. Confirm that a conflicting reservation belongs to the absent actor.
func (a *App) resetDeploymentAdminRegistrationRequest(ctx context.Context, user, name, operation string) (string, error) {
	conflict := fail(409, "JOURNAL_CONFLICT", "Original journal operation differs")
	if !validObjectID(operation) {
		return "", conflict
	}
	config, err := pgx.ParseConfig(a.Config.JournalDatabaseURL)
	if err != nil {
		return "", fmt.Errorf("invalid independent journal configuration for administrator initialization")
	}
	config.RuntimeParams["default_transaction_read_only"] = "on"
	journal, err := pgx.ConnectConfig(ctx, config)
	if err != nil {
		return "", fmt.Errorf("independent journal unavailable for administrator initialization")
	}
	defer journal.Close(ctx)
	var oldKind, oldUser, oldName string
	err = journal.QueryRow(ctx, `SELECT e.kind, COALESCE(e.payload->>'userId',''), COALESCE(e.payload->>'username','')
		FROM journal.entries e CROSS JOIN journal.instance i
		WHERE i.singleton AND i.deployment_id=$2 AND e.owner='identity' AND e.operation_key=$1 AND e.phase='intent'`,
		"register:bootstrap:"+operation, a.Config.DeploymentID).Scan(&oldKind, &oldUser, &oldName)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", conflict
	}
	if err != nil {
		return "", fmt.Errorf("could not verify the administrator initialization journal entry")
	}
	if oldKind != "auth.reserve_username" || !validObjectID(oldUser) || oldName != name || oldUser == user {
		return "", conflict
	}
	var oldAccountExists bool
	if err = a.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM auth.users WHERE id=$1)`, oldUser).Scan(&oldAccountExists); err != nil {
		return "", fmt.Errorf("could not verify retirement of the previous deployment administrator")
	}
	if oldAccountExists {
		return "", conflict
	}
	return "deployment-bootstrap:" + operation + ":" + user, nil
}

func (a *App) verifiedDeploymentAdminReceipt(ctx context.Context, candidate deploymentAdminSecret) (DeploymentAdminReceipt, error) {
	account, err := a.deploymentAdminIdentity(ctx, candidate)
	if errors.Is(err, pgx.ErrNoRows) {
		return DeploymentAdminReceipt{Status: "credentials-changed"}, nil
	}
	if err != nil {
		return DeploymentAdminReceipt{}, err
	}
	if account.pending || !verifyPassword(account.passwordHash, candidate.Password) {
		return DeploymentAdminReceipt{Status: "credentials-changed"}, nil
	}
	return DeploymentAdminReceipt{Status: "ready", Username: candidate.Username, Password: candidate.Password}, nil
}

func (a *App) rotateDeploymentAdminPassword(ctx context.Context, path string, old deploymentAdminSecret, legacy bool) (deploymentAdminSecret, error) {
	lock, err := a.admissionFence(ctx, true)
	if err != nil {
		return old, err
	}
	defer closeExportFence(lock)
	ctx, expire := a.heldAdmissionScope(ctx, "exclusive")
	defer expire()
	markers, err := a.admissionMarkers()
	if err != nil {
		return old, err
	}
	if len(markers) != 0 {
		if err = a.rpc(ctx, "message", "/internal/admission/recover", map[string]string{}, nil); err != nil {
			return old, err
		}
	}

	request := "deployment-admin-private-alias-v1:" + old.OperationID
	if legacy {
		request = "deployment-admin-six-v1:" + old.OperationID
	}
	// Derive a stable replacement so a restart after the DB commit can repair the private receipt.
	proof := keyedDigest(a.Config.Key, request+":password", []byte(a.Config.DeploymentID))
	next := old
	next.Password = generatedDeploymentAdminPassword(proof)
	var persisted deploymentAdminSecret
	payload, err := readPrivateHostChatDebugFile(path, 4096)
	if err != nil {
		return old, err
	}
	if json.Unmarshal(payload, &persisted) != nil || persisted != old && persisted != next {
		return old, fmt.Errorf("deployment administrator receipt changed during password update")
	}
	if persisted == next {
		return next, nil
	}

	account, err := a.deploymentAdminIdentity(ctx, old)
	if errors.Is(err, pgx.ErrNoRows) {
		return old, nil
	}
	if err != nil {
		return old, err
	}
	intent := keyedDigest(a.Config.Key, request+":intent", []byte(account.userID))
	device := stableID(a.Config.Key, request+":device")
	value, err := scanPasswordChange(a.DB.QueryRow(ctx, `SELECT `+passwordChangeColumns+` FROM auth.password_changes WHERE user_id=$1 AND request_id=$2`, account.userID, request))
	first := errors.Is(err, pgx.ErrNoRows)
	if first {
		managed := strings.HasPrefix(account.passwordHash, deploymentAdminPasswordHashPrefix+"$")
		if (!legacy && !managed) || (legacy && account.generation != 1) ||
			account.pending || !verifyPassword(account.passwordHash, old.Password) {
			return old, nil
		}
	}
	if !first && err != nil {
		return old, err
	}
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return old, err
	}
	if first {
		value = passwordChangeRecord{
			User: account.userID, Request: request, Device: device,
			Epoch: str(epoch), Operation: request, State: "prepared", ExpectedGeneration: account.generation, ExpectedSecurity: account.security,
			Digest: intent,
		}
		value, err = a.stagePasswordChange(ctx, value, account.passwordHash, deploymentAdminPasswordHashPrefix+hashPassword(next.Password))
		if err != nil {
			return old, err
		}
	} else if value.Operation != request || value.Epoch != str(epoch) || value.Device != device || !hmac.Equal(value.Digest, intent) {
		return old, fmt.Errorf("deployment administrator password update context changed")
	}
	if err = a.finishPasswordChange(ctx, value); err != nil {
		return old, err
	}

	account, err = a.deploymentAdminIdentity(ctx, next)
	if err != nil {
		return old, err
	}
	var state string
	err = a.DB.QueryRow(ctx, `SELECT state FROM auth.password_changes WHERE user_id=$1 AND request_id=$2`, account.userID, request).Scan(&state)
	if err != nil {
		return old, err
	}
	if state != "completed" || account.generation != value.Generation || account.security != value.Security ||
		!strings.HasPrefix(account.passwordHash, deploymentAdminPasswordHashPrefix+"$") || !verifyPassword(account.passwordHash, next.Password) {
		return old, fmt.Errorf("deployment administrator password update is not current")
	}
	if err = writePrivateHostChatJSON(path, next); err != nil {
		return old, err
	}
	return next, nil
}
