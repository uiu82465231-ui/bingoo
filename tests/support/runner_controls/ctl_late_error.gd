extends RefCounted
## 4W-05E negative control: a script error raised by a callback AFTER the suite returned (outside its window) must fail the run.
func run(runner) -> void:
	runner.check(true, "control: suite itself is fine")
	runner.set_meta("ctl_keep", self)   # the suite object must outlive run() or the callback never fires
	runner.process_frame.connect(_late, CONNECT_ONE_SHOT)
func _late() -> void:
	var n = null
	n.late_call()
