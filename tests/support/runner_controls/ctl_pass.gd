extends RefCounted
## Positive control for the runner: a normal suite with an await.
var t
func run(runner) -> void:
	t = runner
	t.check(true, "control: first")
	await t.process_frame
	t.check(1 + 1 == 2, "control: after an await")
