package recorder

import (
	"errors"
	"fmt"
	"net/http"
	"net/url"
)

// Push is a notification for the family's phones.
type Push struct {
	Title string `json:"title"`
	Text  string `json:"text"`
}

// push goes through Home Assistant, which knows the phones.
func (r *Recorder) push(req *http.Request, p Push) error {
	var failed error
	for _, phone := range r.config.Notify {
		err := r.house(req).post(req.Context(), "services/notify/"+url.PathEscape(phone), map[string]any{
			"title": p.Title, "message": p.Text,
			"data": map[string]any{"push": map[string]any{"interruption-level": "time-sensitive"}},
		})
		if err != nil {
			failed = errors.Join(failed, fmt.Errorf("%s: %w", phone, err)) // the other phones still get it
		}
	}
	return failed
}

func (r *Recorder) postPush(w http.ResponseWriter, req *http.Request) {
	var p Push
	take(w, req, &p, func() error {
		if p.Title == "" || p.Text == "" {
			return errors.New("a push needs a title and a text")
		}
		return nil
	}, func() error { return r.push(req, p) })
}
