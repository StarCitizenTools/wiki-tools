package itemstubs

import "testing"

func TestModelsSplit(t *testing.T) {
	m := Models{
		TypeWords: []string{"Rifle", "Sniper Rifle", "Pistol"},
		Names:     map[string]string{"A03": "A03 Sniper Rifle"},
	}
	for _, tc := range []struct{ name, model, cosmetic string }{
		{`Arclight "Tripwire" Pistol`, "Arclight", "Tripwire"},
		{`Custodian "Foundry's Fire" Pistol`, "Custodian", "Foundry's Fire"},
		{"Model-K2 Rifle", "Model-K2", ""},
		{"Arrowhead Sniper Rifle", "Arrowhead", ""},
		{"A03 Sniper Rifle", "A03 Sniper Rifle", ""},
		{`A03 "Canuto" Sniper Rifle`, "A03 Sniper Rifle", "Canuto"},
		// Not weapons, or not a shape that splits without guessing.
		{`Pyro RYT "Crusader" Multi-Tool`, "", ""},
		{"ParaMed Medical Device", "", ""},
		{"Coda Pistol (Modified)", "", ""},
		{"Deadrig 'Noxious' Rifle", "", ""},
		{`Animus "Quite Useful Rifle`, "", ""},
		{"Pistol", "", ""},
	} {
		if model, cosmetic := m.Split(tc.name); model != tc.model || cosmetic != tc.cosmetic {
			t.Errorf("Split(%q) = %q, %q, want %q, %q", tc.name, model, cosmetic, tc.model, tc.cosmetic)
		}
	}
}
