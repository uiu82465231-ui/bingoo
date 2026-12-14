extends RefCounted
## No extra nodes or collision shapes. The rock retains a low sill on the
## camera side so a player at the shaft can still see the return marker.

const SEAMS := ["a47cd3","7cc79b","56d4e0","fa8764","f4c367"]
const STONE := ["483a65","354a51","2e4567","623854","524368"]

static func rock(original: Material, layer: int, wall: bool) -> Material:
	if SpriteManifest.study_id() != "B":
		return original
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/canopy_cavern.gdshader")
	mat.set_shader_parameter("wall", wall)
	mat.set_shader_parameter("stone", Color(STONE[layer-1]))
	mat.set_shader_parameter("vein", Color(SEAMS[layer-1]))
	return mat


static func lower_lip(mesh: MeshInstance3D, sz: Vector3) -> void:
	if SpriteManifest.study_id() != "B" or sz.y < 1.0:
		return
	mesh.scale.y = .56 / sz.y
	mesh.position.y -= (sz.y - .56) * .5
