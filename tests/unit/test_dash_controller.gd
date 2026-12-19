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

	# Fire rate limiter (4W-01A): while the trigger is held the AVERAGE gap is exactly the interval (the overshoot of the tick
	# that made the weapon ready is credited to the next shot). Before 4W-01A every gap was rounded up to 15 ticks (0.25 s)
	# and this check said "4 shots in 1 s, every gap >= 0.24 s"; that pinned the rounding error, not the configured rate.
	# Now: 5 shots in the first second (t = 0 .. 0.97 s), a single gap may be one tick short of 0.24 s, the mean is 0.24 s,
	# and no window ever holds more shots than the interval allows (no burst).
	var fire := CooldownTimer.new(0.24)
	var shot_frames: Array[int] = []
	for i in 600:  # ten seconds of holding the trigger
		if fire.is_ready():
			fire.trigger()
			shot_frames.append(i)
		fire.tick(DT)
	var min_gap := 999
	for i in range(1, shot_frames.size()):
		min_gap = mini(min_gap, shot_frames[i] - shot_frames[i - 1])
	var first_second := shot_frames.filter(func(f: int) -> bool: return f < 60).size()
	t.check(first_second == 5, "holding fire 1 s at 0.24 s interval = 5 shots (t = 0, .25, .48, .73, .97)", str(shot_frames.slice(0, 6)))
	t.check(min_gap * DT >= 0.24 - DT - 1e-6, "no gap shorter than the interval minus one physics tick", "min gap %.3f s" % (min_gap * DT))
	var mean_gap := float(shot_frames[-1] - shot_frames[0]) * DT / float(shot_frames.size() - 1)
	t.check(absf(mean_gap - 0.24) < 0.003, "mean gap over 10 s = 0.24 s", "mean %.4f s" % mean_gap)
	var burst_ok := true
	for i in shot_frames.size():
		for j in range(i + 1, shot_frames.size()):
			var span := float(shot_frames[j] - shot_frames[i]) * DT
			if float(j - i) > floor((span + DT) / 0.24 + 1e-6):
				burst_ok = false
	t.check(burst_ok, "no window of time holds more shots than interval allows (no banked shots)")
