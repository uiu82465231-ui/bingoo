class_name WildlifeBody
extends StaticBody3D
## Hittable, target-lockable body for alien wildlife, cave fauna, wetland moths,
## aquatic creatures, and territorial guardians. Provides full-body LAYER_ENEMY
## collision, instant visual/audio hit feedback, damage popups, and optional
## next-phase resource drop hooks on defeat.

signal hit_taken(amount: int, remaining_hp: int)
signal defeated(body: WildlifeBody)

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

@export var species_id := "wildlife"
@export var display_name := "Alien Creature"
@export var max_hp := 3
@export var hit_radius := 0.68
@export var hit_height := 1.35
@export var hit_center_y := 0.68
@export var hit_color := Color(0.55, 0.96, 1.0, 0.9)
@export var drop_item_id := ""
@export var drop_count := 1
@export var stable_loot_id := ""

var hp := 3
## 4W-05B: true for a creature that attacks the explorer (underground hunters, the Abyss lantern stalker, the Crystal Guardian,
## AETHRON's defense drones). Only these, Phase 4O enemies and 1B bugs take the Venom burn or count as Arc-hop / Blade-sweep
## secondaries; passive wildlife is hit only when the explorer locks it on purpose. Set at the spawn site; never saved.
var combat_hostile := false
var _col: CollisionShape3D
var _flash_left := 0.0


func _ready() -> void:
	hp = max_hp
	add_to_group("enemy")
	collision_layer = ShotResolver.LAYER_ENEMY
	collision_mask = 0
	_ensure_collider()
	_check_persisted_defeat()


func _host_scene() -> Node:
	if not is_inside_tree():
		return null
	var sc := get_tree().current_scene
	if sc != null:
		return sc
	for ch in get_tree().root.get_children():
		if ch.get("harvest_ctl") != null or ch.get("state") != null:
			return ch
	return null


func _check_persisted_defeat() -> void:
	var sc := _host_scene()
	if sc == null or sc.get("state") == null or sc.state.get("res4j") == null:
		return
	var lid := stable_loot_id if stable_loot_id != "" else "loot_%s_%s" % [species_id, name]
	if sc.state.res4j.is_creature_defeated(lid):
		hp = 0
		collision_layer = 0
		hide()


func configure(p_species: String, p_name: String, p_hp: int, p_radius := 0.68, p_height := 1.35, p_center_y := -1.0, p_color := Color(0.55, 0.96, 1.0, 0.9)) -> void:
	species_id = p_species
	display_name = p_name
	max_hp = maxi(1, p_hp)
	hp = max_hp
	hit_radius = maxf(0.42, p_radius)
	hit_height = maxf(0.75, p_height)
	hit_center_y = p_center_y if p_center_y >= 0.0 else hit_height * 0.5
	hit_color = p_color
	if _col != null:
		_sync_collider()


func _ensure_collider() -> void:
	if _col != null:
		_sync_collider()
		return
	_col = CollisionShape3D.new()
	_col.name = "HitCollider"
	add_child(_col)
	_sync_collider()


func _sync_collider() -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = hit_radius
	cyl.height = hit_height
	_col.shape = cyl
	_col.position = Vector3(0.0, hit_center_y, 0.0)


func is_alive() -> bool:
	return hp > 0 and visible


func aim_center() -> Vector3:
	return global_position + Vector3.UP * hit_center_y


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		_set_sprite_tint(Color.WHITE)


func _set_sprite_tint(col: Color) -> void:
	for ch in get_children():
		if ch is Sprite3D:
			(ch as Sprite3D).modulate = col
		elif ch is ForestProp and (ch as ForestProp).sprite:
			(ch as ForestProp).sprite.modulate = col


func _spawn_popup(text: String, col: Color) -> void:
	if not is_inside_tree():
		return
	var host_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	if host_parent == null:
		return
	var pop := Label3D.new()
	pop.text = text
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = 34
	pop.outline_size = 9
	pop.pixel_size = 0.0052
	pop.no_depth_test = true
	pop.render_priority = 16
	pop.modulate = col
	host_parent.add_child(pop)
	pop.global_position = global_position + Vector3(0.0, hit_center_y + hit_height * 0.45, 0.0)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "global_position:y", pop.global_position.y + 0.85, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.65).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)


func apply_shot(damage: int, _result: Dictionary = {}) -> void:
	if hp <= 0 or not is_visible_in_tree():
		return
	var dealt := maxi(1, damage)
	hp = maxi(0, hp - dealt)
	_flash_left = 0.14
	_set_sprite_tint(Color(1.0, 0.45, 0.45, 1.0))
	if is_inside_tree():
		var fx_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		if fx_parent:
			ActionJuiceScript.spawn_burst(fx_parent, aim_center(), hit_color, 7 if hp > 0 else 14, 2.2 if hp > 0 else 3.0, 0.10, 0.32)
		SfxSynthScript.play_tone(self, &"ore_hit" if hp > 0 else &"deposit")
	hit_taken.emit(dealt, hp)
	if hp > 0:
		_spawn_popup("-%d (%d/%d)" % [dealt, hp, max_hp], Color(1.0, 0.72, 0.45))
		return
	_spawn_popup("%s defeated" % display_name, Color(0.55, 1.0, 0.82))
	_grant_optional_drop()
	collision_layer = 0
	hide()
	if is_inside_tree():
		var sc := _host_scene()
		if sc != null and sc.get("harvest_ctl") != null and sc.harvest_ctl.has_method("on_wildlife_defeated"):
			sc.harvest_ctl.on_wildlife_defeated(self)
	defeated.emit(self)


func _grant_optional_drop() -> void:
	if drop_item_id.is_empty() or drop_count <= 0 or not is_inside_tree():
		return
	var sc := get_tree().current_scene
	if sc == null or sc.get("state") == null or sc.state.get("bag") == null:
		return
	if sc.state.bag.space_for(drop_item_id) >= drop_count:
		sc.state.bag.add(drop_item_id, drop_count)
		var iname := String(sc._db.item(drop_item_id).get("name", drop_item_id)) if sc.get("_db") != null else drop_item_id
		if sc.get("hud") != null:
			sc.hud.show_toast("+%d %s" % [drop_count, iname], 2.0)
