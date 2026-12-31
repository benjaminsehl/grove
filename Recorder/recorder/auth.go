package recorder

import (
	"crypto/sha256"
	"net/http"
	"strings"
	"sync"
	"time"
)

const (
	trustedFor = 10 * time.Minute
	refusedFor = time.Minute
	askAtMost  = 2 * time.Second // Home Assistant reports each wrong token to its owner
)

// gate lets in whoever Home Assistant lets in: the same token works for both.
type gate struct {
	server string
	client http.Client
	mu     sync.Mutex
	known  map[[sha256.Size]byte]verdict
	failed time.Time
}

type verdict struct {
	isAllowed bool
	until     time.Time
}

func newGate(server string) *gate {
	return &gate{
		server: strings.TrimSuffix(server, "/"),
		client: http.Client{Timeout: 5 * time.Second},
		known:  map[[sha256.Size]byte]verdict{},
	}
}

func (g *gate) guard(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if status := g.check(r); status != http.StatusOK {
			http.Error(w, http.StatusText(status), status)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func (g *gate) check(r *http.Request) int {
	token, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
	if !ok || strings.Count(token, ".") != 2 {
		return http.StatusUnauthorized
	}
	// One at a time, so a flood of guesses reaches Home Assistant slowly. Known tokens don't wait long.
	g.mu.Lock()
	defer g.mu.Unlock()
	key := sha256.Sum256([]byte(token))
	if v, ok := g.known[key]; ok && time.Now().Before(v.until) {
		if v.isAllowed {
			return http.StatusOK
		}
		return http.StatusUnauthorized
	}
	if time.Since(g.failed) < askAtMost {
		return http.StatusTooManyRequests
	}
	for k, v := range g.known {
		if time.Now().After(v.until) {
			delete(g.known, k)
		}
	}
	ask, err := http.NewRequestWithContext(r.Context(), http.MethodGet, g.server+"/api/", nil)
	if err != nil {
		return http.StatusInternalServerError
	}
	ask.Header.Set("Authorization", "Bearer "+token)
	answer, err := g.client.Do(ask)
	if err != nil {
		return http.StatusBadGateway
	}
	answer.Body.Close()
	switch answer.StatusCode {
	case http.StatusOK:
		g.known[key] = verdict{true, time.Now().Add(trustedFor)}
		return http.StatusOK
	case http.StatusUnauthorized, http.StatusForbidden:
		g.failed = time.Now()
		g.known[key] = verdict{false, time.Now().Add(refusedFor)}
		return http.StatusUnauthorized
	}
	return http.StatusBadGateway
}
