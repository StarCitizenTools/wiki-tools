package docindex

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func writeFile(t *testing.T, path, content string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func fixture(t *testing.T) string {
	t.Helper()
	root := t.TempDir()
	writeFile(t, filepath.Join(root, "module", "Entity", "README.md"),
		"# Module:Entity\n\nRenders the [entity](https://example.org/x) infobox. Second sentence.\n")
	writeFile(t, filepath.Join(root, "module", "Entity", "Location", "README.md"),
		"# Module:Entity/Location\n\n**Kind** for systems, e.g. Stanton, with a `|` pipe. More.\n")
	writeFile(t, filepath.Join(root, "module", "Entity", "Facet", "Armor.lua"), "return {}\n")
	writeFile(t, filepath.Join(root, "template", "Data table", "README.md"),
		"# Template:Data table\n\n<!-- a comment -->\n\nBrowse table for a category.\n")
	writeFile(t, filepath.Join(root, "mediawiki", "README.md"), "# MediaWiki namespace: gadgets\n\nNot a page.\n")
	writeFile(t, filepath.Join(root, "mediawiki", "Gadgets-definition.wikitext"),
		"== browsing ==\n* blame[ResourceLoader|package]|blame.js\n* unmirrored [ResourceLoader]|unmirrored.js\n")
	writeFile(t, filepath.Join(root, "mediawiki", "blame", "README.md"),
		"# Gadget-blame\n\nGit blame for articles.\n\n```text\n* blame[ResourceLoader|package]|blame.js\n```\n")
	writeFile(t, filepath.Join(root, "mediawiki", "blame", "Gadget-blame.wikitext"),
		"'''["+gadgetSource+"blame Blame]''': Git blame for articles.\n")
	return root
}

func TestScanCollectsSortedEntries(t *testing.T) {
	entries, err := Scan(fixture(t))
	if err != nil {
		t.Fatal(err)
	}
	got := make([]string, 0, len(entries))
	for _, e := range entries {
		got = append(got, e.Title+" | "+e.Dir+" | "+e.Summary)
	}
	want := []string{
		"Module:Entity | module/Entity | Renders the entity infobox.",
		"Module:Entity/Location | module/Entity/Location | Kind for systems, e.g. Stanton, with a `|` pipe.",
		"Template:Data table | template/Data table | Browse table for a category.",
		"Gadget-blame | mediawiki/blame | Git blame for articles.",
	}
	if strings.Join(got, "\n") != strings.Join(want, "\n") {
		t.Errorf("entries:\n%s\nwant:\n%s", strings.Join(got, "\n"), strings.Join(want, "\n"))
	}
}

func TestScanRequiresTopLevelReadme(t *testing.T) {
	root := fixture(t)
	writeFile(t, filepath.Join(root, "module", "Orphan", "Orphan.lua"), "return {}\n")
	_, err := Scan(root)
	if err == nil || !strings.Contains(err.Error(), "module/Orphan") {
		t.Fatalf("expected a missing-README error naming pages/module/Orphan, got %v", err)
	}
}

func TestScanRejectsStaleGadgetLine(t *testing.T) {
	root := fixture(t)
	writeFile(t, filepath.Join(root, "mediawiki", "Gadgets-definition.wikitext"),
		"* blame[ResourceLoader|package|rights=edit]|blame.js\n")
	_, err := Scan(root)
	if err == nil || !strings.Contains(err.Error(), "rights=edit") {
		t.Fatalf("expected an error quoting the current registry line, got %v", err)
	}
}

func TestScanChecksGadgetDescription(t *testing.T) {
	root := fixture(t)
	path := filepath.Join(root, "mediawiki", "blame", "Gadget-blame.wikitext")
	writeFile(t, path, "'''["+gadgetSource+"blame Blame]''': Something else.\n")
	if _, err := Scan(root); err == nil || !strings.Contains(err.Error(), "Git blame for articles.") {
		t.Fatalf("expected an error giving the README's summary, got %v", err)
	}
	if err := os.Remove(path); err != nil {
		t.Fatal(err)
	}
	if _, err := Scan(root); err == nil || !strings.Contains(err.Error(), "Gadget-blame.wikitext") {
		t.Fatalf("expected an error naming the missing description, got %v", err)
	}
}

func TestScanAllowsHiddenGadgetWithoutDescription(t *testing.T) {
	root := fixture(t)
	line := "* blame[ResourceLoader|hidden]|blame.js"
	writeFile(t, filepath.Join(root, "mediawiki", "Gadgets-definition.wikitext"), line+"\n")
	writeFile(t, filepath.Join(root, "mediawiki", "blame", "README.md"), "# Gadget-blame\n\nLead.\n\n"+line+"\n")
	if err := os.Remove(filepath.Join(root, "mediawiki", "blame", "Gadget-blame.wikitext")); err != nil {
		t.Fatal(err)
	}
	if _, err := Scan(root); err != nil {
		t.Fatal(err)
	}
}

func TestScanRejectsUnregisteredGadget(t *testing.T) {
	root := fixture(t)
	writeFile(t, filepath.Join(root, "mediawiki", "ghost", "README.md"), "# Gadget-ghost\n\nLead.\n")
	_, err := Scan(root)
	if err == nil || !strings.Contains(err.Error(), "ghost") {
		t.Fatalf("expected an error naming the unregistered gadget, got %v", err)
	}
}

func TestScanRejectsWrongH1(t *testing.T) {
	root := fixture(t)
	writeFile(t, filepath.Join(root, "module", "Entity", "README.md"), "# Module:Entities\n\nLead.\n")
	_, err := Scan(root)
	if err == nil || !strings.Contains(err.Error(), `"# Module:Entity"`) {
		t.Fatalf("expected an H1 mismatch error, got %v", err)
	}
}

func TestFirstSentence(t *testing.T) {
	cases := map[string]string{
		"One. Two.":                           "One.",
		"Uses `a.b` values, e.g. x. Next.":    "Uses `a.b` values, e.g. x.",
		"No terminator at all":                "No terminator at all",
		"Ends with a question? Then more.":    "Ends with a question?",
		"A [link](https://x) and **bold**. Z": "A link and bold.",
	}
	for in, want := range cases {
		if got := FirstSentence(in); got != want {
			t.Errorf("FirstSentence(%q) = %q, want %q", in, got, want)
		}
	}
}

func TestRenderAndSplice(t *testing.T) {
	entries, err := Scan(fixture(t))
	if err != nil {
		t.Fatal(err)
	}
	catalog := Render(entries)
	for _, want := range []string{
		"### Module pages",
		"### Template pages",
		"### Gadgets",
		"| [Gadget-blame](mediawiki/blame) | Git blame for articles. |",
		"| [Module:Entity](module/Entity) ([doc](https://starcitizen.tools/Module:Entity/doc)) | Renders the entity infobox. |",
		"| [Template:Data table](template/Data%20table) ([doc](https://starcitizen.tools/Template:Data_table/doc)) |",
		"with a `\\|` pipe.",
	} {
		if !strings.Contains(catalog, want) {
			t.Errorf("catalog missing %q:\n%s", want, catalog)
		}
	}
	readme := "# Repo\n\nintro\n\n" + StartMarker + "\nstale\n" + EndMarker + "\n\n## After\n"
	out, err := Splice(readme, catalog)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(out, "stale") || !strings.HasPrefix(out, "# Repo\n\nintro\n\n"+StartMarker) || !strings.HasSuffix(out, EndMarker+"\n\n## After\n") {
		t.Errorf("splice result:\n%s", out)
	}
	if _, err := Splice("no markers", catalog); err == nil {
		t.Error("expected an error when the markers are absent")
	}
}
