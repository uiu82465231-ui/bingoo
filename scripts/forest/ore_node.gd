class_name OreNode
extends Interactable
## Mineable ore. Charges live in GameState1B (by stable node id); this node
## only shows them. Depleted nodes dim and stop glowing.

@export var item_id := "ore_cyan"
@export var glow_color := Color(0.3, 1.0, 0.9)
## Phase 2B: placeholder tint (spore crystal reuses the cyan sprite) and name.
@export var tint := Color.WHITE
@export var ore_label := ""

@onready var prop: ForestProp = $Prop
@onready var glow: OmniLight3D = $Glow


func _ready() -> void:
	super()
	kind = "ore"
	needs_facing = true


func show_charges(charges: int) -> void:
	enabled = charges > 0
	if prop and prop.sprite:
		prop.sprite.modulate = tint if charges > 0 else Color(0.35, 0.35, 0.4, 1)
	if glow:
		glow.visible = charges > 0
	var label := ore_label if ore_label != "" else ("violet ore" if item_id == "ore_violet" else "cyan ore")
	prompt = "Mine %s (%d left)" % [label, charges]
