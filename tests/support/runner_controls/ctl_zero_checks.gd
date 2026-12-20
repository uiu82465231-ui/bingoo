extends RefCounted
## 4W-05E negative control: a suite that returns without a single check() must fail the run.
func run(_runner) -> void:
	return
