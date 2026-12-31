package recorder

import (
	"context"
	"errors"
	"net/http"
	"sync"
)

// What Home Assistant hears about the rooms in `indoors`, as events. Never a picture, only that someone was there.
const (
	personEvent   = "events/grove_person"   // someone is in a room
	watchingEvent = "events/grove_watching" // every room that is recorded was looked at, so no news means nobody
)

const (
	personEvery   = 30_000  // ms between two events about someone who stays in a room
	watchingEvery = 240_000 // ms
	watchedLately = 300_000 // ms after which a room counts as not looked at
	watchedEnough = 225_000 // ms of video it needs in that time, because a weak camera sends only a little now and then
)

// indoors keeps what Home Assistant was told, so it isn't told all the time.
type indoors struct {
	mu       sync.Mutex
	watched  map[string]int64 // until when each camera's video was looked at
	seen     map[string]int64 // the last person that was told, by camera
	watching int64            // when it last said that every room was looked at
}

func newIndoors() *indoors {
	return &indoors{watched: map[string]int64{}, seen: map[string]int64{}}
}

// sawPerson tells whether Home Assistant should hear about a person.
func (i *indoors) sawPerson(camera string, at int64) bool {
	i.mu.Lock()
	defer i.mu.Unlock()
	if at-i.seen[camera] < personEvery {
		return false
	}
	i.seen[camera] = at
	return true
}

// hasWatched notes how far a camera was looked at, and tells whether Home Assistant should hear that all were.
func (i *indoors) hasWatched(camera string, until, now int64, rooms []*Camera) bool {
	i.mu.Lock()
	defer i.mu.Unlock()
	i.watched[camera] = max(i.watched[camera], until)
	if len(rooms) == 0 || now-i.watching < watchingEvery {
		return false
	}
	for _, room := range rooms {
		until := i.watched[room.Name]
		if now-until > watchedLately || room.store.recorded(until-watchedLately, until) < watchedEnough {
			return false
		}
	}
	i.watching = now
	return true
}

// failed makes the next news count again.
func (i *indoors) failed(camera string) {
	i.mu.Lock()
	defer i.mu.Unlock()
	delete(i.seen, camera)
	i.watching = 0
}

// tell never holds up the program that looks at the pictures.
func (r *Recorder) tell(req *http.Request, event, camera string, content any) {
	house := r.house(req)
	go func() {
		if err := house.post(context.Background(), event, content); err != nil {
			r.indoors.failed(camera)
			log.Error().Err(err).Str("camera", camera).Msg("[recorder] " + event)
		}
	}()
}

func (r *Recorder) tellPerson(req *http.Request, m Moment) {
	room, isIndoors := r.config.Indoors[m.Camera]
	if !isIndoors || m.Kind != "person" || !r.indoors.sawPerson(m.Camera, m.End) {
		return
	}
	r.tell(req, personEvent, m.Camera, map[string]any{"room": room, "at": m.End / 1000})
}

func (r *Recorder) putWatched(w http.ResponseWriter, req *http.Request, c *Camera) {
	var watched struct {
		Until int64 `json:"until"`
	}
	take(w, req, &watched, func() error {
		if watched.Until <= 0 {
			return errors.New("until when?")
		}
		return nil
	}, func() error {
		var rooms []*Camera
		for _, other := range r.cameras {
			if _, isIndoors := r.config.Indoors[other.Name]; isIndoors && other.currentMode() != Live {
				rooms = append(rooms, other)
			}
		}
		if r.indoors.hasWatched(c.Name, watched.Until, now(), rooms) {
			r.tell(req, watchingEvent, c.Name, map[string]any{"rooms": len(rooms)})
		}
		return nil
	})
}
