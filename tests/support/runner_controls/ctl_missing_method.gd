extends RefCounted
## Negative control: calling a nonexistent method (the 4W-03B-01 case) must fail the run.
var t
func run(runner) -> void:
	t = runner
	t.check(true, "control: first")
	var db := ContentDB.load_default()
	t.check(db.has_recipe("x"), "never reached")
	t.check(true, "never reached 2")
