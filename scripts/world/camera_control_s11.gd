class_name CameraControlS11
extends Node
## Sprint 11 "Calm Planet" camera controls (`ForestLanding.cam_ctl`), on top of CameraRig (which keeps following the explorer):
##   - Zoom: mouse wheel (unhandled input only, so scroll lists in windows keep the wheel) or [-] / [=]; the orthographic size moves
##     smoothly to a target in [ZOOM_MIN, ZOOM_MAX] (10..26) and the target is saved in Settings (camera_zoom). 10.8 = shipped.
##   - Rotate: [,] / [.] snap the view 90 deg left / right with a smooth turn (CameraRig.view_yaw_offset; not saved: every session
##     starts with the shipped -18 deg framing). WASD stays camera-relative (PlayerController uses the camera basis).
##   - While zoomed far out (> STREAM_WIDE_AT) the Frontier streams a 5 x 5 chunk window instead of 3 x 3.
## Nothing here runs per frame while the camera is settled: tick() returns at once.

const ZOOM_STEP := 1.6
const ZOOM_RATE := 10.0
const ROT_STEP := 90.0
const ROT_RATE := 9.0
const STREAM_WIDE_AT := 15.0

var host                                  # ForestLanding
var rig: CameraRig
var zoom_target := SettingsState.ZOOM_DEFAULT
var yaw_target := 0.0
var zoom_steps := 0
var rotate_steps := 0


func setup(p_host) -> void:
	host = p_host
	name = "CameraCtlS11"
	rig = host.camera_rig
	process_mode = Node.PROCESS_MODE_PAUSABLE


func settings() -> SettingsState:
	var mu = host.get("menu_ui")
	return mu.settings if mu != null and mu.settings != null else null


## Applies the saved zoom at once (boot / settings load).
func apply_saved() -> void:
	var s := settings()
	var z := s.camera_zoom if s != null else SettingsState.ZOOM_DEFAULT
	zoom_target = clampf(z, SettingsState.ZOOM_MIN, SettingsState.ZOOM_MAX)
	rig.ortho_size = zoom_target
	rig.apply_projection()
	_sync_stream()


func animating() -> bool:
	return not is_equal_approx(rig.ortho_size, zoom_target) or not is_equal_approx(rig.view_yaw_offset, yaw_target)


## +1 zooms out (wider view), -1 zooms in. `persist` saves the new zoom in Settings.
func zoom_step(dir: int, persist := true) -> void:
	var z := clampf(zoom_target + float(signi(dir)) * ZOOM_STEP, SettingsState.ZOOM_MIN, SettingsState.ZOOM_MAX)
	if is_equal_approx(z, zoom_target):
		return
	zoom_target = z
	zoom_steps += 1
	var s := settings()
	if s != null:
		s.camera_zoom = zoom_target
		if persist:
			s.save()


## Sets the zoom target directly (tests, settings). Not saved unless `persist`.
func set_zoom(z: float, persist := false, instant := false) -> void:
	zoom_target = clampf(z, SettingsState.ZOOM_MIN, SettingsState.ZOOM_MAX)
	var s := settings()
	if s != null:
		s.camera_zoom = zoom_target
		if persist:
			s.save()
	if instant:
		rig.ortho_size = zoom_target
		rig.apply_projection()
		_sync_stream()


## +1 turns the view 90 deg clockwise, -1 counter-clockwise.
func rotate_step(dir: int) -> void:
	yaw_target += float(signi(dir)) * ROT_STEP
	rotate_steps += 1


func reset_view(instant := true) -> void:
	yaw_target = 0.0
	if instant:
		rig.view_yaw_offset = 0.0
		rig.apply_projection()


func tick(delta: float) -> void:
	if rig == null or not animating():
		return
	var kz := 1.0 - exp(-ZOOM_RATE * maxf(delta, 0.001))
	var kr := 1.0 - exp(-ROT_RATE * maxf(delta, 0.001))
	rig.ortho_size = lerpf(rig.ortho_size, zoom_target, kz)
	if absf(rig.ortho_size - zoom_target) < 0.01:
		rig.ortho_size = zoom_target
	rig.view_yaw_offset = lerpf(rig.view_yaw_offset, yaw_target, kr)
	if absf(rig.view_yaw_offset - yaw_target) < 0.05:
		rig.view_yaw_offset = yaw_target
		# keep the offset small: a full turn is the same view
		if absf(yaw_target) >= 360.0:
			yaw_target = fposmod(yaw_target, 360.0)
			if yaw_target > 180.0:
				yaw_target -= 360.0
			rig.view_yaw_offset = yaw_target
	rig.apply_projection()
	_sync_stream()


func _sync_stream() -> void:
	var fc = host.get("frontier_ctl")
	if fc != null:
		fc.view_radius_chunks = 2 if zoom_target > STREAM_WIDE_AT else 1


## Keyboard: called from ForestLanding._handle_input (gameplay only, never under a modal).
func handle_input(pressed: Callable) -> void:
	if pressed.call(&"camera_zoom_in"):
		zoom_step(-1)
	if pressed.call(&"camera_zoom_out"):
		zoom_step(1)
	if pressed.call(&"camera_rotate_left"):
		rotate_step(-1)
	if pressed.call(&"camera_rotate_right"):
		rotate_step(1)


## Mouse wheel: only what no window / scroll list used (unhandled), and never under a modal, a menu or Build Mode.
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if host == null or host.is_ui_input_blocked():
		return
	zoom_step(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	get_viewport().set_input_as_handled()


func debug() -> Dictionary:
	return {"zoom": snappedf(rig.ortho_size, 0.01), "zoom_target": zoom_target, "view_yaw_offset": snappedf(rig.view_yaw_offset, 0.1),
		"yaw_target": yaw_target, "stream_radius": host.frontier_ctl.view_radius_chunks if host.get("frontier_ctl") != null else 1}
