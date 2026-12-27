package itemstubs

import (
	"fmt"
	"strings"
)

// sectionBody maps a canonical section heading to the template it transcludes.
// The set matches the migrate-category-to-entity skill's canonical layout.
var sectionBody = map[string]string{
	"Description": "{{Entity/Description}}",
	"Ports":       "{{Entity/Ports}}",
	"Acquisition": "{{Entity/Availability}}",
	"Crafting":    "{{Entity/Blueprints}}",
	"Related":     "{{Entity/Related}}",
	"Used by":     "{{Entity/UsedBy}}",
}

// StubData is everything the renderer needs for one page.
//
// The two manufacturer fields answer different questions. MfrPage empty means
// there is no company to name, so the lead's "manufactured by" clause is
// dropped — NONE (hand-made, no proper maker) and
// UNKN (unidentified) are real classifications with no article behind them.
// MfrCode empty means the code is not a manufacturer at all, only a generic
// consumable marker, and writing it into the infobox would invent a category
// (Category:GEND); live food and drink pages leave the field blank.
// MfrName is the brand the lead shows when it differs from the article title:
// ArcCorp's article is "ArcCorp (company)" because "ArcCorp" is the planet, and
// an unpiped link would print the disambiguator in the sentence.
type StubData struct {
	Name, UUID                string
	Model, Cosmetic           string // personal weapons only; empty writes no line
	MfrCode, MfrPage, MfrName string
	Label, LabelLink          string
	// NoLabelLink renders Label as plain text instead of [[Label]] or
	// [[LabelLink|Label]]. Set alongside LabelLink is a config error.
	NoLabelLink bool
	Sections    []string
	LeadSize    bool
	Size        *int
	Version     string // "4.9.0"
	Date        string // accessdate, YYYY-MM-DD
}

// RenderStub renders the canonical {{Entity}} stub. Layout mirrors the
// migrate-category-to-entity skill: infobox, one-line cited lead, fixed
// section order, references, and the {{Entity/Navplates}} browse row, which
// resolves manufacturer and type from the page itself. The lead is deliberately minimal —
// anything richer than name/size/label/manufacturer would be fabrication at
// stub time; the applying agent polishes where context warrants.
func RenderStub(d StubData) string {
	var b strings.Builder

	manufacturer := "|manufacturer ="
	if d.MfrCode != "" {
		manufacturer += " " + d.MfrCode
	}
	b.WriteString("{{Entity\n")
	if d.Model != "" {
		fmt.Fprintf(&b, "|model = %s\n", d.Model)
	}
	if d.Cosmetic != "" {
		fmt.Fprintf(&b, "|cosmetic = %s\n", d.Cosmetic)
	}
	fmt.Fprintf(&b, "|uuid = %s\n|name = %s\n|image =\n%s\n}}\n\n", d.UUID, d.Name, manufacturer)

	subject := d.Label
	if d.LeadSize && d.Size != nil {
		subject = fmt.Sprintf("size %d %s", *d.Size, d.Label)
	}
	label := "[[" + d.Label + "]]"
	switch {
	case d.LabelLink != "":
		label = "[[" + d.LabelLink + "|" + d.Label + "]]"
	case d.NoLabelLink:
		label = d.Label
	}
	lead := fmt.Sprintf("The '''%s''' is %s ", d.Name, article(subject))
	if d.LeadSize && d.Size != nil {
		lead += fmt.Sprintf("size %d %s", *d.Size, label)
	} else {
		lead += label
	}
	if d.MfrPage != "" {
		link := d.MfrPage
		if d.MfrName != "" && d.MfrName != d.MfrPage {
			link += "|" + d.MfrName
		}
		lead += fmt.Sprintf(" manufactured by [[%s]]", link)
	}
	// text=Datamine is not optional: without it {{Cite game}} renders "In-game
	// survey", which claims someone observed the item in the game. These pages
	// come from the item dump, and nobody has looked.
	ref := fmt.Sprintf(`<ref name="ig%s">{{Cite game|build={{Alpha|%s}}|accessdate=%s|text=Datamine}}</ref>`,
		strings.ReplaceAll(d.Version, ".", ""), d.Version, d.Date)
	b.WriteString(lead + "." + ref + "\n")

	for _, section := range d.Sections {
		fmt.Fprintf(&b, "\n== %s ==\n%s\n", section, sectionBody[section])
	}
	b.WriteString("\n== References ==\n<references />\n")

	b.WriteString("\n{{Entity/Navplates}}\n")
	return b.String()
}

// article picks the indefinite article by the first letter of what follows it
// in the sentence ("a size 1 …", "an EMP generator"). Letter-based, not
// phonetic — good enough for game-item labels, and wrong cases surface in
// review before apply.
func article(subject string) string {
	if subject == "" {
		return "a"
	}
	switch strings.ToLower(subject)[0] {
	case 'a', 'e', 'i', 'o', 'u':
		return "an"
	}
	return "a"
}
