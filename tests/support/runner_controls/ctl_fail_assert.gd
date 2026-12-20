extends RefCounted
## Negative control: a failed assertion must make the run fail.
var t
func run(runner) -> void:
	t = runner
	t.check(true, "control: first")
	t.check(false, "control: deliberate failure")
