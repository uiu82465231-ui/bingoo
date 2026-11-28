extends RefCounted
## Player visual priority: Hit > Dash > Shoot > Walk > Idle.


func run(t) -> void:
	t.check(PlayerVisual.select_state(false, false, false, false) == &"idle", "nothing -> idle")
	t.check(PlayerVisual.select_state(false, false, false, true) == &"walk", "moving -> walk")
	t.check(PlayerVisual.select_state(false, false, true, true) == &"shoot", "shoot beats walk")
	t.check(PlayerVisual.select_state(false, true, true, true) == &"dash", "dash beats shoot")
	t.check(PlayerVisual.select_state(true, true, true, true) == &"hit", "hit beats everything")
