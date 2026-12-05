extends SceneTree
## Run one tests/<unit|integration> suite alone: godot --headless --path . -s res://tools/qa/run_suite.gd -- res://tests/unit/test_x.gd
var passed := 0
var failed := 0
func check(c: bool, n: String, d := "") -> bool:
	if c: passed += 1; print("  ok   ", n)
	else: failed += 1; print("  FAIL ", n, " :: ", d)
	return c
func near(a: float, b: float, tol: float, n: String) -> bool:
	return check(absf(a-b) <= tol, n)
func _initialize():
	var path := OS.get_cmdline_user_args()[0]
	var s = load(path).new()
	await s.run(self)
	print("RESULT %d passed %d failed" % [passed, failed])
	quit(1 if failed else 0)
