package deadlinks

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"regexp"
	"time"

	"golang.org/x/net/html"
)

// Copy is an archived copy whose content was checked.
type Copy struct {
	URL   string `json:"url"`
	Title string `json:"title"`           // For the person who reviews the plan
	Check string `json:"check,omitempty"` // Why that person has to open it
}

// errThrottled means that archive.org asked for fewer requests. Nothing more
// should be sent to it in the same run.
var errThrottled = errors.New("archive.org is limiting requests")

const availability = "https://archive.org/wayback/available"

// minText is how many characters of text a copy needs. Below it, the page only
// held a frame that a script fills.
const minText = 200

var playback = regexp.MustCompile(`^https?://web\.archive\.org/web/(\d{14})(?:id_)?/(.+)$`)

// findCopy looks for a copy of a page on the Wayback Machine that shows the
// page and not an error or an empty frame. It tries the copy closest to the
// day the page was read, then the oldest, then the newest. It returns nil when
// none of them will do, with the reason the last was refused.
func findCopy(ctx context.Context, get Get, link, readOn string) (*Copy, string, error) {
	u, err := url.Parse(link)
	if err != nil {
		return nil, "", err
	}
	var moments []string
	if day, err := time.Parse("2006-01-02", readOn); err == nil {
		moments = append(moments, day.Format("20060102"))
	}
	moments = append(moments, "19960101", "20991231")

	tried := map[string]bool{}
	why := "no copy on the Wayback Machine"
	for _, moment := range moments {
		stamp, err := closest(ctx, get, link, moment)
		if err != nil {
			return nil, "", err
		}
		// An empty answer does not end the search, because its result marks the
		// citation as dead without a copy.
		if stamp == "" || tried[stamp] {
			continue
		}
		tried[stamp] = true
		// id_ asks for the page as it was saved, without the Wayback toolbar.
		res, err := ask(ctx, get, "https://web.archive.org/web/"+stamp+"id_/"+link)
		if err != nil {
			return nil, "", err
		}
		// The Wayback Machine may redirect to a copy from another moment.
		m := playback.FindStringSubmatch(res.Final)
		if m == nil || res.Code != http.StatusOK {
			why = fmt.Sprintf("the copy from %s does not open", stamp)
			continue
		}
		doc := parse(res.Body)
		bad, check := inspect(u, res, doc)
		if bad != "" {
			why = fmt.Sprintf("the copy from %s %s", m[1], bad)
			continue
		}
		return &Copy{URL: "https://web.archive.org/web/" + m[1] + "/" + m[2], Title: textOf(doc, "title"), Check: check}, "", nil
	}
	return nil, why, nil
}

// closest returns the timestamp of the copy closest to a moment, or "".
func closest(ctx context.Context, get Get, link, moment string) (string, error) {
	res, err := ask(ctx, get, availability+"?"+url.Values{"url": {link}, "timestamp": {moment}}.Encode())
	if err != nil {
		return "", err
	}
	if res.Code != http.StatusOK {
		return "", fmt.Errorf("the availability API answers %d", res.Code)
	}
	var answer struct {
		Snapshots struct {
			Closest struct {
				Available bool   `json:"available"`
				Status    string `json:"status"`
				Timestamp string `json:"timestamp"`
			} `json:"closest"`
		} `json:"archived_snapshots"`
	}
	if err := json.Unmarshal([]byte(res.Body), &answer); err != nil {
		return "", fmt.Errorf("decoding the availability API: %w", err)
	}
	c := answer.Snapshots.Closest
	if !c.Available || c.Status != "200" {
		return "", nil
	}
	return c.Timestamp, nil
}

func ask(ctx context.Context, get Get, link string) (Response, error) {
	res, err := get(ctx, link)
	switch {
	case err != nil:
		return res, err
	case res.Code == http.StatusTooManyRequests:
		return res, errThrottled
	case res.Code >= 500:
		// An outage must not pass for a page without a copy.
		return res, fmt.Errorf("archive.org answers %d", res.Code)
	}
	return res, nil
}

// inspect says why a copy will not do, or else what a person has to check.
func inspect(link *url.URL, r Response, doc *html.Node) (bad, check string) {
	if !r.isPage() {
		return "", "it is a file, which was not opened"
	}
	if missingTitle.MatchString(textOf(doc, "title")) {
		return "is an error page", ""
	}
	content := doc
	if isCommLink(link) {
		if isCommLinkList(doc) {
			return "is the list of Comm-Links", ""
		}
		if article := commLinkArticle(doc); article != nil {
			content = article
		} else {
			// Event pages have none, but neither does a copy of the menu alone.
			check = "the article was not found in it"
		}
	}
	if len(words(content)) < minText {
		return "has no text", ""
	}
	return "", check
}
