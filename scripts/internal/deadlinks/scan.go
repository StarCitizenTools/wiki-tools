package deadlinks

import (
	"context"
	"fmt"
	"maps"
	"net/url"
	"slices"
	"strings"

	"github.com/StarCitizenTools/wiki-tools/scripts/internal/mediawiki"
)

// Page is a wiki page that cites the web.
type Page struct {
	Title     string
	RevID     int64
	Text      string
	Citations []Citation
}

type revisionPage struct {
	Title     string `json:"title"`
	Revisions []struct {
		RevID int64 `json:"revid"`
		Slots struct {
			Main struct {
				Content string `json:"content"`
			} `json:"main"`
		} `json:"slots"`
	} `json:"revisions"`
}

// Scan reads every page in the namespaces ("0|3016") that uses a web citation
// template.
func Scan(ctx context.Context, client *mediawiki.Client, namespaces string) ([]Page, error) {
	seen := map[string]bool{}
	for _, template := range []string{"Template:Cite web", "Template:Cite RSI"} {
		next := ""
		for {
			form := url.Values{
				"action": {"query"}, "list": {"embeddedin"}, "eititle": {template},
				"einamespace": {namespaces}, "eilimit": {"500"},
				"format": {"json"}, "formatversion": {"2"},
			}
			if next != "" {
				form.Set("eicontinue", next)
			}
			var res struct {
				mediawiki.Response
				Continue struct {
					Next string `json:"eicontinue"`
				} `json:"continue"`
				Query struct {
					EmbeddedIn []struct {
						Title string `json:"title"`
					} `json:"embeddedin"`
				} `json:"query"`
			}
			if err := client.Request(ctx, form, &res); err != nil {
				return nil, fmt.Errorf("listing the pages that use %s: %w", template, err)
			}
			for _, p := range res.Query.EmbeddedIn {
				seen[p.Title] = true
			}
			if next = res.Continue.Next; next == "" {
				break
			}
		}
	}

	titles := slices.Sorted(maps.Keys(seen))
	var pages []Page
	for batch := range slices.Chunk(titles, 50) {
		got, err := read(ctx, client, batch)
		if err != nil {
			return nil, err
		}
		pages = append(pages, got...)
	}
	return pages, nil
}

func read(ctx context.Context, client *mediawiki.Client, titles []string) ([]Page, error) {
	form := url.Values{
		"action": {"query"}, "prop": {"revisions"}, "rvprop": {"ids|content"}, "rvslots": {"main"},
		"titles": {strings.Join(titles, "|")}, "format": {"json"}, "formatversion": {"2"},
	}
	byTitle := map[string]Page{}
	for {
		// A batch over the size limit of an answer comes in parts.
		var res struct {
			mediawiki.Response
			Continue map[string]string `json:"continue"`
			Query    struct {
				Pages []revisionPage `json:"pages"`
			} `json:"query"`
		}
		if err := client.Request(ctx, form, &res); err != nil {
			return nil, fmt.Errorf("reading pages: %w", err)
		}
		for _, p := range res.Query.Pages {
			if len(p.Revisions) == 0 {
				continue
			}
			text := p.Revisions[0].Slots.Main.Content
			byTitle[p.Title] = Page{Title: p.Title, RevID: p.Revisions[0].RevID, Text: text, Citations: ParseCitations(text)}
		}
		if len(res.Continue) == 0 {
			break
		}
		for k, v := range res.Continue {
			form.Set(k, v)
		}
	}
	out := make([]Page, 0, len(titles))
	for _, t := range titles {
		p, ok := byTitle[t]
		if !ok {
			return nil, fmt.Errorf("the wiki did not give the page %q", t)
		}
		out = append(out, p)
	}
	return out, nil
}
