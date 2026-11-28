extends RefCounted
## Dash duration, cooldown, hold/spam behaviour, buffer; fire-rate limiter.

const DT := 1.0 / 60.0


func run(t) -> void:
	var dash := DashController.new(0.18, 0.65, 0.1)
	t.check(dash.is_ready(), "dash ready at start")
	t.check(dash.request(Vector3(1, 0, 0)), "first request starts dash")
	t.check(dash.is_active(), "dash active after start")
	t.check(not dash.request(Vector3(1, 0, 0)), "second request during dash is rejected")

	var active_frames := 0
	while dash.is_active() and active_frames < 100:
		dash.tick(DT)
		active_frames += 1
	t.near(active_frames * DT, 0.18, DT + 1e-6, "dash lasts 0.18 s of physics time")
	t.check(not dash.is_ready(), "cooldown running after dash")
	t.near(dash.cooldown_left(), 0.65, 1e-6, "cooldown 0.65 s starts when dash ends")

	# Spamming the key every frame during cooldown never starts a dash early.
	dash.buffer_window = 0.0
	var spam_frames := 0
	var restarted := false
	while spam_frames < 200:
		if dash.request(Vector3(0, 0, 1)):
			restarted = true
			break
		dash.tick(DT)
		spam_frames += 1
	t.near(spam_frames * DT, 0.65, DT * 1.5, "spammed dash restarts only after cooldown")
	t.check(restarted, "dash available again after cooldown")
	t.check(dash.direction.is_equal_approx(Vector3(0, 0, 1)), "new dash uses new direction")

	# Buffer: press slightly before cooldown ends -> dash fires when ready.
	var d2 := DashController.new(0.18, 0.65, 0.1)
	d2.request(Vector3.RIGHT)
	for i in 11:
		d2.tick(DT)
	var frames_until_ready := ceili(d2.cooldown_left() / DT)
	for i in frames_until_ready - 3:
		d2.tick(DT)
	t.check(not d2.request(Vector3.LEFT), "early press is buffered, not instant")
	var started := false
	for i in 6:
		if d2.tick(DT):
			started = true
			break
	t.check(started and d2.is_active(), "buffered press starts dash once ready")

	# Zero direction never starts a dash.
	var d3 := DashController.new()
	t.check(not d3.request(Vector3.ZERO), "zero direction ignored")

	# Fire rate limiter: >= 0.24 s between shots while the trigger is held.
	var fire := CooldownTimer.new(0.24)
	var shot_frames: Array[int] = []
	for i in 60:  # one second of holding the trigger
		if fire.is_ready():
			fire.trigger()
			shot_frames.append(i)
		fire.tick(DT)
	var min_gap := 999
	for i in range(1, shot_frames.size()):
		min_gap = mini(min_gap, shot_frames[i] - shot_frames[i - 1])
	t.check(shot_frames.size() == 4, "holding fire 1 s at 0.24 s interval = 4 shots", str(shot_frames))
	t.check(min_gap * DT >= 0.24 - 1e-6, "shots never closer than 0.24 s", "min gap %.3f s" % (min_gap * DT))
