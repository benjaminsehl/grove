package recorder

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/AlexxIT/go2rtc/pkg/core"
)

const start = int64(1_699_948_800_000) // 2023-11-14 08:00 UTC

// A real 64x64 picture, so that headers can be made and ffmpeg can check the files.
func testVideo(t *testing.T) (key, other []byte) {
	t.Helper()
	out, err := exec.Command("ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc=s=64x64:r=20", "-frames:v", "2",
		"-c:v", "libx264", "-pix_fmt", "yuv420p", "-bf", "0", "-x264-params", "slices=1:sei=0", "-f", "h264", "-").Output()
	if err != nil {
		t.Skip("needs ffmpeg")
	}
	for _, part := range bytes.Split(bytes.ReplaceAll(out, []byte{0, 0, 0, 1}, []byte{0, 0, 1}), []byte{0, 0, 1})[1:] {
		sized := append([]byte{0, 0, byte(len(part) >> 8), byte(len(part))}, part...)
		switch part[0] & 0x1F {
		case 7, 8, 5:
			key = append(key, sized...)
		case 1:
			other = append(other, sized...)
		}
	}
	return
}

func testCamera(t *testing.T, folder string) *Camera {
	t.Helper()
	store, err := OpenStore(filepath.Join(folder, "Hall"), "")
	if err != nil {
		t.Fatal(err)
	}
	c := NewCamera("Hall", Sound, store, nil)
	c.video = &core.Codec{Name: core.CodecH264, ClockRate: videoClock}
	c.audio = &core.Codec{Name: core.CodecOpus, ClockRate: 48000, Channels: 1}
	return c
}

// film plays 20 pictures a second into the camera, a full one every 5 s, and sound every 20 ms.
func film(c *Camera, key, other []byte, from int64, seconds int) {
	for i := range seconds * 20 {
		ms := from + int64(i)*50
		picture := other
		if i%100 == 0 {
			picture = key
		}
		c.addPicture(picture, uint32(ms*90), ms)
		for a := ms; a < ms+50; a++ {
			if a%20 == 0 {
				c.addSound([]byte{0xF8, 0xFF, 0xFE}, uint32(a*48), a)
			}
		}
	}
}

func probe(t *testing.T, video []byte, args ...string) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "v.mp4")
	os.WriteFile(path, video, 0o644)
	out, err := exec.Command("ffprobe", append(append([]string{"-v", "error", "-of", "csv=p=0"}, args...), path)...).Output()
	if err != nil {
		t.Fatalf("%v: %s", err, out)
	}
	return strings.TrimSpace(string(out))
}

func clipOf(t *testing.T, s *Store, pieces []Piece) []byte {
	t.Helper()
	var b bytes.Buffer
	n, err := s.copy(&b, pieces, false)
	if err != nil {
		t.Fatal(err)
	}
	if want, _ := s.length(pieces, false); want != n || n != int64(b.Len()) {
		t.Fatalf("length %d, written %d", want, n)
	}
	return b.Bytes()
}

func TestRecordsPiecesWithSound(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	film(c, key, other, start, 21)

	pieces := c.store.Find(start, start+20_000)
	if len(pieces) != 4 {
		t.Fatalf("%d pieces", len(pieces))
	}
	for i, p := range pieces {
		if p.Start != start+int64(i)*5000 || p.Dur != 5000 {
			t.Fatalf("piece %d: %+v", i, p)
		}
	}
	if got := c.store.Find(start+7000, start+7001); len(got) != 1 || got[0].Start != start+5000 {
		t.Fatalf("moment: %+v", got)
	}
	video := clipOf(t, c.store, pieces[1:3])
	if got := probe(t, video, "-select_streams", "v", "-count_packets", "-show_entries", "stream=start_time,nb_read_packets"); got != "0.000000,200" {
		t.Fatal(got)
	}
	if got := probe(t, video, "-select_streams", "a", "-count_packets", "-show_entries", "stream=start_time,nb_read_packets"); got != "0.000000,500" {
		t.Fatal(got)
	}
}

// Sound comes in bursts and late, and the camera's clock runs a little fast. Each sound carries the time it was made.
func TestSoundStaysWithThePicture(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	const early = 1.001 // of the camera's clock
	for ms := int64(0); ms < 300_000; ms += 50 {
		picture := other
		if ms%5000 == 0 {
			picture = key
		}
		c.addPicture(picture, uint32(float64(ms)*early*90), start+ms)
		if ms%450 == 0 && ms > 0 {
			for a := ms - 450; a < ms; a += 20 - a%20 {
				if a%20 == 0 {
					c.addSound([]byte{0xF8, byte(a / 20 >> 8), byte(a / 20)}, uint32(float64(a)*early*48), start+ms)
				}
			}
		}
	}
	c.Stop()
	pieces := c.store.Find(0, forever)
	if off := pieces[len(pieces)-1].End() - (start + 300_000); off > 60 || off < -60 {
		t.Fatal("the picture's time ran away", off)
	}
	last := int64(-1)
	for i, p := range pieces {
		b := clipOf(t, c.store, pieces[i:i+1])
		got := strings.Fields(probe(t, b, "-select_streams", "a", "-show_entries", "packet=pts_time,pos"))
		for j, line := range got {
			var at float64
			var pos int64
			if _, err := fmt.Sscanf(line, "%f,%d", &at, &pos); err != nil {
				t.Fatal(line, err)
			}
			n := int64(b[pos+1])<<8 | int64(b[pos+2])
			if off := p.Start + int64(at*1000) - (start + n*20); i > 0 && (off > 120 || off < -120) {
				t.Fatalf("piece %d, sound %d is %d ms off", i, j, off)
			}
			if n <= last || i > 1 && n > last+5 {
				t.Fatalf("piece %d: sound %d after %d", i, n, last)
			}
			last = n
		}
	}
}

func TestClipAcrossTheHour(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	hour := start + 3600_000
	film(c, key, other, hour-10_000, 21)
	pieces := c.store.Find(hour-10_000, hour+10_000)
	if len(pieces) != 4 || pieces[0].Video() == pieces[3].Video() {
		t.Fatalf("%+v", pieces)
	}
	times := strings.Fields(probe(t, clipOf(t, c.store, pieces), "-select_streams", "v", "-show_entries", "packet=pts_time"))
	if len(times) != 400 || times[200] != "10.000000" || times[399] != "19.950000" {
		t.Fatal(len(times), times[200], times[len(times)-1])
	}
}

func TestPauseAndRestart(t *testing.T) {
	key, other := testVideo(t)
	folder := t.TempDir()
	c := testCamera(t, folder)
	film(c, key, other, start, 12)
	film(c, key, other, start+60_000, 6) // the camera was away
	c.Stop()

	index := c.store.path(indexName(start))
	file, _ := os.OpenFile(index, os.O_APPEND|os.O_WRONLY, 0)
	file.Write([]byte("half a record"))
	file.Close()

	c = testCamera(t, folder)
	film(c, key, other, start+50_000, 6) // our clock jumped back
	c.Stop()

	pieces := c.store.Find(0, forever)
	for i := range pieces[1:] {
		if pieces[i+1].Start < pieces[i].End() {
			t.Fatalf("out of order: %+v", pieces)
		}
	}
	if len(pieces) != 7 || pieces[2].Dur != 2000 || pieces[3].Start != start+60_000 {
		t.Fatalf("%d: %+v", len(pieces), pieces)
	}
}

func TestDeletesOldestFirst(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	for h := range int64(30) { // over two days
		film(c, key, other, start+h*3600_000, 6)
	}
	never := room{isLow: func() bool { return false }}
	if n := clean([]*Store{c.store}, start+10*3600_000, never); n != 9 && n != 10 {
		t.Fatal("by age", n)
	}
	first, _ := c.store.Bounds()
	if first < start+9*3600_000 || c.store.Find(0, first) != nil {
		t.Fatal("still finds what is gone")
	}
	left := 20
	clean([]*Store{c.store}, 0, room{isLow: func() bool { left--; return left > 0 }})
	if len(names(c.store.dir, ".idx")) != 1 {
		t.Fatal("index of a day without video", names(c.store.dir, ".idx"))
	}
	always := func() bool { return true }
	clean([]*Store{c.store}, 0, room{always, always}) // ends although the disk stays full
	if n := len(names(c.store.dir, ".mp4")); n != 1 {
		t.Fatal("must keep the one being recorded", n)
	}
	c.setMode(Live)
	clean([]*Store{c.store}, 0, room{always, always})
	if n := len(names(c.store.dir, ".mp4")) + len(names(c.store.dir, ".idx")); n != 0 {
		t.Fatal("nothing is being recorded", n)
	}
}

// A camera that sends its picture settings only when the connection starts comes back with other ones.
func TestNewPictureSettings(t *testing.T) {
	c := testCamera(t, t.TempDir())
	codec := func(settings string) *core.Codec {
		return &core.Codec{Name: core.CodecH264, ClockRate: videoClock, PayloadType: 96, FmtpLine: "packetization-mode=1;sprop-parameter-sets=" + settings}
	}
	media := &core.Media{Kind: core.KindVideo, Direction: core.DirectionRecvonly}
	before, after := core.NewReceiver(media, codec("Z0IAH5WoFAFuQA==,aM48gA==")), core.NewReceiver(media, codec("Z0IAKeKQFAe2AtwEBAaQeJEV,aM48gA=="))
	sender := core.NewSender(media, before.Codec)
	sender.Handler = c.depay(sender)
	sender.HandleRTP(before)

	key := func(from *core.Receiver, number uint16) []byte {
		packet := &core.Packet{Payload: []byte{0x65, 1, 2, 3}}
		packet.Marker, packet.SequenceNumber, packet.Timestamp = true, number, uint32(number)*videoClock
		from.Input(packet)
		for range 200 {
			time.Sleep(time.Millisecond)
			c.mu.Lock()
			if p := &c.open; len(p.samples) > 0 && p.stamp == packet.Timestamp {
				defer c.mu.Unlock()
				sps, _ := parameterSets(p.data)
				return bytes.Clone(sps)
			}
			c.mu.Unlock()
		}
		t.Fatal("no picture")
		return nil
	}
	first := key(before, 1)
	before.Replace(after)
	if second := key(after, 2); len(first) == 0 || len(second) == 0 || bytes.Equal(first, second) {
		t.Fatalf("kept the old settings: %x %x", first, second)
	}
}

// The packet with the settings can get lost while the rest of its full picture arrives.
func TestLostPictureSettings(t *testing.T) {
	key, other := testVideo(t)
	bare := key[bytes.Index(key, []byte{0x65})-4:]
	c := testCamera(t, t.TempDir())
	film(c, bare, other, start, 5) // can't be shown, because no settings came yet
	film(c, key, other, start+5000, 5)
	film(c, bare, other, start+10_000, 5)
	c.Stop()
	pieces := c.store.Find(start, start+20_000)
	if len(pieces) != 2 || pieces[0].Start != start+5000 {
		t.Fatalf("pieces %+v", pieces)
	}
	if got := probe(t, clipOf(t, c.store, pieces[1:]), "-count_frames", "-select_streams", "v", "-show_entries", "stream=width,nb_read_frames"); got != "64,100" {
		t.Fatalf("width and pictures: %s", got)
	}
}

func TestModes(t *testing.T) {
	key, other := testVideo(t)
	settings := config{Folder: t.TempDir(), Cameras: map[string]Mode{"Hall": Sound, "Nursery": Live}}
	r, err := open(settings)
	if err != nil {
		t.Fatal(err)
	}
	server := httptest.NewServer(r.routes())
	defer server.Close()
	choose := func(camera, mode string) (int, cameraInfo) {
		req, _ := http.NewRequest("PUT", server.URL+"/"+camera+"/mode", strings.NewReader(`{"mode":"`+mode+`"}`))
		answer, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		defer answer.Body.Close()
		var info cameraInfo
		json.NewDecoder(answer.Body).Decode(&info)
		return answer.StatusCode, info
	}
	c, nursery := r.cameras[0], r.cameras[1]
	for _, c := range r.cameras {
		c.video, c.audio = testCamera(t, t.TempDir()).video, testCamera(t, t.TempDir()).audio
	}
	record := func(from int64) { film(c, key, other, start+from, 10); film(nursery, key, other, start+from, 10) }

	record(0)
	if status, info := choose("Hall", "live"); status != 200 || info.Mode != Live || info.Start != start || info.End < start+9_900 {
		t.Fatal(status, info)
	}
	record(10_000)
	choose("Hall", "picture")
	record(20_000)
	choose("Hall", "sound") // in the middle of nothing, so with the next full picture
	record(30_000)
	c.Stop()
	for from, want := range map[int64]string{0: "video,audio", 10_000: "", 20_000: "video", 30_000: "video,audio"} {
		pieces := c.store.Find(start+from+100, start+from+9_000)
		if want == "" {
			if len(pieces) > 0 {
				t.Errorf("recorded while live only: %+v", pieces)
			}
			continue
		}
		if len(pieces) != 2 {
			t.Fatalf("at %d: %+v", from, pieces)
		}
		if got := strings.Fields(probe(t, clipOf(t, c.store, pieces), "-show_entries", "stream=codec_type")); strings.Join(got, ",") != want {
			t.Errorf("at %d: %s, not %s", from, got, want)
		}
	}
	if start, end := nursery.store.Bounds(); start != 0 || end != 0 || len(names(nursery.store.dir, ".mp4")) > 0 {
		t.Error("recorded a camera that is live only")
	}

	for want, bad := range map[int][2]string{400: {"Hall", "loud"}, 404: {"Attic", "live"}} {
		if status, _ := choose(bad[0], bad[1]); status != want {
			t.Error(bad, status)
		}
	}
	choose("Hall", "picture")
	if r, err = open(settings); err != nil || r.cameras[0].mode != Picture || r.cameras[1].mode != Live {
		t.Error("forgot the choice", err)
	}
	os.WriteFile(filepath.Join(settings.Folder, "modes.json"), []byte("{"), 0o644)
	if r, _ = open(settings); r.cameras[0].mode != Live {
		t.Error("must not guess what was chosen")
	}
	r, err = open(config{Folder: t.TempDir(), Cameras: map[string]Mode{"Hall": Sound, "Nursery": "liev"}})
	if err != nil || r.cameras[0].mode != Sound || r.cameras[1].mode != Live {
		t.Error("a mistake in the settings", err)
	}
}

// Sound that is turned off stops at once, even within a piece.
func TestSoundOffWithinAPiece(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	film(c, key, other, start, 2)
	c.setMode(Picture)
	for ms := start + 2000; ms < start+12_000; ms += 50 {
		picture := other
		if (ms-start)%5000 == 0 {
			picture = key
		}
		c.addPicture(picture, uint32(ms*90), ms)
		c.addSound([]byte{0xF8, 0xFF, 0xFE}, uint32(ms*48), ms)
	}
	c.Stop()
	pieces := c.store.Find(start, start+20_000)
	if len(pieces) != 3 {
		t.Fatalf("%+v", pieces)
	}
	if got := probe(t, clipOf(t, c.store, pieces[:1]), "-count_packets", "-show_entries", "stream=nb_read_packets"); got != "100\n100" {
		t.Errorf("pictures and sounds: %s", got)
	}
	if got := probe(t, clipOf(t, c.store, pieces[1:]), "-show_entries", "stream=codec_type"); got != "video" {
		t.Error(got)
	}
}

// Someone who stays is written again and again, with a longer path each time.
func TestMomentsFileStaysSmall(t *testing.T) {
	path := filepath.Join(t.TempDir(), "moments.jsonl")
	m, err := OpenMoments(path)
	if err != nil {
		t.Fatal(err)
	}
	long := Moment{ID: "long", Camera: "Den", Kind: "person", Start: start, End: start + 1}
	m.Put(Moment{ID: "short", Camera: "Den", Kind: "person", Start: start, End: start + 1})
	for i := range 2000 {
		long.Path = append(long.Path, [5]float64{float64(start + int64(i)*500), 0.123, 0.456, 0.1, 0.2})
		if err = m.Put(long); err != nil {
			t.Fatal(err)
		}
	}
	if info, _ := os.Stat(path); info.Size() > 2<<20 {
		t.Fatal("grew to", info.Size())
	}
	if m, err = OpenMoments(path); err != nil || len(m.Find(start, forever)) != 2 || len(m.all["long"].Path) != 2000 {
		t.Fatal("lost something", err)
	}
}

func TestFullDiskWaitsForTheCopy(t *testing.T) {
	key, other := testVideo(t)
	store, _ := OpenStore(filepath.Join(t.TempDir(), "Hall"), t.TempDir())
	c := NewCamera("Hall", Sound, store, nil)
	c.video, c.audio = testCamera(t, t.TempDir()).video, testCamera(t, t.TempDir()).audio
	film(c, key, other, now()-hourMs, 5)
	film(c, key, other, now()-15_000, 5)
	c.Stop()
	always := func() bool { return true }
	if clean([]*Store{store}, 0, room{always, always}) != 1 || len(store.Find(now()-20_000, now())) == 0 {
		t.Fatal("must keep what just ended", names(store.dir, ".mp4"))
	}
}

func TestArchive(t *testing.T) {
	key, other := testVideo(t)
	nas := t.TempDir()
	r, err := open(config{Folder: t.TempDir(), Archive: nas, Cameras: map[string]Mode{"Hall": Sound}, KeepDays: 365 * 100})
	if err != nil {
		t.Fatal(err)
	}
	c := r.cameras[0]
	c.video, c.audio = testCamera(t, t.TempDir()).video, testCamera(t, t.TempDir()).audio
	at := func(hour int64) int64 { return start + hour*hourMs }
	for h := range int64(30) { // over two days
		film(c, key, other, at(h), 6)
	}
	plays := func(hour int64) bool {
		pieces := c.store.Find(at(hour), at(hour)+1)
		return len(pieces) == 1 && probe(t, clipOf(t, c.store, pieces), "-select_streams", "v", "-count_packets", "-show_entries", "stream=nb_read_packets") == "100"
	}
	fullUntil := func(left int, isAlmostUp bool) room {
		return room{func() bool { return len(names(c.store.dir, ".mp4")) > left }, func() bool { return isAlmostUp }}
	}

	// What is nowhere else stays as long as it can.
	if clean(r.stores(), 0, fullUntil(3, false)) != 0 {
		t.Fatal("deleted before it was copied")
	}

	if dropCopied(r.stores(), at(100)) != 0 {
		t.Fatal("dropped before it was copied")
	}

	r.fillArchive(true)
	if n := len(names(filepath.Join(nas, "Hall"), ".mp4")); n != 29 {
		t.Fatal("must copy all but the one being recorded", n)
	}
	if n := dropCopied(r.stores(), at(10)); n != 10 && n != 9 || !plays(0) || !plays(12) {
		t.Fatal("must play from the archive", n)
	}
	clean(r.stores(), 0, fullUntil(3, false))
	if len(names(c.store.dir, ".mp4")) != 3 || !plays(0) || !plays(28) || !plays(29) {
		t.Fatal("must play from both")
	}
	file := httptest.NewRecorder()
	r.routes().ServeHTTP(file, httptest.NewRequest("GET", "/Hall/file/"+names(filepath.Join(nas, "Hall"), ".mp4")[0], nil))
	if file.Code != 200 {
		t.Fatal("the player can't get a file from the archive", file.Code)
	}

	// The NAS goes away, and recording goes on.
	r.fillArchive(false)
	film(c, key, other, at(30), 6)
	film(c, key, other, at(31), 6)
	if plays(0) || !plays(28) || len(names(filepath.Join(nas, "Hall"), ".mp4")) != 29 {
		t.Fatal("what isn't there can't be listed")
	}
	if clean(r.stores(), 0, fullUntil(2, false)); len(names(c.store.dir, ".mp4")) != 5 {
		t.Fatal("deleted while the NAS was away")
	}
	clean(r.stores(), 0, fullUntil(2, true))
	if len(names(c.store.dir, ".idx")) != 2 {
		t.Fatal("forgot what is on the NAS")
	}

	// It comes back, and gets what it missed. Hour 29 had to go to make room.
	r.fillArchive(true)
	if !plays(0) || !plays(28) || plays(29) || !plays(30) || !plays(31) {
		t.Fatal("after it came back", names(filepath.Join(nas, "Hall"), ".mp4"))
	}
	if start, _ := c.store.Bounds(); start != at(0) {
		t.Fatal(start)
	}

	// Old video goes from both, and its index with it.
	cleanFolder(r.stores(), at(20), true, room{isLow: func() bool { return false }})
	if plays(18) || !plays(20) || len(names(c.store.dir, ".idx")) != 1 {
		t.Fatal("by age", names(c.store.dir, ".idx"))
	}
	if isOtherDisk(nas, r.config.Folder) || isOtherDisk(nas+"/gone", r.config.Folder) || !isOtherDisk("/dev", r.config.Folder) {
		t.Fatal("must know a NAS from an empty folder")
	}
}

func TestPreviewFilm(t *testing.T) {
	key, other := testVideo(t)
	c := testCamera(t, t.TempDir())
	from := start/filmLength*filmLength + 3000
	film(c, key, other, from, 60)
	film(c, key, other, from+120_000, 60)
	c.store.makeFilms(from+filmLength+60_000, map[int64]bool{})
	films := c.store.films()
	if len(films) != 1 || films[0].Start != from {
		t.Fatalf("%+v", films)
	}
	video, _ := os.ReadFile(c.store.path(films[0].File))
	times := strings.Fields(probe(t, video, "-show_entries", "packet=pts_time"))
	if len(times) != 23 && len(times) != 24 || times[0] != "0.000000" || times[1] != "5.000000" || times[12] != "120.000000" {
		t.Fatal(times)
	}
}

func TestMoments(t *testing.T) {
	path := filepath.Join(t.TempDir(), "moments.jsonl")
	m, _ := OpenMoments(path)
	m.Put(Moment{ID: "a", Camera: "Hall", Kind: "person", Start: 10, End: 20})
	m.Put(Moment{ID: "b", Camera: "Hall", Kind: "animal", Start: 5, End: 6})
	m.Put(Moment{ID: "a", Camera: "Hall", Kind: "person", Start: 10, End: 40})
	m, err := OpenMoments(path)
	if err != nil {
		t.Fatal(err)
	}
	if got := m.Find(30, 50); len(got) != 1 || got[0].End != 40 {
		t.Fatalf("%+v", got)
	}
	m.Forget(func(m Moment) bool { return m.End < 10 })
	m, _ = OpenMoments(path)
	if got := m.Find(0, 100); len(got) != 1 {
		t.Fatalf("%+v", got)
	}
}

func TestOnlyHomeAssistantsPeopleGetIn(t *testing.T) {
	asked := 0
	house := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		asked++
		if r.URL.Path != "/api/" || r.Header.Get("Authorization") != "Bearer good.to.ken" {
			w.WriteHeader(401)
		}
	}))
	defer house.Close()
	r, err := open(config{Folder: t.TempDir(), Cameras: map[string]Mode{"Hall": Sound}})
	if err != nil {
		t.Fatal(err)
	}
	server := httptest.NewServer(newGate(house.URL).guard(r.routes()))
	defer server.Close()
	get := func(token, path string) (int, string) {
		req, _ := http.NewRequest("GET", server.URL+path, nil)
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		answer, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		defer answer.Body.Close()
		b, _ := io.ReadAll(answer.Body)
		return answer.StatusCode, string(b)
	}
	for _, step := range []struct {
		token string
		want  int
	}{{"", 401}, {"nonsense", 401}, {"good.to.ken", 200}, {"good.to.ken", 200}, {"bad.to.ken", 401}, {"bad.to.ken", 401}, {"other.bad.token", 429}} {
		if got, _ := get(step.token, "/cameras"); got != step.want {
			t.Fatalf("%q: %d, not %d", step.token, got, step.want)
		}
	}
	if asked != 2 {
		t.Fatal("asked Home Assistant", asked, "times")
	}
	for _, path := range []string{"/Hall/file/../../moments.jsonl", "/Hall/file/..%2f..%2fmoments.mp4", "/Hall/file/20231114.idx", "/../x/timeline"} {
		if got, _ := get("good.to.ken", path); got == 200 {
			t.Fatal("served", path)
		}
	}
}

func TestPlaylistPlays(t *testing.T) {
	key, other := testVideo(t)
	r, _ := open(config{Folder: t.TempDir(), Cameras: map[string]Mode{"Hall": Sound}})
	c := r.cameras[0]
	c.video, c.audio = testCamera(t, t.TempDir()).video, testCamera(t, t.TempDir()).audio
	film(c, key, other, start+3600_000-10_000, 21)
	server := httptest.NewServer(r.routes())
	defer server.Close()
	for query, want := range map[string]string{"": "400", "&keys=1": "4"} {
		url := server.URL + "/Hall/play.m3u8?from=1699952390000&to=1699952410000" + query
		// Without http_seekable=0, newer ffprobes lose a piece when two lie next to each other in a file.
		out, err := exec.Command("ffprobe", "-v", "error", "-http_seekable", "0", "-of", "csv=p=0", "-select_streams", "v", "-count_packets", "-show_entries", "stream=nb_read_packets", url).Output()
		if lines := strings.Fields(string(out)); err != nil || len(lines) == 0 || strings.Trim(lines[0], ",") != want {
			t.Errorf("%s: %v %s", query, err, out)
		}
	}
	answer, _ := http.Get(server.URL + "/Hall/timeline?from=1699952390000&to=1699952410000&n=4")
	var line struct{ Stretches [][2]int64 }
	json.NewDecoder(answer.Body).Decode(&line)
	if len(line.Stretches) != 1 {
		t.Fatalf("%+v", line)
	}
}

func TestPlaylistGrowsWhileRecording(t *testing.T) {
	key, other := testVideo(t)
	r, _ := open(config{Folder: t.TempDir(), Cameras: map[string]Mode{"Hall": Sound}})
	c := r.cameras[0]
	c.video, c.audio = testCamera(t, t.TempDir()).video, testCamera(t, t.TempDir()).audio
	server := httptest.NewServer(r.routes())
	defer server.Close()
	film(c, key, other, now()-20_000, 16)
	for to, want := range map[int64]string{now() + 60_000: "EVENT", now() - 1000: "VOD"} {
		answer, _ := http.Get(fmt.Sprintf("%s/Hall/play.m3u8?from=%d&to=%d", server.URL, now()-30_000, to))
		list, _ := io.ReadAll(answer.Body)
		if !strings.Contains(string(list), "TYPE:"+want) || strings.Contains(string(list), "ENDLIST") != (want == "VOD") {
			t.Errorf("not %s: %s", want, list)
		}
	}
}

func TestMissing(t *testing.T) {
	key, other := testVideo(t)
	r, err := open(config{Folder: t.TempDir(), Cameras: map[string]Mode{"Attic": Live, "Den": Picture, "Gate": Picture, "Hall": Picture}})
	if err != nil {
		t.Fatal(err)
	}
	for _, c := range r.cameras {
		c.video = testCamera(t, t.TempDir()).video
	}
	film(r.cameras[1], key, other, now()-10*60_000, 595)
	film(r.cameras[2], key, other, now()-10*60_000, 60) // a weak camera
	w := httptest.NewRecorder()
	r.routes().ServeHTTP(w, httptest.NewRequest("GET", "/missing?minutes=10", nil))
	if got := w.Body.String(); got != "Gate\nHall\n" {
		t.Fatalf("missing: %q", got)
	}
}
