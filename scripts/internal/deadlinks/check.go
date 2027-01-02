package deadlinks

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"strings"

	"golang.org/x/net/html"
)

// Status is what a check says about a link.
type Status string

const (
	Live Status = "live"
	Dead Status = "dead"
	// Unsure is a link that a person has to open: the site blocks the check,
	// fails, or answers the same for every address.
	Unsure Status = "unsure"
)

// Verdict is the outcome of one check.
type Verdict struct {
	Status Status `json:"status"`
	Reason string `json:"reason,omitempty"`
	Code   int    `json:"code,omitempty"`  // Zero without an answer
	Retry  bool   `json:"retry,omitempty"` // The site failed, which can pass
}

// Response is the answer to a request, after its redirects.
type Response struct {
	Code  int
	Final string
	Type  string // Content-Type
	Body  string
}

// Get requests a page.
type Get func(ctx context.Context, link string) (Response, error)

// shellText is how many characters of text a page needs before its answer says
// anything. Below it, a script builds the page, often with the same 200 for
// every address.
const shellText = 50

// opaqueSites answer 200 for posts and profiles that do not exist, or never
// answer a program at all.
var opaqueSites = []string{
	"twitter.com", "x.com", "instagram.com", "facebook.com", "linkedin.com",
	"reddit.com", "bsky.app", "twitch.tv", "discord.com", "discord.gg",
	"tiktok.com", "soundcloud.com", "vimeo.com", "issue-council." + rsiHost,
}

var (
	missingTitle = regexp.MustCompile(`(?i)^(?:error )?404\b|\b(?:page|article) (?:was )?not found\b`)
	homePath     = regexp.MustCompile(`^/*(?:[a-z]{2}/*)?$`) // RSI's home page is /en/
)

// probe is how to find out whether a link still works.
type probe struct {
	url   string // What to request; empty when no request can tell
	judge func(Response) Verdict
}

// probeFor picks the probe for a link. The link itself is requested unless its
// site answers 200 for pages that do not exist.
func probeFor(link string) probe {
	u, err := url.Parse(link)
	if err != nil {
		return probe{}
	}
	for _, site := range opaqueSites {
		if onSite(u, site) {
			return probe{}
		}
	}
	if id := videoID(u); id != "" {
		return videoProbe(id)
	}
	if bareHost(u) == rsiHost {
		return rsiProbe(u, link)
	}
	return probe{link, func(r Response) Verdict { return judgePage(u, r, shellText) }}
}

// check requests a link and says whether it still works.
func check(ctx context.Context, get Get, link string) Verdict {
	p := probeFor(link)
	if p.url == "" {
		return unsure("the site answers the same for every address")
	}
	res, err := get(ctx, p.url)
	var dns *net.DNSError
	switch {
	case errors.As(err, &dns) && dns.IsNotFound:
		return dead("the domain is gone")
	case err != nil:
		v := unsure("no answer: %v", err)
		v.Retry = true
		return v
	}
	v := p.judge(res)
	v.Code = res.Code
	v.Retry = v.Status == Unsure && (res.Code == http.StatusTooManyRequests || res.Code >= 500)
	return v
}

func dead(format string, args ...any) Verdict {
	return Verdict{Status: Dead, Reason: fmt.Sprintf(format, args...)}
}

func unsure(format string, args ...any) Verdict {
	return Verdict{Status: Unsure, Reason: fmt.Sprintf(format, args...)}
}

// judgePage judges the answer to the link itself. A web page with less than
// minText characters of text says nothing.
func judgePage(asked *url.URL, r Response, minText int) Verdict {
	switch {
	case r.Code == http.StatusNotFound || r.Code == http.StatusGone:
		return dead("answers %d", r.Code)
	case r.Code != http.StatusOK:
		return unsure("answers %d", r.Code)
	}
	final, err := url.Parse(r.Final)
	if err == nil && homePath.MatchString(final.Path) && final.RawQuery == "" && !homePath.MatchString(asked.Path) {
		return unsure("redirects to a home page")
	}
	if !r.isPage() {
		return Verdict{Status: Live}
	}
	doc := parse(r.Body)
	if missingTitle.MatchString(textOf(doc, "title")) {
		return unsure("the title says that the page is missing")
	}
	if len(textOf(doc, "body")) < minText {
		return unsure("shows nothing without a browser")
	}
	return Verdict{Status: Live}
}

// isPage tells a web page from a file, such as a PDF or an image.
func (r Response) isPage() bool { return strings.HasPrefix(r.Type, "text/html") }

func bareHost(u *url.URL) string {
	return strings.TrimPrefix(strings.ToLower(u.Hostname()), "www.")
}

// onSite tells whether a link leads to a site or one of its subdomains, such
// as the mobile one.
func onSite(u *url.URL, site string) bool {
	host := bareHost(u)
	return host == site || strings.HasSuffix(host, "."+site)
}

// parse reads a web page. What cannot be read is an empty page.
func parse(body string) *html.Node {
	doc, err := html.Parse(strings.NewReader(body))
	if err != nil {
		return &html.Node{Type: html.DocumentNode}
	}
	return doc
}

// textOf returns the text of the first element with a tag.
func textOf(doc *html.Node, tag string) string {
	return words(find(doc, func(n *html.Node) bool { return n.Data == tag }))
}

// find returns the first element in doc that matches.
func find(doc *html.Node, match func(*html.Node) bool) *html.Node {
	for n := range doc.Descendants() {
		if n.Type == html.ElementNode && match(n) {
			return n
		}
	}
	return nil
}

// words returns the text that a reader sees in n, with single spaces.
func words(n *html.Node) string {
	var b strings.Builder
	var walk func(*html.Node)
	walk = func(n *html.Node) {
		if n.Type == html.TextNode {
			b.WriteString(n.Data)
			b.WriteByte(' ')
		}
		if n.Type == html.ElementNode && (n.Data == "script" || n.Data == "style" || n.Data == "noscript") {
			return
		}
		for c := n.FirstChild; c != nil; c = c.NextSibling {
			walk(c)
		}
	}
	if n != nil {
		walk(n)
	}
	return strings.Join(strings.Fields(b.String()), " ")
}
