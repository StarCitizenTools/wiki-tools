package itemstubs

import (
	"strings"
	"testing"
)

func TestRenderComponentStub(t *testing.T) {
	size := 1
	got := RenderStub(StubData{
		Name: "Dominance-1 Scattergun", UUID: "beabe016-3fb4-4e3f-b464-374076d91f04",
		MfrCode: "HRST", MfrPage: "Hurston Dynamics",
		Label:    "vehicle weapon",
		Sections: []string{"Description", "Ports", "Acquisition", "Crafting", "Related", "Used by"},
		LeadSize: true, Size: &size,
		Version: "4.9.0", Date: "2026-08-13",
	})
	want := `{{Entity
|uuid = beabe016-3fb4-4e3f-b464-374076d91f04
|name = Dominance-1 Scattergun
|image =
|manufacturer = HRST
}}

The '''Dominance-1 Scattergun''' is a size 1 [[vehicle weapon]] manufactured by [[Hurston Dynamics]].<ref name="ig490">{{Cite game|build={{Alpha|4.9.0}}|accessdate=2026-08-13|text=Datamine}}</ref>

== Description ==
{{Entity/Description}}

== Ports ==
{{Entity/Ports}}

== Acquisition ==
{{Entity/Availability}}

== Crafting ==
{{Entity/Blueprints}}

== Related ==
{{Entity/Related}}

== Used by ==
{{Entity/UsedBy}}

== References ==
<references />

{{Entity/Navplates}}
`
	if got != want {
		t.Errorf("component stub mismatch:\n--- got ---\n%s\n--- want ---\n%s", got, want)
	}
}

func TestRenderConsumableNoManufacturer(t *testing.T) {
	got := RenderStub(StubData{
		Name: "Big Benny's Mug", UUID: "6259d9a0-b449-4427-924a-e7713c5e15ee",
		MfrCode: "", MfrPage: "", // generic maker: plan.go blanks the code
		Label:    "drink",
		Sections: []string{"Description", "Acquisition", "Related"},
		Version:  "4.9.0", Date: "2026-08-13",
	})
	want := `{{Entity
|uuid = 6259d9a0-b449-4427-924a-e7713c5e15ee
|name = Big Benny's Mug
|image =
|manufacturer =
}}

The '''Big Benny's Mug''' is a [[drink]].<ref name="ig490">{{Cite game|build={{Alpha|4.9.0}}|accessdate=2026-08-13|text=Datamine}}</ref>

== Description ==
{{Entity/Description}}

== Acquisition ==
{{Entity/Availability}}

== Related ==
{{Entity/Related}}

== References ==
<references />

{{Entity/Navplates}}
`
	if got != want {
		t.Errorf("consumable stub mismatch:\n--- got ---\n%s\n--- want ---\n%s", got, want)
	}
}

func TestRenderIndefiniteArticleAndLabelLink(t *testing.T) {
	got := RenderStub(StubData{
		Name: "Sledge II", UUID: "aaaaaaaa-0000-4000-8000-00000000000a",
		MfrCode: "ASAR", MfrPage: "A.S. Armaments",
		Label: "EMP generator", LabelLink: "EMP generator (component)",
		Sections: []string{"Description"},
		Version:  "4.9.0", Date: "2026-08-13",
	})
	wantLead := "The '''Sledge II''' is an [[EMP generator (component)|EMP generator]] manufactured by [[A.S. Armaments]]."
	if !strings.Contains(got, wantLead) {
		t.Errorf("lead: want %q in:\n%s", wantLead, got)
	}
}

func TestRenderPipesMakerWhoseArticleIsDisambiguated(t *testing.T) {
	got := RenderStub(StubData{
		Name: "Pico the Penguin Plushie", UUID: "aaaaaaaa-0000-4000-8000-00000000000e",
		MfrCode: "MITE", MfrPage: "MicroTech (company)", MfrName: "microTech",
		Label: "hangar item", LabelLink: "Hangar items",
		Sections: []string{"Description"},
		Version:  "4.9.0", Date: "2026-08-13",
	})
	wantLead := "manufactured by [[MicroTech (company)|microTech]]."
	if !strings.Contains(got, wantLead) {
		t.Errorf("lead: want %q in:\n%s", wantLead, got)
	}

	got = RenderStub(StubData{
		Name: "Dominance-1 Scattergun", UUID: "aaaaaaaa-0000-4000-8000-00000000000f",
		MfrCode: "HRST", MfrPage: "Hurston Dynamics", MfrName: "Hurston Dynamics",
		Label: "vehicle weapon", Sections: []string{"Description"},
		Version: "4.9.0", Date: "2026-08-13",
	})
	if !strings.Contains(got, "manufactured by [[Hurston Dynamics]].") {
		t.Errorf("a brand that is its own article title must not be piped, got:\n%s", got)
	}
}

func TestRenderUnnamedMakerStillFillsInfobox(t *testing.T) {
	// NONE tags an item as hand-made or without a proper maker. There is no
	// company to name in the lead, but the code is real data and categorises
	// the page, so it belongs in the infobox.
	got := RenderStub(StubData{
		Name: "Argon", UUID: "aaaaaaaa-0000-4000-8000-00000000000d",
		MfrCode: "NONE", MfrPage: "",
		Label: "gadget", Sections: []string{"Description"},
		Version: "4.9.0", Date: "2026-08-13",
	})
	if !strings.Contains(got, "|manufacturer = NONE") {
		t.Errorf("an unnamed maker still fills the infobox, got:\n%s", got)
	}
	if strings.Contains(got, "manufactured by") {
		t.Errorf("there is no company to name, so the lead clause must be dropped, got:\n%s", got)
	}
	if strings.Contains(got, "{{Navplate") {
		t.Errorf("the per-manufacturer and per-type navplates are deleted on the wiki, got:\n%s", got)
	}
}

func TestRenderNoLabelLink(t *testing.T) {
	got := RenderStub(StubData{
		Name: "FieldWorks Bunker", UUID: "aaaaaaaa-0000-4000-8000-00000000000b",
		MfrCode: "ARGO", MfrPage: "X",
		Label: "deployable", NoLabelLink: true,
		Sections: []string{"Description"},
		Version:  "4.9.0", Date: "2026-08-13",
	})
	wantLead := "is a deployable manufactured by [[X]]."
	if !strings.Contains(got, wantLead) {
		t.Errorf("lead: want %q in:\n%s", wantLead, got)
	}
	if strings.Contains(got, "[[deployable") {
		t.Errorf("noLabelLink label must not be linked, got:\n%s", got)
	}
}

func TestRenderSentinelManufacturerLeavesInfoboxBlank(t *testing.T) {
	// An empty code leaves the field blank rather than writing "|manufacturer =
	// " with a dangling space. Deciding WHICH codes are blanked belongs to
	// plan.go, which consults notAManufacturer.
	got := RenderStub(StubData{
		Name: "Pickle", UUID: "aaaaaaaa-0000-4000-8000-00000000000c",
		MfrCode: "", MfrPage: "",
		Label: "food", Sections: []string{"Description"},
		Version: "4.9.0", Date: "2026-08-13",
	})
	if !strings.Contains(got, "|manufacturer =\n") {
		t.Errorf("sentinel maker must leave the infobox field blank, got:\n%s", got)
	}
	if strings.Contains(got, "GENF") {
		t.Errorf("no code was given, so none may appear, got:\n%s", got)
	}
}

func TestRenderModelAndCosmetic(t *testing.T) {
	d := StubData{
		Name: `Arclight "Tripwire" Pistol`, UUID: "aaaaaaaa-0000-4000-8000-000000000010",
		Model: "Arclight", Cosmetic: "Tripwire",
		MfrCode: "KLWE", MfrPage: "Klaus & Werner",
		Label: "sidearm weapon", Sections: []string{"Description"},
		Version: "4.9.0", Date: "2026-08-13",
	}
	if got, want := RenderStub(d), "{{Entity\n|model = Arclight\n|cosmetic = Tripwire\n|uuid = aaaaaaaa"; !strings.HasPrefix(got, want) {
		t.Errorf("want prefix %q, got:\n%s", want, got)
	}
	d.Cosmetic = ""
	if got, want := RenderStub(d), "{{Entity\n|model = Arclight\n|uuid = aaaaaaaa"; !strings.HasPrefix(got, want) {
		t.Errorf("a base weapon has a model only: want prefix %q, got:\n%s", want, got)
	}
}
