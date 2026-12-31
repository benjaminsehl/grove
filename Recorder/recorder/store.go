package recorder

import (
	"maps"
	"os"
	"path/filepath"
	"slices"
	"sort"
	"strings"
	"sync"
)

// Store keeps one camera's video in a folder, and older video in a second one if there is one.
//
// Each .mp4 holds up to ten minutes and only ever grows, a piece at a time, so it can be played at any moment.
// Each day (UTC) has one .idx with a fixed-size record per piece, so finding a moment is a binary search.
// The index and the preview films are always here. Only .mp4 files move to the archive.
type Store struct {
	dir     string
	archive string // empty without one

	mu      sync.RWMutex
	here    map[string]bool // the .mp4 files in dir
	there   map[string]bool // and in the archive, or nil while it can't be reached
	growing string          // the one that is being recorded
}

func OpenStore(dir, archive string) (*Store, error) {
	s := &Store{dir: dir, archive: archive}
	err := os.MkdirAll(filepath.Join(dir, previewFolder), 0o755)
	s.here = videos(dir)
	return s, err
}

func (s *Store) path(name string) string { return filepath.Join(s.dir, name) }

// find is where a file is. What is here opens faster.
func (s *Store) find(name string) string {
	s.mu.RLock()
	defer s.mu.RUnlock()
	if !s.here[name] && s.there[name] {
		return filepath.Join(s.archive, name)
	}
	return s.path(name)
}

func (s *Store) isKept(name string) bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.here[name] || s.there[name]
}

// isComplete is false while the archive is away. Then nothing may be forgotten only because its video isn't found.
func (s *Store) isComplete() bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.archive == "" || s.there != nil
}

func (s *Store) added(name string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.here[name], s.growing = true, name
}

func (s *Store) closed() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.growing = ""
}

// Each calls f for every piece that overlaps [from, to) in Unix ms and is still there, oldest first.
func (s *Store) Each(from, to int64, f func(Piece)) {
	var file uint32
	isKept := false
	for _, name := range names(s.dir, ".idx") {
		if name < indexName(from-day) || name > indexName(to) {
			continue
		}
		isFirst := true
		eachInIndex(s.path(name), from, to, func(p Piece) {
			if isFirst || p.File != file {
				isFirst, file, isKept = false, p.File, s.isKept(p.Video())
			}
			if isKept {
				f(p)
			}
		})
	}
}

func eachInIndex(path string, from, to int64, f func(Piece)) {
	file, err := os.Open(path)
	if err != nil {
		return
	}
	defer file.Close()
	info, err := file.Stat()
	if err != nil {
		return
	}
	n := int(info.Size() / pieceSize)
	at := func(i int) Piece {
		var b [pieceSize]byte
		file.ReadAt(b[:], int64(i)*pieceSize)
		return parsePiece(b[:])
	}
	first := sort.Search(n, func(i int) bool { return at(i).End() > from })
	last := first + sort.Search(n-first, func(i int) bool { return at(first+i).Start >= to })
	b := make([]byte, (last-first)*pieceSize)
	if _, err = file.ReadAt(b, int64(first)*pieceSize); err != nil && len(b) > 0 {
		return
	}
	for ; len(b) > 0; b = b[pieceSize:] {
		f(parsePiece(b))
	}
}

// recorded tells how many ms of video there are of a stretch.
func (s *Store) recorded(from, to int64) (ms int64) {
	s.Each(from, to, func(p Piece) { ms += max(0, min(p.End(), to)-max(p.Start, from)) })
	return
}

func (s *Store) Find(from, to int64) (found []Piece) {
	s.Each(from, to, func(p Piece) { found = append(found, p) })
	return
}

// Bounds returns when the kept video starts and ends, or zeros without any.
func (s *Store) Bounds() (start, end int64) {
	if first := s.oldest(); first != "" {
		at := fileTime(first)
		if pieces := s.Find(at, at+hourMs); len(pieces) > 0 {
			start = pieces[0].Start
		}
	}
	if days := names(s.dir, ".idx"); len(days) > 0 {
		eachInIndex(s.path(days[len(days)-1]), 0, forever, func(p Piece) { end = p.End() })
	}
	return
}

const forever = 253_402_300_000_000 // the year 9999, the last one that file names have room for

func (s *Store) oldest() (name string) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	for _, files := range []map[string]bool{s.here, s.there} {
		for n := range files {
			if name == "" || n < name {
				name = n
			}
		}
	}
	return
}

// names returns the files that end in suffix. They sort by time.
func names(dir, suffix string) (found []string) {
	entries, _ := os.ReadDir(dir)
	for _, e := range entries {
		if strings.HasSuffix(e.Name(), suffix) {
			found = append(found, e.Name())
		}
	}
	return
}

func videos(dir string) map[string]bool {
	found := map[string]bool{}
	for _, name := range names(dir, ".mp4") {
		found[name] = true
	}
	return found
}

func sorted(files map[string]bool) []string { return slices.Sorted(maps.Keys(files)) }

// finished lists the files here that don't grow any more.
func (s *Store) finished() []string {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return slices.DeleteFunc(sorted(s.here), func(name string) bool { return name == s.growing })
}

func (s *Store) archived() []string {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return sorted(s.there)
}

// remove takes a file out of sight first, and then deletes it.
func (s *Store) remove(name string, fromArchive bool) {
	dir, files := s.dir, s.here
	s.mu.Lock()
	if fromArchive {
		dir, files = s.archive, s.there
	}
	delete(files, name)
	s.mu.Unlock()
	if err := os.Remove(filepath.Join(dir, name)); err != nil {
		log.Warn().Err(err).Msg("[recorder] delete")
	}
}

// forget deletes the index and films of days whose video is gone.
func (s *Store) forget() {
	if !s.isComplete() {
		return
	}
	oldest := s.oldest()
	start, _ := s.Bounds()
	if oldest == "" { // a camera that is live only now
		start = now()
		oldest = indexName(start)
	}
	for _, name := range names(s.dir, ".idx") {
		if name[:8] < oldest[:8] {
			os.Remove(s.path(name))
		}
	}
	for _, film := range s.films() {
		if film.End <= start {
			os.Remove(s.path(film.File))
		}
	}
}

// room tells how full a disk is.
type room struct {
	isLow      func() bool
	isAlmostUp func() bool // then even video that is nowhere else must go
}

// clean deletes video from before a moment. While the disk is low on room it also deletes the oldest of any camera, but
// with an archive only what has been copied there, until the room is almost used up.
func clean(stores []*Store, before int64, room room) int {
	return cleanFolder(stores, before, false, room)
}

func cleanFolder(stores []*Store, before int64, archive bool, room room) (deleted int) {
	list := (*Store).finished
	if archive {
		list = (*Store).archived
	}
	for _, s := range stores {
		for _, name := range list(s) {
			if fileTime(name)+fileLength < before {
				s.remove(name, archive)
				deleted++
			}
		}
	}
	oldest := func(isWanted func(s *Store, name string) bool) (from *Store, first string) {
		for _, s := range stores {
			for _, name := range list(s) {
				if (from == nil || name < first) && isWanted(s, name) {
					from, first = s, name
				}
			}
		}
		return
	}
	for room.isLow() {
		from, name := oldest(func(s *Store, name string) bool { return archive || s.archive == "" || s.isCopied(name) })
		if from == nil && room.isAlmostUp() {
			// What just ended is copied within a minute, and wouldn't free much.
			isStuck := func(_ *Store, name string) bool { return fileTime(name)+2*fileLength < now() }
			if from, name = oldest(isStuck); from != nil {
				log.Error().Str("file", from.path(name)).Msg("[recorder] no room left, so video goes that was never copied to the archive")
			}
		}
		if from == nil {
			break
		}
		from.remove(name, archive)
		deleted++
	}
	if deleted > 0 {
		for _, s := range stores {
			s.forget()
		}
	}
	return
}

// dropCopied deletes the files here from before a moment that are in the archive too, so the timeline stays as it is.
func dropCopied(stores []*Store, before int64) (deleted int) {
	for _, s := range stores {
		for _, name := range s.finished() {
			if fileTime(name)+fileLength < before && s.isCopied(name) {
				s.remove(name, false)
				deleted++
			}
		}
	}
	return
}

func (s *Store) isCopied(name string) bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.there[name]
}
