package recorder

import (
	"bytes"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

const (
	previewFolder = "preview"
	filmLength    = 10 * 60 * 1000 // ms
)

// Film is a tiny film of ten minutes, with one picture per piece, for dragging along the timeline.
// A picture's time in the film is its real time after Start.
type Film struct {
	Start int64  `json:"start"`
	End   int64  `json:"end"`
	File  string `json:"file"`
}

func (s *Store) films() (films []Film) {
	entries, _ := os.ReadDir(s.path(previewFolder))
	for _, e := range entries {
		var f Film
		if n, _ := fmt.Sscanf(e.Name(), "%d-%d.mp4", &f.Start, &f.End); n == 2 && strings.HasSuffix(e.Name(), ".mp4") {
			f.File = previewFolder + "/" + e.Name()
			films = append(films, f)
		}
	}
	return
}

// makeFilms makes what is missing of the last day.
func (s *Store) makeFilms(now int64, skip map[int64]bool) {
	made := map[int64]bool{}
	for _, f := range s.films() {
		made[f.Start/filmLength] = true
	}
	// The piece that crosses the end arrives a little later.
	for n := (now - day) / filmLength; (n+1)*filmLength < now-30_000; n++ {
		if made[n] || skip[n] {
			continue
		}
		if err := s.makeFilm(n*filmLength, (n+1)*filmLength); err != nil {
			log.Warn().Err(err).Str("folder", s.dir).Msg("[recorder] preview")
			skip[n] = true
		}
	}
}

// makeFilm hands only the full pictures to ffmpeg, so there is little to read and decode.
func (s *Store) makeFilm(from, to int64) error {
	var pieces []Piece
	s.Each(from, to, func(p Piece) {
		if p.Start >= from {
			pieces = append(pieces, p)
		}
	})
	if len(pieces) == 0 {
		return nil
	}
	first, last := pieces[0], pieces[len(pieces)-1]
	part := s.path(filepath.Join(previewFolder, "part.tmp"))
	defer os.Remove(part)
	cmd := exec.Command("nice", "-n", "15", "ffmpeg", "-y", "-loglevel", "error", "-threads", "1", "-f", "mp4", "-i", "pipe:0",
		"-map", "0:v", "-vf", "scale=384:-2", "-fps_mode", "passthrough", "-c:v", "libx264", "-preset", "veryfast",
		"-threads", "1", "-g", "12", "-bf", "0", "-crf", "27", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-f", "mp4", part)
	var problem bytes.Buffer
	cmd.Stderr = &problem
	in, err := cmd.StdinPipe()
	if err != nil {
		return err
	}
	if err = cmd.Start(); err != nil {
		return err
	}
	_, copyErr := s.copy(in, pieces, true)
	in.Close()
	if err = cmd.Wait(); err != nil {
		return fmt.Errorf("%w: %s", err, bytes.TrimSpace(problem.Bytes()))
	}
	if copyErr != nil {
		return copyErr
	}
	return os.Rename(part, s.path(fmt.Sprintf("%s/%d-%d.mp4", previewFolder, first.Start, last.End())))
}
