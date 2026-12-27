package doclinks

import (
	"fmt"
	"strings"
	"testing"
)

func check(t *testing.T, docs map[string]string) []string {
	t.Helper()
	var files []string
	for f := range docs {
		files = append(files, f)
	}
	problems, err := Check(files, func(f string) ([]byte, error) { return []byte(docs[f]), nil })
	if err != nil {
		t.Fatal(err)
	}
	var got []string
	for _, p := range problems {
		got = append(got, p.String())
	}
	return got
}

func TestCheckAcceptsLinksThatResolve(t *testing.T) {
	got := check(t, map[string]string{
		"README.md": strings.Join([]string{
			"# Repo",
			"[file](docs/a.md), [directory](docs), [slash](docs/), [root](/docs/a.md)",
			"[heading](docs/a.md#the-apis-text), [again](docs/a.md#twice-1), [here](#repo)",
			"[`code`](docs/a.md), [escaped](docs/Data%20table.md), [titled](docs/a.md \"A title\")",
			"[parens](docs/Terra_(star).md), [id](docs/a.md#custom), [line](docs/x.go#L3)",
			"[web](https://example.org/missing), [mail](mailto:a@example.org)",
			"[ref][r]",
			"",
			"[r]: docs/a.md",
		}, "\n"),
		"docs/a.md":            "# A\n\n## The API's `text`\n\n## Twice\n\n## Twice\n\n<a id=\"custom\"></a>\n[up](../README.md)\n",
		"docs/Data table.md":   "",
		"docs/Terra_(star).md": "",
		"docs/x.go":            "",
	})
	if len(got) != 0 {
		t.Errorf("unexpected problems:\n%s", strings.Join(got, "\n"))
	}
}

func TestCheckReportsBrokenLinks(t *testing.T) {
	got := check(t, map[string]string{
		"docs/a.md": "# A\n\n[gone](gone.md)\n[case](A.md) and [up](../../x.md)\n\n[heading](#b)\n\n[r]: nope.md\n",
	})
	want := []string{
		"docs/a.md:3: gone.md: no such file in the repository",
		"docs/a.md:4: A.md: no such file in the repository",
		"docs/a.md:4: ../../x.md: no such file in the repository",
		"docs/a.md:6: #b: no such heading in docs/a.md",
		"docs/a.md:8: nope.md: no such file in the repository",
	}
	if strings.Join(got, "\n") != strings.Join(want, "\n") {
		t.Errorf("problems:\n%s\nwant:\n%s", strings.Join(got, "\n"), strings.Join(want, "\n"))
	}
}

func TestCheckIgnoresExamples(t *testing.T) {
	got := check(t, map[string]string{
		"a.md": "`[x](one.md)` and ``[y](two.md) ` ``\n\n```md\n[z](three.md)\n# Not a heading\n```\n\n<!-- [c](four.md) -->\n\n" +
			"A stray ` here.\n\n[real](five.md) `code`\n[fenced heading](#not-a-heading)\n",
	})
	want := []string{
		"a.md:12: five.md: no such file in the repository",
		"a.md:13: #not-a-heading: no such heading in a.md",
	}
	if strings.Join(got, "\n") != strings.Join(want, "\n") {
		t.Errorf("problems:\n%s\nwant:\n%s", strings.Join(got, "\n"), strings.Join(want, "\n"))
	}
}

func TestCheckReturnsReadErrors(t *testing.T) {
	_, err := Check([]string{"a.md"}, func(string) ([]byte, error) { return nil, fmt.Errorf("unreadable") })
	if err == nil {
		t.Fatal("expected the read error")
	}
}
