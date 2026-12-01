class_name CharacterArt
extends RefCounted
## Swap point for the three character sprites (explorer, Lumen, Emberling).
## data/definitions/character_art.json maps each slot the game uses to the
## new painted file (`art`) and the art shown before it (`placeholder`).
## texture() returns the new art when it exists, so new files can be dropped
## in one character at a time; report() says which slots are still
## placeholders. Visual only: no state, timing, collision or save data.

const TABLE := "res://data/definitions/character_art.json"
## Set to true (e.g. from a debug key or test) to show the placeholders.
static var force_placeholder := false
static var _data: Dictionary = {}


static func table() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(TABLE, FileAccess.READ)
		if f == null:
			push_error("CharacterArt: missing %s" % TABLE)
			return {}
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		_data = parsed.characters if parsed is Dictionary else {}
	return _data


static func entry(character: String, slot: String) -> Dictionary:
	return table().get(character, {}).get(slot, {})


static func has_art(character: String, slot: String) -> bool:
	var e := entry(character, slot)
	return not force_placeholder and not e.is_empty() and ResourceLoader.exists(String(e.get("art", "")))


## New art when present, else the placeholder (null when the placeholder is
## a manifest frame: the caller keeps what it already shows).
static func texture(character: String, slot: String) -> Texture2D:
	var e := entry(character, slot)
	if e.is_empty():
		push_error("CharacterArt: unknown slot %s/%s" % [character, slot])
		return null
	if has_art(character, slot):
		return load(String(e.art)) as Texture2D
	var ph := String(e.get("placeholder", ""))
	return load(ph) as Texture2D if ph.begins_with("res://") and ResourceLoader.exists(ph) else null


## Slots per character that still show placeholder art.
static func report() -> Dictionary:
	var out := {}
	for character: String in table():
		var missing: Array = []
		for slot: String in table()[character]:
			if not has_art(character, slot):
				missing.append(slot)
		out[character] = missing
	return out
