package main

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
)

// Catches a Gmail list or proxy send that does not name the user it is for: the router would
// then list every user's connections, or refuse the user's own connection.
func TestGmailCallsNameTheUser(t *testing.T) {
	var mu sync.Mutex
	seen := map[string]string{}
	router := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		seen[r.Method+" "+r.URL.Path] = tokenUser(r.Header.Get("Authorization"))
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		if strings.Contains(r.URL.Path, "/proxy/") {
			_, _ = w.Write([]byte(`{"id":"m1"}`))
			return
		}
		_, _ = w.Write([]byte(`{"items":[{"id":"c1","status":"connected"}],"has_more":false}`))
	}))
	defer router.Close()
	t.Setenv("STREAM_ACCELERATION_URL", router.URL)
	t.Setenv("STREAM_ACCELERATION_CUSTOMER_ID", "acme")

	if _, err := gmailConnections(t.Context(), "anya"); err != nil {
		t.Fatal(err)
	}
	if _, err := proxy(t.Context(), "anya", "c1", "gmail/v1/users/me/messages/send", map[string]string{"raw": "x"}); err != nil {
		t.Fatal(err)
	}
	for _, request := range []string{"GET /v1/agents/connections", "POST /v1/agents/connections/c1/proxy/gmail/v1/users/me/messages/send"} {
		if got := seen[request]; got != "anya" {
			t.Errorf("%s named %q, want anya", request, got)
		}
	}
}

// Catches a send the hosted router refuses: with a key and secret, the router takes a request
// only with the key in its query, as it is on the SDK's own calls.
func TestGmailSendCarriesTheAPIKey(t *testing.T) {
	var mu sync.Mutex
	var key string
	router := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		key = r.URL.Query().Get("api_key")
		mu.Unlock()
		_, _ = w.Write([]byte(`{"id":"m1"}`))
	}))
	defer router.Close()
	t.Setenv("STREAM_ACCELERATION_URL", router.URL)
	t.Setenv("STREAM_API_KEY", "key")
	t.Setenv("STREAM_API_SECRET", "secret")

	if _, err := proxy(t.Context(), "anya", "c1", "gmail/v1/users/me/messages/send", map[string]string{"raw": "x"}); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	defer mu.Unlock()
	if key != "key" {
		t.Errorf("the send carried api_key %q, want key", key)
	}
}

// tokenUser is the user_id claim of a bearer token, which names the user a backend acts for.
// A local router's token is unsigned, so it is read without checking a signature.
func tokenUser(authorization string) string {
	parts := strings.Split(strings.TrimPrefix(authorization, "Bearer "), ".")
	if len(parts) != 3 {
		return ""
	}
	payload, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return ""
	}
	var claims struct {
		UserID string `json:"user_id"`
	}
	if json.Unmarshal(payload, &claims) != nil {
		return ""
	}
	return claims.UserID
}

// Each UI format teaches the agent from its own instructions file, and a format the app may not
// ask for reads no file, whatever its name points at.
func TestUIInstructionsComeFromTheFormatsOwnFile(t *testing.T) {
	for id, ui := range uiFormats {
		got, err := uiInstructionsFor("..", id)
		if err != nil {
			t.Fatalf("%s: %v", id, err)
		}
		if !strings.HasPrefix(got, uiHeading(ui.name)+"\n\n") || len(got) <= len(uiHeading(ui.name))+2 {
			t.Errorf("%s: instructions start %q", id, got[:min(len(got), 60)])
		}
	}
	if got, err := uiInstructionsFor("..", markdown); err != nil || got != "" {
		t.Errorf("markdown: got %q, %v; want no instructions", got, err)
	}
	// "." would name the agent's own instructions.md, one directory up from a format's.
	if _, err := uiInstructionsFor("..", "."); err == nil {
		t.Error("a format outside the list read a file")
	}
}

// Every line of the body is sent with one CRLF, whichever line endings it was written with: some
// mail servers reject a stray CR.
func TestPlainMailEndsEachLineOnce(t *testing.T) {
	message, err := plainMail("anya@example.com", "Hi", "one\r\ntwo\nthree\rfour")
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(message), "\r\r\n") {
		t.Errorf("a line ends in a stray CR: %q", message)
	}
	if !strings.HasSuffix(string(message), "\r\n\r\none\r\ntwo\r\nthree\r\nfour") {
		t.Errorf("body sent as %q", message)
	}
}
