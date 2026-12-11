extends SceneTree
## Headless test runner for STARLiT Phase 1A.
##   godot --headless --path . --script res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = at least one failure.
## Integration suites run the real greybox scene with real physics frames, so
## the run takes a few seconds of wall-clock time.

const SUITES := [
	"res://tests/unit/test_movement_math.gd",
	"res://tests/unit/test_dash_controller.gd",
	"res://tests/unit/test_sprite_manifest.gd",
	"res://tests/unit/test_character_art.gd",
	"res://tests/unit/test_visual_state.gd",
	"res://tests/integration/test_greybox_scene.gd",
	"res://tests/unit/test_1b_rules.gd",
	"res://tests/unit/test_save_v1.gd",
	"res://tests/integration/test_forest_landing.gd",
	"res://tests/unit/test_2a_rules.gd",
	"res://tests/unit/test_save_v2.gd",
	"res://tests/integration/test_phase2a_scene.gd",
	"res://tests/unit/test_2b_rules.gd",
	"res://tests/unit/test_save_v3.gd",
	"res://tests/integration/test_phase2b_scene.gd",
	"res://tests/integration/test_first_planet.gd",
	"res://tests/unit/test_camp_rules.gd",
	"res://tests/integration/test_camp_scene.gd",
	"res://tests/integration/test_forest_camp.gd",
	"res://tests/integration/test_phase3_first_planet.gd",
	"res://tests/unit/test_route_rules.gd",
	"res://tests/integration/test_forest_route.gd",
	"res://tests/unit/test_survey_rules.gd",
	"res://tests/integration/test_lookout_survey.gd",
	"res://tests/unit/test_rover_rules.gd",
	"res://tests/integration/test_rover_scene.gd",
	"res://tests/unit/test_drone_rules.gd",
	"res://tests/integration/test_drone_scene.gd",
	"res://tests/unit/test_companion_rules.gd",
	"res://tests/unit/test_companion_advanced.gd",
	"res://tests/unit/test_outpost_protect.gd",
	"res://tests/unit/test_industry_rules.gd",
	"res://tests/unit/test_planet_rules.gd",
	"res://tests/integration/test_companion_scene.gd",
	"res://tests/integration/test_companion_advanced_scene.gd",
	"res://tests/integration/test_nest_regions_scene.gd",
	"res://tests/integration/test_industry_scene.gd",
	"res://tests/unit/test_civilization_rules.gd",
	"res://tests/integration/test_settlement_scene.gd",
	"res://tests/unit/test_dungeon_defense_rules.gd",
	"res://tests/integration/test_dungeon_defense_scene.gd",
	"res://tests/unit/test_save_compat_4o.gd",
	"res://tests/integration/test_reload_raid_4o.gd",
	"res://tests/unit/test_world_4t_rules.gd",
	"res://tests/unit/test_audit_4v2.gd",
	"res://tests/unit/test_audit_4v3.gd",
	"res://tests/unit/test_acquisition_4v3.gd",
	"res://tests/unit/test_survival_4v3.gd",
	"res://tests/unit/test_crafting_lifecycle_4v3.gd",
	"res://tests/unit/test_weapon_combat_4w1.gd",
	"res://tests/unit/test_guardian_attacks_4w1b.gd",
	"res://tests/unit/test_core_integrity_4w05a.gd",
	"res://tests/integration/test_building_world_4w05c.gd",
	"res://tests/unit/test_equipment_hp_4w02a.gd",
	"res://tests/unit/test_recipe_categories_4w03b.gd",
	"res://tests/integration/test_world_4t_scene.gd",
	"res://tests/integration/test_interact_priority_4u.gd",
	"res://tests/integration/test_beacon_travel_4u.gd",
	"res://tests/integration/test_waterfall_cave_4u.gd",
	"res://tests/integration/test_habitats_4u.gd",
	"res://tests/integration/test_aquatic_4u.gd",
	"res://tests/integration/test_presentation_4u.gd",
	"res://tests/integration/test_asset_pipeline_4v.gd",
	"res://tests/integration/test_audio_4v.gd",
	"res://tests/integration/test_ux_4v.gd",
	"res://tests/unit/test_construction_4p.gd",
	"res://tests/unit/test_blueprint_4p.gd",
	"res://tests/unit/test_vertical_logistics_4p.gd",
	"res://tests/unit/test_energy_4p.gd",
	"res://tests/unit/test_cargo_network_4p.gd",
	"res://tests/unit/test_analytics_vehicles_4p.gd",
	"res://tests/unit/test_spaceship_4p.gd",
	"res://tests/unit/test_phase4q_systems.gd",
	"res://tests/unit/test_phase4r_guardians.gd",
	"res://tests/unit/test_phase4s_sandbox.gd",
	"res://tests/unit/test_industry_effects_4w02b.gd",
	"res://tests/unit/test_companion_effects_4w02c.gd",
	"res://tests/unit/test_companion_completion_4w02d.gd",
	"res://tests/unit/test_companion_integrity_4w02e.gd",
	"res://tests/unit/test_progression_4w03b.gd",
	"res://tests/unit/test_survival_recovery_4w04.gd",
	"res://tests/unit/test_combat_balance_4w05b.gd",
]

var passed := 0
var failed := 0
var failures := PackedStringArray()
var _suite := ""
var _script_errors := ScriptErrorLogger.new()


## Runtime script errors (nonexistent method, null access, ...) abort the running suite function, `await suite.run()` then
## returns as if it had finished, and nothing was counted as failed (4W-03B-01: "PASSED 1 FAILED 0" after a crash). This
## logger records every engine script error with the suite that was running; `_run` turns each into a failure.
## Only script errors count: warnings and other engine messages stay non-fatal.
class ScriptErrorLogger extends Logger:
	var errors: Array = []
	var current := ""
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		errors.append("%s :: script error at %s:%d: %s" % [current, file.get_file(), line, rationale if not rationale.is_empty() else code])
		_mutex.unlock()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("STARLiT 1A tests · Godot %s · renderer %s" % [
		Engine.get_version_info().string,
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	OS.add_logger(_script_errors)
	InputSetup.ensure_actions()
	# Headless windows do not start at the project size; pin the reference
	# resolution so screen-space checks (boot framing) are deterministic.
	root.size = Vector2i(1280, 720)
	await process_frame
	var only := OS.get_environment("STARLIT_TEST_ONLY")
	var paths: Array = SUITES.duplicate()
	var explicit := OS.get_environment("STARLIT_TEST_SUITE")   # one explicit suite path (runner negative / positive controls)
	if not explicit.is_empty():
		paths = [explicit]
		only = ""
	for path: String in paths:
		if not only.is_empty() and not path.contains(only):
			continue
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			_suite = path.get_file().get_basename()
			_fail("load %s" % path, "script failed to load (parse error?)")
			continue
		var suite = script.new()
		_suite = path.get_file().get_basename()
		print("\n== %s" % _suite)
		_script_errors.current = _suite
		var before := _script_errors.errors.size()
		await suite.run(self)
		for i in range(before, _script_errors.errors.size()):
			_fail("suite terminated by a script error", String(_script_errors.errors[i]))
	print("\n----------------------------------------")
	print("PASSED %d  FAILED %d" % [passed, failed])
	for f in failures:
		print("  FAIL " + f)
	quit(1 if failed > 0 else 0)


func check(condition: bool, name: String, detail := "") -> bool:
	if condition:
		passed += 1
		print("  ok   %s" % name)
	else:
		_fail(name, detail)
	return condition


func near(a: float, b: float, tolerance: float, name: String) -> bool:
	return check(absf(a - b) <= tolerance, name, "got %.4f expected %.4f ±%.4f" % [a, b, tolerance])


func _fail(name: String, detail: String) -> void:
	failed += 1
	var line := "%s :: %s%s" % [_suite, name, (" — " + detail) if not detail.is_empty() else ""]
	failures.append(line)
	print("  FAIL %s%s" % [name, (" — " + detail) if not detail.is_empty() else ""])


func physics_frames(count: int) -> void:
	for i in count:
		await physics_frame
