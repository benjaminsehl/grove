package recorder

import (
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/AlexxIT/go2rtc/pkg/core"
)

func TestHouseHearsWhoIsIndoors(t *testing.T) {
	heard := make(chan string, 10)
	status := http.StatusOK
	home := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		body, _ := io.ReadAll(req.Body)
		w.WriteHeader(status)
		heard <- req.URL.Path + " " + req.Header.Get("Authorization") + " " + string(body)
	}))
	defer home.Close()
	r, err := open(config{Folder: t.TempDir(), HomeAssistant: home.URL,
		Cameras: map[string]Mode{"DEN": Sound, "HALL": Picture, "ATTIC": Live, "PORCH": Sound},
		Indoors: map[string]string{"DEN": "Sam's Den", "HALL": "Hall", "ATTIC": "Attic"}})
	if err != nil {
		t.Fatal(err)
	}
	put := func(path, body string) {
		t.Helper()
		w := httptest.NewRecorder()
		req := httptest.NewRequest("PUT", path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer a.b.c")
		if r.routes().ServeHTTP(w, req); w.Code != 200 {
			t.Fatal(path, w.Code, w.Body)
		}
	}
	hears := func(want string) {
		t.Helper()
		select {
		case got := <-heard:
			if want == "" || got != want {
				t.Fatalf("heard %q, not %q", got, want)
			}
		case <-time.After(300 * time.Millisecond):
			if want != "" {
				t.Fatalf("never heard %q", want)
			}
		}
	}
	saw := func(camera, kind string, at int64) {
		t.Helper()
		put("/moments", fmt.Sprintf(`{"id":"%s-%d","camera":"%s","kind":"%s","start":1000,"end":%d}`, camera, at, camera, kind, at))
	}
	const person = `/api/events/grove_person Bearer a.b.c {"at":%d,"room":"%s"}`

	saw("DEN", "person", 1_000_000)
	hears(fmt.Sprintf(person, 1000, "Sam's Den"))
	saw("DEN", "person", 1_010_000) // still there
	saw("DEN", "animal", 1_100_000)
	saw("PORCH", "person", 1_100_000) // outside
	hears("")
	status = http.StatusBadGateway
	saw("DEN", "person", 1_200_000)
	hears(fmt.Sprintf(person, 1200, "Sam's Den"))
	time.Sleep(100 * time.Millisecond) // the answer arrives after the question
	status = http.StatusOK
	saw("DEN", "person", 1_201_000) // the house missed the last one
	hears(fmt.Sprintf(person, 1201, "Sam's Den"))

	watched := func(camera string, ago int64) {
		t.Helper()
		put("/"+camera+"/watched", fmt.Sprintf(`{"until":%d}`, now()-ago))
	}
	key, other := testVideo(t)
	shows := func(camera, minutes int) { // the last minutes until now
		c := r.cameras[camera]
		c.video = &core.Codec{Name: core.CodecH264, ClockRate: videoClock}
		c.audio = &core.Codec{Name: core.CodecOpus, ClockRate: 48000, Channels: 1}
		film(c, key, other, now()-int64(minutes)*60_000, minutes*60)
	}
	const den, hall = 1, 2 // by name
	shows(den, 6)
	watched("DEN", 0)
	watched("HALL", 2*watchedLately) // far behind
	hears("")
	shows(hall, 6)
	watched("HALL", 0) // the attic is live only, so nobody waits for it
	hears(`/api/events/grove_watching Bearer a.b.c {"rooms":2}`)
	watched("DEN", 0)
	hears("")
}

func TestAWeakCameraDoesNotWatch(t *testing.T) {
	key, other := testVideo(t)
	c, i := testCamera(t, t.TempDir()), newIndoors()
	const minute = int64(60_000)
	film(c, key, other, start, 60)
	film(c, key, other, start+4*minute, 60) // two of five minutes
	if at := start + 5*minute; i.hasWatched("Hall", at, at, []*Camera{c}) {
		t.Fatal("a few looks aren't watching")
	}
	film(c, key, other, start+5*minute, 270)
	if at := start + 10*minute; !i.hasWatched("Hall", at, at, []*Camera{c}) {
		t.Fatal("a short gap is fine")
	}
}
