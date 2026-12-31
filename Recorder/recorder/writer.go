package recorder

import (
	"bytes"
	"os"
	"time"
)

const largestFile = 3 << 30 // positions in a file are 32 bits

// writer adds pieces to a camera's files.
type writer struct {
	store  *Store
	header []byte
	video  *os.File
	index  *os.File
	file   uint32 // see fileName
	part   int64  // which ten minutes since 1970
	size   int64
	last   int64 // end of the last piece
}

// add writes a piece whose place in the file is still open. A new header, ten minutes or the size limit start a new file.
func (w *writer) add(p Piece, header, data []byte) (err error) {
	if w.video == nil || p.Start/fileLength != w.part || w.size > largestFile || !bytes.Equal(header, w.header) {
		if err = w.open(p.Start, header); err != nil {
			w.close()
			return
		}
	}
	p.File, p.Off = w.file, uint32(w.size)
	if _, err = w.video.WriteAt(data, w.size); err != nil {
		return
	}
	w.size += int64(len(data))
	// The record comes last, so what is in the index is always in the file.
	if _, err = w.index.Write(p.append(nil)); err != nil {
		w.close()
		return
	}
	w.last = p.End()
	return
}

func (w *writer) open(start int64, header []byte) (err error) {
	w.close()
	w.file = secondOfDay(start)
	for {
		w.video, err = os.OpenFile(w.store.path(fileName(start, w.file)), os.O_RDWR|os.O_CREATE|os.O_EXCL, 0o644)
		if !os.IsExist(err) {
			break
		}
		w.file++
	}
	if err != nil {
		return
	}
	if w.index, err = os.OpenFile(w.store.path(indexName(start)), os.O_RDWR|os.O_CREATE|os.O_APPEND, 0o644); err != nil {
		return
	}
	// A crash can leave half a record.
	info, err := w.index.Stat()
	if err != nil {
		return
	}
	if err = w.index.Truncate(info.Size() / pieceSize * pieceSize); err != nil {
		return
	}
	if _, err = w.video.WriteAt(header, 0); err != nil {
		return
	}
	w.header, w.part, w.size = bytes.Clone(header), start/fileLength, int64(len(header))
	w.store.added(fileName(start, w.file))
	return
}

func (w *writer) close() {
	if w.video != nil {
		w.video.Close()
	}
	if w.index != nil {
		w.index.Close()
	}
	w.video, w.index = nil, nil
	w.store.closed()
}

func now() int64 { return time.Now().UnixMilli() }
