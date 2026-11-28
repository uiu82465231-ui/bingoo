class_name Hud1A
extends CanvasLayer
## Minimal Phase 1A HUD: HP, dash cooldown, flashlight state, enemy fixture,
## last shot result, test keys, and the mouse reticle (clear / blocked).

@export var reticle_size := 72.0

var player: PlayerController
var enemy: PrototypeEnemy

@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_label: Label = %HpLabel
@onready var dash_bar: ProgressBar = %DashBar
@onready var flashlight_label: Label = %FlashlightLabel
@onready var fixture_label: Label = %FixtureLabel
@onready var enemy_label: Label = %EnemyLabel
@onready var shot_label: Label = %ShotLabel
@onready var debug_label: Label = %DebugLabel
@onready var toast_label: Label = %ToastLabel
@onready var reticle: TextureRect = %Reticle

var _tex_clear: Texture2D
var _tex_blocked: Texture2D
var _toast_left := 0.0


func _ready() -> void:
	var manifest := SpriteManifest.load_default()
	if manifest.is_valid():
		_tex_clear = manifest.hud_texture("clear")
		_tex_blocked = manifest.hud_texture("blocked")
	reticle.texture = _tex_clear
	reticle.size = Vector2(reticle_size, reticle_size)
	reticle.pivot_offset = reticle.size * 0.5
	toast_label.visible = false


func bind(p_player: PlayerController, p_enemy: PrototypeEnemy) -> void:
	player = p_player
	enemy = p_enemy
	player.health_changed.connect(_on_player_health)
	player.flashlight_toggled.connect(_on_flashlight)
	player.shot_fired.connect(_on_shot)
	player.downed.connect(func() -> void: show_toast("Explorer down — press R to reset", 999.0))
	enemy.hp_changed.connect(func(_hp: int, _max: int) -> void: _refresh_enemy())
	enemy.state_changed.connect(func(_s: int) -> void: _refresh_enemy())
	_on_player_health(player.hp, player.max_hp)
	_on_flashlight(player.flashlight_on)
	_refresh_enemy()


func set_fixture_name(fixture: String, ai_on: bool) -> void:
	fixture_label.text = "Enemy spot: %s · AI %s" % [fixture, "on" if ai_on else "paused"]


func show_toast(text: String, seconds := 2.0) -> void:
	toast_label.text = text
	toast_label.visible = true
	_toast_left = seconds


func hide_toast() -> void:
	toast_label.visible = false
	_toast_left = 0.0


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			toast_label.visible = false
	if player == null:
		return
	dash_bar.value = (1.0 - player.dash.cooldown_ratio()) * 100.0
	var mouse := get_viewport().get_mouse_position()
	reticle.position = mouse - reticle.size * 0.5
	reticle.texture = _tex_blocked if player.aim_blocked else _tex_clear
	debug_label.text = "FPS %d\npos (%.1f, %.2f, %.1f)\nfloor %s · aim %s" % [
		Engine.get_frames_per_second(),
		player.global_position.x, player.global_position.y, player.global_position.z,
		"yes" if player.is_on_floor() else "no", player.aim_kind]


func _on_player_health(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_label.text = "HP %d / %d" % [hp, max_hp]


func _on_flashlight(on: bool) -> void:
	flashlight_label.text = "Flashlight [F]: %s" % ("ON" if on else "OFF")


func _on_shot(res: Dictionary) -> void:
	var text := "Shot: miss"
	if res.get("hit", false):
		var c = res.collider
		if c is Node and (c as Node).is_in_group("enemy"):
			text = "Shot: HIT enemy"
		elif c is Node:
			text = "Shot: blocked by %s" % (c as Node).name
	shot_label.text = text


func _refresh_enemy() -> void:
	if enemy:
		enemy_label.text = "Bug HP %d / %d · %s" % [enemy.hp, enemy.max_hp, enemy.state_name()]
