package deadlinks

import (
	"context"
	"errors"
	"net/http"
	"net/url"
	"sync"
	"time"
)

const (
	// sitesAtOnce is how many sites are checked at the same time. Each site
	// still gets one request at a time.
	sitesAtOnce = 12
	saveEvery   = 25
	// maxFailures in a row mean that a site is down, or blocks the tool.
	maxFailures = 3
)

// Runner makes the requests of a run and notes the results in State.
type Runner struct {
	State State
	Get   Get
	// Save is called now and then, so that a run that is cut off loses little.
	Save     func() error
	Progress func(format string, args ...any)

	mu    sync.Mutex
	noted int
}

func (r *Runner) update(change func()) {
	r.mu.Lock()
	defer r.mu.Unlock()
	change()
	if r.noted++; r.noted%saveEvery == 0 {
		if err := r.Save(); err != nil {
			r.Progress("saving the results: %v", err)
		}
	}
}

// Check checks the first links, up to limit. Links that no request can judge
// do not count towards it.
func (r *Runner) Check(ctx context.Context, links []string, limit int) {
	// By the site that is asked, which is not always the one that is cited.
	sites := map[string][]string{}
	asked := 0
	for _, l := range links {
		target := probeFor(l).url
		if target == "" {
			r.update(func() { r.State.Note(l, check(ctx, r.Get, l), time.Now().UTC()) })
			continue
		}
		if asked == limit {
			continue
		}
		asked++
		host := ""
		if u, err := url.Parse(target); err == nil {
			host = bareHost(u)
		}
		sites[host] = append(sites[host], l)
	}
	r.Progress("checking %d of %d links that are due", asked, len(links))

	var wg sync.WaitGroup
	slots := make(chan struct{}, sitesAtOnce)
	for host, queue := range sites {
		wg.Add(1)
		go func() {
			defer wg.Done()
			slots <- struct{}{}
			defer func() { <-slots }()
			r.checkSite(ctx, host, queue)
		}()
	}
	wg.Wait()
}

func (r *Runner) checkSite(ctx context.Context, host string, links []string) {
	failures := 0
	for _, l := range links {
		v := check(ctx, r.Get, l)
		if ctx.Err() != nil {
			return // The check was cut off and says nothing.
		}
		r.update(func() { r.State.Note(l, v, time.Now().UTC()) })
		failures++
		if !v.Retry {
			failures = 0
		}
		if v.Code == http.StatusTooManyRequests || failures == maxFailures {
			r.Progress("%s is down or limits requests; the next run continues with its other links", host)
			return
		}
	}
}

// Search looks for the copies that are wanted.
func (r *Runner) Search(ctx context.Context, wants []Want) {
	if len(wants) > 0 {
		r.Progress("making %d searches for copies of dead links", len(wants))
	}
	// Searches for one link with several access dates ask much the same.
	var link string
	var answers map[string]Response
	get := func(ctx context.Context, address string) (Response, error) {
		if res, ok := answers[address]; ok {
			return res, nil
		}
		res, err := r.Get(ctx, address)
		if err == nil {
			answers[address] = res
		}
		return res, err
	}
	failures := 0
	for _, w := range wants {
		if w.Link != link || answers == nil {
			link, answers = w.Link, map[string]Response{}
		}
		found, why, err := findCopy(ctx, get, w.Link, w.ReadOn)
		if ctx.Err() != nil {
			return
		}
		if err != nil {
			r.Progress("%s: %v", w.Link, err)
			if failures++; failures == maxFailures || errors.Is(err, errThrottled) {
				r.Progress("the search stops here; the next run continues with the rest")
				return
			}
			answers = nil
			continue
		}
		failures = 0
		r.update(func() { r.State.NoteCopy(w, found, why, time.Now().UTC()) })
	}
}
