// Package deadlinks finds cited web pages that are gone, looks for a copy of
// each on the Wayback Machine, and plans the edits that point citations to it.
package deadlinks

import (
	"cmp"
	"regexp"
	"slices"
	"strings"
)

// Citation is one {{Cite web}} or {{Cite RSI}} in a page's wikitext.
type Citation struct {
	Raw     string // The whole template call
	URL     string // As the template resolves it; empty when it is not a link, or one to leave alone
	Date    string // The access date
	Archive string
	Dead    bool // Already marked with urlstatus=dead
	params  []param
}

type param struct {
	name       string // Empty for a positional parameter
	value      string
	start, end int // The value with its surrounding space, in Raw
}

var (
	// MediaWiki ignores the case of a title's first letter only.
	citeStart = regexp.MustCompile(`\{\{\s*(?:[Tt]emplate:)?[Cc]ite[ _](web|RSI)\s*[|}]`)
	// Template calls in here are text, not citations.
	inert  = regexp.MustCompile(`(?is)<!--.*?-->|<nowiki>.*?</nowiki>|<pre\b.*?</pre>|<syntaxhighlight\b.*?</syntaxhighlight>`)
	scheme = regexp.MustCompile(`^[A-Za-z][A-Za-z0-9+.-]*://`)
)

// ParseCitations returns the web citations in wikitext, in order.
func ParseCitations(text string) []Citation {
	// Blanking keeps every offset valid in the original text.
	masked := inert.ReplaceAllStringFunc(text, func(s string) string { return strings.Repeat(" ", len(s)) })
	var out []Citation
	for _, m := range citeStart.FindAllStringSubmatchIndex(masked, -1) {
		end, pipes := closeTemplate(masked, m[0])
		if end < 0 {
			continue
		}
		c := Citation{Raw: text[m[0]:end]}
		for i, p := range pipes {
			stop := end - 2
			if i+1 < len(pipes) {
				stop = pipes[i+1]
			}
			c.params = append(c.params, readParam(masked[p+1:stop], p+1-m[0]))
		}
		c.URL = resolveURL(cmp.Or(c.get("url", "1"), c.positional()), masked[m[2]:m[3]] == "RSI")
		if subscribersStore.MatchString(c.URL) {
			c.URL = ""
		}
		c.Date = c.get("accessdate", "access-date")
		c.Archive = c.get("archiveurl", "archive-url")
		c.Dead = strings.EqualFold(c.get("urlstatus", "url-status"), "dead")
		out = append(out, c)
	}
	return out
}

// closeTemplate returns the end of the template that starts at start, and the
// pipes that separate its parameters. The end is -1 when it is not closed.
func closeTemplate(s string, start int) (end int, pipes []int) {
	var open []string
	for i := start; i < len(s); {
		two := s[i:min(i+2, len(s))]
		switch {
		case two == "{{" || two == "[[":
			open = append(open, two)
			i += 2
		case two == "}}" && open[len(open)-1] == "{{":
			open = open[:len(open)-1]
			i += 2
			if len(open) == 0 {
				return i, pipes
			}
		case two == "]]" && open[len(open)-1] == "[[":
			open = open[:len(open)-1]
			i += 2
		default:
			if s[i] == '|' && len(open) == 1 {
				pipes = append(pipes, i)
			}
			i++
		}
	}
	return -1, nil
}

func readParam(s string, offset int) param {
	name, value, named := strings.Cut(s, "=")
	if !named {
		return param{value: strings.TrimSpace(s), start: offset, end: offset + len(s)}
	}
	return param{
		name:  strings.TrimSpace(name),
		value: strings.TrimSpace(value),
		start: offset + len(name) + 1,
		end:   offset + len(s),
	}
}

// find returns the parameter that gives name its value: the last one wins.
func (c Citation) find(name string) *param {
	for i := len(c.params) - 1; i >= 0; i-- {
		if c.params[i].name == name {
			return &c.params[i]
		}
	}
	return nil
}

// get reads a parameter as the template does: a blank value counts as absent.
func (c Citation) get(name, alias string) string {
	for _, n := range []string{name, alias} {
		if p := c.find(n); p != nil && p.value != "" {
			return p.value
		}
	}
	return ""
}

// positional returns the first parameter without a name.
func (c Citation) positional() string {
	for _, p := range c.params {
		if p.name == "" {
			return p.value
		}
	}
	return ""
}

// resolveURL turns a link parameter into the address the citation leads to,
// following Module:CiteWeb/RSI for {{Cite RSI}}. It returns "" for text that is
// not a link, such as one built by another template.
func resolveURL(value string, rsi bool) string {
	value = strings.ReplaceAll(value, "&amp;", "&")
	if rsi {
		value = strings.TrimLeft(value, "/")
		if i := strings.IndexAny(value, " \t\n"); i >= 0 {
			value = value[:i]
		}
		if value != "" && !scheme.MatchString(value) && !strings.Contains(strings.ToLower(value), rsiHost) {
			value = "https://" + rsiHost + "/" + value
		}
	}
	if value == "" || strings.ContainsAny(value, "{}<>[]| \t\n") {
		return ""
	}
	if !scheme.MatchString(value) {
		value = "https://" + value
	}
	host, _, _ := strings.Cut(strings.SplitN(value, "://", 2)[1], "/")
	if !strings.HasPrefix(strings.ToLower(value), "http") || !strings.Contains(host, ".") {
		return ""
	}
	return value
}

// MarkDead returns the citation with urlstatus=dead and, unless it is empty,
// the link to the archived copy. Nothing else in it changes.
func (c Citation) MarkDead(archive string) string {
	type fill struct {
		at    *param
		value string
	}
	var fills []fill
	var added string
	set := func(value, name, alias string) {
		for _, n := range []string{name, alias} {
			// Filling a blank parameter avoids giving it twice.
			if p := c.find(n); p != nil {
				fills = append(fills, fill{p, value})
				return
			}
		}
		added += "|" + name + "=" + value
	}
	if archive != "" {
		set(escape(archive), "archiveurl", "archive-url")
	}
	set("dead", "urlstatus", "url-status")

	raw := c.Raw
	body := strings.TrimRight(raw[:len(raw)-2], " \t\n")
	raw = body + added + raw[len(body):]
	// The last one first, so that the offsets of the others hold.
	slices.SortFunc(fills, func(a, b fill) int { return b.at.start - a.at.start })
	for _, f := range fills {
		raw = raw[:f.at.start] + withSpaceOf(c.Raw[f.at.start:f.at.end], f.value) + raw[f.at.end:]
	}
	return raw
}

// withSpaceOf puts value in place of the text in old, and keeps the line break
// of a citation that has one parameter on each line.
func withSpaceOf(old, value string) string {
	if strings.TrimSpace(old) == "" {
		if i := strings.IndexByte(old, '\n'); i >= 0 {
			return old[:i] + value + old[i:]
		}
		return value
	}
	lead := old[:len(old)-len(strings.TrimLeft(old, " \t\n"))]
	return lead + value + old[len(strings.TrimRight(old, " \t\n")):]
}

// escape encodes what would end a template parameter or an external link.
func escape(link string) string {
	return strings.NewReplacer("|", "%7C", "{", "%7B", "}", "%7D", "[", "%5B", "]", "%5D",
		"<", "%3C", ">", "%3E", `"`, "%22", " ", "%20").Replace(link)
}
