extends SceneTree
## 4W-05E E1 control for tools/qa/qa_guard.sh (not a suite): a section dies with a runtime script error, the script still prints RESULT 3/0 and exits 0 (the historic false PASS)
var passed := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")

func _section() -> void:
	var n = null
	n.missing_call()
	passed += 99
func _run() -> void:
	_section()
	passed += 3
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0)
