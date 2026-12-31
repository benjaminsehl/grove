package recorder

import (
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

const hour = int64(3_600_000)

func starts(list []Nap) (at []int64) {
	for _, nap := range list {
		at = append(at, (nap.Asleep-start)/hour)
	}
	return
}

func TestNaps(t *testing.T) {
	path := filepath.Join(t.TempDir(), "naps.json")
	n := openNaps(path)
	nap := func(from, to int64) Nap { return Nap{Asleep: start + from*hour, Woke: start + to*hour} }
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	must(n.find("Den", start, []Nap{nap(1, 2), nap(5, 7)}))
	must(n.find("Den", start+4*hour, []Nap{nap(5, 6), {Asleep: start + 9*hour}})) // looked at again, one still going on
	if got := starts(n.list("Den", start, forever)); !slices.Equal(got, []int64{1, 5, 9}) {
		t.Fatal("found", got)
	}
	if got := starts(n.list("Den", start+20*hour, start+21*hour)); !slices.Equal(got, []int64{9}) {
		t.Fatal("a nap without an end goes on", got)
	}

	// Moved to later, then what was found is looked at again: it stays hidden.
	must(n.fix("Den", fix{Nap: nap(7, 8), From: start + 5*hour, To: start + 8*hour}))
	must(n.find("Den", start+4*hour, []Nap{nap(5, 6)}))
	if got := starts(n.list("Den", start, forever)); !slices.Equal(got, []int64{1, 7}) {
		t.Fatal("moved", got)
	}
	// Said to be no nap at all.
	must(n.fix("Den", fix{Nap: nap(7, 8), From: start + 7*hour, To: start + 8*hour, Gone: true}))
	n = openNaps(path)
	if got := starts(n.list("Den", start, forever)); !slices.Equal(got, []int64{1}) {
		t.Fatal("after a restart", got)
	}
	if len(n.list("Porch", 0, forever)) != 0 {
		t.Fatal("another camera's")
	}
}

func TestUnreadableNapsNeverStopRecording(t *testing.T) {
	folder := t.TempDir()
	path := filepath.Join(folder, "naps.json")
	os.WriteFile(path, []byte(`{"Den":{"fou`), 0o600)
	r, err := open(config{Folder: folder, Cameras: map[string]Mode{"Den": Live}})
	if err != nil || len(r.cameras) != 1 {
		t.Fatal(err)
	}
	if err = r.naps.find("Den", start, []Nap{{Asleep: start}}); err != nil {
		t.Fatal(err)
	}
	if old, _ := os.ReadFile(path + ".unreadable"); string(old) != `{"Den":{"fou` {
		t.Fatal("lost the old file")
	}
	// No video comes, so nobody knows whether the child still sleeps.
	w := httptest.NewRecorder()
	r.routes().ServeHTTP(w, httptest.NewRequest("GET", fmt.Sprintf("/Den/naps?from=0&to=%d", forever), nil))
	if !strings.Contains(w.Body.String(), `"ending":"unknown"`) {
		t.Fatal(w.Body)
	}
}

func TestNapsAndPushOverTheWeb(t *testing.T) {
	var pushed []string
	home := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		body, _ := io.ReadAll(req.Body)
		pushed = append(pushed, req.URL.Path+" "+req.Header.Get("Authorization")+" "+string(body))
	}))
	defer home.Close()
	r, err := open(config{Folder: t.TempDir(), HomeAssistant: home.URL, Cameras: map[string]Mode{"Den": Live, "Porch": Live},
		Naps: map[string]string{"Den": "Sam", "Attic": "Nobody"}, Notify: []string{"mobile_app_one", "mobile_app_two"}})
	if err != nil {
		t.Fatal(err)
	}
	ask := func(method, path, body string) *httptest.ResponseRecorder {
		w := httptest.NewRecorder()
		req := httptest.NewRequest(method, path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer a.b.c")
		r.routes().ServeHTTP(w, req)
		return w
	}
	if got := ask("GET", "/cameras", "").Body.String(); strings.Count(got, "child") != 1 || !strings.Contains(got, `"child":"Sam"`) {
		t.Fatal(got)
	}
	for path, body := range map[string]string{
		"/Den/naps": `{"from":1000,"naps":[{"asleep":500}]}`,
		"/Den/nap":  `{"asleep":2000,"woke":1000}`,
	} {
		if code := ask("PUT", path, body).Code; code != http.StatusBadRequest {
			t.Fatal(path, code)
		}
	}
	if code := ask("PUT", "/Den/naps", `{"from":1000,"naps":[{"asleep":2000,"woke":5000,"slept":3000,"ending":"alone"}]}`).Code; code != 200 {
		t.Fatal(code)
	}
	if code := ask("PUT", "/Den/nap", `{"asleep":2500,"woke":4000,"from":2000,"to":5000}`).Code; code != 200 {
		t.Fatal(code)
	}
	if got := strings.TrimSpace(ask("GET", "/Den/naps?from=0&to=9000", "").Body.String()); got != `[{"asleep":2500,"woke":4000,"slept":1500,"byHand":true}]` {
		t.Fatal(got)
	}
	if code := ask("POST", "/push", `{"title":"Sam is awake","text":"Slept 1 h"}`).Code; code != 200 || len(pushed) != 2 {
		t.Fatal(code, pushed)
	}
	if !strings.HasPrefix(pushed[1], "/api/services/notify/mobile_app_two Bearer a.b.c {") || !strings.Contains(pushed[1], `"message":"Slept 1 h"`) {
		t.Fatal(pushed[1])
	}
}
