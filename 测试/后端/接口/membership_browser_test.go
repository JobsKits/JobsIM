// membership_browser_test.go
// JobsIM
// Created by Jobs on 2026年12月23日，星期三.

package jobsim

import (
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

// The browser drives production handlers against a new test database. The bridge supplies
// the isolated native test session, so this suite makes no TLS or browser-login claims.
func TestMembershipBrowserPublication(t *testing.T) {
	if os.Getenv("JOBS_IM_MEMBERSHIP_BROWSER") != "1" {
		t.Skip("explicit browser and private PostgreSQL fixture required")
	}
	f := newDeletionPG(t, 7)
	for _, node := range f.nodes {
		node.Config.DeploymentMode = "debug"
	}
	deletionExec(t, f.ctx, f.nodes["identity"], "UPDATE auth.users SET admin=true WHERE id=$1", f.user.ID)
	seedMembershipMessages(t, f)
	routes := map[string]string{
		"GET /api/admin/users": "identity", "POST /api/auth/step-up": "identity",
		"GET /api/splash": "control", "GET /api/capabilities": "control",
		"GET /api/admin/membership": "control", "POST /api/admin/membership/preview": "control",
		"PUT /api/admin/membership": "control", "GET /api/me/membership": "control",
		"GET /api/search": "message",
	}
	key := newID()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		role, allowed := routes[r.Method+" "+r.URL.Path]
		if !allowed || r.Header.Get("X-JobsIM-Test-Proof") != key {
			http.NotFound(w, r)
			return
		}
		r.Header.Set("Authorization", "Bearer "+f.token)
		f.nodes[role].Handler().ServeHTTP(w, r)
	}))
	defer srv.Close()
	entry := filepath.Join("..", "..", "..", "..", "测试", "前端", "Web", "admin-membership.cjs", "admin-membership.cjs")
	cmd := exec.CommandContext(f.ctx, "node", entry, "--postgres")
	cmd.Env = append(os.Environ(), "JOBS_IM_TEST_ACTOR="+f.user.ID, "JOBS_IM_TEST_PROOF="+key, "JOBS_IM_TEST_URL="+srv.URL)
	if log, err := cmd.CombinedOutput(); err != nil {
		t.Fatalf("browser publication failed: %v\n%s", err, log)
	}
}
