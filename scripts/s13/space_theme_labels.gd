class_name SpaceThemeLabels
extends RefCounted
## Sprint 13: a display-only label layer for the space theme. Item ids, biome ids, zone strings, save data, prompts, toasts
## and every string a test or a save reads stay exactly as they are; only the text a screen draws goes through here
## (S13 suit telemetry, the minimap footer). Lookups are exact (whole names) first, then whole-word phrases inside a line.

## Whole display names -> space names.
const LABELS := {
	"Wood": "Regolith Alloy",
	"Berry": "O2 Algae",
	"Berries": "O2 Algae",
	"Campfire": "Habitat Relay",
	"Camp Fire": "Habitat Relay",
	"Forest": "Crater Plains",
	"Food": "Rations",
	"Tent": "Habitat Dome",
	"Dome Tent": "Habitat Dome",
	"Flashlight": "Suit Power",
	"Explorer Suit": "EVA Suit",
	"Sungrain": "Energy Crystals",
	"Emberpepper": "Ember Crystals",
	"Glowroot": "O2 Algae",
	"Starleaf": "Star Algae",
	"Dewberry": "Bio-Polymer Bulbs",
	"Farm Plot": "Hydroponic Planter",
	"Glow Forest": "Xenogrove",
	"Giant Root Forest": "Xenogrove",
	"Biolum Wetlands": "Alien Sea Shallows",
	"Shallow Sea & Islands": "Alien Sea",
	"Landing Clearing": "Landing Pad",
	"Camp & Nest": "Habitat & Nest",
}
## Phrases replaced inside longer lines (longest first so "Glow Forest" wins over "Forest").
const PHRASES := ["Shallow Sea & Islands", "Giant Root Forest", "Biolum Wetlands", "Landing Clearing", "Glow Forest", "Camp & Nest",
	"Explorer Suit", "Farm Plot", "Campfire", "Flashlight", "Forest"]


## The space display name for a whole name (unchanged when there is none).
static func display(text: String) -> String:
	return String(LABELS.get(text, text))


## A line of text with every known phrase replaced on word boundaries (for drawn lines such as "Glow Forest (2,2) · Gate 42m").
static func display_text(text: String) -> String:
	if text == "" or LABELS.has(text):
		return display(text)
	var out := text
	for ph: String in PHRASES:
		var at := out.find(ph)
		while at >= 0:
			var end := at + ph.length()
			var before_ok := at == 0 or not _is_word_char(out.unicode_at(at - 1))
			var after_ok := end >= out.length() or not _is_word_char(out.unicode_at(end))
			if before_ok and after_ok:
				var rep := String(LABELS[ph])
				out = out.substr(0, at) + rep + out.substr(end)
				at = out.find(ph, at + rep.length())
			else:
				at = out.find(ph, end)
	return out


static func _is_word_char(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
