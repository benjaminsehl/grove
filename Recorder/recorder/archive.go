package recorder

import (
	"fmt"
	"io"
	"os"
	"path/filepath"
	"syscall"
	"time"
)

// The archive is a folder on another disk, such as a NAS. Recording never waits for it: finished files are copied there
// each minute, and stay here too for as long as there is room.

// copyRate leaves room on the network and the disk for the cameras. After a night without the archive, hours of video
// wait to be copied. It is still many times faster than all cameras together.
const copyRate = 20_000_000 // bytes a second

// keepArchive has its own loop, because a NAS that hangs must not keep the disk here from being cleaned.
func (r *Recorder) keepArchive() {
	wasThere := true
	for {
		isThere := isOtherDisk(r.config.Archive, r.config.Folder)
		if isThere != wasThere {
			log.Info().Bool("reachable", isThere).Msg("[recorder] archive")
			wasThere = isThere
		}
		r.fillArchive(isThere)
		time.Sleep(time.Minute)
	}
}

func (r *Recorder) fillArchive(isThere bool) {
	stores := r.stores()
	for _, s := range stores {
		if err := s.fillArchive(isThere); err != nil {
			log.Warn().Err(err).Msg("[recorder] archive")
		}
	}
	if isThere && cleanFolder(stores, r.keepFrom(), true, r.room(r.config.Archive)) > 0 {
		r.forgetMoments()
	}
}

func (s *Store) fillArchive(isThere bool) error {
	var there map[string]bool
	if isThere {
		if err := os.MkdirAll(s.archive, 0o755); err != nil {
			return err
		}
		there = videos(s.archive)
	}
	s.mu.Lock()
	s.there = there
	s.mu.Unlock()
	if !isThere {
		return nil
	}
	for _, name := range s.finished() {
		if there[name] {
			continue
		}
		if err := copyFile(s.path(name), filepath.Join(s.archive, name)); err != nil {
			return err
		}
		s.mu.Lock()
		s.there[name] = true
		s.mu.Unlock()
	}
	return nil
}

// copyFile gives the copy its name only once all of it is there.
func copyFile(from, to string) error {
	in, err := os.Open(from)
	if err != nil {
		return err
	}
	defer in.Close()
	info, err := in.Stat()
	if err != nil {
		return err
	}
	part := to + ".part"
	out, err := os.Create(part)
	if err != nil {
		return err
	}
	n, err := io.Copy(out, &pacedReader{from: in, rate: copyRate, start: time.Now()})
	if err == nil {
		err = out.Sync()
	}
	if closeErr := out.Close(); err == nil {
		err = closeErr
	}
	if err == nil && n != info.Size() {
		err = fmt.Errorf("copied %d of %d bytes", n, info.Size())
	}
	if err != nil {
		os.Remove(part)
		return err
	}
	return os.Rename(part, to)
}

// pacedReader reads no faster than its rate, in bytes a second.
type pacedReader struct {
	from  io.Reader
	rate  int64
	start time.Time
	bytes int64
}

func (r *pacedReader) Read(b []byte) (int, error) {
	n, err := r.from.Read(b)
	r.bytes += int64(n)
	time.Sleep(time.Until(r.start.Add(time.Duration(r.bytes) * time.Second / time.Duration(r.rate))))
	return n, err
}

// isOtherDisk tells a connected NAS from the empty folder that can be left when it is away. Writing to that would fill
// the disk here.
func isOtherDisk(folder, other string) bool {
	var a, b syscall.Stat_t
	return syscall.Stat(folder, &a) == nil && syscall.Stat(other, &b) == nil && a.Dev != b.Dev
}
