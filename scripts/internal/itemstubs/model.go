package itemstubs

import (
	"regexp"
	"strings"
)

// Models configures how a personal weapon's name splits into the infobox's
// model and cosmetic fields. Only types whose rule sets modelFields use it.
type Models struct {
	// TypeWords are the weapon words a name ends in ("Sniper Rifle"). A name
	// ending in none of them gets no fields: the same dump types also hold
	// multi-tools, medical devices and tractor beams, which are not weapons.
	TypeWords []string `json:"typeWords,omitempty"`
	// Names overrides the derived model, keyed by it, for a weapon whose
	// model on the wiki is not simply its name without the weapon word.
	Names map[string]string `json:"names,omitempty"`
}

var cosmeticRe = regexp.MustCompile(`^([^"]+) "([^"]+)" ([^"]+)$`)

// Split derives the model and cosmetic from a weapon's name:
// `Arclight "Tripwire" Pistol` is model Arclight, cosmetic Tripwire, and
// `Arclight Pistol` is model Arclight alone. A name of any other shape yields
// two empty strings, because a missing field is easier to spot than a wrong one.
func (m Models) Split(name string) (model, cosmetic string) {
	if parts := cosmeticRe.FindStringSubmatch(name); parts != nil {
		for _, word := range m.TypeWords {
			if parts[3] == word {
				model, cosmetic = parts[1], parts[2]
				break
			}
		}
	} else if !strings.Contains(name, `"`) && !strings.Contains(name, " '") {
		// The longest word wins, so "Arrowhead Sniper Rifle" is not cut down
		// to "Arrowhead Sniper".
		longest := ""
		for _, word := range m.TypeWords {
			if len(word) > len(longest) && strings.HasSuffix(name, " "+word) {
				longest = word
			}
		}
		if longest != "" {
			model = strings.TrimSuffix(name, " "+longest)
		}
	}
	if override, ok := m.Names[model]; ok {
		model = override
	}
	return model, cosmetic
}
