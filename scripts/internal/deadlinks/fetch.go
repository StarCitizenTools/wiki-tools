package deadlinks

import (
	"context"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"sync"
	"time"
)

// maxBody is how much of a page is read: enough for its title and text.
const maxBody = 3 << 20

// fileType are the files whose content says nothing to this tool.
var fileType = regexp.MustCompile(`^(?:application/pdf|image/|video/|audio/)`)

// Fetcher requests pages from many sites, and paces the requests to each.
// internal/httpx does not fit: it has one pace for all sites, and it hides the
// status and the final address, which are what a link check is about.
type Fetcher struct {
	userAgent string
	client    http.Client
	mu        sync.Mutex
	next      map[string]time.Time
}

// NewFetcher builds a Fetcher.
func NewFetcher(userAgent string) *Fetcher {
	return &Fetcher{
		userAgent: userAgent,
		client:    http.Client{Timeout: 30 * time.Second},
		next:      map[string]time.Time{},
	}
}

// Get requests a page and follows its redirects. Any status is an answer, not
// an error.
func (f *Fetcher) Get(ctx context.Context, link string) (Response, error) {
	u, err := url.Parse(link)
	if err != nil {
		return Response{}, err
	}
	if err := f.wait(ctx, u); err != nil {
		return Response{}, err
	}
	method := http.MethodGet
	if strings.HasPrefix(link, starmapAPI) {
		method = http.MethodPost
	}
	req, err := http.NewRequestWithContext(ctx, method, link, nil)
	if err != nil {
		return Response{}, err
	}
	req.Header.Set("User-Agent", f.userAgent)
	res, err := f.client.Do(req)
	if err != nil {
		return Response{}, err
	}
	defer res.Body.Close()
	out := Response{Code: res.StatusCode, Final: res.Request.URL.String(), Type: res.Header.Get("Content-Type")}
	if !fileType.MatchString(out.Type) {
		body, err := io.ReadAll(io.LimitReader(res.Body, maxBody))
		if err != nil {
			return Response{}, err
		}
		out.Body = string(body)
	}
	return out, nil
}

func (f *Fetcher) wait(ctx context.Context, u *url.URL) error {
	host, pace := bareHost(u), time.Second
	if onSite(u, "archive.org") {
		pace = 3 * time.Second
	}
	f.mu.Lock()
	at := f.next[host]
	if now := time.Now(); at.Before(now) {
		at = now
	}
	f.next[host] = at.Add(pace)
	f.mu.Unlock()
	select {
	case <-time.After(time.Until(at)):
		return nil
	case <-ctx.Done():
		return ctx.Err()
	}
}
