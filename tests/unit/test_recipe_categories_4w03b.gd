extends RefCounted
## Phase 4W-03B-01: focused recipe category mapping verification for underwater recipes.

var t


func run(runner) -> void:
	t = runner
	var db := ContentDB.load_default()
	var reg: ResourceRegistry = db.registry
	t.check(db.is_valid() and reg != null and reg.is_valid(), "ContentDB and ResourceRegistry load cleanly")

	t.check(db.recipe_ids().has("craft_uw_mining_tool"), "craft_uw_mining_tool exists in ContentDB")
	t.check(String(db.recipe("craft_uw_mining_tool").get("output", {}).get("item_id", "")) == "underwater_mining_tool",
		"craft_uw_mining_tool outputs underwater_mining_tool")
	t.check(reg.recipe_category("craft_uw_mining_tool") == "tools",
		"craft_uw_mining_tool maps to tools category (not components fallback)")

	t.check(db.recipe_ids().has("craft_oxygen_tank"), "craft_oxygen_tank exists in ContentDB")
	t.check(String(db.recipe("craft_oxygen_tank").get("output", {}).get("item_id", "")) == "advanced_oxygen_tank",
		"craft_oxygen_tank outputs advanced_oxygen_tank")
	t.check(reg.recipe_category("craft_oxygen_tank") == "equipment",
		"craft_oxygen_tank maps to equipment category (not components fallback)")

	t.check(not reg.recipe_categories.has("craft_underwater_mining_tool"),
		"stale key craft_underwater_mining_tool removed from recipe_categories")
	t.check(not reg.recipe_categories.has("craft_advanced_oxygen_tank"),
		"stale key craft_advanced_oxygen_tank removed from recipe_categories")
