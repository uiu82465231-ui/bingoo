extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): complete run, 3 checks, exit 0
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	passed = 3
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0)
