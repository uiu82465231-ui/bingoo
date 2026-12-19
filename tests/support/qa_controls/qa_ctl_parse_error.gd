extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): parse error in the script
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var x: int = "not an int"
	print("RESULT: 1 passed, 0 failed")
	quit(0)
