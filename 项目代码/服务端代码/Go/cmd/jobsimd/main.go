package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	jobsim "jobsim/backend"
	"log/slog"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/signal"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
)

func main() {
	if e := run(); e != nil {
		slog.Error("JobsIM stopped", "error", e)
		os.Exit(1)
	}
}

// Keep the test policy confined to the directly advertised local endpoint.
func localRegistrationAllowed(address, publicURL string) bool {
	host, port, err := net.SplitHostPort(address)
	listener := net.ParseIP(host)
	if err != nil || listener == nil || !(listener.IsLoopback() || listener.IsPrivate()) {
		return false
	}
	origin, err := url.Parse(publicURL)
	if err != nil || origin.Scheme != "https" || origin.User != nil || origin.RawQuery != "" || origin.Fragment != "" ||
		(origin.Path != "" && origin.Path != "/") {
		return false
	}
	originPort := origin.Port()
	if originPort == "" {
		originPort = "443"
	}
	originIP := net.ParseIP(origin.Hostname())
	return originPort == port && (listener.Equal(originIP) ||
		(listener.IsLoopback() && strings.EqualFold(origin.Hostname(), "localhost")))
}

func run() error {
	exports := flag.Bool("experimental-exports", false, "Controlled export protocol validation only; not full I data export")
	cooldownDefault := 7
	if text := os.Getenv("JOBS_IM_ACCOUNT_DELETION_COOLDOWN_DAYS"); text != "" {
		value, err := strconv.Atoi(text)
		if err != nil || value < 0 || value > 30 {
			return fmt.Errorf("JOBS_IM_ACCOUNT_DELETION_COOLDOWN_DAYS must be an integer 0..30")
		}
		cooldownDefault = value
	}
	deletionCooldown := flag.Int("account-deletion-cooldown-days", cooldownDefault, "Account erasure cooldown in days, 0..30; original request deadline never changes")
	receiptPolicy := flag.String("receipt-policy-file", os.Getenv("JOBS_IM_RECEIPT_POLICY_FILE"), "Deployment-approved exact native builds and storage verification digests; empty keeps every store transport-only")
	webDir := flag.String("web-dir", os.Getenv("JOBS_IM_WEB_DIR"), "Same-origin built Web distribution directory")
	role := flag.String("service", "all", "gateway|identity|directory|conversation|message|media|control|journal|governance|sync|all")
	addr := flag.String("addr", "127.0.0.1:8443", "Gateway listen address")
	base := flag.Int("internal-base-port", 8101, "First internal role port")
	state := flag.String("state-dir", os.Getenv("JOBS_IM_STATE_DIR"), "External private instance data directory")
	cert := flag.String("tls-cert", os.Getenv("JOBS_IM_TLS_CERT"), "TLS certificate")
	key := flag.String("tls-key", os.Getenv("JOBS_IM_TLS_KEY"), "TLS private key")
	localRegistration := flag.Bool("local-test-registration", false, "Enable short user passwords on a direct loopback or private test endpoint")
	deploymentMode := flag.String("deployment-mode", "", "Deployment profile: online (default) requires administrator TOTP, debug uses password login")
	debugResetCode := flag.String("debug-data-reset-code-file", os.Getenv("JOBS_IM_DEBUG_DATA_RESET_CODE_FILE"), "Private owner code file for wiping an explicitly opted-in local test instance")
	hostChatDebug := flag.Bool("host-chat-debug", false, "Seed a marked isolated loopback Debug host chat instance")
	adminFile := flag.String("ensure-deployment-admin-file", "", "Ensure and verify the first administrator using a private deployment enrollment file")
	verifyAdminFile := flag.String("verify-deployment-admin-file", "", "Verify existing administrator credentials without enrollment or password changes")
	adminPrefillOrigin := flag.String("admin-prefill-origin", "", "Issue a short-lived browser prefill for this verified HTTPS origin")
	prepareProductionAdmin := flag.Bool("prepare-production-admin", false, "Issue local first administrator setup material for this production instance")
	productionAdminOrigin := flag.String("production-admin-origin", "", "Production HTTPS origin for the first administrator setup link")
	flag.Parse()
	urls := map[string]string{}
	roles := []string{"identity", "directory", "conversation", "message", "media", "control", "journal", "governance", "sync"}
	for i, r := range roles {
		urls[r] = "http://127.0.0.1:" + strconv.Itoa(*base+i)
	}
	if *adminFile != "" && *verifyAdminFile != "" {
		return fmt.Errorf("choose one administrator enrollment or verification mode")
	}
	if *prepareProductionAdmin {
		if *adminFile != "" || *verifyAdminFile != "" || *adminPrefillOrigin != "" ||
			(*deploymentMode != "" && *deploymentMode != "online") {
			return fmt.Errorf("production administrator setup requires its own online operation")
		}
		contactDelivery, err := jobsim.LoadContactBindingDelivery(os.Getenv("JOBS_IM_CONTACT_BINDING_DELIVERY_FILE"))
		if err != nil {
			return err
		}
		config, err := jobsim.ReadDeploymentAdminConfig(jobsim.Config{
			ContactBindingDelivery: contactDelivery,
			DeploymentMode:         *deploymentMode, StateDir: *state, RoleURLs: urls,
			DatabaseURL: os.Getenv("JOBS_IM_DATABASE_URL"), JournalDatabaseURL: os.Getenv("JOBS_IM_JOURNAL_DATABASE_URL"),
		})
		if err != nil {
			return err
		}
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()
		receipt, err := jobsim.PrepareProductionAdminSetup(ctx, config, *productionAdminOrigin)
		if err != nil {
			return err
		}
		return json.NewEncoder(os.Stdout).Encode(receipt)
	}
	if *productionAdminOrigin != "" {
		return fmt.Errorf("production administrator origin requires explicit preparation")
	}
	if *adminFile != "" || *verifyAdminFile != "" {
		config, err := jobsim.ReadDeploymentAdminConfig(jobsim.Config{
			DeploymentMode: *deploymentMode, StateDir: *state, RoleURLs: urls,
			DatabaseURL: os.Getenv("JOBS_IM_DATABASE_URL"), JournalDatabaseURL: os.Getenv("JOBS_IM_JOURNAL_DATABASE_URL"),
		})
		if err != nil {
			return err
		}
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()
		var receipt jobsim.DeploymentAdminReceipt
		if *verifyAdminFile != "" {
			receipt, err = jobsim.VerifyDeploymentAdministrator(ctx, config, *verifyAdminFile, *adminPrefillOrigin)
		} else {
			receipt, err = jobsim.EnsureDeploymentAdministrator(ctx, config, *adminFile, *adminPrefillOrigin)
		}
		if err != nil {
			return err
		}
		return json.NewEncoder(os.Stdout).Encode(receipt)
	}
	if *adminPrefillOrigin != "" {
		return fmt.Errorf("administrator prefill requires explicit local administrator verification")
	}
	if *hostChatDebug && (*role != "all" || *state == "" || !*localRegistration) {
		return fmt.Errorf("host chat debug requires an explicit instance, TLS and all roles")
	}
	if (*role == "gateway" || *role == "all") && (*cert == "" || *key == "") {
		return fmt.Errorf("TLS certificate and key are required for the HTTPS gateway")
	}
	public := os.Getenv("JOBS_IM_PUBLIC_URL")
	if public == "" {
		public = "https://" + *addr
	}
	origin, err := url.Parse(public)
	if err != nil || origin.Scheme != "https" || origin.Host == "" {
		return fmt.Errorf("JOBS_IM_PUBLIC_URL must use HTTPS")
	}
	shortRegistration := *localRegistration && localRegistrationAllowed(*addr, public)
	profiles, e := jobsim.LoadReceiptProfiles(*receiptPolicy)
	if e != nil {
		return e
	}
	hostChat, e := jobsim.LoadHostChatConfig(os.Getenv("JOBS_IM_HOST_CHAT_CONFIG"))
	if e != nil {
		return e
	}
	contactDelivery, e := jobsim.LoadContactBindingDelivery(os.Getenv("JOBS_IM_CONTACT_BINDING_DELIVERY_FILE"))
	if e != nil {
		return e
	}
	cfg, e := jobsim.PrepareConfig(jobsim.Config{ContactBindingDelivery: contactDelivery, AccountDeletionCooldownDays: deletionCooldown, HostChat: hostChat, ReceiptProfiles: profiles, ExperimentalExports: *exports, JournalDatabaseURL: os.Getenv("JOBS_IM_JOURNAL_DATABASE_URL"), WebDir: *webDir, DatabaseURL: os.Getenv("JOBS_IM_DATABASE_URL"), StateDir: *state, Name: os.Getenv("JOBS_IM_NAME"), PublicURL: public, LocalTestRegistration: shortRegistration, DeploymentMode: *deploymentMode, RoleURLs: urls})
	if e != nil {
		return e
	}
	cfg.NATSURL = os.Getenv("JOBS_IM_NATS_URL")
	cfg.NATSTokenFile = os.Getenv("JOBS_IM_NATS_TOKEN_FILE")
	if *role == "all" || *role == "conversation" {
		if e = jobsim.ConfigureRTC(&cfg, os.Getenv("JOBS_IM_RTC_ICE_URLS"), os.Getenv("JOBS_IM_RTC_TURN_SECRET_FILE")); e != nil {
			return e
		}
	}
	if *debugResetCode != "" && (!shortRegistration || *role != "all" || *state == "" || *hostChatDebug || cfg.HostChat != nil) {
		return fmt.Errorf("debug data reset requires a direct private TLS test endpoint with explicit state and all roles")
	}
	if e = jobsim.ConfigureDebugDataReset(&cfg, *debugResetCode); e != nil {
		return e
	}
	if handoff := os.Getenv("JOBS_IM_LAN_CONNECTION_FILE"); handoff != "" {
		listenerOrigin := "https://" + *addr
		quickTunnel := public == "https://"+origin.Hostname() && strings.HasSuffix(origin.Hostname(), ".trycloudflare.com")
		if public == listenerOrigin || quickTunnel {
			cfg.LANConnectionFile = handoff
			cfg.LANConnectionOrigin = listenerOrigin
		}
	}
	ctx, cancel := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer cancel()
	selected := []string{*role}
	if *role == "all" {
		selected = append(roles, "gateway")
	}
	apps := []*jobsim.App{}
	servers := []*http.Server{}
	failures := make(chan error, len(selected))
	defer func() {
		for _, a := range apps {
			a.Close()
		}
	}()
	for _, r := range selected {
		if r != "gateway" {
			valid := false
			for _, v := range roles {
				if r == v {
					valid = true
				}
			}
			if !valid {
				return fmt.Errorf("unknown service role")
			}
		}
		roleConfig := cfg
		if err := jobsim.ConfigureVoIP(&roleConfig, r, os.Getenv("JOBS_IM_APNS_VOIP_ENVIRONMENT"),
			os.Getenv("JOBS_IM_APNS_VOIP_BUNDLE_ID"), os.Getenv("JOBS_IM_APNS_VOIP_CERT_FILE"),
			os.Getenv("JOBS_IM_APNS_VOIP_KEY_FILE")); err != nil {
			slog.Warn("VoIP push disabled", "reason", err)
		}
		if r == "gateway" && *hostChatDebug {
			roleConfig.HostChat, e = jobsim.PrepareHostChatDebug(ctx, cfg, *addr, filepath.Join(filepath.Dir(*cert), "ca.crt"))
			if e != nil {
				return e
			}
		}
		if d := os.Getenv("JOBS_IM_" + strings.ToUpper(r) + "_DATABASE_URL"); d != "" && r != "journal" {
			roleConfig.DatabaseURL = d
		}
		app, e := jobsim.NewApp(ctx, roleConfig, r)
		if e != nil {
			return e
		}
		jobsim.BindDebugDataResetRole(app)
		apps = append(apps, app)
		if e = app.EnforceDeploymentAdminMode(ctx); e != nil {
			return e
		}
		if r == "gateway" {
			if e = jobsim.ResumeDebugDataReset(ctx, app); e != nil {
				return e
			}
		}
		listen := *addr
		if r != "gateway" {
			for i, v := range roles {
				if r == v {
					listen = "127.0.0.1:" + strconv.Itoa(*base+i)
				}
			}
		}
		srv := &http.Server{Addr: listen, Handler: app.Handler(), ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 30 * time.Second, WriteTimeout: 30 * time.Second, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 32 << 10}
		servers = append(servers, srv)
		listener, e := net.Listen("tcp", listen)
		if e != nil {
			return e
		}
		go func(s *http.Server, l net.Listener, gateway bool) {
			var err error
			if gateway {
				err = s.ServeTLS(l, *cert, *key)
			} else {
				err = s.Serve(l)
			}
			if !errors.Is(err, http.ErrServerClosed) {
				failures <- err
			}
		}(srv, listener, r == "gateway")
	}
	for _, app := range apps {
		switch os.Getenv("JOBS_IM_NGROK_CA_SHARE") {
		case "1":
			app.StartLANCertificateSharing(ctx, false)
		case "on-demand":
			app.StartLANCertificateSharing(ctx, true)
		}
		app.StartSupportLogWorker(ctx)
		app.StartSyncWorkers(ctx)
		app.StartReceiptDeliveryWorkers(ctx)
		app.StartRetentionWorkers(ctx)
		app.StartMediaRetentionWorkers(ctx)
		app.StartAccountDeletionWorkers(ctx)
		app.StartMigrationWorkers(ctx)
		app.StartMigrationOwnerWorkers(ctx)
		app.StartPersonalExportOwnerWorkers(ctx)
		app.StartWebsiteContactCleanup(ctx)
		if app.Role == "sync" {
			app.StartSelfDraftWorkers(ctx)
		}
		if app.Role == "message" {
			app.StartRTCMessageWorker(ctx)
			app.StartForwardWorkers(ctx)
			app.StartDraftReplyWorkers(ctx)
		}
		if app.Role == "identity" {
			app.StartSessionWorkers(ctx)
		}
		if app.Role == "governance" {
			if *exports {
				app.StartExportWorkers(ctx)
			} else {
				app.StartExportCleanup(ctx)
			}
		}
	}
	slog.Info("JobsIM development slice running; close this terminal to stop", "deploymentId", cfg.DeploymentID, "url", public, "roles", selected)
	select {
	case <-ctx.Done():
	case e = <-failures:
		cancel()
	}
	shutdown, c := context.WithTimeout(context.Background(), 5*time.Second)
	defer c()
	for _, s := range servers {
		_ = s.Shutdown(shutdown)
	}
	return e
}
