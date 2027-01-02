package deadlinks

import (
	"net/http"
	"net/url"
	"regexp"
	"strings"

	"golang.org/x/net/html"
)

const (
	rsiHost = "robertsspaceindustries.com"
	wikiAPI = "https://api.star-citizen.wiki/api/"
)

var (
	// RSI answers 200 for every address in these sections.
	shellSection = regexp.MustCompile(`^/(?:[a-z]{2}/)?(?:starmap|galactapedia)\b`)
	galactapedia = regexp.MustCompile(`/galactapedia/article/(\w+)`)
	commLink     = regexp.MustCompile(`/comm-link/(?:[^/]+/)?/?\d+`)
	// Every item of this store answers 404 while the store itself opens, so a
	// 404 does not show that an item is gone.
	subscribersStore = regexp.MustCompile(`(?i)robertsspaceindustries\.com/(?:[a-z]{2}/)?pledge/subscribers-store/`)
)

func rsiProbe(u *url.URL, link string) probe {
	switch m := galactapedia.FindStringSubmatch(u.Path); {
	case m != nil:
		return probe{wikiAPI + "galactapedia/" + m[1], judgeGalactapedia}
	case shellSection.MatchString(u.Path):
		return probe{}
	}
	return probe{link, func(r Response) Verdict {
		if r.Code == http.StatusOK && isCommLink(u) && isCommLinkList(parse(r.Body)) {
			return dead("delisted: opens the list of Comm-Links")
		}
		// RSI answers 404 for what it does not have, so a page that a script
		// builds is still a page.
		return judgePage(u, r, 0)
	}}
}

func judgeGalactapedia(r Response) Verdict {
	switch r.Code {
	case http.StatusOK:
		return Verdict{Status: Live}
	case http.StatusNotFound:
		// The API follows RSI with a delay, so a new article can be missing.
		return unsure("not in the Star Citizen Wiki API")
	}
	return unsure("the Star Citizen Wiki API answers %d", r.Code)
}

func isCommLink(u *url.URL) bool {
	return bareHost(u) == rsiHost && commLink.MatchString(u.Path)
}

// isCommLinkList tells the page that RSI shows, with a 200, in place of a
// Comm-Link it has delisted.
func isCommLinkList(doc *html.Node) bool {
	return strings.HasPrefix(textOf(doc, "title"), "Comm-Link - Roberts Space Industries")
}

// commLinkArticle returns the article of a Comm-Link, or nil. The rest of the
// page is the same menu on every Comm-Link.
func commLinkArticle(doc *html.Node) *html.Node {
	return find(doc, func(n *html.Node) bool {
		for _, a := range n.Attr {
			if a.Key == "id" && a.Val == "post" {
				return true
			}
		}
		return false
	})
}
