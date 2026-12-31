package recorder

import (
	"encoding/binary"
	"fmt"
	"time"
)

// Piece is one full picture and everything up to the next: about 5 seconds of video.
type Piece struct {
	Start int64  // Unix ms
	Dur   uint32 // ms
	File  uint32 // which of the day's files, see fileName
	Off   uint32 // where in that file
	Size  uint32
	Key   uint32 // size of the full picture alone, which comes first and can be played by itself
	Mean  uint16 // size of the other pictures, in 16 bytes: more means more movement
	Max   uint16
}

const pieceSize = 32

const day = 24 * 3600 * 1000 // ms

func (p Piece) End() int64 { return p.Start + int64(p.Dur) }

// Video is the name of the file that holds the piece.
func (p Piece) Video() string { return fileName(p.Start, p.File) }

func fileName(ms int64, file uint32) string { return fmt.Sprintf("%s-%05d.mp4", dayName(ms), file) }

// fileTime is when a file starts, by its name.
func fileTime(name string) int64 {
	var file int64
	at, err := time.Parse("20060102", name[:min(8, len(name))])
	if _, scanErr := fmt.Sscanf(name[min(9, len(name)):], "%d.mp4", &file); err != nil || scanErr != nil {
		return forever // not one of ours, so never old
	}
	return at.UnixMilli() + file*1000
}

// secondOfDay is the number of a file that starts then, unless that one is taken.
func secondOfDay(ms int64) uint32 { return uint32(ms % day / 1000) }

func indexName(ms int64) string { return dayName(ms) + ".idx" }

func dayName(ms int64) string { return time.UnixMilli(ms).UTC().Format("20060102") }

func (p Piece) append(b []byte) []byte {
	le := binary.LittleEndian
	b = le.AppendUint64(b, uint64(p.Start))
	for _, v := range []uint32{p.Dur, p.File, p.Off, p.Size, p.Key} {
		b = le.AppendUint32(b, v)
	}
	b = le.AppendUint16(b, p.Mean)
	return le.AppendUint16(b, p.Max)
}

func parsePiece(b []byte) Piece {
	le := binary.LittleEndian
	return Piece{
		Start: int64(le.Uint64(b)), Dur: le.Uint32(b[8:]), File: le.Uint32(b[12:]), Off: le.Uint32(b[16:]),
		Size: le.Uint32(b[20:]), Key: le.Uint32(b[24:]), Mean: le.Uint16(b[28:]), Max: le.Uint16(b[30:]),
	}
}
