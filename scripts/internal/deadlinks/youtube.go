package deadlinks

import (
	"net/http"
	"net/url"
	"regexp"
	"strings"
)

var (
	videoName = regexp.MustCompile(`^[\w-]+`)
	// players are the first path segments that a video ID follows.
	players = map[string]bool{"embed": true, "live": true, "shorts": true, "v": true}
	// notVideos can follow /embed/ too, and have the length of an ID.
	notVideos = map[string]bool{"videoseries": true, "live_stream": true}
)

// videoID returns the YouTube video that a link leads to, or "". It follows
// getVideoId in Module:CiteWeb/YouTube.
func videoID(u *url.URL) string {
	path := strings.Split(strings.Trim(u.Path, "/"), "/")
	id := ""
	switch {
	case bareHost(u) == "youtu.be":
		id = path[0]
	case !onSite(u, "youtube.com"):
	case players[path[0]] && len(path) > 1:
		id = path[1]
	case path[0] == "watch":
		id = u.Query().Get("v")
	}
	// Some links have `&` in place of the first `?`.
	id = videoName.FindString(id)
	if len(id) != 11 || notVideos[id] {
		return ""
	}
	return id
}

// videoProbe asks the oEmbed service, because the page of a removed video
// answers 200. The service does not know the /embed/ form of a link.
func videoProbe(id string) probe {
	watch := "https://www.youtube.com/watch?v=" + id
	return probe{"https://www.youtube.com/oembed?format=json&url=" + url.QueryEscape(watch), func(r Response) Verdict {
		switch r.Code {
		case http.StatusOK:
			return Verdict{Status: Live}
		case http.StatusNotFound:
			return dead("YouTube has no such video")
		}
		// 401 and 403 are private videos, but also ones that forbid embedding.
		return unsure("YouTube answers %d", r.Code)
	}}
}
