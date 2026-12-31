package recorder

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"
)

// house is Home Assistant, asked with the token of whoever asks the recorder.
type house struct {
	server string
	token  string // the whole Authorization header
}

func (r *Recorder) house(req *http.Request) house {
	return house{r.config.HomeAssistant, req.Header.Get("Authorization")}
}

func (h house) post(ctx context.Context, path string, content any) error {
	body, err := json.Marshal(content)
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	ask, err := http.NewRequestWithContext(ctx, http.MethodPost, h.server+"/api/"+path, bytes.NewReader(body))
	if err != nil {
		return err
	}
	ask.Header.Set("Authorization", h.token)
	ask.Header.Set("Content-Type", "application/json")
	answer, err := http.DefaultClient.Do(ask)
	if err != nil {
		return err
	}
	answer.Body.Close()
	if answer.StatusCode != http.StatusOK {
		return fmt.Errorf("Home Assistant answered %d", answer.StatusCode)
	}
	return nil
}
