package recorder

import (
	"encoding/json"
	"fmt"
	"net/http"
	"path"
	"strconv"
	"sync"
	"time"
)

// news wakes whoever waits for a new piece.
type news struct {
	mu   sync.Mutex
	next chan struct{}
}

func (n *news) wait() <-chan struct{} {
	n.mu.Lock()
	defer n.mu.Unlock()
	if n.next == nil {
		n.next = make(chan struct{})
	}
	return n.next
}

func (n *news) tell() {
	n.mu.Lock()
	defer n.mu.Unlock()
	if n.next != nil {
		close(n.next)
		n.next = nil
	}
}

// handler asks everyone for a Home Assistant token, except for alerts.
func (r *Recorder) handler() http.Handler {
	mux := http.NewServeMux()
	mux.Handle("/", newGate(r.config.HomeAssistant).guard(r.routes()))
	if r.apple != nil {
		mux.HandleFunc("POST /notify", r.postNotify)
	}
	return mux
}

// routes: all times are Unix ms.
func (r *Recorder) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /cameras", r.listCameras)
	mux.HandleFunc("GET /missing", r.listMissing)
	mux.HandleFunc("GET /moments", r.listMoments)
	mux.HandleFunc("PUT /moments", r.putMoment)
	mux.HandleFunc("POST /push", r.postPush)
	of := func(pattern string, handle func(http.ResponseWriter, *http.Request, *Camera)) {
		mux.HandleFunc(pattern, func(w http.ResponseWriter, req *http.Request) {
			for _, c := range r.cameras {
				if c.Name == req.PathValue("camera") {
					handle(w, req, c)
					return
				}
			}
			http.NotFound(w, req)
		})
	}
	of("PUT /{camera}/mode", r.putMode)
	of("PUT /{camera}/watched", r.putWatched)
	of("GET /{camera}/naps", r.listNaps)
	of("PUT /{camera}/naps", r.putNaps)
	of("PUT /{camera}/nap", r.putNap)
	of("GET /{camera}/timeline", timeline)
	of("GET /{camera}/play.m3u8", playlist)
	of("GET /{camera}/clip.mp4", clip)
	of("GET /{camera}/picture.mp4", picture)
	of("GET /{camera}/films", films)
	of("GET /{camera}/pieces", r.pieces)
	of("GET /{camera}/file/{name...}", func(w http.ResponseWriter, req *http.Request, c *Camera) {
		name := path.Clean("/" + req.PathValue("name"))
		if path.Ext(name) != ".mp4" {
			http.NotFound(w, req)
			return
		}
		http.ServeFile(w, req, c.store.find(name[1:]))
	})
	return mux
}

func number(req *http.Request, name string) int64 {
	n, _ := strconv.ParseInt(req.URL.Query().Get(name), 10, 64)
	return n
}

func reply(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(v)
}

type cameraInfo struct {
	Name  string `json:"name"`
	Mode  Mode   `json:"mode"`
	Start int64  `json:"start"`
	End   int64  `json:"end"`
	Child string `json:"child,omitempty"` // who sleeps there, when it watches naps
}

func (r *Recorder) info(c *Camera) cameraInfo {
	start, end := c.store.Bounds()
	return cameraInfo{c.Name, c.currentMode(), start, end, r.config.Naps[c.Name]}
}

func (r *Recorder) listCameras(w http.ResponseWriter, _ *http.Request) {
	list := []cameraInfo{}
	for _, c := range r.cameras {
		list = append(list, r.info(c))
	}
	reply(w, list)
}

// listMissing names the cameras that recorded less than half of the last minutes, as text for a script.
func (r *Recorder) listMissing(w http.ResponseWriter, req *http.Request) {
	last := number(req, "minutes") * 60_000
	for _, c := range r.cameras {
		if c.currentMode() != Live && c.store.recorded(now()-last, now()) < last/2 {
			fmt.Fprintln(w, c.Name)
		}
	}
}

func (r *Recorder) putMode(w http.ResponseWriter, req *http.Request, c *Camera) {
	var wanted struct{ Mode Mode }
	err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 1<<10)).Decode(&wanted)
	if err == nil {
		err = wanted.Mode.check()
	}
	if err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	if err = r.modes.choose(c, wanted.Mode); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	log.Info().Str("camera", c.Name).Str("mode", string(wanted.Mode)).Msg("[recorder] mode")
	reply(w, r.info(c))
}

func (r *Recorder) listMoments(w http.ResponseWriter, req *http.Request) {
	reply(w, r.moments.Find(number(req, "from"), number(req, "to")))
}

func (r *Recorder) putMoment(w http.ResponseWriter, req *http.Request) {
	var m Moment
	err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 1<<20)).Decode(&m)
	if err == nil {
		err = m.check()
	}
	if err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	r.tellPerson(req, m)
	if err = r.moments.Put(m); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
	}
}

const closeTogether = 1000 // ms between pieces that still count as one stretch

// timeline tells which stretches were recorded, and how much moved in each of n steps.
func timeline(w http.ResponseWriter, req *http.Request, c *Camera) {
	from, to := number(req, "from"), number(req, "to")
	n := min(max(number(req, "n"), 1), 5000)
	answer := struct {
		Stretches [][2]int64 `json:"stretches"`
		Movement  []uint16   `json:"movement"`
	}{[][2]int64{}, make([]uint16, n)}
	if to > from {
		c.store.Each(from, to, func(p Piece) {
			if l := len(answer.Stretches); l > 0 && p.Start-answer.Stretches[l-1][1] < closeTogether {
				answer.Stretches[l-1][1] = p.End()
			} else {
				answer.Stretches = append(answer.Stretches, [2]int64{p.Start, p.End()})
			}
			step := max(0, p.Start-from) * n / (to - from)
			answer.Movement[step] = max(answer.Movement[step], p.Mean)
		})
	}
	reply(w, answer)
}

const longestSilence = 60_000 // ms without a new piece after which a camera counts as away

// playlist is HLS made of parts of the files themselves. With keys=1 it has only the full pictures.
// It grows while its end is still to come.
func playlist(w http.ResponseWriter, req *http.Request, c *Camera) {
	to := number(req, "to")
	pieces := c.store.Find(number(req, "from"), to)
	if len(pieces) == 0 {
		http.NotFound(w, req)
		return
	}
	// The player asks again for a playlist without an end.
	kind, isGrowing := "VOD", to > now() && now()-pieces[len(pieces)-1].End() < longestSilence
	if isGrowing {
		kind = "EVENT"
	}
	keysOnly := number(req, "keys") == 1
	var longest uint32
	for _, p := range pieces {
		longest = max(longest, p.Dur)
	}
	b := fmt.Appendf(nil, "#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:%d\n#EXT-X-PLAYLIST-TYPE:%s\n", longest/1000+1, kind)
	if keysOnly {
		b = append(b, "#EXT-X-I-FRAMES-ONLY\n"...)
	}
	var file string
	var end int64
	for _, p := range pieces {
		isNewFile := p.Video() != file
		if isNewFile || p.Start-end >= closeTogether {
			if file != "" {
				b = append(b, "#EXT-X-DISCONTINUITY\n"...)
			}
			if isNewFile {
				file = p.Video()
				size, err := c.store.length([]Piece{{Start: p.Start, File: p.File}}, false)
				if err != nil {
					http.Error(w, err.Error(), http.StatusInternalServerError)
					return
				}
				b = fmt.Appendf(b, "#EXT-X-MAP:URI=\"file/%s\",BYTERANGE=\"%d@0\"\n", file, size)
			}
			b = fmt.Appendf(b, "#EXT-X-PROGRAM-DATE-TIME:%s\n", time.UnixMilli(p.Start).UTC().Format("2006-01-02T15:04:05.000Z"))
		}
		end = p.End()
		size := p.Size
		if keysOnly {
			size = p.Key
		}
		b = fmt.Appendf(b, "#EXTINF:%.3f,\n#EXT-X-BYTERANGE:%d@%d\nfile/%s\n", float64(p.Dur)/1000, size, p.Off, file)
	}
	if !isGrowing {
		b = append(b, "#EXT-X-ENDLIST\n"...)
	}
	w.Header().Set("Content-Type", "application/vnd.apple.mpegurl")
	w.Write(b)
}

// clip is one MP4 of a stretch. It starts at the full picture before it: X-Start says when that was.
func clip(w http.ResponseWriter, req *http.Request, c *Camera) {
	send(w, req, c, c.store.Find(number(req, "from"), number(req, "to")), false)
}

// picture is the last full picture at a moment, as an MP4 with one picture.
func picture(w http.ResponseWriter, req *http.Request, c *Camera) {
	at := number(req, "at")
	send(w, req, c, c.store.Find(at, at+1), true)
}

func send(w http.ResponseWriter, req *http.Request, c *Camera, pieces []Piece, keysOnly bool) {
	if len(pieces) == 0 {
		http.NotFound(w, req)
		return
	}
	size, err := c.store.length(pieces, keysOnly)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "video/mp4")
	w.Header().Set("Content-Length", strconv.FormatInt(size, 10))
	w.Header().Set("X-Start", strconv.FormatInt(pieces[0].Start, 10))
	if _, err = c.store.copy(w, pieces, keysOnly); err != nil {
		log.Debug().Err(err).Msg("[recorder] clip")
	}
}

func films(w http.ResponseWriter, req *http.Request, c *Camera) {
	from, to := number(req, "from"), number(req, "to")
	list := []Film{}
	for _, f := range c.store.films() {
		if f.End > from && f.Start < to {
			list = append(list, f)
		}
	}
	reply(w, list)
}

const longestWait = 30 * time.Second

// pieces lists what was recorded after a moment, and waits for the next piece when there is none.
// It is for the program that looks at the pictures, so it says how much moved in each.
func (r *Recorder) pieces(w http.ResponseWriter, req *http.Request, c *Camera) {
	type piece struct {
		Start int64  `json:"start"`
		End   int64  `json:"end"`
		Mean  uint16 `json:"mean"`
		Max   uint16 `json:"max"`
	}
	after := max(number(req, "after"), now()-day)
	timeout := time.After(longestWait)
	for {
		next := r.news.wait()
		list := []piece{}
		c.store.Each(after, forever, func(p Piece) {
			if p.Start >= after {
				list = append(list, piece{p.Start, p.End(), p.Mean, p.Max})
			}
		})
		if len(list) > 0 {
			reply(w, list)
			return
		}
		select {
		case <-next:
		case <-timeout:
			reply(w, list)
			return
		case <-req.Context().Done():
			return
		}
	}
}
