class_name ExpeditionS15
extends RefCounted

const ENCOUNTERS := {
	"neravoss": {"name": "Tidal Conduit", "part": "thruster_core", "region": "Alien Sea · dive at the reef pool [V]",
		"tint": Color("42ddff"), "hp": 255.0, "prep": "Pressure Seal · Oxygen Capsules",
		"phases": ["Tidal Contact", "Pressure Surge", "Deep Resonance"]},
	"vespara": {"name": "Spore Sovereign", "part": "life_support_regulator", "region": "Xenogrove · west clearing",
		"tint": Color("ed65f7"), "hp": 260.0, "prep": "Spore Filter · Power Cells",
		"phases": ["Grove Contact", "Resonating Bloom", "Spore Saturation"]},
	"kryolith": {"name": "Rift Monolith", "part": "quantum_nav_core", "region": "Crystal Highlands · southern passage from the Alien Sea pool",
		"tint": Color("b68cff"), "hp": 300.0, "prep": "Thermal Protection · Headlamp · Oxygen Capsules",
		"phases": ["Rift Contact", "Gravity Lens", "Rift Cascade"]},
}
const TIDAL_ARENA := {"home": Vector3(52, 0, -43), "rect": Rect2(45, -47, 14, 9),
	"chunk": "ShallowGlowReef", "underwater": true}
const REEF_VENT := Vector3(52, 0, -35.5)

# Retain the 4W attack IDs for reports and the existing weapon effects.
const ATTACKS := {
	"tidal_charge": {"name": "DIRECTIONAL BURST", "moves_boss": false, "min_range": 0.0, "damage": 1},
	"pressure_pulse": {"name": "TIDAL WAVE", "shape": "quake", "radius": 2.4, "ring_outer": 4.9,
		"second_wave_from_phase": 1, "wave_delay_s": 0.55, "heavy": true},
	"current_surge": {"name": "HYDROPLASMA SWEEP", "shape": "sweep", "radius": 5.0, "damage": 1,
		"pull_speed": 0.0, "execute_s": 0.2, "telegraph_s": 1.2, "recover_s": 1.65},
	"claw_rush": {"name": "SPORE RING", "shape": "quake", "radius": 1.8, "ring_outer": 3.6,
		"second_wave_from_phase": 1, "wave_delay_s": 0.5, "min_range": 0.0, "moves_boss": false},
	"sweeping_claw": {"name": "RESONANCE PULSE", "shape": "circle", "radius": 2.7, "telegraph_s": 1.0},
	"spore_bloom": {"name": "SPORE SECTORS", "hazard_s": 2.8, "recover_s": 1.45},
	"crystal_quake": {"name": "GRAVITY PULSE", "radius": 2.6, "ring_outer": 5.1, "second_wave_from_phase": 1},
	"resonance_beam": {"name": "RIFT BEAM", "shape": "sweep", "radius": 7.0, "execute_s": 0.2, "recover_s": 1.5},
	"crystal_eruption": {"name": "CRYSTALLINE ERUPTION", "recover_s": 1.55},
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func encounter_attacks(gid: String) -> Dictionary:
	var config := GuardianAttacks4W.guardian(gid).duplicate(true)
	for aid in config.attacks:
		config.attacks[aid].merge(ATTACKS[aid], true)
	# A player at any phase can see the full move set.
	var cycle: Array = config.attacks.keys()
	config.patterns = [cycle.duplicate(), cycle.duplicate(), cycle.duplicate()]
	return config


static func material(tint: Color, emissive := false) -> StandardMaterial3D:
	var key := [tint, emissive]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.55
		mat.emission_enabled = emissive
		mat.emission = tint
		mat.emission_energy_multiplier = 0.85
		_materials[key] = mat
	return _materials[key]


static func geometry(parent: Node3D, shape: String, offset: Vector3, size: Vector3,
		tint: Color, emissive := false) -> MeshInstance3D:
	if not _meshes.has(shape):
		var mesh: PrimitiveMesh
		match shape:
			"ring":
				var ring := TorusMesh.new()
				ring.inner_radius = 0.38
				ring.outer_radius = 0.50
				ring.rings = 24
				ring.ring_segments = 8
				mesh = ring
			"hex", "crystal":
				var prism := CylinderMesh.new()
				prism.radial_segments = 6 if shape == "hex" else 4
				prism.rings = 0
				prism.height = 1.0
				prism.top_radius = 0.5 if shape == "hex" else 0.0
				mesh = prism
			_:
				mesh = BoxMesh.new()
		_meshes[shape] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = _meshes[shape]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.material_override = material(tint, emissive)
	instance.position = offset
	instance.scale = size
	parent.add_child(instance)
	return instance


static func boss_body(parent: Node3D, gid: String) -> Node3D:
	var body := Node3D.new()
	body.position.y = 1.4
	parent.add_child(body)
	var tint: Color = ENCOUNTERS[gid].tint
	var dark := tint.darkened(0.81)
	geometry(body, "crystal", Vector3.ZERO, Vector3(0.85, 1.2, 0.85), tint, true)
	geometry(body, "crystal", Vector3.DOWN * 0.27, Vector3(0.72, 0.54, 0.72), tint, true).rotation.z = PI
	match gid:
		"neravoss":
			geometry(body, "ring", Vector3.ZERO, Vector3(2.65, 0.72, 2.65), dark).rotation.x = 0.52
			geometry(body, "ring", Vector3.ZERO, Vector3(2.12, 0.64, 2.12), tint, true).rotation.z = -0.62
			for index in 4:
				var turn := float(index) * TAU / 4.0
				geometry(body, "hex", Vector3(cos(turn), 0, sin(turn)), Vector3(0.47, 0.42, 0.47), dark)
		"vespara":
			for index in 6:
				var turn := float(index) * TAU / 6.0
				var axis := Vector3(cos(turn), 0, sin(turn))
				var petal := geometry(body, "hex", axis * 0.74, Vector3(0.66, 0.28, 0.92), dark)
				petal.rotation = Vector3(0.37, -turn, 0.32)
				geometry(body, "hex", axis * 0.89 + Vector3.UP * 0.14, Vector3(0.36, 0.12, 0.59), tint, true)
			geometry(body, "ring", Vector3.DOWN * 0.29, Vector3(2.24, 0.54, 2.24), dark)
		"kryolith":
			geometry(body, "hex", Vector3.DOWN * 0.68, Vector3(0.78, 0.46, 0.78), dark)
			geometry(body, "crystal", Vector3.UP * 0.73, Vector3(0.73, 0.82, 0.73), dark)
			for index in 3:
				var turn := float(index) * TAU / 3.0
				geometry(body, "crystal", Vector3(cos(turn), -0.2, sin(turn)), Vector3(0.38, 0.75, 0.38), tint, true)
	return body
