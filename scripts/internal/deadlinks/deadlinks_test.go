package deadlinks

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/url"
	"strings"
	"testing"
	"time"
)

func TestParseCitations(t *testing.T) {
	text := `A<ref>{{Cite RSI|url=comm-link/transmission/1-A label|text=[[X|Y]]|accessdate=2024-03-18}}</ref>
<!-- {{Cite web|url=https://hidden.example/a}} --><nowiki>{{Cite web|url=https://hidden.example/b}}</nowiki>
{{cite web|https://a.example/x?b={{c|d}}|archive-url=https://web.archive.org/web/20200101000000/https://a.example}}
{{Cite web|1=a.example/one|url-status=Dead}} {{Cite web|url=|title=T}} {{Cite website|url=https://no.example}}
{{Cite web|url=https://a.example/?x=1&amp;y=2}} {{Cite web|url=https://open.example`
	got := ParseCitations(text)
	want := []string{
		"https://robertsspaceindustries.com/comm-link/transmission/1-A", "", "https://a.example/one", "",
		"https://a.example/?x=1&y=2",
	}
	if len(got) != len(want) {
		t.Fatalf("got %d citations, want %d: %+v", len(got), len(want), got)
	}
	for i, c := range got {
		if c.URL != want[i] {
			t.Errorf("citation %d: url %q, want %q", i, c.URL, want[i])
		}
	}
	if got[0].Date != "2024-03-18" || !strings.HasSuffix(got[0].Raw, "2024-03-18}}") {
		t.Errorf("first citation: %+v", got[0])
	}
	if got[1].Archive == "" || !got[2].Dead {
		t.Errorf("aliases were not read: %+v", got[1:3])
	}
}

func TestSubscribersStoreIsLeftAlone(t *testing.T) {
	const pledge = "https://robertsspaceindustries.com/en/pledge/"
	got := ParseCitations("{{Cite RSI|url=" + pledge + "Subscribers-Store/A}}{{Cite RSI|url=pledge/Subscribers-Store/A}}{{Cite RSI|url=" + pledge + "Gear/A}}")
	if len(got) != 3 || got[0].URL != "" || got[1].URL != "" || got[2].URL != pledge+"Gear/A" {
		t.Errorf("got %+v", got)
	}
}

func TestMarkDead(t *testing.T) {
	const copied = "https://web.archive.org/web/20240101000000/https://a.example/a"
	for _, c := range []struct{ name, raw, archive, want string }{
		{"new", "{{Cite web|url=https://a.example/a}}", copied, "{{Cite web|url=https://a.example/a|archiveurl=" + copied + "|urlstatus=dead}}"},
		{"no copy", "{{Cite web|url=https://a.example/a}}", "", "{{Cite web|url=https://a.example/a|urlstatus=dead}}"},
		{"blank", "{{Cite web|url=https://a.example/a|archiveurl=|title=T}}", copied, "{{Cite web|url=https://a.example/a|archiveurl=" + copied + "|title=T|urlstatus=dead}}"},
		{"status before archive", "{{Cite web|url-status=live|archive-url= |url=https://a.example/a}}", copied, "{{Cite web|url-status=dead|archive-url=" + copied + "|url=https://a.example/a}}"},
		{"lines", "{{Cite web\n| url = https://a.example/a\n| archiveurl =\n| title = T\n}}", copied, "{{Cite web\n| url = https://a.example/a\n| archiveurl =" + copied + "\n| title = T|urlstatus=dead\n}}"},
		{"unsafe", "{{Cite web|url=https://a.example/a}}", "https://web.archive.org/web/1/https://a.example/a|b]", "{{Cite web|url=https://a.example/a|archiveurl=https://web.archive.org/web/1/https://a.example/a%7Cb%5D|urlstatus=dead}}"},
	} {
		cites := ParseCitations(c.raw)
		if len(cites) != 1 {
			t.Fatalf("%s: %d citations", c.name, len(cites))
		}
		if got := cites[0].MarkDead(c.archive); got != c.want {
			t.Errorf("%s:\n got %s\nwant %s", c.name, got, c.want)
		}
	}
}

const list = "<title>Comm-Link - Roberts Space Industries | Follow the development</title>"

func TestCheck(t *testing.T) {
	const rsi = "https://robertsspaceindustries.com/"
	const oembed = "youtube.com/oembed?format=json&url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3Dn1Fjctpk2qU"
	page := func(code int, body string) Response {
		return Response{Code: code, Type: "text/html; charset=utf-8", Body: body + "<p>" + strings.Repeat("word ", 20)}
	}
	for _, c := range []struct {
		link   string
		asked  string // Part of the address that is requested
		answer Response
		want   Status
	}{
		{rsi + "pledge/Gear/X", "pledge/Gear/X", page(404, ""), Dead},
		{rsi + "pledge/Gear/X", "pledge/Gear/X", page(200, "<title>X</title>"), Live},
		{rsi + "comm-link/transmission/14399-A", "14399", page(200, list), Dead},
		{rsi + "comm-link//14399-A", "14399", page(200, list), Dead},
		{rsi + "comm-link?channel=x", "channel", page(200, list), Live},
		{rsi + "en/comm-link/transmission/14399-A", "14399", page(200, "<title>A - Roberts Space Industries</title>"), Live},
		{rsi + "galactapedia/article/RAdk7jx5Kv-a", wikiAPI + "galactapedia/RAdk7jx5Kv", page(200, "{}"), Live},
		{rsi + "galactapedia/article/ZZZ-a", wikiAPI, page(404, "{}"), Unsure},
		{rsi + "starmap?camera=60,0,0,0,0", "", Response{}, Unsure},
		{rsi + "starmap?location=SOL&camera=60,0", starmapAPI + "star-systems/SOL", Response{Code: 200, Body: `{"success":1,"data":{"resultset":[{"code":"SOL"}]}}`}, Live},
		{rsi + "en/starmap?location=SOL.PLANETS.EARTH&system=SOL", starmapAPI + "celestial-objects/SOL.PLANETS.EARTH", Response{Code: 200, Body: `{"success":1,"data":{"resultset":[{}]}}`}, Live},
		{rsi + "starmap?location=SOL.PLANET.EARTH", starmapAPI, Response{Code: 200, Body: `{"success":1,"data":{"resultset":[]}}`}, Unsure},
		{rsi + "starmap?location=SOL", starmapAPI, Response{Code: 200, Body: `{"success":0,"data":null}`}, Unsure},
		{rsi + "starmap?location=SOL", starmapAPI, page(404, ""), Unsure},
		{"https://x.com/a/status/1", "", Response{}, Unsure},
		{"https://youtu.be/n1Fjctpk2qU?t=5", oembed, page(404, ""), Dead},
		{"https://www.youtube.com/watch?v=n1Fjctpk2qU", oembed, page(401, ""), Unsure},
		{"https://m.youtube.com/watch?v=n1Fjctpk2qU", oembed, page(404, ""), Dead},
		{"https://www.youtube.com/embed/n1Fjctpk2qU", oembed, page(200, ""), Live},
		{"https://www.youtube.com/embed/videoseries?list=PL1", "videoseries", page(200, ""), Live},
		{"https://mobile.twitter.com/a/status/1", "", Response{}, Unsure},
		{"https://www.reddit.com/r/a/comments/b", "", Response{}, Unsure},
		{rsi + "contest/a", "contest", Response{Code: 200, Final: rsi + "en/"}, Unsure},
		{rsi + "en", "en", Response{Code: 200, Final: rsi + "en/"}, Live},
		{"https://app.example/a", "app.example", Response{Code: 200, Type: "text/html", Body: "<title>App</title><body>App</body>"}, Unsure},
		{"https://app.example/a.pdf", "app.example", Response{Code: 200, Type: "application/pdf", Body: "%PDF"}, Live},
		{"https://www.youtube.com/@channel", "@channel", page(200, ""), Live},
		{"https://a.example/a", "a.example", page(403, ""), Unsure},
		{"https://a.example/a", "a.example", page(503, ""), Unsure},
		{"https://a.example/a", "a.example", page(410, ""), Dead},
		{"https://a.example/a", "a.example", Response{Code: 200, Final: "https://a.example/"}, Unsure},
		{"https://a.example/a", "a.example", page(200, "<title>Page not found | A</title>"), Unsure},
	} {
		asked := ""
		got := check(context.Background(), func(_ context.Context, link string) (Response, error) {
			asked = link
			if c.answer.Final == "" {
				c.answer.Final = link
			}
			return c.answer, nil
		}, c.link)
		if got.Status != c.want || !strings.Contains(asked, c.asked) || (c.asked == "") != (asked == "") {
			t.Errorf("%s (%d): %+v after asking %q, want %s", c.link, c.answer.Code, got, asked, c.want)
		}
	}
	for err, want := range map[error]Status{
		&net.DNSError{IsNotFound: true}: Dead,
		&net.DNSError{IsTimeout: true}:  Unsure,
	} {
		got := check(context.Background(), func(context.Context, string) (Response, error) { return Response{}, err }, "https://a.example/a")
		if got.Status != want {
			t.Errorf("%v: %+v, want %s", err, got, want)
		}
	}
}

// archive answers like the Wayback Machine: near maps a requested moment to
// the closest copy, and copies holds the page of each.
func archive(near, copies map[string]string) (Get, *int) {
	asked := 0
	return func(_ context.Context, link string) (Response, error) {
		asked++
		if strings.HasPrefix(link, availability) {
			for moment, stamp := range near {
				if strings.Contains(link, "timestamp="+moment) {
					return Response{Code: 200, Body: `{"archived_snapshots":{"closest":{"available":true,"status":"200","timestamp":"` + stamp + `"}}}`}, nil
				}
			}
			return Response{Code: 200, Body: `{"archived_snapshots":{}}`}, nil
		}
		for stamp, body := range copies {
			if strings.Contains(link, "/web/"+stamp+"id_/") {
				return Response{Code: 200, Final: link, Type: "text/html", Body: body}, nil
			}
		}
		return Response{Code: 404, Final: link}, nil
	}, &asked
}

func TestFindCopySkipsCopiesWithoutTheArticle(t *testing.T) {
	const link = "https://robertsspaceindustries.com/comm-link/transmission/1-A"
	menu := strings.Repeat("menu ", 100)
	article := "<title>A - Roberts Space Industries</title>" + menu + `<div id="post">` + strings.Repeat("word ", 60) + "</div>"
	get, _ := archive(
		map[string]string{"20240318": "20240320000000", "1996": "20180101000000", "2099": "20260101000000"},
		map[string]string{
			"20240320000000": list + menu,
			"20180101000000": "<title>A - Roberts Space Industries</title>" + menu + `<div id="post"></div>`,
			"20260101000000": article,
		})
	found, why, err := findCopy(context.Background(), get, link, "2024-03-18")
	if err != nil || found == nil {
		t.Fatalf("found %v (%s), %v", found, why, err)
	}
	if found.URL != "https://web.archive.org/web/20260101000000/"+link || found.Title != "A - Roberts Space Industries" {
		t.Errorf("found %+v", found)
	}
}

func TestFindCopyWithoutAny(t *testing.T) {
	get, asked := archive(nil, nil)
	found, why, err := findCopy(context.Background(), get, "https://a.example/a", "")
	if found != nil || why != "no copy on the Wayback Machine" || err != nil || *asked != 2 {
		t.Errorf("found %v (%s), %v after %d requests", found, why, err, *asked)
	}
}

// A failure of archive.org must not pass for a page without a copy.
func TestFindCopyReportsAnOutage(t *testing.T) {
	near, _ := archive(map[string]string{"1996": "20180101000000"}, nil)
	for code, want := range map[int]string{429: errThrottled.Error(), 503: "archive.org answers 503"} {
		for _, down := range []string{"archive.org/wayback", "web.archive.org"} {
			get := func(ctx context.Context, link string) (Response, error) {
				if strings.Contains(link, down) {
					return Response{Code: code}, nil
				}
				return near(ctx, link)
			}
			if _, _, err := findCopy(context.Background(), get, "https://a.example/a", ""); err == nil || err.Error() != want {
				t.Errorf("%s answers %d: %v", down, code, err)
			}
		}
	}
}

func TestFindCopyTriesTheNextMoment(t *testing.T) {
	const link = "https://robertsspaceindustries.com/comm-link/transmission/1-A"
	get, _ := archive(map[string]string{"1996": "20180101000000"},
		map[string]string{"20180101000000": "<title>A</title>" + strings.Repeat("word ", 60)})
	found, why, err := findCopy(context.Background(), get, link, "2024-03-18")
	if err != nil || found == nil {
		t.Fatalf("found %v (%s), %v", found, why, err)
	}
	if found.Check == "" {
		t.Error("nobody is told that the copy has no article element")
	}
}

func TestChooseRetriesAfterAFailure(t *testing.T) {
	const gap, recheck = 24 * time.Hour, 30 * 24 * time.Hour
	start := time.Date(2027, 1, 1, 0, 0, 0, 0, time.UTC)
	text := "{{Cite web|url=https://a.example/down}}{{Cite web|url=https://a.example/blocked}}"
	pages := []Page{{Title: "P", Text: text, Citations: ParseCitations(text)}}
	state := State{}
	for name, code := range map[string]int{"down": 503, "blocked": 403} {
		link := "https://a.example/" + name
		state.Note(link, check(context.Background(), func(context.Context, string) (Response, error) {
			return Response{Code: code}, nil
		}, link), start)
	}
	if got := Choose(pages, state, start.Add(gap), gap, recheck); len(got) != 1 || got[0] != "https://a.example/down" {
		t.Errorf("checked again the next day: %v", got)
	}
}

func TestWantedSearchesForEachAccessDate(t *testing.T) {
	const gap, recheck = time.Duration(0), 30 * 24 * time.Hour
	now := time.Date(2027, 1, 1, 0, 0, 0, 0, time.UTC)
	text := "{{Cite web|url=https://a.example/a|accessdate=2015-01-01}}{{Cite web|url=https://a.example/a|accessdate=2024-01-01}}"
	pages := []Page{{Title: "P", Text: text, Citations: ParseCitations(text)}}
	state := State{}
	state.Note("https://a.example/a", Verdict{Status: Dead}, now)
	wants := Wanted(pages, state, now, gap, recheck)
	if len(wants) != 2 {
		t.Fatalf("wanted %v", wants)
	}
	for _, w := range wants {
		state.NoteCopy(w, &Copy{URL: "https://web.archive.org/web/" + w.ReadOn[:4] + "/a"}, "", now)
	}
	for _, e := range Build(pages, state, now, gap).Pages[0].Edits {
		year := e.Find[strings.Index(e.Find, "accessdate=")+11:][:4]
		if !strings.Contains(e.ReplaceWith, "/web/"+year+"/") {
			t.Errorf("wrong copy in %s", e.ReplaceWith)
		}
	}
}

func TestChooseAndBuild(t *testing.T) {
	const gap, recheck = 24 * time.Hour, 30 * 24 * time.Hour
	start := time.Date(2027, 1, 1, 0, 0, 0, 0, time.UTC)
	cite := func(name, more string) string { return "{{Cite web|url=https://a.example/" + name + more + "}}" }
	text := cite("dead", "") + cite("blocked", "") + cite("live", "") + cite("twice", "|title=T") + cite("twice", "|title=T") +
		cite("archived", "|archiveurl=https://web.archive.org/web/20200101000000/x") + cite("done", "|archiveurl=https://b.example|urlstatus=dead")
	pages := []Page{{Title: "P", RevID: 7, Text: text, Citations: ParseCitations(text)}}
	link := func(name string) string { return "https://a.example/" + name }

	state := State{}
	if got := Choose(pages, state, start, gap, recheck); len(got) != 5 {
		t.Fatalf("first run checks %v", got)
	}
	for name, status := range map[string]Status{"dead": Dead, "twice": Dead, "archived": Dead, "blocked": Unsure, "live": Live} {
		state.Note(link(name), Verdict{Status: status, Reason: "r"}, start)
	}
	if plan := Build(pages, state, start, gap); len(plan.Pages) != 0 || len(plan.Waiting) != 3 || len(plan.Review) != 1 {
		t.Errorf("one check is enough for an edit: %+v", plan)
	}
	if got := Choose(pages, state, start.Add(time.Hour), gap, recheck); len(got) != 0 {
		t.Errorf("checked again too early: %v", got)
	}

	later := start.Add(gap)
	again := Choose(pages, state, later, gap, recheck)
	if len(again) != 3 {
		t.Errorf("second run checks %v", again)
	}
	for _, l := range again {
		state.Note(l, Verdict{Status: Dead, Reason: "r"}, later)
	}
	wanted := Wanted(pages, state, later, gap, recheck)
	if len(wanted) != 2 || wanted[0].Link != link("dead") {
		t.Errorf("searches for %v", wanted)
	}
	if plan := Build(pages, state, later, gap); len(plan.Pages) != 1 || len(plan.Pages[0].Edits) != 1 {
		t.Errorf("only the citation that has a copy can be marked before the search: %+v", plan.Pages)
	}
	state.NoteCopy(Want{Link: link("dead")}, &Copy{URL: "https://web.archive.org/web/20240101000000/" + link("dead")}, "", later)
	state.NoteCopy(Want{Link: link("twice")}, nil, "none", later)
	plan := Build(pages, state, later, gap)
	if len(plan.Pages) != 1 || plan.Pages[0].LatestID != 7 || len(plan.Pages[0].Edits) != 2 || len(plan.Review) != 2 {
		t.Fatalf("plan: %+v", plan)
	}
	edits := plan.Pages[0].Edits
	if !strings.Contains(edits[0].ReplaceWith, "|archiveurl=https://web.archive.org/web/20240101000000/") {
		t.Errorf("no copy in %s", edits[0].ReplaceWith)
	}
	if want := cite("archived", "|archiveurl=https://web.archive.org/web/20200101000000/x|urlstatus=dead"); edits[1].ReplaceWith != want {
		t.Errorf("got %s, want %s", edits[1].ReplaceWith, want)
	}

	state.Note(link("dead"), Verdict{Status: Live}, later.Add(gap))
	if state[link("dead")].DeadSince != nil {
		t.Error("a link that works again still counts as dead")
	}
}

func TestVideoID(t *testing.T) {
	for link, want := range map[string]string{
		"http://youtu.be/n1Fjctpk2qU?si=abc":                                       "n1Fjctpk2qU",
		"https://youtu.be/n1Fjctpk2qU&t=45":                                        "n1Fjctpk2qU",
		"https://m.youtube.com/watch?app=desktop&v=n1Fjctpk2qU&list=PL1":           "n1Fjctpk2qU",
		"https://www.youtube.com/live/n1Fjctpk2qU?t=1h2m3s":                        "n1Fjctpk2qU",
		"https://www.youtube.com/embed/n1Fjctpk2qU":                                "n1Fjctpk2qU",
		"https://www.youtube.com/embed/videoseries?list=PL1":                       "",
		"https://www.youtube.com/embed/live_stream?channel=UC1":                    "",
		"https://www.youtube.com/playlist?list=PL1":                                "",
		"https://www.youtube.com/redirect?q=https%3A%2F%2Fa.example&v=n1Fjctpk2qU": "",
		"https://youtu.be/":                     "",
		"https://a.example/watch?v=n1Fjctpk2qU": "",
	} {
		u, err := url.Parse(link)
		if err != nil {
			t.Fatal(err)
		}
		if got := videoID(u); got != want {
			t.Errorf("%s: %q, want %q", link, got, want)
		}
	}
}

func newRunner(get Get) *Runner {
	return &Runner{State: State{}, Get: get, Save: func() error { return nil }, Progress: func(string, ...any) {}}
}

func TestRunnerLeavesASiteThatFails(t *testing.T) {
	var links []string
	for i := range 10 {
		links = append(links, fmt.Sprintf("https://www.a.example/%d", i), fmt.Sprintf("https://a.example/%d", i))
	}
	for name, c := range map[string]struct {
		answer Response
		err    error
		want   int
	}{
		"429":     {answer: Response{Code: 429}, want: 1},
		"503":     {answer: Response{Code: 503}, want: maxFailures},
		"timeout": {err: errors.New("timeout"), want: maxFailures},
		"403":     {answer: Response{Code: 403}, want: 20},
	} {
		asked := 0
		r := newRunner(func(context.Context, string) (Response, error) { asked++; return c.answer, c.err })
		r.Check(context.Background(), links, 100)
		if asked != c.want || len(r.State) != c.want {
			t.Errorf("%s: %d requests and %d results, want %d", name, asked, len(r.State), c.want)
		}
	}
}

func TestRunnerLimitCountsRequests(t *testing.T) {
	asked := 0
	r := newRunner(func(context.Context, string) (Response, error) { asked++; return Response{Code: 404}, nil })
	r.Check(context.Background(), []string{"https://x.com/a", "https://x.com/b", "https://a.example/1", "https://a.example/2"}, 1)
	if asked != 1 || len(r.State) != 3 {
		t.Errorf("%d requests and %d results", asked, len(r.State))
	}
}

func TestRunnerStopsSearchingWhenTheArchiveFails(t *testing.T) {
	wants := []Want{{"https://a.example/1", ""}, {"https://a.example/2", ""}, {"https://a.example/3", ""}, {"https://a.example/4", ""}}
	for code, want := range map[int]int{429: 1, 503: maxFailures} {
		asked := 0
		r := newRunner(func(context.Context, string) (Response, error) { asked++; return Response{Code: code}, nil })
		r.Search(context.Background(), wants)
		if asked != want || len(r.State) != 0 {
			t.Errorf("%d: %d requests and %d results", code, asked, len(r.State))
		}
	}
}

func TestRunnerAsksOnceForEachLink(t *testing.T) {
	get, asked := archive(nil, nil)
	r := newRunner(get)
	r.Search(context.Background(), []Want{{"https://a.example/1", "2015-01-01"}, {"https://a.example/1", "2016-01-01"}})
	// A moment for each date, and the oldest and newest once.
	if *asked != 4 || len(r.State["https://a.example/1"].Searches) != 2 {
		t.Errorf("%d requests: %+v", *asked, r.State)
	}
}
