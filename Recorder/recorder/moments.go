package recorder

import (
	"bufio"
	"cmp"
	"encoding/json"
	"errors"
	"os"
	"slices"
	"sync"
)

// Moment is something a camera saw, found by the program that looks at the pictures.
type Moment struct {
	ID     string `json:"id"`
	Camera string `json:"camera"`
	Kind   string `json:"kind"`
	Start  int64  `json:"start"` // Unix ms
	End    int64  `json:"end"`
	// Path is where it was: time in Unix ms, then left, top, width and height as parts of the picture.
	Path [][5]float64 `json:"path,omitempty"`
}

var kinds = []string{"person", "vehicle", "animal", "package", "ring"}

func (m Moment) check() error {
	switch {
	case m.ID == "" || len(m.ID) > 100:
		return errors.New("a moment needs an id")
	case !slices.Contains(kinds, m.Kind):
		return errors.New("unknown kind")
	case m.Start <= 0 || m.End < m.Start:
		return errors.New("a moment can't end before it starts")
	}
	return nil
}

// Moments keeps them in a file with one line for each change. The last line about a moment counts.
type Moments struct {
	mu   sync.Mutex
	path string
	all  map[string]Moment
	file *os.File
	size int64 // of the file
	most int64 // the size at which it is written anew, because old lines about the same moments pile up
}

const smallFile = 1 << 20

func OpenMoments(path string) (*Moments, error) {
	m := &Moments{path: path, all: map[string]Moment{}}
	if file, err := os.Open(path); err == nil {
		lines := bufio.NewScanner(file)
		lines.Buffer(nil, 4<<20)
		for lines.Scan() {
			var moment Moment
			if json.Unmarshal(lines.Bytes(), &moment) == nil { // a crash can leave half a line
				m.all[moment.ID] = moment
			}
		}
		file.Close()
	}
	return m, m.rewrite()
}

func (m *Moments) Put(moment Moment) error {
	line, err := json.Marshal(moment)
	if err != nil {
		return err
	}
	m.mu.Lock()
	defer m.mu.Unlock()
	if _, err = m.file.Write(append(line, '\n')); err != nil {
		return err
	}
	m.all[moment.ID] = moment
	if m.size += int64(len(line)) + 1; m.size > m.most {
		if err = m.rewrite(); err != nil { // the moment is kept all the same
			log.Warn().Err(err).Msg("[recorder] moments")
		}
	}
	return nil
}

// Find returns what overlaps [from, to), oldest first.
func (m *Moments) Find(from, to int64) []Moment {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.sorted(func(o Moment) bool { return o.End > from && o.Start < to })
}

// Forget drops the moments whose video is gone.
func (m *Moments) Forget(isGone func(Moment) bool) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	before := len(m.all)
	for id, moment := range m.all {
		if isGone(moment) {
			delete(m.all, id)
		}
	}
	if len(m.all) == before {
		return nil
	}
	return m.rewrite()
}

func (m *Moments) sorted(isWanted func(Moment) bool) []Moment {
	found := []Moment{}
	for _, moment := range m.all {
		if isWanted(moment) {
			found = append(found, moment)
		}
	}
	slices.SortFunc(found, func(a, b Moment) int {
		return cmp.Or(cmp.Compare(a.Start, b.Start), cmp.Compare(a.ID, b.ID))
	})
	return found
}

// rewrite replaces the file by one line per moment, and leaves it open for more.
func (m *Moments) rewrite() error {
	file, err := os.Create(m.path + ".tmp")
	if err != nil {
		return err
	}
	out := json.NewEncoder(file)
	for _, moment := range m.sorted(func(Moment) bool { return true }) {
		if err = out.Encode(moment); err != nil {
			file.Close()
			return err
		}
	}
	info, err := file.Stat()
	if err == nil {
		err = os.Rename(m.path+".tmp", m.path)
	}
	if err != nil {
		file.Close()
		return err
	}
	if m.file != nil {
		m.file.Close()
	}
	m.file, m.size, m.most = file, info.Size(), max(smallFile, 4*info.Size())
	return nil
}
