package recorder

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"io"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestAlerts(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	var asked *http.Request
	var sent string
	status := http.StatusOK
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		body, _ := io.ReadAll(req.Body)
		asked, sent = req, string(body)
		w.WriteHeader(status)
		if status != http.StatusOK {
			io.WriteString(w, `{"reason":"Unregistered"}`)
		}
	}))
	defer server.Close()
	config := config{Folder: t.TempDir(), HomeAssistant: "http://127.0.0.1:1", Cameras: map[string]Mode{"Den": Live},
		Apple: &appleConfig{Key: base64.StdEncoding.EncodeToString(der), KeyID: "KEY", Team: "TEAM", App: "app.grove"}}
	r, err := open(config)
	if err != nil {
		t.Fatal(err)
	}
	r.apple.server = server.URL
	phone := strings.Repeat("ab", 32)
	ask := func(path, body string) *httptest.ResponseRecorder {
		w := httptest.NewRecorder()
		r.handler().ServeHTTP(w, httptest.NewRequest("POST", path, strings.NewReader(body)))
		return w
	}

	if w := ask("/notify", `{"message":"Dryer’s done","push_token":"`+phone+`","registration_info":{}}`); w.Code != 200 || strings.TrimSpace(w.Body.String()) != "{}" {
		t.Fatal(w.Code, w.Body)
	}
	if asked.URL.Path != "/3/device/"+phone || asked.Header.Get("apns-topic") != "app.grove" || asked.Header.Get("apns-push-type") != "alert" {
		t.Fatal(asked.URL, asked.Header)
	}
	if sent != `{"aps":{"alert":{"body":"Dryer’s done"},"interruption-level":"active","sound":"default"}}` {
		t.Fatal(sent)
	}
	parts := strings.Split(strings.TrimPrefix(asked.Header.Get("Authorization"), "bearer "), ".")
	signature, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil || len(signature) != 64 {
		t.Fatal(parts, err)
	}
	sum := sha256.Sum256([]byte(parts[0] + "." + parts[1]))
	if !ecdsa.Verify(&key.PublicKey, sum[:], new(big.Int).SetBytes(signature[:32]), new(big.Int).SetBytes(signature[32:])) {
		t.Fatal("the signature is wrong")
	}

	ask("/notify", `{"title":"Sam is awake","message":"Slept 1 h","push_token":"`+phone+`","data":{"push":{"interruption-level":"time-sensitive"}}}`)
	if !strings.Contains(sent, `"title":"Sam is awake"`) || !strings.Contains(sent, `"time-sensitive"`) {
		t.Fatal(sent)
	}
	for _, body := range []string{`no`, `{"message":"Hi","push_token":"../x"}`, `{"push_token":"` + phone + `"}`} {
		if code := ask("/notify", body).Code; code != http.StatusBadRequest {
			t.Fatal(body, code)
		}
	}
	status = http.StatusGone
	if w := ask("/notify", `{"message":"Hi","push_token":"`+phone+`"}`); w.Code != http.StatusBadGateway || !strings.Contains(w.Body.String(), "Unregistered") {
		t.Fatal(w.Code, w.Body)
	}
	if code := ask("/push", `{"title":"a","text":"b"}`).Code; code != http.StatusUnauthorized {
		t.Fatal("everything else still needs a token", code)
	}

	config.Apple = &appleConfig{Key: "secret!"}
	if r, err = open(config); err != nil || r.apple != nil {
		t.Fatal("recording goes on without alerts", err)
	}
	if code := ask("/notify", `{}`).Code; code != http.StatusUnauthorized {
		t.Fatal(code)
	}
}
