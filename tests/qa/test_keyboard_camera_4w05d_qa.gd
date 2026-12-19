extends SceneTree
## STARLiT Phase 4W-05D · D3 keyboard-only navigation QA (real key events through Input.parse_input_event).
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/qa/test_keyboard_camera_4w05d_qa.gd
## Contract: no HUD button holds focus in gameplay; each modal gets initial focus and keeps Tab/Shift+Tab inside itself;
## Enter activates the focused button; Esc closes and releases focus; Space (dash) never re-triggers a clicked HUD button.

const SAVE_PATH := "user://test_saves/keyboard_4w05d_qa.json"
const MIN_CHECKS := 30

var passed := 0
var failed := 0
var failures := PackedStringArray()
var scene: ForestLanding


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String, detail := "") -> bool:
	if cond:
		passed += 1
		print("  PASS: %s" % msg)
	else:
		failed += 1
		failures.append(msg + (" — " + detail if detail != "" else ""))
		print("  FAIL: %s%s" % [msg, (" — " + detail) if detail != "" else ""])
	return cond


func _step(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _key(code: Key, shift := false, frames := 3) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		ev.shift_pressed = shift
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(frames)


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _inside(modal: Node) -> bool:
	var f := _focus()
	return f != null and modal != null and (modal == f or modal.is_ancestor_of(f))


func _run() -> void:
	print("=== STARLiT Phase 4W-05D D3 keyboard QA ===")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = SAVE_PATH
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	await _step(15)
	await _sec_gameplay()
	await _sec_menu()
	await _sec_panels()
	await _sec_nested()
	check(passed >= MIN_CHECKS, "all D3 sections ran (%d passed, at least %d expected)" % [passed, MIN_CHECKS])
	scene.queue_free()
	await _step(2)
	check(not paused, "SceneTree.paused is false after teardown")
	SaveService.new(SAVE_PATH).delete_save()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	for f in failures:
		print("  FAIL-DETAIL: " + f)
	quit(1 if failed > 0 else 0)


func _sec_gameplay() -> void:
	print("-- D3.1 gameplay state holds no keyboard focus")
	var f := _focus()
	check(f == null or f is RichTextLabel, "no focus owner in gameplay", str(f))
	var btn: Button = scene.find_child("Btn_menu_open", true, false) as Button
	check(btn != null and btn.focus_mode == Control.FOCUS_NONE, "Menu [Esc] button is mouse-only (FOCUS_NONE)")
	# mouse click then Esc then Space must not reopen the menu
	if btn != null:
		btn.pressed.emit()
		await _step(3)
		check(scene.menu_ui.is_open, "mouse click opens the menu")
		await _key(KEY_ESCAPE)
		check(not scene.menu_ui.is_open, "Esc closes the menu")
		await _key(KEY_SPACE)
		check(not scene.menu_ui.is_open, "Space (dash) after click+Esc does not reopen the menu")
		await _key(KEY_ENTER)
		check(not scene.menu_ui.is_open, "Enter after click+Esc does not reopen the menu")
	check(_focus() == null or _focus() is RichTextLabel, "focus released after closing")


func _sec_menu() -> void:
	print("-- D3.2 Esc menu is fully keyboard operable")
	await _key(KEY_ESCAPE)
	check(scene.menu_ui.is_open and get_root_paused(), "Esc opens the menu and pauses")
	var modal: Node = scene.menu_ui.focus_root()
	check(_inside(modal), "initial focus lands inside the menu", str(_focus()))
	check(_focus() != null and _focus().focus_mode == Control.FOCUS_ALL, "initial focus is a FOCUS_ALL control (FOCUS_ACCESSIBILITY warns on Web grab_focus)")
	for i in range(12):
		await _key(KEY_TAB)
		if not check(_inside(modal), "Tab %d stays inside the menu" % (i + 1), str(_focus())):
			break
	await _key(KEY_TAB, true)
	check(_inside(modal), "Shift+Tab stays inside the menu")
	await _key(KEY_DOWN)
	check(_inside(modal), "arrow key stays inside the menu")
	# activate Resume with Enter
	var resume: Control = scene.find_child("Menu_continue", true, false) as Control
	check(resume != null, "Resume button exists")
	if resume != null:
		resume.grab_focus()
		await _step(1)
		await _key(KEY_ENTER)
		check(not scene.menu_ui.is_open and not get_root_paused(), "Enter on Resume closes the menu and unpauses")
	check(_focus() == null or _focus() is RichTextLabel, "focus released after Resume")
	# Esc closes
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	check(not scene.menu_ui.is_open, "Esc closes the menu again")


func get_root_paused() -> bool:
	return paused


func _sec_panels() -> void:
	print("-- D3.3 [I] [O] [J] [H] panels")
	for pair in [[KEY_I, "inventory"], [KEY_O, "crafting"], [KEY_J, "journal"], [KEY_H, "codex"]]:
		await _key(pair[0])
		var ui = scene.phase4j_ui
		if not check(ui.is_open(), "%s opens with its key" % pair[1]):
			continue
		var modal: Node = scene._active_modal_root()
		check(modal != null and _inside(modal), "%s: initial focus inside the panel" % pair[1], str(_focus()))
		await _key(KEY_TAB)
		check(_inside(modal), "%s: Tab stays inside" % pair[1], str(_focus()))
		await _key(KEY_TAB, true)
		check(_inside(modal), "%s: Shift+Tab stays inside" % pair[1])
		await _key(KEY_ESCAPE)
		check(not ui.is_open() and not scene.menu_ui.is_open, "%s: Esc closes only the panel" % pair[1])
		check(_focus() == null or _focus() is RichTextLabel, "%s: focus released" % pair[1])


func _sec_nested() -> void:
	print("-- D3.4 nested: Esc menu over [I], bindings intact")
	await _key(KEY_I)
	check(scene.phase4j_ui.is_open(), "[I] open")
	await _key(KEY_ESCAPE)
	check(scene.phase4j_ui.is_open() == false, "first Esc closes [I] (ordinary modal first)")
	check(not scene.menu_ui.is_open, "menu not opened by the same Esc")
	await _key(KEY_I)
	scene.menu_ui.open("main")
	await _step(3)
	check(_inside(scene.menu_ui.focus_root()), "menu over [I] takes focus")
	await _key(KEY_ESCAPE)
	await _step(2)
	check(not scene.menu_ui.is_open, "Esc closes the menu on top")
	check(scene.phase4j_ui.is_open(), "[I] still open beneath it")
	check(_inside(scene._active_modal_root()), "focus returns to [I]", str(_focus()))
	await _key(KEY_ESCAPE)
	check(not scene.phase4j_ui.is_open(), "Esc closes [I]")
	# bindings: WASD still move
	var p0: Vector3 = scene.player.global_position
	Input.action_press("move_up")
	await _step(30)
	Input.action_release("move_up")
	check(scene.player.global_position.distance_to(p0) > 0.3, "movement binding still works after modal use")
