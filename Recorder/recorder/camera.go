package recorder

import (
	"bytes"
	"errors"
	"sync"
	"time"

	"github.com/AlexxIT/go2rtc/internal/streams"
	"github.com/AlexxIT/go2rtc/pkg/aac"
	"github.com/AlexxIT/go2rtc/pkg/core"
	"github.com/AlexxIT/go2rtc/pkg/h264"
	"github.com/AlexxIT/go2rtc/pkg/iso"
	"github.com/pion/rtp"
)

const (
	longestPause = 2000 // ms without a picture that ends a piece early
	largestPiece = 64 << 20
	longestRetry = 15 * time.Second

	// The camera counts time by its own clock, and we place its video by ours.
	smallDrift = 40 * videoClock / 1000  // corrected by making a picture a little longer or shorter
	largeDrift = 500 * videoClock / 1000 // corrected at once
	soundDrift = 60                      // ms that sound may be away from its picture
	soundWait  = 1000                    // ms that a piece waits for the end of its sound
)

// Camera records one stream. It joins the stream as any viewer does, and never decodes a picture.
type Camera struct {
	core.Connection
	Name  string
	store *Store
	added func(Piece)

	mu     sync.Mutex
	mode   Mode
	writer writer
	video  *core.Codec
	audio  *core.Codec
	buffer []byte
	seq    uint32
	open   pictures // still arriving
	closed pictures // waits for the end of its sound
	end    int64    // where the last closed piece ends, video clock since 1970
	sound  sound

	settings []byte // the newest SPS and PPS, as parts of a picture
	isWarned bool   // about pictures that go back in time
}

// pictures are one piece's: a full picture and those that build on it.
type pictures struct {
	header  []byte
	isMute  bool  // its header has no sound
	came    int64 // when the first one came, had none been late; video clock since 1970
	start   int64 // where the piece is placed
	length  int64
	stamp   uint32
	seen    int64 // when the last one came, Unix ms
	samples []sample
	data    []byte
}

// sound is what no piece has taken yet. It comes in bursts, up to half a second after its picture.
type sound struct {
	base    int64 // where at = 0 is placed, sound clock since 1970
	at      int64 // of the newest
	stamp   uint32
	seen    int64 // when the newest came, Unix ms
	samples []heard
	data    []byte
}

type heard struct {
	sample
	at, came int64 // came is when at = 0 would have come
}

func NewCamera(name string, mode Mode, store *Store, added func(Piece)) *Camera {
	c := &Camera{Name: name, mode: mode, store: store, added: added}
	c.writer.store = store
	_, c.writer.last = store.Bounds()
	c.end = c.writer.last * videoClock / 1000
	c.ID, c.FormatName = core.NewID(), "recorder"
	c.Medias = []*core.Media{
		{Kind: core.KindVideo, Direction: core.DirectionSendonly, Codecs: []*core.Codec{{Name: core.CodecH264}}},
		{Kind: core.KindAudio, Direction: core.DirectionSendonly, Codecs: []*core.Codec{{Name: core.CodecAAC}, {Name: core.CodecOpus}}},
	}
	return c
}

// connect keeps trying, because the camera can be away. Once it is there, go2rtc itself reconnects it.
func (c *Camera) connect() {
	for wait := time.Second / 4; ; wait = min(2*wait, longestRetry) { // go2rtc's other parts may still be starting
		err := errors.New("no such stream")
		if stream := streams.Get(c.Name); stream != nil {
			if err = stream.AddConsumer(c); err == nil {
				log.Info().Str("camera", c.Name).Str("mode", string(c.currentMode())).Msg("[recorder] connected")
				return
			}
		}
		log.Warn().Err(err).Str("camera", c.Name).Msg("[recorder] will try again")
		time.Sleep(wait)
	}
}

func (c *Camera) AddTrack(media *core.Media, _ *core.Codec, track *core.Receiver) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	codec := track.Codec
	sender := core.NewSender(media, codec)
	sender.Replay = core.ReplayNone
	switch codec.Name {
	case core.CodecH264:
		c.video = codec
		if codec.IsRTP() {
			sender.Handler = c.depay(sender)
		} else {
			sender.Handler = h264.RepairAVCC(codec, c.picture)
		}
	case core.CodecAAC:
		c.audio = codec
		sender.Handler = c.heard
		if codec.IsRTP() {
			sender.Handler = aac.RTPDepay(codec, c.heard)
		}
	case core.CodecOpus:
		c.audio = codec
		sender.Handler = c.heard
	default:
		return errors.New("recorder: can't record " + codec.Name)
	}
	sender.HandleRTP(track)
	c.Senders = append(c.Senders, sender)
	return nil
}

func (c *Camera) Stop() error {
	err := c.Connection.Stop()
	c.mu.Lock()
	defer c.mu.Unlock()
	c.rest()
	return err
}

// rest saves what came until now.
func (c *Camera) rest() {
	c.finish(now())
	c.write()
	c.writer.close()
	c.sound = sound{}
}

// setMode takes effect at once when it means less, and with the next full picture when it means more. The camera stays
// connected either way, so that nobody who watches notices.
func (c *Camera) setMode(mode Mode) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.mode = mode; mode == Live {
		c.rest()
	}
}

func (c *Camera) currentMode() Mode {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.mode
}

// depay makes pictures from packets. It begins anew when the camera comes back with other picture settings, because
// some cameras send those only when the connection starts.
func (c *Camera) depay(sender *core.Sender) core.HandlerFunc {
	var codec *core.Codec
	var handle core.HandlerFunc
	return func(packet *rtp.Packet) {
		if source := sender.SourceCodec(); codec == nil || source.FmtpLine != codec.FmtpLine {
			codec, handle = source, h264.RTPDepay(source, c.picture)
			c.mu.Lock()
			c.video, c.settings = source, nil
			c.mu.Unlock()
		}
		handle(packet)
	}
}

func (c *Camera) picture(packet *rtp.Packet) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.addPicture(packet.Payload, packet.Timestamp, now())
}

func (c *Camera) heard(packet *rtp.Packet) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.addSound(packet.Payload, packet.Timestamp, now())
}

func (c *Camera) addPicture(picture []byte, stamp uint32, now int64) {
	if c.mode == Live {
		return
	}
	if len(c.closed.samples) > 0 && now-c.closed.seen > soundWait {
		c.write()
	}
	p := &c.open
	isKey := h264.IsKeyframe(picture)
	if isKey {
		picture, isKey = c.withSettings(picture)
	}
	step := stamp - p.stamp
	if n := len(p.samples); n > 0 {
		if back := int32(step); back < 0 && back > -videoClock && !c.isWarned { // further back is a camera that began to count anew
			c.isWarned = true
			log.Error().Str("camera", c.Name).Msg("[recorder] pictures come out of order (B-frames), so most are lost. Turn B-frames off in the camera")
		}
		if step > longestPause*videoClock/1000 || now-p.seen > longestPause || len(p.data) > largestPiece {
			// What follows can't be shown without the pictures that are missing.
			log.Warn().Str("camera", c.Name).Int64("since_picture_ms", now-p.seen).Int64("since_sound_ms", now-c.sound.seen).
				Int64("camera_clock_ms", int64(int32(step))*1000/videoClock).Int("bytes", len(p.data)).Msg("[recorder] pause")
			c.finish(now)
		} else {
			p.samples[n-1].dur = step
			p.length += int64(step)
			if isKey {
				c.finish(now)
			}
		}
	}
	came := now * videoClock / 1000
	if len(p.samples) == 0 {
		if !isKey {
			return
		}
		audio := c.audio
		if c.mode != Sound {
			audio = nil
		}
		header, err := header(c.video, audio, picture)
		if err != nil {
			log.Error().Err(err).Str("camera", c.Name).Msg("[recorder] header")
			return
		}
		p.header, p.isMute, p.came = header, audio == nil, came
	}
	p.came = min(p.came, came-p.length)
	p.stamp, p.seen = stamp, now
	p.samples = append(p.samples, sample{size: uint32(len(picture))})
	p.data = append(p.data, picture...)
}

// withSettings makes sure that a full picture has its SPS and PPS. The packet with them can get lost, and the picture
// can't be shown without.
func (c *Camera) withSettings(picture []byte) (_ []byte, ok bool) {
	if sps, pps := parameterSets(picture); sps != nil && pps != nil {
		c.settings = h264.JoinNALU(sps, pps)
		return picture, true
	}
	return append(bytes.Clone(c.settings), picture...), c.settings != nil
}

func (c *Camera) addSound(data []byte, stamp uint32, now int64) {
	s := &c.sound
	if c.mode != Sound || len(c.open.samples) == 0 && len(c.closed.samples) == 0 {
		return
	}
	clock := int64(c.audio.ClockRate)
	if n := len(s.samples); n > 0 {
		step := stamp - s.stamp
		if int64(step) > clock { // it began to count anew
			step = uint32(max(0, min(now-s.seen, soundWait)) * clock / 1000)
		}
		s.samples[n-1].dur = step
		s.at += int64(step)
	}
	s.stamp, s.seen = stamp, now
	s.samples = append(s.samples, heard{sample{size: uint32(len(data))}, s.at, now*clock/1000 - s.at})
	s.data = append(s.data, data...)
	if p := &c.closed; len(p.samples) > 0 {
		if c.placeSound(); s.base+s.at >= (p.start+p.length)*clock/videoClock {
			c.write()
		}
	}
}

// finish ends the piece that was arriving. It follows the last one directly unless the clocks are too far apart.
func (c *Camera) finish(now int64) {
	c.write()
	p := &c.open
	if len(p.samples) == 0 {
		return
	}
	last := &p.samples[len(p.samples)-1]
	if last.dur == 0 { // there was a pause
		last.dur = videoClock / 20
		p.length += int64(last.dur)
	}
	p.start = c.end // never earlier, because the index must stay in order when our clock jumps back
	if off := p.came - p.start; off > largeDrift {
		p.start = p.came
	} else if off > smallDrift || off < -smallDrift {
		most := int64(last.dur / 4)
		off = max(-most, min(most, off))
		last.dur = uint32(int64(last.dur) + off)
		p.length += off
	}
	c.end = p.start + p.length
	p.seen = now
	c.open, c.closed = c.closed, c.open
	if len(c.sound.samples) == 0 {
		c.write()
	}
}

// placeSound puts sound where its picture is. The least late of the last seconds tells when it was really made.
func (c *Camera) placeSound() {
	s, p := &c.sound, &c.closed
	if len(s.samples) == 0 {
		return
	}
	came := s.samples[0].came
	for _, h := range s.samples {
		came = min(came, h.came)
	}
	clock := int64(c.audio.ClockRate)
	came += (p.start - p.came) * clock / videoClock
	if off := came - s.base; off > soundDrift*clock/1000 || off < -soundDrift*clock/1000 {
		s.base = came
	}
}

// takeSound gives the closed piece the sound that belongs to it, and drops what is older.
func (c *Camera) takeSound() (at int64, samples []sample, data []byte) {
	s, p := &c.sound, &c.closed
	if len(s.samples) == 0 {
		return
	}
	c.placeSound()
	clock := int64(c.audio.ClockRate)
	start, end := p.start*clock/videoClock, (p.start+p.length)*clock/videoClock
	n, size := 0, 0
	for i, h := range s.samples {
		if s.base+h.at >= end {
			break
		}
		if h.dur == 0 && i > 0 { // its length only shows with the next one
			h.dur = s.samples[i-1].dur
		}
		if s.base+h.at >= start {
			if len(samples) == 0 {
				at = s.base + h.at
			}
			samples = append(samples, sample{dur: max(1, h.dur), size: h.size})
			data = append(data, s.data[size:size+int(h.size)]...)
		}
		n, size = i+1, size+int(h.size)
	}
	s.samples = append(s.samples[:0], s.samples[n:]...)
	s.data = append(s.data[:0], s.data[size:]...)
	return
}

// write saves the closed piece.
func (c *Camera) write() {
	p := &c.closed
	if len(p.samples) == 0 {
		return
	}
	defer func() { p.samples, p.data, p.length = p.samples[:0], p.data[:0], 0 }()

	const hour = 3600 * videoClock
	start := p.start % hour
	key, rest := p.samples[0], p.samples[1:]
	c.seq += 2
	c.buffer = appendFragment(c.buffer[:0], c.seq, run{videoTrack, iso.SampleVideoIFrame, uint64(start), p.samples[:1], p.data[:key.size]})
	piece := Piece{Start: p.start * 1000 / videoClock, Key: uint32(len(c.buffer))}
	piece.Dur = uint32((p.start+p.length)*1000/videoClock - piece.Start)

	var runs []run
	if len(rest) > 0 {
		var sum, most uint32
		for _, s := range rest {
			sum += s.size
			most = max(most, s.size)
		}
		piece.Mean, piece.Max = halfWord(sum/uint32(len(rest))/16), halfWord(most/16)
		runs = append(runs, run{videoTrack, iso.SampleVideoNonIFrame, uint64(start + int64(key.dur)), rest, p.data[key.size:]})
	}
	if at, samples, data := c.takeSound(); len(samples) > 0 && !p.isMute {
		hourStart := (p.start - start) / videoClock * int64(c.audio.ClockRate)
		runs = append(runs, run{audioTrack, iso.SampleAudio, uint64(at - hourStart), samples, data})
	}
	if len(runs) > 0 {
		c.buffer = appendFragment(c.buffer, c.seq+1, runs...)
	}
	piece.Size = uint32(len(c.buffer))

	if err := c.writer.add(piece, p.header, c.buffer); err != nil {
		log.Error().Err(err).Str("camera", c.Name).Msg("[recorder] write")
		return
	}
	if c.added != nil {
		c.added(piece)
	}
}

func halfWord(n uint32) uint16 { return uint16(min(n, 1<<16-1)) }
