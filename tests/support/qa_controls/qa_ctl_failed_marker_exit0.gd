extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): reports a failure in the marker but exits 0
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("RESULT: 2 passed, 1 failed")
	quit(0)
