package recorder

import (
	"io"
	"os"
)

const (
	hourMs     = 3600 * 1000
	fileLength = 10 * 60 * 1000 // ms, short enough that a file can soon move to the archive or be deleted
)

// copy writes pieces as one MP4 that starts at zero, or only their full pictures.
// All pieces must be like the first one: the same picture size and sound.
func (s *Store) copy(w io.Writer, pieces []Piece, keysOnly bool) (written int64, err error) {
	var file *os.File
	defer func() { file.Close() }()
	var name string
	var buffer []byte
	var clock int64
	for i, p := range pieces {
		if v := p.Video(); v != name {
			file.Close()
			if file, err = os.Open(s.find(v)); err != nil {
				return
			}
			name = v
		}
		if i == 0 {
			var head []byte
			if head, err = readHeader(file); err != nil {
				return
			}
			clock = soundClock(head)
			if _, err = w.Write(head); err != nil {
				return
			}
			written += int64(len(head))
		}
		size := int(p.Size)
		if keysOnly {
			size = int(p.Key)
		}
		if cap(buffer) < size {
			buffer = make([]byte, size)
		}
		buffer = buffer[:size]
		if _, err = file.ReadAt(buffer, int64(p.Off)); err != nil {
			return
		}
		// Files count from the start of the hour.
		shift(buffer, pieces[0].Start-p.Start/hourMs*hourMs, clock)
		if _, err = w.Write(buffer); err != nil {
			return
		}
		written += int64(size)
	}
	return
}

// length is how many bytes copy will write.
func (s *Store) length(pieces []Piece, keysOnly bool) (int64, error) {
	file, err := os.Open(s.find(pieces[0].Video()))
	if err != nil {
		return 0, err
	}
	defer file.Close()
	head, err := readHeader(file)
	n := int64(len(head))
	for _, p := range pieces {
		if keysOnly {
			n += int64(p.Key)
		} else {
			n += int64(p.Size)
		}
	}
	return n, err
}
