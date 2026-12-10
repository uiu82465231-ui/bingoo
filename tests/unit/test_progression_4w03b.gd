extends RefCounted
## Phase 4W-03B rules: recipe requirement text, material hints, refusal without loss.

var t


func run(runner) -> void:
	t = runner
	var db := ContentDB.load_default()
	_crafting(db)


func _crafting(db: ContentDB) -> void:
	var gs := GameState1B.new(db)
	var cost := CraftInfo.inputs_of(db.recipe("craft_cargo_expansion"))
	gs.locker.add("ore_cyan", 2)
	t.check(CraftInfo.counts_text(db, gs, cost).contains("2/3"), "4W-03B: owned / required counts come from bag + locker",
		CraftInfo.counts_text(db, gs, cost))
	var missing := CraftInfo.missing_text(db, gs, cost, [], 5)
	t.check(missing.contains("Missing 1 ") and missing.contains("Missing 2 "), "4W-03B: each short material is listed", missing)
	t.check(missing.contains("Quarry"), "4W-03B: the cyan hint names an area from the resource registry", missing)

	var before_bag := gs.bag.to_array()
	var before_locker := gs.locker.to_array()
	var err := gs.craft("craft_cargo_expansion")
	t.check(err != "" and gs.bag.to_array() == before_bag and gs.locker.to_array() == before_locker,
		"4W-03B: a refused craft consumes nothing", err)
	t.check(CraftInfo.refusal(db, gs, "craft_cargo_expansion", err).begins_with(err), "4W-03B: the refusal keeps the rule's reason")

	# Undiscovered material: areas only (what the Codex already shows), no source name.
	var fresh := GameState1B.new(db)
	var hidden := CraftInfo.source_hint(db, fresh, "cavern_prism")
	t.check(hidden.begins_with("look in "), "4W-03B: an unrecorded material shows only its habitat", hidden)
	fresh.locker.add("cavern_prism", 1)
	t.check(not CraftInfo.source_hint(db, fresh, "cavern_prism").begins_with("look in "), "4W-03B: a carried material names its source")
	t.check(not CraftInfo.source_hint(db, fresh, "cavern_prism").contains("Phase"), "4W-03B: no internal phase labels in hints")

	var no_effect: Array[String] = []
	for rid in db.recipe_ids():
		for iid in CraftInfo.inputs_of(db.recipe(rid)):
			if CraftInfo.item_name(db, iid) == iid:
				no_effect.append(String(iid))
	t.check(no_effect.is_empty(), "4W-03B: every recipe ingredient has a display name", str(no_effect))
