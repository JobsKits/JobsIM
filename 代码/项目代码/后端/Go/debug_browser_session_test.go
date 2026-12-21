package jobsim

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

func TestDebugBrowserSessionDeadlineAndCookie(t *testing.T) {
	now := time.Now().UTC().Truncate(time.Second)
	for _, tc := range []struct {
		name     string
		debug    bool
		web      bool
		noExpiry bool
	}{
		{name: "debug administrator browser", debug: true, web: true, noExpiry: true},
		{name: "ordinary or production browser", web: true},
		{name: "debug native administrator", debug: true},
		{name: "ordinary native"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			absolute := sessionAbsoluteDeadline(now, tc.debug, tc.web)
			access, idle := sessionDeadlines(now, absolute)
			if tc.noExpiry {
				if !absolute.Equal(debugWebSessionDeadline) || !access.Equal(absolute) || !idle.Equal(absolute) {
					t.Fatal("debug browser login has a time-based expiry")
				}
				if renewedAccess, renewedIdle := sessionDeadlines(now.Add(1000*24*time.Hour), absolute); !renewedAccess.Equal(absolute) || !renewedIdle.Equal(absolute) {
					t.Fatal("rotating debug credentials reintroduced a time limit")
				}
			} else if absolute.Sub(now) != refreshAbsoluteLifetime || access.Sub(now) != accessLifetime || idle.Sub(now) != refreshIdleLifetime {
				t.Fatal("ordinary session deadlines changed")
			}
			if tc.web {
				w := httptest.NewRecorder()
				(&App{}).setSessionCookie(w, "synthetic-cookie", idle)
				cookies := w.Result().Cookies()
				if len(cookies) != 1 || !cookies[0].Secure || !cookies[0].HttpOnly || cookies[0].SameSite != http.SameSiteLaxMode {
					t.Fatal("browser cookie isolation changed")
				}
				if (cookies[0].MaxAge == 0 && cookies[0].Expires.IsZero()) != tc.noExpiry {
					t.Fatal("browser cookie persistence differs from session policy")
				}
			}
		})
	}
}
