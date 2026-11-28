class_name ShipInterior
extends Area3D
## Walk-in ship. The roof is a separate visual node; it hides whenever the
## explorer stands inside this box and shows again outside. The state is
## recomputed from position every physics frame (not only on enter/exit
## signals), so reset, respawn or loading a save inside the ship can never
## leave the roof stuck.

@export var roof_path: NodePath
@export var zone_path: NodePath   # CollisionShape3D of the wider "on the ship" zone

var roof: Node3D
var _labels: Array[Label3D] = []
var _station_visuals: Array[Node3D] = []
var _shape: BoxShape3D
var _shape_xf: Transform3D
var _zone: BoxShape3D
var _zone_xf: Transform3D


func _ready() -> void:
	roof = get_node_or_null(roof_path) as Node3D
	var ship := get_parent()
	if ship:
		for c in ship.find_children("*", "Label3D", true, false):
			if c is Label3D:
				_labels.append(c as Label3D)
		for st_name in ["BatteryStation", "CargoLocker", "CloneBay", "PetPad"]:
			var st := ship.get_node_or_null(st_name)
			if st == null:
				continue
			for vis_name in ["Visual", "Prop", "Leds", "Ring"]:
				var vis := st.get_node_or_null(vis_name) as Node3D
				if vis:
					_station_visuals.append(vis)
	var cs := get_node("CollisionShape3D") as CollisionShape3D
	_shape = cs.shape as BoxShape3D
	_shape_xf = cs.global_transform
	var z := get_node_or_null(zone_path) as CollisionShape3D
	if z:
		_zone = z.shape as BoxShape3D
		_zone_xf = z.global_transform


func contains(pos: Vector3) -> bool:
	return _inside(_shape, _shape_xf, pos)


## Ship deck + ramp (used for "on the ship" = location ship).
func on_ship(pos: Vector3) -> bool:
	return contains(pos) or (_zone != null and _inside(_zone, _zone_xf, pos))


func update_roof(player_pos: Vector3) -> void:
	var inside := contains(player_pos)
	if roof:
		roof.visible = not inside
	for lbl in _labels:
		lbl.visible = inside
	for vis in _station_visuals:
		vis.visible = inside


func _inside(box: BoxShape3D, xf: Transform3D, pos: Vector3) -> bool:
	if box == null:
		return false
	var local := xf.affine_inverse() * pos
	var h := box.size * 0.5
	return absf(local.x) <= h.x and absf(local.y) <= h.y and absf(local.z) <= h.z
