package deadlinks

import (
	"bytes"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"time"
)

// Record is what earlier runs found out about a link.
type Record struct {
	Verdict
	Checked   time.Time  `json:"checked"`
	DeadSince *time.Time `json:"dead_since,omitempty"` // First dead check since it was last live
	// Searches holds the last search for a copy, for each access date: two
	// articles can cite what a page said in different years.
	Searches map[string]*Search `json:"searches,omitempty"`
}

// Search is the outcome of a search for a copy.
type Search struct {
	Copy   *Copy     `json:"copy,omitempty"`
	NoCopy string    `json:"no_copy,omitempty"` // Why there is none
	At     time.Time `json:"at"`
}

// State holds a Record for each link, so that a run continues the one before.
type State map[string]*Record

// LoadState reads the state, which is empty before the first run.
func LoadState(path string) (State, error) {
	data, err := os.ReadFile(path)
	if errors.Is(err, fs.ErrNotExist) {
		return State{}, nil
	}
	if err != nil {
		return nil, err
	}
	s := State{}
	return s, json.Unmarshal(data, &s)
}

// WriteJSON writes the state or the plan. The rename keeps the old file whole
// if the run is stopped in the middle of the write.
func WriteJSON(path string, v any) error {
	var b bytes.Buffer
	enc := json.NewEncoder(&b)
	enc.SetEscapeHTML(false) // People read the edits too.
	enc.SetIndent("", "  ")
	if err := enc.Encode(v); err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(path+".tmp", b.Bytes(), 0o644); err != nil {
		return err
	}
	return os.Rename(path+".tmp", path)
}

func (s State) record(link string) *Record {
	if s[link] == nil {
		s[link] = &Record{}
	}
	return s[link]
}

// Note adds the result of a check.
func (s State) Note(link string, v Verdict, now time.Time) {
	r := s.record(link)
	r.Verdict, r.Checked = v, now
	switch {
	case v.Status == Live:
		r.DeadSince = nil
	case v.Status == Dead && r.DeadSince == nil:
		r.DeadSince = &now
	}
}

// NoteCopy adds the result of a search for a copy.
func (s State) NoteCopy(w Want, found *Copy, why string, now time.Time) {
	r := s.record(w.Link)
	if r.Searches == nil {
		r.Searches = map[string]*Search{}
	}
	r.Searches[w.ReadOn] = &Search{Copy: found, NoCopy: why, At: now}
}

// Confirmed tells whether a link was dead in two checks at least gap apart. A
// site that is down for an afternoon answers 404 too.
func (r *Record) Confirmed(gap time.Duration) bool {
	return r != nil && r.Status == Dead && r.DeadSince != nil && r.Checked.Sub(*r.DeadSince) >= gap
}
