class_name InputSetup
extends RefCounted
## Registers the Phase 1A input actions at runtime.
##
## Keys are bound by physical position (physical_keycode) so WASD keeps working
## on non-QWERTY layouts such as Thai Kedmanee. Actions that already exist in
## Project Settings > Input Map are left untouched, so designers can rebind there.

const KEY_ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"dash": [KEY_SPACE],
	"handbrake": [KEY_SHIFT],
	"flashlight": [KEY_F],
	"reset_test": [KEY_R],
	"fixture_next": [KEY_T],
	"fixture_1": [KEY_1],
	"fixture_2": [KEY_2],
	"fixture_3": [KEY_3],
	"fixture_4": [KEY_4],
	"fixture_5": [KEY_5],
	"fixture_6": [KEY_6],
	"fixture_7": [KEY_7],
	"toggle_enemy_ai": [KEY_P],
	# Phase 1B
	"interact": [KEY_E],
	"craft": [KEY_C],
	"use_battery": [KEY_Q],
	"save_game": [KEY_K],
	"load_game": [KEY_L],
	"confirm_overwrite": [KEY_F8],
	"new_game": [KEY_F9],
	"toggle_debug": [KEY_F3],
	# Phase 2A
	"pet_skill": [KEY_X],
	"new_game_hardcore": [KEY_F10],
	"star_map_close": [KEY_ESCAPE],
	"eat_ration": [KEY_R],
	# Phase 4B
	"drone": [KEY_G],
	# Phase 4F
	"dive": [KEY_V],
	# Phase 4H
	"build_mode": [KEY_B],
	"build_rotate": [KEY_Z],
	"cycle_recipe": [KEY_TAB],
	"dismantle": [KEY_U],
	# Phase 4J
	"toggle_inventory": [KEY_I],
	"toggle_crafting": [KEY_O],
	"toggle_codex": [KEY_J],
	# Phase 4K
	"toggle_map": [KEY_M],
	"use_o2_canister": [KEY_N],
	# Phase 4L
	"toggle_companions": [KEY_H],
	"capture": [KEY_Y],
	# Phase 4M (the last free keys: every letter is taken)
	"toggle_industry": [KEY_8],
	# Phase 4O: Quest Journal and Faction Directory (all letters and digits are taken).
	"toggle_journal": [KEY_F2],
	"toggle_factions": [KEY_F4],
	"build_category": [KEY_9],
	"build_search": [KEY_0],
	# Phase 4P: Build Mode construction elevation levels 0..3
	"build_level_up": [KEY_BRACKETRIGHT, KEY_PAGEUP],
	"build_level_down": [KEY_BRACKETLEFT, KEY_PAGEDOWN],
	# Sprint 10: every letter and digit is taken (J = Codex, V = dive, F = flashlight), so the Scan Pulse is the backquote key
	# (left of 1) and the Field Journal is F1, like the 4O F2 / F4 windows.
	"scan_pulse": [KEY_QUOTELEFT],
	"toggle_field_journal": [KEY_F1],
	# Sprint 11 Calm Planet: camera rotate (90 deg snaps) on , and . (the < > keys), keyboard zoom on - and = (the mouse wheel zooms
	# too, read as unhandled input so scroll lists keep it), Explore HUD on \ .
	"camera_rotate_left": [KEY_COMMA],
	"camera_rotate_right": [KEY_PERIOD],
	"camera_zoom_out": [KEY_MINUS],
	"camera_zoom_in": [KEY_EQUAL],
	"toggle_explore_hud": [KEY_BACKSLASH],
}

const MOUSE_ACTIONS := {
	"shoot": [MOUSE_BUTTON_LEFT],
	"click_order": [MOUSE_BUTTON_RIGHT],
}


static func ensure_actions() -> void:
	for action: String in KEY_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key: Key in KEY_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for button: MouseButton in MOUSE_ACTIONS[action]:
			var mb := InputEventMouseButton.new()
			mb.button_index = button
			InputMap.action_add_event(action, mb)
