package recorder

import (
	"bytes"
	"io"
	"testing"
	"time"
)

func TestPacedReader(t *testing.T) {
	want := bytes.Repeat([]byte("video"), 40_000)
	start := time.Now()
	got, err := io.ReadAll(&pacedReader{from: bytes.NewReader(want), rate: 1_000_000, start: start})
	if err != nil || !bytes.Equal(got, want) {
		t.Fatalf("read %d of %d bytes: %v", len(got), len(want), err)
	}
	if took := time.Since(start); took < 200*time.Millisecond || took > time.Second {
		t.Fatalf("200 KB at 1 MB a second took %v", took)
	}
}
