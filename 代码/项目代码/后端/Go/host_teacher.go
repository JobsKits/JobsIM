// Created by Jobs on 2026年12月17日，星期四.
package jobsim

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"strings"

	"github.com/jackc/pgx/v5"
)

const hostTeacherSchema = `
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS host_teacher_id uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS host_teacher_request uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS host_teacher_initial boolean NOT NULL DEFAULT false;
CREATE UNIQUE INDEX IF NOT EXISTS host_teacher_id ON auth.users(host_teacher_id) WHERE host_teacher_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS host_teacher_request ON auth.users(host_teacher_request) WHERE host_teacher_request IS NOT NULL;`

type hostTeacherCommand struct {
	Action    string
	HostID    string
	RequestID string
	Username  string
	Password  string
}

type hostTeacherResult struct {
	ID              string
	Username        string
	Initial         bool
	InitialPassword string      `json:",omitempty"`
	Session         *authResult `json:",omitempty"`
}

func initialPasswordRequired() error {
	return fail(403, "INITIAL_PASSWORD_REQUIRED", "Change your initial password in JobsIM before signing in")
}

// Only the trusted host server receives the first delivery. Neither session
// tokens nor a password verifier cross the host-chat boundary.
func (a *App) hostTeacherOperation(w http.ResponseWriter, r *http.Request, q hostChatRequest) error {
	config := a.Config.HostChat
	if q.ActorID != "admin" || config.Accounts[q.ActorID] == nil || !validObjectID(q.PeerID) ||
		config.Accounts[q.PeerID] != nil || q.PeerID != strings.ToLower(q.PeerID) {
		return fail(403, "HOST_TEACHER_FORBIDDEN", "A dedicated coordinator and new host identity are required")
	}
	if _, err := a.hostChatSession(r.Context(), config.Accounts[q.ActorID]); err != nil {
		return err
	}
	cmd := hostTeacherCommand{Action: q.Action, HostID: q.PeerID, RequestID: q.ClientID, Username: q.Username, Password: q.Password}
	var teacher hostTeacherResult
	if err := a.rpc(r.Context(), "identity", "/internal/host-teacher", cmd, &teacher); err != nil {
		return err
	}
	reply := map[string]string{"peer_username": teacher.Username, "peer_user_id": teacher.ID, "initial_password_required": strconv.FormatBool(teacher.Initial)}
	if teacher.InitialPassword != "" {
		reply["initial_password"] = teacher.InitialPassword
	}
	respond(w, 200, reply)
	return nil
}

func (a *App) findHostTeacher(ctx context.Context, id string, lookup bool) (*hostChatAccount, error) {
	config := a.Config.HostChat
	if entry, ok := config.teachers.Load(id); ok && !lookup {
		return entry.(*hostChatAccount), nil
	}
	var teacher hostTeacherResult
	err := a.rpc(ctx, "identity", "/internal/host-teacher", hostTeacherCommand{Action: "lookup", HostID: id}, &teacher)
	if err != nil || teacher.ID == "" {
		return nil, err
	}
	account := &hostChatAccount{teacherID: id, Username: teacher.Username, UserID: teacher.ID, initial: teacher.Initial}
	if lookup {
		return account, nil
	}
	if teacher.Initial {
		return nil, initialPasswordRequired()
	}
	entry, _ := config.teachers.LoadOrStore(id, account)
	return entry.(*hostChatAccount), nil
}

func (a *App) pairHostTeacher(ctx context.Context, left, right *hostChatAccount) error {
	config := a.Config.HostChat
	config.pairMu.Lock()
	defer config.pairMu.Unlock()
	if left.UserID > right.UserID {
		left, right = right, left
	}
	first, err := a.hostChatSession(ctx, left)
	if err != nil {
		return err
	}
	second, err := a.hostChatSession(ctx, right)
	if err != nil {
		return err
	}
	key := stableID(a.Config.Key, "host-assigned-contact:"+left.UserID+":"+right.UserID)
	return a.ensureHostPair(ctx, first, second, key)
}

func (a *App) hostTeacherIdentity(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "gateway" {
		return fail(403, "HOST_TEACHER_FORBIDDEN", "Gateway required")
	}
	var cmd hostTeacherCommand
	if err := decode(r, &cmd); err != nil {
		return err
	}
	if !validObjectID(cmd.HostID) {
		return fail(400, "HOST_TEACHER_INVALID", "Invalid host account")
	}
	ctx := r.Context()
	epoch, err := a.epoch(ctx)
	if err != nil {
		return err
	}
	var baseline int64
	if err = a.DB.QueryRow(ctx, `SELECT restore_epoch FROM auth.instance WHERE singleton`).Scan(&baseline); err != nil {
		return err
	}
	if epoch != baseline {
		return fail(503, "RESTORE_GATE_CLOSED", "Restore not ready")
	}
	if cmd.Action == "register_teacher" {
		return a.registerHostTeacher(w, r, cmd)
	}
	invalid := fail(401, "INVALID_CREDENTIALS", "Invalid credentials")
	if cmd.Action == "verify_teacher" {
		if err := a.rate(ctx, "host-teacher:"+cmd.HostID, 5); err != nil {
			return err
		}
		if err := a.passwordSlot(ctx); err != nil {
			return err
		}
		defer func() { <-a.hashSlots }()
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var teacher hostTeacherResult
	var generation, security int64
	var hash, state string
	var available bool
	err = tx.QueryRow(ctx, `SELECT id::text,username,host_teacher_initial,password_hash,credential_generation,security_version,state,
NOT admin AND recovery_state='normal' AND deletion_state='none' AND pending_operation_id IS NULL
FROM auth.users WHERE host_teacher_id=$1 FOR UPDATE`, cmd.HostID).Scan(&teacher.ID, &teacher.Username, &teacher.Initial, &hash, &generation, &security, &state, &available)
	if errors.Is(err, pgx.ErrNoRows) {
		if cmd.Action == "lookup" {
			respond(w, 200, hostTeacherResult{})
			return nil
		}
		return invalid
	}
	if err != nil {
		return err
	}
	if !available || state != "active" {
		return fail(403, "HOST_TEACHER_DISABLED", "Account unavailable")
	}
	switch cmd.Action {
	case "lookup":
	case "verify_teacher":
		password, err := normalizePassword(cmd.Password)
		if err != nil || cmd.Username != teacher.Username || !verifyPassword(hash, password) {
			return invalid
		}
		if teacher.Initial {
			return initialPasswordRequired()
		}
	case "session":
		if teacher.Initial {
			return initialPasswordRequired()
		}
		delivery, err := a.issueSession(ctx, tx, User{ID: teacher.ID, Username: teacher.Username}, "JobsIM host chat", generation, security, epoch, false)
		if err != nil {
			return err
		}
		teacher.Session = &delivery.Result
	default:
		return fail(400, "HOST_TEACHER_INVALID", "Unsupported operation")
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, teacher)
	return nil
}

func (a *App) registerHostTeacher(w http.ResponseWriter, r *http.Request, cmd hostTeacherCommand) error {
	ctx := r.Context()
	if !validObjectID(cmd.RequestID) || cmd.Username != "" || cmd.Password != "" {
		return fail(400, "HOST_TEACHER_INVALID", "Stable request ID required")
	}
	if err := a.requireFeature(ctx, "registration"); err != nil {
		return err
	}
	if err := a.rate(ctx, "host-teacher-register", 30); err != nil {
		return err
	}
	if err := a.passwordSlot(ctx); err != nil {
		return err
	}
	defer func() { <-a.hashSlots }()
	name := "jt_" + strings.ReplaceAll(newID(), "-", "")[:24]
	password := randomToken(18)
	var teacher hostTeacherResult
	var state string
	// Only the winner receives the unpersisted initial secret.
	err := a.DB.QueryRow(ctx, `INSERT INTO auth.users (id,username,display_name,password_hash,state,host_teacher_id,host_teacher_request,host_teacher_initial)
SELECT $1,$2,$2,$3,'pending',$4,$5,true WHERE NOT EXISTS(SELECT 1 FROM auth.identity_reservations WHERE username=$2)
ON CONFLICT DO NOTHING RETURNING id::text,username,host_teacher_initial,state`, newID(), name, hashPassword(password), cmd.HostID, cmd.RequestID).Scan(&teacher.ID, &teacher.Username, &teacher.Initial, &state)
	if errors.Is(err, pgx.ErrNoRows) {
		err = a.DB.QueryRow(ctx, `SELECT id::text,username,host_teacher_initial,state FROM auth.users
WHERE host_teacher_id=$1 AND host_teacher_request=$2 AND NOT admin AND state IN ('pending','active')
AND recovery_state='normal' AND deletion_state='none' AND pending_operation_id IS NULL`, cmd.HostID, cmd.RequestID).Scan(&teacher.ID, &teacher.Username, &teacher.Initial, &state)
		if errors.Is(err, pgx.ErrNoRows) {
			return fail(409, "HOST_TEACHER_CONFLICT", "Registration already assigned")
		}
	} else if err == nil {
		teacher.InitialPassword = password
	}
	if err != nil {
		return err
	}
	if state == "pending" {
		if err = a.completeRegistration(ctx, teacher.ID, teacher.Username, stableID(a.Config.Key, "host-registration:"+cmd.RequestID)); err != nil {
			return err
		}
	}
	respond(w, 200, teacher)
	return nil
}
