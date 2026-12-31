package recorder

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"slices"
	"sync"
)

// Mode is how much of a camera is recorded.
type Mode string

const (
	Live    Mode = "live" // nothing
	Picture Mode = "picture"
	Sound   Mode = "sound" // with the picture
)

func (m Mode) check() error {
	if !slices.Contains([]Mode{Live, Picture, Sound}, m) {
		return fmt.Errorf("unknown mode %q", m)
	}
	return nil
}

// modes keeps what the family chose, which counts more than go2rtc.yaml.
type modes struct {
	mu     sync.Mutex
	path   string
	chosen map[string]Mode
}

// openModes makes all cameras live only when it can't read the choices, because none may record against one.
func openModes(path string, cameras map[string]Mode) *modes {
	m := &modes{path: path, chosen: map[string]Mode{}}
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return m
	}
	if err == nil {
		err = json.Unmarshal(data, &m.chosen)
	}
	if err != nil {
		log.Error().Err(err).Msg("[recorder] can't read what was chosen, so all cameras are live only")
		for name := range cameras {
			m.chosen[name] = Live
		}
	}
	return m
}

// choose saves the choice first, so that it can't be in force and then be forgotten.
func (m *modes) choose(c *Camera, mode Mode) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	before, wasChosen := m.chosen[c.Name]
	m.chosen[c.Name] = mode
	if err := m.save(); err != nil {
		if m.chosen[c.Name] = before; !wasChosen {
			delete(m.chosen, c.Name)
		}
		return err
	}
	c.setMode(mode)
	return nil
}

func (m *modes) save() error {
	data, err := json.Marshal(m.chosen)
	if err != nil {
		return err
	}
	if err = os.WriteFile(m.path+".tmp", data, 0o644); err != nil {
		return err
	}
	return os.Rename(m.path+".tmp", m.path)
}
