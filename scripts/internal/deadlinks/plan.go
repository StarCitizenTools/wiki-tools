package deadlinks

import (
	"cmp"
	"maps"
	"slices"
	"strings"
	"time"
)

// Plan is what a run found, for someone to read and then apply.
type Plan struct {
	GeneratedAt time.Time  `json:"generated_at"`
	Pages       []PageEdit `json:"pages"`
	// Waiting are links that were dead once and need a second check.
	Waiting []Finding `json:"waiting"`
	// Review are links that a person has to open.
	Review []Finding `json:"review"`
}

// PageEdit is one edit of one page, for update-page with find-replace.
type PageEdit struct {
	Title    string        `json:"title"`
	LatestID int64         `json:"latest_id"`
	Edits    []Replacement `json:"edits"`
}

// Replacement marks one citation as dead.
type Replacement struct {
	Find        string `json:"find"`
	ReplaceWith string `json:"replace_with"`
	URL         string `json:"url"`
	Reason      string `json:"reason"`
	Copy        *Copy  `json:"copy,omitempty"`
	NoCopy      string `json:"no_copy,omitempty"`
}

// Finding is a link and the pages that cite it.
type Finding struct {
	URL    string   `json:"url"`
	Reason string   `json:"reason"`
	Pages  []string `json:"pages"`
}

// Choose returns the links to check in this run, the most useful first: those
// that were dead once and can be confirmed now, then those never checked, then
// those checked longest ago. Links checked within recheck are left out, or
// within gap when the site failed.
func Choose(pages []Page, state State, now time.Time, gap, recheck time.Duration) []string {
	links := map[string]bool{}
	for _, p := range pages {
		for _, c := range p.Citations {
			if c.URL != "" && !c.Dead {
				links[c.URL] = true
			}
		}
	}
	rank := func(link string) int {
		r := state[link]
		switch {
		case r == nil || r.Checked.IsZero():
			return 1
		case r.Status == Dead && !r.Confirmed(gap) && now.Sub(*r.DeadSince) >= gap:
			return 0
		case r.Status == Dead && !r.Confirmed(gap):
			return -1
		case now.Sub(r.Checked) >= recheck || r.Retry && now.Sub(r.Checked) >= gap:
			return 2
		}
		return -1
	}
	due := slices.DeleteFunc(slices.Collect(maps.Keys(links)), func(l string) bool { return rank(l) < 0 })
	checked := func(link string) int64 {
		if r := state[link]; r != nil {
			return r.Checked.Unix()
		}
		return 0
	}
	slices.SortFunc(due, func(a, b string) int {
		return cmp.Or(cmp.Compare(rank(a), rank(b)), cmp.Compare(checked(a), checked(b)), strings.Compare(a, b))
	})
	return due
}

// Want is a dead link that needs a copy from around the day it was read.
type Want struct{ Link, ReadOn string }

// Wanted returns the searches to make for the dead links. A search that found
// nothing is made again after recheck.
func Wanted(pages []Page, state State, now time.Time, gap, recheck time.Duration) []Want {
	wants := map[Want]bool{}
	for _, p := range pages {
		for _, c := range p.Citations {
			r := state[c.URL]
			if c.URL == "" || c.Archive != "" || !c.Dead && !r.Confirmed(gap) {
				continue
			}
			if r != nil {
				if s := r.Searches[c.Date]; s != nil && (s.Copy != nil || now.Sub(s.At) < recheck) {
					continue
				}
			}
			wants[Want{c.URL, c.Date}] = true
		}
	}
	return slices.SortedFunc(maps.Keys(wants), func(a, b Want) int {
		return cmp.Or(strings.Compare(a.Link, b.Link), strings.Compare(a.ReadOn, b.ReadOn))
	})
}

// Build turns the state into a plan. It proposes an edit only for a link that
// is confirmed dead and was searched for.
func Build(pages []Page, state State, now time.Time, gap time.Duration) *Plan {
	plan := &Plan{GeneratedAt: now.UTC(), Pages: []PageEdit{}}
	waiting, review := map[string]*Finding{}, map[string]*Finding{}
	add := func(to map[string]*Finding, link, reason, title string) {
		if to[link] == nil {
			to[link] = &Finding{URL: link, Reason: reason}
		}
		if !slices.Contains(to[link].Pages, title) {
			to[link].Pages = append(to[link].Pages, title)
		}
	}
	for _, p := range pages {
		edit := PageEdit{Title: p.Title, LatestID: p.RevID}
		for _, c := range p.Citations {
			r := state[c.URL]
			if r == nil {
				continue
			}
			if !c.Dead && !r.Confirmed(gap) {
				switch r.Status {
				case Unsure:
					add(review, c.URL, r.Reason, p.Title)
				case Dead:
					add(waiting, c.URL, r.Reason, p.Title)
				}
				continue
			}
			rep := Replacement{Find: c.Raw, URL: c.URL, Reason: r.Reason}
			archive := ""
			if c.Archive == "" {
				search := r.Searches[c.Date]
				if search == nil {
					continue
				}
				rep.Copy, rep.NoCopy = search.Copy, search.NoCopy
				if search.Copy != nil {
					archive = search.Copy.URL
				}
			}
			if c.Dead && archive == "" {
				continue // Marked already, with nothing to add
			}
			if strings.Count(p.Text, c.Raw) > 1 {
				add(review, c.URL, "dead, but the page has this citation more than once: edit it by hand", p.Title)
				continue
			}
			rep.ReplaceWith = c.MarkDead(archive)
			edit.Edits = append(edit.Edits, rep)
		}
		if len(edit.Edits) > 0 {
			plan.Pages = append(plan.Pages, edit)
		}
	}
	plan.Waiting, plan.Review = sorted(waiting), sorted(review)
	return plan
}

func sorted(m map[string]*Finding) []Finding {
	out := make([]Finding, 0, len(m))
	for _, link := range slices.Sorted(maps.Keys(m)) {
		out = append(out, *m[link])
	}
	return out
}
