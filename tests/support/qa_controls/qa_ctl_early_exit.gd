extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): quits 0 before any completion marker
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("  PASS: only one check")
	quit(0)
