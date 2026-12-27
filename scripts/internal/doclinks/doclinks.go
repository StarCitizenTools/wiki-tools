// Package doclinks finds relative Markdown links that lead nowhere: a file that
// is not in the repository, or a heading its target does not have.
package doclinks

import (
	"fmt"
	"net/url"
	"path"
	"regexp"
	"sort"
	"strings"
	"unicode"
)

// Problem is one broken link.
type Problem struct {
	File   string
	Line   int
	Link   string
	Reason string
}

func (p Problem) String() string {
	return fmt.Sprintf("%s:%d: %s: %s", p.File, p.Line, p.Link, p.Reason)
}

var (
	// An inline link's or image's destination, allowing one level of
	// parentheses, as in "Terra_(star).md".
	inlineLink = regexp.MustCompile(`\]\(\s*<?((?:[^()\s<>]|\([^()\s]*\))+)>?(?:\s+"[^"]*")?\s*\)`)
	// A reference definition: "[label]: destination".
	refLink = regexp.MustCompile(`(?m)^ {0,3}\[[^\]\n]+\]:[ \t]*<?([^\s<>]+)`)
	scheme  = regexp.MustCompile(`^(?:[A-Za-z][A-Za-z0-9+.-]*:|//)`)
	comment = regexp.MustCompile(`(?s)<!--.*?-->`)
	heading = regexp.MustCompile(`^ {0,3}#{1,6}[ \t]+(.*?)(?:[ \t]+#+)?[ \t]*$`)
	mdLink  = regexp.MustCompile(`!?\[([^\]]*)\]\([^)]*\)`)
	htmlID  = regexp.MustCompile(`<[a-zA-Z][^>]*\s(?:id|name)="([^"]+)"`)
)

// Check reads every .md file in files, the repository's slash-separated paths,
// and returns its broken relative links in file and line order. Existence is
// judged by files rather than the disk, so a link to a gitignored file, or one
// whose case is wrong, fails on every machine and not only in CI.
func Check(files []string, read func(string) ([]byte, error)) ([]Problem, error) {
	known := map[string]bool{".": true}
	docs := map[string]string{}
	var names []string
	for _, f := range files {
		for p := f; p != "." && !known[p]; p = path.Dir(p) {
			known[p] = true
		}
		if path.Ext(f) != ".md" {
			continue
		}
		data, err := read(f)
		if err != nil {
			return nil, err
		}
		docs[f] = strings.ReplaceAll(string(data), "\r\n", "\n")
		names = append(names, f)
	}
	sort.Strings(names)

	anchors := map[string]map[string]bool{}
	var problems []Problem
	for _, f := range names {
		text := blankCode(docs[f])
		var found [][]int
		for _, re := range []*regexp.Regexp{inlineLink, refLink} {
			for _, m := range re.FindAllStringSubmatchIndex(text, -1) {
				found = append(found, m[2:4])
			}
		}
		sort.Slice(found, func(i, j int) bool { return found[i][0] < found[j][0] })
		for _, m := range found {
			link := text[m[0]:m[1]]
			if scheme.MatchString(link) {
				continue
			}
			reason := ""
			target, fragment, err := resolve(f, link)
			switch {
			case err != nil:
				reason = err.Error()
			case !known[target]:
				reason = "no such file in the repository"
			case fragment != "" && path.Ext(target) == ".md":
				if anchors[target] == nil {
					anchors[target] = headingAnchors(docs[target])
				}
				if !anchors[target][fragment] {
					reason = "no such heading in " + target
				}
			}
			if reason != "" {
				line := 1 + strings.Count(text[:m[0]], "\n")
				problems = append(problems, Problem{File: f, Line: line, Link: link, Reason: reason})
			}
		}
	}
	return problems, nil
}

// resolve is the repository path and fragment a link in file leads to. As on
// GitHub, a leading slash means the repository root.
func resolve(file, link string) (target, fragment string, err error) {
	dest, fragment, _ := strings.Cut(link, "#")
	dest, _, _ = strings.Cut(dest, "?")
	if dest, err = url.PathUnescape(dest); err != nil {
		return "", "", err
	}
	if fragment, err = url.PathUnescape(fragment); err != nil {
		return "", "", err
	}
	switch {
	case dest == "":
		target = file
	case strings.HasPrefix(dest, "/"):
		target = path.Clean(strings.TrimLeft(dest, "/"))
	default:
		target = path.Join(path.Dir(file), dest)
	}
	return target, fragment, nil
}

// blankCode replaces fenced blocks, code spans and HTML comments with spaces, so
// that example links in them are not checked and line numbers still hold.
func blankCode(text string) string {
	lines := strings.Split(text, "\n")
	eachLine(lines, func(i int, fenced bool) {
		if fenced {
			lines[i] = strings.Repeat(" ", len(lines[i]))
		}
	})
	text = comment.ReplaceAllStringFunc(strings.Join(lines, "\n"), blank)
	// A code span never crosses a blank line, so an unpaired backtick cannot
	// hide the links of the paragraphs after it.
	paragraphs := strings.Split(text, "\n\n")
	for i, p := range paragraphs {
		paragraphs[i] = blankSpans(p)
	}
	return strings.Join(paragraphs, "\n\n")
}

// blankSpans blanks code spans: a run of backticks up to the next run of the
// same length.
func blankSpans(s string) string {
	var b strings.Builder
	for i := 0; i < len(s); {
		if s[i] != '`' {
			b.WriteByte(s[i])
			i++
			continue
		}
		n := tickRun(s[i:])
		end := -1
		for j := i + n; j < len(s); {
			if s[j] != '`' {
				j++
				continue
			}
			m := tickRun(s[j:])
			if m == n {
				end = j + m
				break
			}
			j += m
		}
		if end < 0 {
			end = i + n
		}
		b.WriteString(blank(s[i:end]))
		i = end
	}
	return b.String()
}

func tickRun(s string) int { return len(s) - len(strings.TrimLeft(s, "`")) }

// blank is s with every byte but its newlines a space.
func blank(s string) string {
	out := []byte(s)
	for i := range out {
		if out[i] != '\n' {
			out[i] = ' '
		}
	}
	return string(out)
}

// eachLine calls fn for every line, saying whether it is part of a fenced block.
func eachLine(lines []string, fn func(i int, fenced bool)) {
	fence := ""
	for i, line := range lines {
		trimmed := strings.TrimSpace(line)
		run := ""
		if strings.HasPrefix(trimmed, "```") || strings.HasPrefix(trimmed, "~~~") {
			run = trimmed[:len(trimmed)-len(strings.TrimLeft(trimmed, trimmed[:1]))]
		}
		switch {
		case fence == "":
			// "```x```" on one line is a code span, not an opening fence.
			if run != "" && !(run[0] == '`' && strings.Contains(trimmed[len(run):], "`")) {
				fence = run
			}
			fn(i, fence != "")
		default:
			if strings.HasPrefix(run, fence) && run == trimmed {
				fence = ""
			}
			fn(i, true)
		}
	}
}

// headingAnchors is the set of fragments a Markdown file answers to on GitHub:
// a slug per heading, numbered from the second of the same slug, and any HTML id.
func headingAnchors(text string) map[string]bool {
	anchors := map[string]bool{}
	seen := map[string]int{}
	lines := strings.Split(text, "\n")
	eachLine(lines, func(i int, fenced bool) {
		if fenced {
			return
		}
		for _, m := range htmlID.FindAllStringSubmatch(lines[i], -1) {
			anchors[m[1]] = true
		}
		m := heading.FindStringSubmatch(lines[i])
		if m == nil {
			return
		}
		s := slug(m[1])
		if n := seen[s]; n > 0 {
			anchors[fmt.Sprintf("%s-%d", s, n)] = true
		} else {
			anchors[s] = true
		}
		seen[s]++
	})
	return anchors
}

// slug is GitHub's anchor for a heading: lower case, spaces as hyphens, and
// every other character but letters, digits, hyphens and underscores dropped.
func slug(h string) string {
	h = strings.ToLower(mdLink.ReplaceAllString(h, "$1"))
	return strings.Map(func(r rune) rune {
		switch {
		case r == ' ':
			return '-'
		case r == '-' || r == '_' || unicode.IsLetter(r) || unicode.IsDigit(r) || unicode.IsMark(r):
			return r
		}
		return -1
	}, h)
}
