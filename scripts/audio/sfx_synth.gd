extends Node
class_name SfxSynth

## Procedural sci-fi, industrial & weather ambient SFX synthesizer (Phase 1B–4P).
## Zero external audio files, cached AudioStreamWAVs, voice-limited (MAX_VOICES=8),
## distance attenuation support, and safe no-op in headless mode. Works on Windows + WebGL 2.

const SAMPLE_RATE: int = 22050
const MAX_VOICES: int = 8

static var _cache: Dictionary = {}
static var _active_voices: int = 0
## Phase 4U QA: every request is counted by kind (also in headless, where nothing plays); `dropped` counts
## requests refused by the voice limit.
static var requests: Dictionary = {}
static var dropped: int = 0
## Phase 4V: per-bus voices, repeat guard and counters (requests per bus, guarded repeats, peak voices).
const REPEAT_GUARD_MS := 45
static var _bus_voices: Dictionary = {}
static var _last_start: Dictionary = {}
static var bus_requests: Dictionary = {}
static var guarded: int = 0
static var peak_voices: int = 0
## Phase 4U weapon identity: weapon_id -> synth kind.
const WEAPON_KINDS := {
	"pulse_rifle": &"wpn_pulse", "plasma_shotgun": &"wpn_shotgun", "crystal_resonance_weapon": &"wpn_lance",
	"venom_pulse_weapon": &"wpn_venom", "arc_blaster": &"wpn_arc", "plasma_blade": &"wpn_blade",
	"tidal_pulse_weapon": &"wpn_tidal",
}
const GUARDIAN_CUES := {"vespara": &"gdn_vespara_warn", "kryolith": &"gdn_kryolith_warn", "neravoss": &"gdn_neravoss_warn"}


static func play_tone(parent: Node, kind: StringName, volume_db := -8.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	requests[kind] = int(requests.get(kind, 0)) + 1
	var bus := AudioBuses4V.bus_for_kind(kind)
	bus_requests[bus] = int(bus_requests.get(bus, 0)) + 1
	if not admit(kind, bus, Time.get_ticks_msec()):
		return
	if DisplayServer.get_name() == "headless":
		release(bus)
		return
	var stream := _get_wav(kind)
	if stream == null:
		release(bus)
		return
	AudioBuses4V.ensure()
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = bus
	parent.add_child(player)
	player.finished.connect(func() -> void:
		release(bus)
		if is_instance_valid(player):
			player.queue_free()
	)
	player.tree_exiting.connect(func() -> void:
		if player.playing:
			release(bus)
	)
	player.play()


## Phase 4V voice accounting (pure, so QA can drive it in headless): a request is refused when all voices are
## busy, when its bus is at its own limit, or when the same kind already started within REPEAT_GUARD_MS
## (rapid fire / multi-ray shots no longer stack copies of one sound). Every admitted voice is released once.
static func admit(kind: StringName, bus: String, now_ms: int) -> bool:
	if _active_voices >= MAX_VOICES or int(_bus_voices.get(bus, 0)) >= int(AudioBuses4V.VOICE_LIMITS.get(bus, MAX_VOICES)):
		dropped += 1
		return false
	if _last_start.has(kind) and now_ms - int(_last_start[kind]) < REPEAT_GUARD_MS:
		guarded += 1
		return false
	_last_start[kind] = now_ms
	_active_voices += 1
	_bus_voices[bus] = int(_bus_voices.get(bus, 0)) + 1
	peak_voices = maxi(peak_voices, _active_voices)
	return true


static func release(bus: String) -> void:
	_active_voices = maxi(0, _active_voices - 1)
	_bus_voices[bus] = maxi(0, int(_bus_voices.get(bus, 0)) - 1)


static func active_voices() -> int:
	return _active_voices


static func reset_voices() -> void:
	_active_voices = 0
	_bus_voices.clear()
	_last_start.clear()


static func play_at_distance(parent: Node, kind: StringName, dist_m: float, max_m := 24.0, base_db := -8.0) -> void:
	if dist_m >= max_m:
		return
	var atten := clampf(1.0 - dist_m / maxf(1.0, max_m), 0.05, 1.0)
	var db := base_db + linear_to_db(atten)
	play_tone(parent, kind, db)


static func _get_wav(kind: StringName) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind] as AudioStreamWAV
	var w := _build_wav(kind)
	_cache[kind] = w
	return w


static func _build_wav(kind: StringName) -> AudioStreamWAV:
	var duration := 0.28
	match kind:
		&"ship_startup":
			duration = 1.3
		&"ship_ignition", &"ship_departure":
			duration = 2.2
		&"pod_open":
			duration = 0.55
		&"lumen_chime", &"lumen_work":
			duration = 0.42
		&"deposit":
			duration = 0.32
		&"switch_clack":
			duration = 0.14
		&"blueprint_stamp":
			duration = 0.36
		&"shipyard_weld":
			duration = 0.48
		&"lift_whir":
			duration = 0.40
		&"machine_hum":
			duration = 0.45
		&"ambient_rain", &"ambient_wind":
			duration = 0.85
		&"wpn_pulse", &"wpn_arc":
			duration = 0.16
		&"wpn_shotgun":
			duration = 0.30
		&"wpn_lance", &"wpn_tidal":
			duration = 0.38
		&"wpn_venom", &"wpn_blade":
			duration = 0.22
		&"gdn_vespara_warn", &"gdn_kryolith_warn", &"gdn_neravoss_warn":
			duration = 0.60
		&"hit_wood", &"hit_crystal", &"hit_organic":
			duration = 0.20
		&"ui_click":
			duration = 0.06
		&"ui_open", &"ui_close":
			duration = 0.16
		&"discovery", &"capture", &"beacon_travel":
			duration = 0.70
		&"craft_done", &"level_up":
			duration = 0.45
		&"victory_sting":
			duration = 1.40
		&"raid_alarm", &"suit_alarm":
			duration = 0.90
		&"creature_call":
			duration = 0.40
	var count := int(float(SAMPLE_RATE) * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42 + String(kind).hash()
	var prev := 0.0

	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := clampf(1.0 - (t / duration), 0.0, 1.0)
		var fade_in := smoothstep(0.0, minf(0.05, duration * 0.2), t)
		var sample := 0.0
		match kind:
			&"ship_startup":
				var hz := 84.0 if t < 0.42 else (128.0 if t < 0.82 else 182.0)
				var segment := minf(fmod(t, 0.42) * 14.0, 1.0)
				sample = (0.21 * sin(TAU * hz * t) + 0.09 * sin(TAU * hz * 2.0 * t)) * segment * env
			&"ship_ignition", &"ship_departure":
				prev = lerpf(prev, rng.randf_range(-1.0, 1.0), 0.18)
				var low := sin(TAU * (52.0 * t + 24.0 * t * t))
				var spool := smoothstep(0.03, 0.43, t) * env * env
				sample = (prev * 0.44 + low * 0.28) * spool
			&"pod_open":
				var latch := sin(TAU * 180.0 * t) * exp(-t * 28.0) * 0.65
				var hiss := rng.randf_range(-1.0, 1.0) * smoothstep(0.04, 0.14, t) * env * 0.25
				var hum := sin(TAU * (320.0 + 260.0 * t) * t) * env * 0.28
				sample = latch + hiss + hum
			&"lumen_chime", &"lumen_work":
				var freq := 587.33 if t < 0.16 else 880.0
				if kind == &"lumen_work":
					freq = 880.0 if t < 0.16 else 587.33
				sample = (sin(TAU * freq * t) * 0.55 + sin(TAU * freq * 1.5 * t) * 0.25) * env * env
			&"ore_hit":
				sample = (sin(TAU * 1120.0 * t) * 0.45 + sin(TAU * 1680.0 * t) * 0.30) * exp(-t * 18.0)
			&"deposit":
				var f2 := 440.0 if t < 0.12 else 659.25
				sample = sin(TAU * f2 * t) * env * 0.45
			&"switch_clack":
				# Crisp industrial breaker snap
				var click := sin(TAU * 240.0 * t) * exp(-t * 45.0) * 0.7
				var spark := rng.randf_range(-1.0, 1.0) * exp(-t * 32.0) * 0.28
				sample = click + spark
			&"blueprint_stamp":
				# Three-step holographic confirmation pulse
				var bf := 523.25 if t < 0.11 else (659.25 if t < 0.22 else 783.99)
				sample = (sin(TAU * bf * t) * 0.42 + sin(TAU * bf * 2.0 * t) * 0.16) * env * fade_in
			&"shipyard_weld":
				# Arc-weld crackle + deep resonant hull lock
				var arc := rng.randf_range(-1.0, 1.0) * exp(-t * 9.0) * 0.24
				var lock := sin(TAU * (150.0 + 90.0 * t) * t) * env * 0.42
				var chime := sin(TAU * 740.0 * t) * smoothstep(0.18, 0.24, t) * env * 0.32
				sample = arc + lock + chime
			&"lift_whir":
				# Smooth hydraulic/electric vertical lift servo
				var f_up := 190.0 + 180.0 * (t / duration)
				sample = (sin(TAU * f_up * t) * 0.35 + sin(TAU * f_up * 2.0 * t) * 0.12) * fade_in * env
			&"machine_hum":
				# Soft warm industrial turbine hum
				sample = (sin(TAU * 110.0 * t) * 0.30 + sin(TAU * 165.0 * t) * 0.16) * fade_in * env
			&"ambient_rain":
				# Low-passed alien rainfall patter
				var white := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, white, 0.18)
				sample = prev * 0.26 * fade_in * env
			&"ambient_wind":
				# Gentle shimmering spore-breeze gust
				var w2 := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, w2, 0.08)
				var tone := sin(TAU * (260.0 + 40.0 * sin(TAU * 1.5 * t)) * t) * 0.08
				sample = (prev * 0.22 + tone) * fade_in * env
			# --- Phase 4U weapon families (each a distinct envelope / spectrum) ---
			&"wpn_pulse":
				# Short energy pulse: falling square-ish tone.
				var fp := 980.0 - 2400.0 * t
				sample = signf(sin(TAU * fp * t)) * 0.22 * exp(-t * 22.0)
			&"wpn_shotgun":
				# Heavy close-range blast: noise burst + low thump.
				var nz := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, nz, 0.35)
				sample = prev * 0.55 * exp(-t * 14.0) + sin(TAU * 70.0 * t) * 0.45 * exp(-t * 10.0)
			&"wpn_lance":
				# Resonant beam: two detuned sines with a slow swell.
				sample = (sin(TAU * 660.0 * t) + sin(TAU * 667.0 * t) * 0.8 + sin(TAU * 1320.0 * t) * 0.3) * 0.18 * fade_in * env
			&"wpn_venom":
				# Organic energy burst: wobbling mid tone + wet noise.
				var wob := 420.0 + 90.0 * sin(TAU * 28.0 * t)
				var wet := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, wet, 0.12)
				sample = sin(TAU * wob * t) * 0.3 * env + prev * 0.2 * env
			&"wpn_arc":
				# Electric discharge: crackle bursts.
				var crack := rng.randf_range(-1.0, 1.0) if rng.randf() < 0.35 else 0.0
				sample = crack * 0.5 * exp(-t * 16.0) + sin(TAU * 1800.0 * t) * 0.12 * env
			&"wpn_blade":
				# Energy slash: rising swoosh.
				var sw := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, sw, 0.05 + 0.3 * t / duration)
				sample = prev * 0.45 * sin(PI * t / duration) + sin(TAU * (300.0 + 900.0 * t) * t) * 0.12 * env
			&"wpn_tidal":
				# Deep pressure pulse: sub sine sweep + bubbles.
				var sub := sin(TAU * (90.0 - 40.0 * t) * t) * 0.6 * env
				var bub := sin(TAU * (500.0 + 300.0 * sin(TAU * 9.0 * t)) * t) * 0.12 * env
				sample = sub + bub
			# --- Phase 4U Guardian attack anticipation cues ---
			&"gdn_vespara_warn":
				# Insect chitter swell.
				var ch := 0.5 + 0.5 * sin(TAU * 34.0 * t)
				sample = sin(TAU * 1250.0 * t) * ch * 0.28 * fade_in * env + rng.randf_range(-1.0, 1.0) * 0.06 * env
			&"gdn_kryolith_warn":
				# Grinding crystal rumble.
				var gr := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, gr, 0.06)
				sample = prev * 0.5 * fade_in * env + sin(TAU * 55.0 * t) * 0.35 * env + sin(TAU * 1760.0 * t) * 0.05 * env
			&"gdn_neravoss_warn":
				# Deep whale-like call sweeping down.
				sample = sin(TAU * (240.0 - 120.0 * t) * t) * 0.45 * fade_in * env
			# --- Phase 4U material impacts ---
			&"hit_wood":
				sample = (sin(TAU * 220.0 * t) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.2) * exp(-t * 26.0)
			&"hit_crystal":
				sample = (sin(TAU * 2093.0 * t) * 0.35 + sin(TAU * 3136.0 * t) * 0.2) * exp(-t * 12.0)
			&"hit_organic":
				var o := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, o, 0.1)
				sample = prev * 0.45 * exp(-t * 20.0)
			# --- Phase 4V UI / event cues ---
			&"ui_click":
				sample = sin(TAU * 1400.0 * t) * exp(-t * 90.0) * 0.4
			&"ui_open":
				sample = sin(TAU * (520.0 + 900.0 * t) * t) * env * fade_in * 0.3
			&"ui_close":
				sample = sin(TAU * (900.0 - 900.0 * t) * t) * env * 0.3
			&"discovery":
				# Rising three-note shimmer (C E G) over a soft bed.
				var df := 523.25 if t < 0.18 else (659.25 if t < 0.36 else 783.99)
				sample = (sin(TAU * df * t) * 0.35 + sin(TAU * df * 2.0 * t) * 0.1) * env * fade_in
			&"capture":
				var cf := 392.0 + 200.0 * minf(1.0, t * 3.0)
				sample = (sin(TAU * cf * t) * 0.3 + sin(TAU * cf * 1.5 * t) * 0.15) * env
			&"beacon_travel":
				var bw := rng.randf_range(-1.0, 1.0)
				prev = lerpf(prev, bw, 0.1)
				sample = sin(TAU * (200.0 + 1200.0 * t * t) * t) * 0.25 * env + prev * 0.15 * env
			&"craft_done":
				var kf := 659.25 if t < 0.15 else 987.77
				sample = sin(TAU * kf * t) * 0.35 * env
			&"level_up":
				var lf := 440.0 * pow(2.0, floorf(t / 0.09) / 12.0 * 4.0)
				sample = sin(TAU * lf * t) * 0.3 * env
			&"victory_sting":
				# Major chord swell (C-E-G-C) that resolves.
				sample = (sin(TAU * 261.63 * t) + sin(TAU * 329.63 * t) * 0.8 + sin(TAU * 392.0 * t) * 0.7 + sin(TAU * 523.25 * t) * 0.5 * smoothstep(0.3, 0.6, t)) * 0.16 * fade_in * env
			&"raid_alarm", &"suit_alarm":
				var af := 700.0 if fmod(t, 0.3) < 0.15 else 520.0
				sample = signf(sin(TAU * af * t)) * 0.18 * env
			&"creature_call":
				sample = sin(TAU * (600.0 + 220.0 * sin(TAU * 7.0 * t)) * t) * 0.3 * env * fade_in
			_:
				sample = sin(TAU * 520.0 * t) * env * 0.35

		var s16 := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
