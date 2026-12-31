package recorder

import (
	"bytes"
	"cmp"
	"context"
	"crypto/ecdsa"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"strconv"
	"sync"
	"time"
)

// appleConfig is what Apple needs to push to Grove.
type appleConfig struct {
	Key   string `yaml:"key"`    // the .p8 file's text on one line, without its first and last line
	KeyID string `yaml:"key_id"` // of that key
	Team  string `yaml:"team"`
	App   string `yaml:"app"` // its bundle ID
}

const (
	appleServer = "https://api.push.apple.com"
	passFor     = 40 * time.Minute // Apple wants a new one after 20 to 60 minutes
	alertFor    = time.Hour        // how long Apple keeps trying a phone that is off
)

// apple sends alerts to Grove on the family's iPhones.
type apple struct {
	config appleConfig
	key    *ecdsa.PrivateKey
	server string
	client http.Client
	mu     sync.Mutex
	pass   string
	made   time.Time
}

func newApple(config appleConfig) (*apple, error) {
	der, err := base64.StdEncoding.DecodeString(config.Key)
	if err != nil {
		return nil, errors.New("the push key isn't the text of a .p8 file on one line") // never the key itself
	}
	parsed, err := x509.ParsePKCS8PrivateKey(der)
	if err != nil {
		return nil, errors.New("the push key can't be read")
	}
	key, isRight := parsed.(*ecdsa.PrivateKey)
	if !isRight || key.Curve.Params().BitSize != 256 {
		return nil, errors.New("the push key is of another kind")
	}
	if config.KeyID == "" || config.Team == "" || config.App == "" {
		return nil, errors.New("apple needs a key_id, a team and an app")
	}
	return &apple{config: config, key: key, server: appleServer, client: http.Client{Timeout: 8 * time.Second}}, nil
}

// signed is the pass that Apple checks, a JSON web token.
func (a *apple) signed() (string, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	if time.Since(a.made) < passFor {
		return a.pass, nil
	}
	made := time.Now()
	encode := base64.RawURLEncoding.EncodeToString
	text := encode(fmt.Appendf(nil, `{"alg":"ES256","kid":%q}`, a.config.KeyID)) + "." +
		encode(fmt.Appendf(nil, `{"iss":%q,"iat":%d}`, a.config.Team, made.Unix()))
	sum := sha256.Sum256([]byte(text))
	r, s, err := ecdsa.Sign(rand.Reader, a.key, sum[:])
	if err != nil {
		return "", err
	}
	signature := make([]byte, 64)
	r.FillBytes(signature[:32])
	s.FillBytes(signature[32:])
	a.pass, a.made = text+"."+encode(signature), made
	return a.pass, nil
}

// alert is what Home Assistant sends for each phone, see its mobile_app integration.
type alert struct {
	Title   string `json:"title"`
	Message string `json:"message"`
	Phone   string `json:"push_token"`
	Data    struct {
		Push struct {
			Level string `json:"interruption-level"`
		} `json:"push"`
	} `json:"data"`
}

func (a *apple) send(ctx context.Context, alert alert) error {
	pass, err := a.signed()
	if err != nil {
		return err
	}
	words := map[string]string{"body": alert.Message}
	if alert.Title != "" {
		words["title"] = alert.Title
	}
	body, err := json.Marshal(map[string]any{"aps": map[string]any{
		"alert": words, "sound": "default", "interruption-level": cmp.Or(alert.Data.Push.Level, "active"),
	}})
	if err != nil {
		return err
	}
	ask, err := http.NewRequestWithContext(ctx, http.MethodPost, a.server+"/3/device/"+alert.Phone, bytes.NewReader(body))
	if err != nil {
		return err
	}
	ask.Header.Set("Authorization", "bearer "+pass)
	ask.Header.Set("apns-topic", a.config.App)
	ask.Header.Set("apns-push-type", "alert")
	ask.Header.Set("apns-expiration", strconv.FormatInt(time.Now().Add(alertFor).Unix(), 10))
	answer, err := a.client.Do(ask)
	if err != nil {
		return errors.New("Apple can't be reached") // the whole error has the phone's token in it
	}
	defer answer.Body.Close()
	if answer.StatusCode != http.StatusOK {
		var problem struct{ Reason string }
		json.NewDecoder(answer.Body).Decode(&problem)
		return fmt.Errorf("Apple answered %d %s", answer.StatusCode, problem.Reason)
	}
	return nil
}

var phoneToken = regexp.MustCompile(`^[0-9a-fA-F]{64,200}$`)

// postNotify takes alerts from Home Assistant, which sends no token of its own along. A phone's push token is
// a secret between that phone and Home Assistant, so whoever knows it may alert that phone.
func (r *Recorder) postNotify(w http.ResponseWriter, req *http.Request) {
	var alert alert
	fail := func(status int, err error) {
		log.Error().Err(err).Msg("[recorder] alert")
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		json.NewEncoder(w).Encode(map[string]string{"errorMessage": err.Error()})
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 1<<14)).Decode(&alert); err != nil {
		fail(http.StatusBadRequest, errors.New("that is no alert"))
		return
	}
	if alert.Message == "" || !phoneToken.MatchString(alert.Phone) {
		fail(http.StatusBadRequest, errors.New("an alert needs a message and a phone"))
		return
	}
	if err := r.apple.send(req.Context(), alert); err != nil {
		fail(http.StatusBadGateway, err)
		return
	}
	reply(w, map[string]any{}) // Home Assistant wants JSON
}
