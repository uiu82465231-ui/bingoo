class_name ShortcutGate
extends Node3D
## Vine gate on the dark shortcut. Closed: solid collider + closed arch art.
## Open: collider off, open arch art, mint marker lit. Lumen's light opens it
## (rule in the level controller); a lever on the far side opens it from the
## exit so the shortcut is never a trap.

signal opened(by: String)

@onready var blocker: CollisionShape3D = $Blocker/CollisionShape3D
@onready var closed_art: ForestProp = $Closed
@onready var open_art: ForestProp = $Open
@onready var marker_light: OmniLight3D = $MarkerLight
@onready var marker: MeshInstance3D = $Marker

var is_open := false


func set_open(v: bool, by := "") -> void:
	var was := is_open
	is_open = v
	if blocker:
		blocker.set_deferred("disabled", v)
	if closed_art:
		closed_art.visible = not v
	if open_art:
		open_art.visible = v
	if marker_light:
		marker_light.visible = v
	if marker:
		marker.visible = v
	if v and not was:
		opened.emit(by)
