extends RefCounted
## Negative control: unexpected script termination (null access after an await) must fail the run.
var t
func run(runner) -> void:
	t = runner
	t.check(true, "control: first")
	await t.process_frame
	var n = null
	n.some_method()
	t.check(true, "never reached")
