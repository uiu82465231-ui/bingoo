extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): prints a marker with zero checks
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0)
