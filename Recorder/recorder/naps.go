package recorder

import (
	"cmp"
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"slices"
	"sync"
)

// Nap is one sleep of a child, found by the program that looks at the pictures or set right by a parent.
type Nap struct {
	Down   int64  `json:"down,omitempty"` // when the child was left alone in bed, Unix ms
	Asleep int64  `json:"asleep"`
	Woke   int64  `json:"woke,omitempty"` // 0 while the child sleeps
	Ending string `json:"ending,omitempty"`
	Slept  int64  `json:"slept"` // ms, without the times the child was awake in between
	ByHand bool   `json:"byHand,omitempty"`
}

// fix is what a parent said. It hides every nap that was found in its time, now and later.
type fix struct {
	Nap
	From int64 `json:"from"`
	To   int64 `json:"to"`
	Gone bool  `json:"gone,omitempty"` // there was no nap
}

func (f fix) hides(n Nap) bool { return n.Asleep < f.To && cmp.Or(n.Woke, forever) > f.From }

type roomNaps struct {
	Found []Nap `json:"found"`
	Fixed []fix `json:"fixed"`
}

// naps outlive the video. They are a few hundred lines a year for each child, so one file holds them all.
type naps struct {
	mu   sync.Mutex
	path string
	all  map[string]*roomNaps
}

// openNaps sets a file aside that it can't read, because naps must never keep a camera from recording.
func openNaps(path string) *naps {
	n := &naps{path: path, all: map[string]*roomNaps{}}
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return n
	}
	if err == nil {
		err = json.Unmarshal(data, &n.all)
	}
	if err != nil {
		aside := path + ".unreadable"
		log.Error().Err(err).Str("aside", aside).Msg("[recorder] can't read the naps, so they start anew")
		n.all = map[string]*roomNaps{}
		if err = os.Rename(path, aside); err != nil {
			n.path = path + ".new" // never over the old one
		}
	}
	return n
}

// list returns a camera's naps that overlap [from, to), oldest first.
func (n *naps) list(camera string, from, to int64) []Nap {
	n.mu.Lock()
	defer n.mu.Unlock()
	list := []Nap{}
	room := n.all[camera]
	if room == nil {
		return list
	}
	for _, nap := range room.Found {
		if !slices.ContainsFunc(room.Fixed, func(f fix) bool { return f.hides(nap) }) {
			list = append(list, nap)
		}
	}
	for _, f := range room.Fixed {
		if !f.Gone {
			list = append(list, f.Nap)
		}
	}
	list = slices.DeleteFunc(list, func(nap Nap) bool { return nap.Asleep >= to || cmp.Or(nap.Woke, forever) <= from })
	slices.SortFunc(list, func(a, b Nap) int { return cmp.Compare(a.Asleep, b.Asleep) })
	return list
}

// find replaces everything that was found to begin at or after a time.
func (n *naps) find(camera string, from int64, found []Nap) error {
	return n.change(camera, func(room *roomNaps) {
		room.Found = append(slices.DeleteFunc(room.Found, func(nap Nap) bool { return nap.Asleep >= from }), found...)
	})
}

// fix takes over from earlier ones about the same time.
func (n *naps) fix(camera string, f fix) error {
	return n.change(camera, func(room *roomNaps) {
		room.Fixed = slices.DeleteFunc(room.Fixed, func(old fix) bool {
			if old.From >= f.To || old.To <= f.From {
				return false
			}
			f.From, f.To = min(f.From, old.From), max(f.To, old.To)
			return true
		})
		room.Fixed = append(room.Fixed, f)
	})
}

// change keeps nothing that it couldn't save.
func (n *naps) change(camera string, how func(*roomNaps)) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	before, room := n.all[camera], &roomNaps{}
	if before != nil {
		room = &roomNaps{slices.Clone(before.Found), slices.Clone(before.Fixed)}
	}
	how(room)
	n.all[camera] = room
	data, err := json.Marshal(n.all)
	if err == nil {
		err = os.WriteFile(n.path+".tmp", data, 0o600)
	}
	if err == nil {
		err = os.Rename(n.path+".tmp", n.path)
	}
	if err != nil {
		if n.all[camera] = before; before == nil {
			delete(n.all, camera)
		}
	}
	return err
}

const longestUnseen = 2 * 60_000 // ms without video after which nobody knows whether the child still sleeps

func (r *Recorder) listNaps(w http.ResponseWriter, req *http.Request, c *Camera) {
	list := r.naps.list(c.Name, number(req, "from"), number(req, "to"))
	if _, end := c.store.Bounds(); now()-end > longestUnseen {
		for i := range list {
			if list[i].Woke == 0 {
				list[i].Woke, list[i].Ending = max(list[i].Asleep, end), "unknown"
			}
		}
	}
	reply(w, list)
}

// putNaps is for the program that looks at the pictures.
func (r *Recorder) putNaps(w http.ResponseWriter, req *http.Request, c *Camera) {
	var found struct {
		From int64 `json:"from"`
		Naps []Nap `json:"naps"`
	}
	take(w, req, &found, func() error {
		for _, nap := range found.Naps {
			if nap.Asleep < found.From || nap.Woke != 0 && nap.Woke < nap.Asleep {
				return errors.New("a nap can't start before the time it was looked for, or end before it starts")
			}
		}
		return nil
	}, func() error { return r.naps.find(c.Name, found.From, found.Naps) })
}

// putNap is for a parent, who also says which time it is about: the nap as it was shown.
func (r *Recorder) putNap(w http.ResponseWriter, req *http.Request, c *Camera) {
	var f fix
	take(w, req, &f, func() error {
		if f.Asleep <= 0 || f.Woke <= f.Asleep {
			return errors.New("a nap needs a start and a later end")
		}
		if f.From == 0 {
			f.From, f.To = f.Asleep, f.Woke
		}
		f.From, f.To = min(f.From, f.Asleep), max(f.To, f.Woke)
		f.Slept, f.ByHand, f.Ending = f.Woke-f.Asleep, true, ""
		return nil
	}, func() error { return r.naps.fix(c.Name, f) })
}

// take reads a request's JSON, checks it and keeps it.
func take(w http.ResponseWriter, req *http.Request, into any, check, keep func() error) {
	err := json.NewDecoder(http.MaxBytesReader(w, req.Body, 1<<20)).Decode(into)
	if err == nil {
		err = check()
	}
	if err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	if err = keep(); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
	}
}
