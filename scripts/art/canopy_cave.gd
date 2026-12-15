extends RefCounted
## Dressing never creates collision shapes. The rock retains a low sill on the
## camera side so a player at the shaft can still see the return marker.

const SEAMS := ["a47cd3","7cc79b","56d4e0","fa8764","f4c367"]
const STONE := ["483a65","354a51","2e4567","623854","524368"]

static func rock(original: Material, layer: int, wall: bool) -> Material:
	if SpriteManifest.study_id() != "B":
		return original
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/canopy_cavern.gdshader")
	mat.set_shader_parameter("wall", wall)
	mat.set_shader_parameter("stratum", layer)
	mat.set_shader_parameter("stone", Color(STONE[layer-1]))
	mat.set_shader_parameter("vein", Color(SEAMS[layer-1]))
	return mat


static func lower_lip(mesh: MeshInstance3D, sz: Vector3) -> void:
	if SpriteManifest.study_id() != "B" or sz.y < 1.0:
		return
	mesh.scale.y = .56 / sz.y
	mesh.position.y -= (sz.y - .56) * .5


## Non-solid low growth/deposits at existing banks and vents. No RNG or physics.
static func fringe(parent: Node3D, pos: Vector3, level: int, variant: int) -> void:
	if SpriteManifest.study_id() != "B":
		return
	var id := "env.cave.l%d_kit"%level
	var frames: Array = AssetLibrary4V.sheet_frames(id).get("props",[]) if level>0 and AssetLibrary4V.is_filled(id) else []
	var art: Texture2D = frames[variant] if frames.size()==4 else CanopyFacing.frame("bank_%d"%level,variant,0,4,Vector2i(128,128),1)
	if not art:
		return
	var prop := ForestProp.new()
	prop.name = "BankFringe"
	prop.asset_key = ""
	prop.custom_texture = art
	prop.custom_pivot_px = Vector2(64,120)
	prop.pixel_size = .0092
	prop.occlude_fade = true
	prop.position = pos
	parent.add_child(prop)


static func bubbles(parent: Node3D, pos: Vector3) -> void:
	ActionJuice.play_strip(parent,parent.to_global(pos),4,.82,true)
