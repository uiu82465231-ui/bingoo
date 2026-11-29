extends Node
class_name SfxSynth

## Zero-asset procedural sci-fi SFX synthesizer (Pod unlock hiss, Lumen chime, ore clink, cargo deposit).
## Safe in headless mode (no-ops cleanly if audio driver is dummy) and works on Windows + WebGL 2.

const SAMPLE_RATE: int = 22050


static func play_tone(parent: Node, kind: StringName) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var stream := _build_wav(kind)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -8.0
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func _build_wav(kind: StringName) -> AudioStreamWAV:
	var duration := 0.28
	if kind == &"pod_open":
		duration = 0.55
	elif kind == &"lumen_chime":
		duration = 0.42
	elif kind == &"deposit":
		duration = 0.32
	var count := int(float(SAMPLE_RATE) * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := clampf(1.0 - (t / duration), 0.0, 1.0)
		var sample := 0.0
		match kind:
			&"pod_open":
				# Mechanical latch click + cryo steam hiss + rising sci-fi hum
				var latch := sin(TAU * 180.0 * t) * exp(-t * 28.0) * 0.65
				var hiss := rng.randf_range(-1.0, 1.0) * smoothstep(0.04, 0.14, t) * env * 0.25
				var hum := sin(TAU * (320.0 + 260.0 * t) * t) * env * 0.28
				sample = latch + hiss + hum
			&"lumen_chime":
				# Gentle mint bioluminescent 2-note harmonic chime
				var freq := 587.33 if t < 0.16 else 880.0
				sample = (sin(TAU * freq * t) * 0.55 + sin(TAU * freq * 1.5 * t) * 0.25) * env * env
			&"ore_hit":
				# Crisp crystal mining clink
				sample = (sin(TAU * 1120.0 * t) * 0.45 + sin(TAU * 1680.0 * t) * 0.30) * exp(-t * 18.0)
			&"deposit":
				# Warm sci-fi confirmation chord
				var f2 := 440.0 if t < 0.12 else 659.25
				sample = sin(TAU * f2 * t) * env * 0.45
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
