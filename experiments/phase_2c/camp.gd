extends Node3D

const Rules := preload("camp_rules.gd")
const REACH := 1.8
var rules := Rules.new()
var feedback := ""
@onready var player: CharacterBody3D = $Explorer

func _ready() -> void:
	InputSetup.ensure_actions()
	refresh()

func _physics_process(_delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.velocity = Vector3(dir.x, 0, dir.y) * 5
	player.move_and_slide()
	player.position = player.position.clamp(Vector3(-9, 0, -7), Vector3(9, 0, 7))
	refresh()

func near(station: Node3D) -> bool:
	return player.position.distance_to(station.position) <= REACH

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if near($Generator) and event.physical_keycode == KEY_E:
		feedback = rules.repair()
	elif near($Trader) and event.physical_keycode == KEY_E:
		feedback = rules.claim()
	elif near($Trader) and event.physical_keycode == KEY_T:
		feedback = rules.trade()
	elif near($Cache) and event.physical_keycode == KEY_R:
		feedback = rules.raid()
	else:
		return
	$Gate.visible = not rules.powered
	$Gate/Solid.set_deferred("disabled", rules.powered)
	refresh()

func refresh() -> void:
	var prompt := "Walk to a station"
	if near($Generator):
		prompt = "E  Repair generator (2 scrap)"
	elif near($Trader):
		prompt = "E  Claim repair reward     T  Trade 1 scrap for 1 cell"
	elif near($Cache):
		prompt = "R  Raid cache (turns camp hostile)"
	$Info.text = "First planet / Relay camp    %s    Scrap %d    Cells %d\nWASD / Arrows    %s\n%s" % [
		Rules.Relation.keys()[rules.relation], rules.inventory.scrap, rules.inventory.cells, prompt, feedback]
