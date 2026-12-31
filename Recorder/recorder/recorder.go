// Package recorder keeps the video of go2rtc's streams, and finds any moment of it.
//
// It has its own port, because the family's devices use it and go2rtc's own page should stay closed to them.
package recorder

import (
	"cmp"
	"maps"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"syscall"
	"time"

	"github.com/AlexxIT/go2rtc/internal/app"
	"github.com/rs/zerolog"
)

var log zerolog.Logger

type config struct {
	Folder        string            `yaml:"folder"`
	Archive       string            `yaml:"archive"`
	Cameras       map[string]Mode   `yaml:"cameras"` // until someone chooses another
	Listen        string            `yaml:"listen"`
	HomeAssistant string            `yaml:"home_assistant"`
	Naps          map[string]string `yaml:"naps"`    // cameras that watch a child sleep, and its name
	Notify        []string          `yaml:"notify"`  // phones, by the names of their notify services in Home Assistant
	Indoors       map[string]string `yaml:"indoors"` // cameras inside the house, and their rooms
	Apple         *appleConfig      `yaml:"apple"`   // for alerts in Grove
	KeepDays      int               `yaml:"keep_days"`
	KeepHereHours int               `yaml:"keep_here_hours"` // for what is in the archive too, 0 for as long as there is room
	KeepFreeGB    uint64            `yaml:"keep_free_gb"`
}

// Recorder is all cameras together.
type Recorder struct {
	config  config
	cameras []*Camera
	modes   *modes
	moments *Moments
	naps    *naps
	indoors *indoors
	news    news
	apple   *apple // nil without a push key
}

// Init records nothing unless go2rtc.yaml has a recorder section with a folder and cameras.
func Init() {
	var file struct {
		Mod config `yaml:"recorder"`
	}
	file.Mod = config{Listen: ":1985", HomeAssistant: "http://127.0.0.1:8123", KeepDays: 7, KeepFreeGB: 20}
	app.LoadConfig(&file)
	log = app.GetLogger("recorder")
	if file.Mod.Folder == "" || len(file.Mod.Cameras) == 0 {
		return
	}
	r, err := open(file.Mod)
	if err != nil {
		log.Error().Err(err).Msg("[recorder] can't start")
		return
	}
	for _, c := range r.cameras {
		go c.connect()
	}
	go r.keepTidy()
	if r.config.Archive != "" {
		go r.keepArchive()
	}
	go func() {
		server := http.Server{Addr: r.config.Listen, Handler: r.handler(), ReadHeaderTimeout: 5 * time.Second}
		log.Error().Err(server.ListenAndServe()).Msg("[recorder] listen")
	}()
}

func open(config config) (*Recorder, error) {
	if err := os.MkdirAll(config.Folder, 0o755); err != nil {
		return nil, err
	}
	modes := openModes(filepath.Join(config.Folder, "modes.json"), config.Cameras)
	r := &Recorder{config: config, modes: modes, indoors: newIndoors()}
	for _, name := range slices.Sorted(maps.Keys(config.Cameras)) {
		mode := cmp.Or(modes.chosen[name], config.Cameras[name])
		if err := mode.check(); err != nil {
			log.Error().Err(err).Str("camera", name).Msg("[recorder] live only")
			mode = Live
		}
		archive := ""
		if config.Archive != "" {
			archive = filepath.Join(config.Archive, name)
		}
		store, err := OpenStore(filepath.Join(config.Folder, name), archive)
		if err != nil {
			return nil, err
		}
		r.cameras = append(r.cameras, NewCamera(name, mode, store, func(Piece) { r.news.tell() }))
	}
	var err error
	if r.moments, err = OpenMoments(filepath.Join(config.Folder, "moments.jsonl")); err != nil {
		return nil, err
	}
	for name := range config.Naps {
		if _, isKnown := config.Cameras[name]; !isKnown {
			log.Error().Str("camera", name).Msg("[recorder] no such camera to watch naps with")
		}
	}
	for name := range config.Indoors {
		if _, isKnown := config.Cameras[name]; !isKnown {
			log.Error().Str("camera", name).Msg("[recorder] no such camera indoors")
		}
	}
	if config.Apple != nil {
		if r.apple, err = newApple(*config.Apple); err != nil {
			log.Error().Err(err).Msg("[recorder] no alerts")
		}
	}
	r.naps = openNaps(filepath.Join(config.Folder, "naps.json"))
	return r, nil
}

// keepTidy deletes old video and makes preview films.
func (r *Recorder) keepTidy() {
	stores := r.stores()
	skip := map[*Store]map[int64]bool{}
	for _, s := range stores {
		skip[s] = map[int64]bool{}
	}
	for {
		n := clean(stores, r.keepFrom(), r.room(r.config.Folder))
		if hours := r.config.KeepHereHours; hours > 0 {
			n += dropCopied(stores, now()-int64(hours)*hourMs)
		}
		if n > 0 {
			log.Info().Int("files", n).Msg("[recorder] deleted old video")
			r.forgetMoments()
		}
		for _, s := range stores {
			s.makeFilms(now(), skip[s])
		}
		time.Sleep(time.Minute)
	}
}

func (r *Recorder) stores() (stores []*Store) {
	for _, c := range r.cameras {
		stores = append(stores, c.store)
	}
	return
}

func (r *Recorder) keepFrom() int64 { return now() - int64(r.config.KeepDays)*day }

// lastRoom is when recording on counts more than what was recorded. The Mac itself needs some room too.
const lastRoom = 5 << 30

func (r *Recorder) room(folder string) room {
	hasLess := func(than uint64) func() bool {
		return func() bool {
			free, err := freeSpace(folder)
			return err == nil && free < than
		}
	}
	return room{isLow: hasLess(r.config.KeepFreeGB << 30), isAlmostUp: hasLess(min(r.config.KeepFreeGB<<30/2, lastRoom))}
}

func (r *Recorder) forgetMoments() {
	starts := map[string]int64{}
	for _, c := range r.cameras {
		if c.store.isComplete() {
			if starts[c.Name], _ = c.store.Bounds(); starts[c.Name] == 0 {
				starts[c.Name] = now() // nothing is left of a camera that is live only now
			}
		}
	}
	err := r.moments.Forget(func(m Moment) bool {
		start, isRecorded := starts[m.Camera]
		return isRecorded && m.End < start
	})
	if err != nil {
		log.Error().Err(err).Msg("[recorder] moments")
	}
}

func freeSpace(folder string) (uint64, error) {
	var s syscall.Statfs_t
	err := syscall.Statfs(folder, &s)
	return s.Bavail * uint64(s.Bsize), err
}
