// Created by Jobs on 2026年12月31日，星期四.
package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// Import the production Web module directly. Private keys stay in the WebCrypto
// process. The pipe only carries test content, public keys and chat envelopes.
const webEndpointScript = `
import { createInterface } from "node:readline";
import { pathToFileURL } from "node:url";
const protocol = await import(pathToFileURL(process.argv[1]));
const devices = new Map();
async function handle(cmd) {
  if (cmd.op === "create") {
    const local = await protocol.createKeys(cmd.user);
    if (local.sign.extractable || local.decrypt.extractable) throw Error("private key policy");
    devices.set(cmd.user, local);
    return { encryptionKey: local.encryptionKey, signingKey: local.signingKey, proof: local.proof };
  }
  const local = devices.get(cmd.user);
  if (cmd.op === "send") {
    const roster = await Promise.all(cmd.roster.map(protocol.verifyDevice));
    return protocol.seal(local, roster, cmd.binding, cmd.text, cmd.file);
  }
  if (cmd.op === "read") {
    const row = cmd.message;
    return protocol.openEnvelope(local, row, row.text, async kid => {
      if (cmd.signer.kid !== kid) throw Error("unexpected signer");
      return protocol.verifyDevice(cmd.signer);
    });
  }
  throw Error("unknown operation");
}
for await (const line of createInterface({ input: process.stdin, crlfDelay: Infinity })) {
  const result = await handle(JSON.parse(line));
  process.stdout.write(JSON.stringify(result) + "\n");
}
`

func webEndpointBridge(t *testing.T) func(*testing.T, string, map[string]any, any) {
	t.Helper()
	node, err := exec.LookPath("node")
	if err != nil {
		if iosGatewayFixture(t) {
			t.Fatal("Web E2EE interoperability needs Node.js with TypeScript stripping")
		}
		t.Skip("Web E2EE interoperability needs Node.js with TypeScript stripping")
	}
	// testing.T cancels its own context before cleanup. Give the child time to finish on EOF.
	ctx, cancel := context.WithTimeout(context.Background(), iosGatewayTimeout(t, 60*time.Second))
	t.Cleanup(cancel)
	probe := exec.CommandContext(ctx, node, "--experimental-strip-types", "-e", "if (!globalThis.crypto?.subtle) process.exit(1)")
	probe.Env = []string{}
	if probe.Run() != nil {
		if iosGatewayFixture(t) {
			t.Fatal("Node.js lacks built-in TypeScript stripping or WebCrypto")
		}
		t.Skip("Node.js lacks built-in TypeScript stripping or WebCrypto")
	}
	source, err := filepath.Abs(filepath.Join("..", "..", "大前端代码", "PC／Web端代码", "Web", "Src", "E2EEProtocol.ts"))
	if err != nil {
		t.Fatal(err)
	}
	if _, err = os.Stat(source); err != nil {
		t.Fatal("Web E2EEProtocol.ts not found")
	}
	cmd := exec.CommandContext(ctx, node, "--experimental-strip-types", "--input-type=module", "--eval", webEndpointScript, source)
	cmd.Env = []string{} // Never pass PostgreSQL configuration or credentials to the Web side.
	input, err := cmd.StdinPipe()
	if err != nil {
		t.Fatal(err)
	}
	output, err := cmd.StdoutPipe()
	if err != nil {
		t.Fatal(err)
	}
	if err = cmd.Start(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		input.Close()
		if err := cmd.Wait(); err != nil && !t.Failed() {
			t.Errorf("WebCrypto child exited: %v", err)
		}
	})
	encode, decode := json.NewEncoder(input), json.NewDecoder(output)
	return func(t *testing.T, op string, payload map[string]any, result any) {
		t.Helper()
		payload["op"] = op
		if err := encode.Encode(payload); err != nil {
			t.Fatalf("cannot send %s to WebCrypto", op)
		}
		if err := decode.Decode(result); err != nil {
			t.Fatalf("WebCrypto operation %s failed", op)
		}
	}
}

func TestE2EEWebPGInterop(t *testing.T) {
	if os.Getenv("JOBS_IM_SYNC_SCHEMAS_TEST") != "1" {
		t.Skip("explicit isolated PostgreSQL required")
	}
	web := webEndpointBridge(t)
	f := newDeletionPG(t, 7)
	peer, pt := uiRegressionPeer(t, f)
	third, tt := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, pt)
	uiRegressionFriend(t, f, third, tt)
	chat := f.nodes["message"]
	// Exercise the actual public HTTPS router, including projection locks.
	// Keep a separate role map so internal calls stay in the fixture.
	messageServer := httptest.NewServer(chat.Handler())
	t.Cleanup(messageServer.Close)
	config := chat.Config
	config.RoleURLs = map[string]string{"message": messageServer.URL}
	gateway := &App{Role: "gateway", Config: config, Client: chat.Client}
	https := httptest.NewTLSServer(gateway.Handler())
	t.Cleanup(https.Close)
	https.Client().Timeout = 10 * time.Second
	call := func(t *testing.T, token, method, path string, body, dest any) {
		t.Helper()
		var data bytes.Buffer
		if body != nil {
			if err := json.NewEncoder(&data).Encode(body); err != nil {
				t.Fatal(err)
			}
		}
		req, err := http.NewRequestWithContext(f.ctx, method, https.URL+path, &data)
		if err != nil {
			t.Fatal(err)
		}
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Content-Type", "application/json")
		res, err := https.Client().Do(req)
		if err != nil {
			t.Fatal(err)
		}
		defer res.Body.Close()
		decoder := json.NewDecoder(res.Body)
		if res.StatusCode != http.StatusOK {
			var problem struct{ Error struct{ Code string } }
			_ = decoder.Decode(&problem)
			t.Fatalf("%s %s: %d %s", method, path, res.StatusCode, problem.Error.Code)
		}
		if err := decoder.Decode(dest); err != nil {
			t.Fatalf("bad %s response: %v", path, err)
		}
	}
	tokens := map[string]string{f.user.ID: f.token, peer.ID: pt, third.ID: tt}
	public := map[string]publicDevice{}
	for uid, token := range tokens {
		var q map[string]string
		web(t, "create", map[string]any{"user": uid}, &q)
		if len(q) != 3 || q["encryptionKey"] == "" || q["signingKey"] == "" || q["proof"] == "" {
			t.Fatal("unexpected registration fields")
		}
		var device publicDevice
		call(t, token, "POST", "/api/e2ee/devices", q, &device)
		if device.UserID != uid || device.Status != "active" {
			t.Fatal("unexpected registration")
		}
		public[uid] = device
	}
	direct := uiRegressionDirect(t, f, peer)["id"].(string)
	group := deletionBody(t, uiRegressionCall(f.nodes["conversation"], "POST", "/api/conversations", f.token, map[string]any{
		"kind": "group", "contactSelection": true, "requestId": newID(), "memberIds": []string{peer.ID, third.ID},
	}), 200)["id"].(string)
	for _, c := range []struct {
		name, cid, sender string
		receivers         []string
		file              bool
	}{
		{"direct", direct, f.user.ID, []string{f.user.ID, peer.ID}, false},
		{"direct-reply", direct, peer.ID, []string{peer.ID, f.user.ID}, false},
		{"group", group, third.ID, []string{third.ID, f.user.ID, peer.ID}, false},
		{"group-file-256KiB", group, f.user.ID, []string{f.user.ID, peer.ID, third.ID}, true},
	} {
		t.Run(c.name, func(t *testing.T) {
			token, path := tokens[c.sender], "/api/conversations/"+c.cid
			var roster deviceRoster
			call(t, token, "GET", path+"/e2ee", nil, &roster)
			if len(roster.Items) != len(c.receivers) || len(roster.Missing) != 0 {
				t.Fatal("incomplete roster")
			}
			marker := "跨端消息 🔐 " + newID()
			mid := newID()
			req := map[string]any{"user": c.sender, "roster": roster.Items, "text": marker,
				"binding": map[string]string{"senderId": c.sender, "conversationId": c.cid, "clientMsgId": mid}}
			var file map[string]string
			if c.file {
				file = map[string]string{"name": "私密测试.bin", "mime": "application/octet-stream",
					"caption": marker, "data": joseEncoding.EncodeToString(bytes.Repeat([]byte{0, 0xfd, 0xfe, 0xff}, 64*1024))}
				req["file"] = file
			}
			var wire string
			web(t, "send", req, &wire)
			if !strings.HasPrefix(wire, "JIM1.") || strings.Contains(wire, marker) || (c.file && strings.Contains(wire, file["name"])) {
				t.Fatal("unexpected unencrypted content")
			}
			body := map[string]string{"clientMsgId": mid, "type": "text", "text": wire, "restoreEpoch": "1",
				"sendAdmission": uiRegressionConversation(t, f, c.sender, token, c.cid).SendAdmission}
			var sent, replay Message
			call(t, token, "POST", path+"/messages", body, &sent)
			call(t, token, "POST", path+"/message-results", body, &replay)
			if sent.ID == "" || sent.ID != replay.ID || sent.Text != wire || replay.Text != wire {
				t.Fatal("result mismatch")
			}
			var saved string
			if err := chat.DB.QueryRow(f.ctx, "SELECT text FROM message.messages WHERE id=$1", sent.ID).Scan(&saved); err != nil || saved != wire {
				t.Fatal("database ciphertext mismatch")
			}
			for _, uid := range c.receivers {
				var history struct{ Items []Message }
				call(t, tokens[uid], "GET", path+"/messages", nil, &history)
				var row Message
				for _, m := range history.Items {
					if m.ID == sent.ID {
						row = m
					}
				}
				if row.Text != wire || row.ClientMsgID != mid || row.SenderID != c.sender || row.ConversationID != c.cid || row.AttachmentID != "" {
					t.Fatal("history row does not match sent ciphertext")
				}
				var signer publicDevice
				call(t, tokens[uid], "GET", "/api/e2ee/keys/"+public[c.sender].KID, nil, &signer)
				var opened struct {
					Text string
					File map[string]string
				}
				web(t, "read", map[string]any{"user": uid, "message": row, "signer": signer}, &opened)
				if opened.Text != marker || len(opened.File) != len(file) {
					t.Fatal("Web content mismatch")
				}
				for key, want := range file {
					if opened.File[key] != want {
						t.Fatalf("Web file mismatch: %s", key)
					}
				}
			}
		})
	}
}
