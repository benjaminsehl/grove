package recorder

import (
	"encoding/base64"
	"encoding/binary"
	"io"

	"github.com/AlexxIT/go2rtc/pkg/core"
	"github.com/AlexxIT/go2rtc/pkg/h264"
	"github.com/AlexxIT/go2rtc/pkg/iso"
	"github.com/AlexxIT/go2rtc/pkg/mp4"
)

const (
	videoClock = 90000
	videoTrack = 1
	audioTrack = 2
)

type sample struct{ size, dur uint32 }

// header is the start of a file. A HomeKit camera only says what its video is like in the video itself, so that
// comes from a full picture.
func header(video, audio *core.Codec, picture []byte) ([]byte, error) {
	v := video.Clone()
	if sps, pps := parameterSets(picture); sps != nil && pps != nil {
		v.FmtpLine = "sprop-parameter-sets=" +
			base64.StdEncoding.EncodeToString(sps) + "," + base64.StdEncoding.EncodeToString(pps)
	}
	muxer := &mp4.Muxer{}
	muxer.AddTrack(v)
	if audio != nil {
		muxer.AddTrack(audio)
	}
	return muxer.GetInit()
}

// parameterSets finds the SPS and PPS among a picture's parts, which each start with their length.
func parameterSets(picture []byte) (sps, pps []byte) {
	for len(picture) > 4 {
		n := int(binary.BigEndian.Uint32(picture))
		if n == 0 || n > len(picture)-4 {
			return
		}
		switch part := picture[4 : 4+n]; part[0] & 0x1F {
		case h264.NALUTypeSPS:
			sps = part
		case h264.NALUTypePPS:
			pps = part
		}
		picture = picture[4+n:]
	}
	return
}

// run is what one track adds to a fragment.
type run struct {
	track   uint32
	flags   uint32
	start   uint64
	samples []sample
	data    []byte
}

const (
	runStart     = 8 + 20 + 12 // from the start of a run to its start time
	fragmentHead = 8 + 16
	trunFlags    = 0x000301 // offset of the data, then duration and size of each sample
)

// appendFragment adds a fragment that can be played by itself after the header.
func appendFragment(out []byte, seq uint32, runs ...run) []byte {
	size := fragmentHead
	for _, r := range runs {
		size += runSize(r)
	}
	m := iso.NewMovie(size)
	m.StartAtom(iso.Moof)
	m.StartAtom(iso.MoofMfhd)
	m.Skip(4)
	m.WriteUint32(seq)
	m.EndAtom()
	data := size + 8
	for _, r := range runs {
		m.StartAtom(iso.MoofTraf)
		m.StartAtom(iso.MoofTrafTfhd)
		m.Skip(1)
		m.WriteUint24(iso.TfhdDefaultBaseIsMoof | iso.TfhdDefaultSampleFlags)
		m.WriteUint32(r.track)
		m.WriteUint32(r.flags)
		m.EndAtom()
		m.StartAtom(iso.MoofTrafTfdt)
		m.WriteBytes(1, 0, 0, 0)
		m.WriteUint64(r.start)
		m.EndAtom()
		m.StartAtom(iso.MoofTrafTrun)
		m.Skip(1)
		m.WriteUint24(trunFlags)
		m.WriteUint32(uint32(len(r.samples)))
		m.WriteUint32(uint32(data))
		for _, s := range r.samples {
			m.WriteUint32(s.dur)
			m.WriteUint32(s.size)
		}
		m.EndAtom()
		m.EndAtom()
		data += len(r.data)
	}
	m.EndAtom()
	out = append(out, m.Bytes()...)
	out = binary.BigEndian.AppendUint32(out, uint32(data-size))
	out = append(out, "mdat"...)
	for _, r := range runs {
		out = append(out, r.data...)
	}
	return out
}

func runSize(r run) int { return 8 + 20 + 20 + 20 + 8*len(r.samples) }

// shift moves every start time in the fragments of a piece back, by a time in ms.
func shift(piece []byte, ms int64, audioClock int64) {
	be := binary.BigEndian
	eachBox(piece, func(name string, moof []byte) {
		if name != "moof" {
			return
		}
		eachBox(moof[8:], func(name string, traf []byte) {
			if name != "traf" {
				return
			}
			clock := audioClock
			if be.Uint32(traf[8+12:]) == videoTrack {
				clock = videoClock
			}
			at := traf[runStart:]
			be.PutUint64(at, uint64(max(0, int64(be.Uint64(at))-ms*clock/1000)))
		})
	})
}

func eachBox(b []byte, f func(name string, box []byte)) {
	for len(b) >= 8 {
		n := int(binary.BigEndian.Uint32(b))
		if n < 8 || n > len(b) {
			return
		}
		f(string(b[4:8]), b[:n])
		b = b[n:]
	}
}

// readHeader returns the start of a file, up to its first piece.
func readHeader(r io.ReaderAt) ([]byte, error) {
	size := 0
	for range 2 { // ftyp and moov
		var b [4]byte
		if _, err := r.ReadAt(b[:], int64(size)); err != nil {
			return nil, err
		}
		size += int(binary.BigEndian.Uint32(b[:]))
	}
	if size > 1<<16 {
		return nil, io.ErrUnexpectedEOF
	}
	b := make([]byte, size)
	_, err := r.ReadAt(b, 0)
	return b, err
}

// soundClock reads the sound's clock from a file's header, or returns 1 without sound.
func soundClock(header []byte) (clock int64) {
	clock = 1
	track := 0
	var walk func(name string, box []byte)
	walk = func(name string, box []byte) {
		switch name {
		case "trak":
			track++
			eachBox(box[8:], walk)
		case "moov", "mdia":
			eachBox(box[8:], walk)
		case "mdhd":
			if track == audioTrack {
				clock = int64(binary.BigEndian.Uint32(box[20:]))
			}
		}
	}
	eachBox(header, walk)
	return
}
