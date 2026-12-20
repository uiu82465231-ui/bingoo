class_name MusicDirector4V
extends Node
## Phase 4V Music Director + biome ambience.
##
## One director per scene owns exactly four players (MusicA/MusicB on the Music bus, AmbA/AmbB on the
## Ambient bus) and never creates more, so a context can never play twice. Each tick it reads the scene
## (menu, Guardian fight, underwater, underground, ship, biome) and crossfades to the matching context.
## Victory is a timed hold after a Guardian's `defeated` signal; then the location context returns.
##
## Tracks: a delivered file `res://assets/audio/music_4v/<context>.ogg` (or `ambience_4v/<id>.ogg`) wins.
## Otherwise a PLACEHOLDER synth loop is built a chunk per frame (no hitch) and loops seamlessly. The synth
## loops are labelled placeholders in the manifest and in `report()`: they are not final music.

const CONTEXTS := ["main_menu", "ship_hub", "forest", "wetlands", "crystal_highlands", "underground", "underwater", "guardian_combat", "victory"]
const AMBIENCES := ["ship_hub", "forest", "wetlands", "crystal_highlands", "underground", "underwater"]
const RATE := 16000
const LOOP_S := 8.0
const XFADE_S := 0.25          # loop-seam crossfade inside the generated buffer
const GEN_CHUNK := 5000        # reference chunk (docs / QA estimate of frames per loop)
const GEN_SLICE := 500         # samples per slice inside the per-frame budget
const GEN_BUDGET_US := 1500    # max microseconds per frame spent building placeholder loops
const FADE_S := 2.0            # context crossfade
const FADE_COMBAT_S := 0.7     # entering a Guardian fight
const VICTORY_S := 7.0
const MUSIC_BASE_DB := -14.0
const AMB_BASE_DB := -18.0

## Synth recipes: root (Hz), chord (semitones), pulse (beats per loop, 0 = none), shimmer, darkness (0..1).
const RECIPES := {
	"main_menu": {"root": 110.0, "chord": [0, 7, 12, 16, 19], "pulse": 0, "shimmer": 0.5, "dark": 0.2},
	"ship_hub": {"root": 98.0, "chord": [0, 7, 14, 16], "pulse": 0, "shimmer": 0.25, "dark": 0.35},
	"forest": {"root": 130.81, "chord": [0, 4, 7, 11, 14], "pulse": 0, "shimmer": 0.35, "dark": 0.25},
	"wetlands": {"root": 116.54, "chord": [0, 3, 7, 10, 15], "pulse": 0, "shimmer": 0.45, "dark": 0.4},
	"crystal_highlands": {"root": 146.83, "chord": [0, 5, 7, 12, 19], "pulse": 0, "shimmer": 0.8, "dark": 0.15},
	"underground": {"root": 73.42, "chord": [0, 1, 7, 12], "pulse": 0, "shimmer": 0.1, "dark": 0.8},
	"underwater": {"root": 87.31, "chord": [0, 7, 10, 14], "pulse": 0, "shimmer": 0.15, "dark": 0.7},
	"guardian_combat": {"root": 82.41, "chord": [0, 3, 6, 12], "pulse": 16, "shimmer": 0.2, "dark": 0.6},
	"victory": {"root": 130.81, "chord": [0, 4, 7, 12, 16, 19], "pulse": 0, "shimmer": 0.7, "dark": 0.0},
}
## Ambience recipes: noise level / brightness (0 dark .. 1 airy), hum (Hz, 0 none), drips / chirps per loop.
const AMB_RECIPES := {
	"ship_hub": {"noise": 0.12, "bright": 0.25, "hum": 60.0, "drips": 0, "chirps": 0},
	"forest": {"noise": 0.16, "bright": 0.5, "hum": 0.0, "drips": 0, "chirps": 10},
	"wetlands": {"noise": 0.14, "bright": 0.35, "hum": 0.0, "drips": 14, "chirps": 5},
	"crystal_highlands": {"noise": 0.2, "bright": 0.85, "hum": 0.0, "drips": 0, "chirps": 3},
	"underground": {"noise": 0.08, "bright": 0.15, "hum": 41.0, "drips": 9, "chirps": 0},
	"underwater": {"noise": 0.22, "bright": 0.05, "hum": 32.0, "drips": 0, "chirps": 0},
}

var host = null                # ForestLanding
var context := ""              # music context now audible (target)
var ambience := ""
var switches := 0              # music context changes (QA: no flapping)
var victory_left := 0.0
var force_synth := false       # QA: build synth loops even in headless
var music_players: Array[AudioStreamPlayer] = []
var amb_players: Array[AudioStreamPlayer] = []
var _music_front := 0
var _amb_front := 0
var _gain := [0.0, 0.0, 0.0, 0.0]          # MusicA, MusicB, AmbA, AmbB (linear 0..1)
var _gain_target := [0.0, 0.0, 0.0, 0.0]
var _fade_rate := [0.5, 0.5, 0.5, 0.5]
var _streams: Dictionary = {}              # "m:<ctx>" / "a:<id>" -> AudioStream
var _sources: Dictionary = {}              # same key -> "track" | "synth placeholder"
var _gen: Dictionary = {}                  # key -> generator state while building
var _pending_music := ""
var _pending_amb := ""
var _watched: Array = []                   # WeakRefs of bosses whose `defeated` is connected


func setup(p_host) -> void:
	host = p_host
	name = "MusicDirector4V"
	AudioBuses4V.ensure()
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.name = "Music%s" % ["A", "B"][i]
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		music_players.append(m)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.name = "Amb%s" % ["A", "B"][i]
		a.bus = "Ambient"
		a.volume_db = -80.0
		add_child(a)
		amb_players.append(a)


## Music and ambience pause while the window is in the background and resume where they were.
var paused_by_focus := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_focus_paused(what == NOTIFICATION_APPLICATION_FOCUS_OUT)


func set_focus_paused(on: bool) -> void:
	paused_by_focus = on
	for p in music_players + amb_players:
		p.stream_paused = on


func audible() -> bool:
	return force_synth or DisplayServer.get_name() != "headless"


# --- context choice (pure) -------------------------------------------------

## Precedence: menu > victory hold > Guardian fight > underwater > underground > ship > biome.
static func pick(f: Dictionary) -> String:
	if bool(f.get("menu", false)):
		return "main_menu"
	if float(f.get("victory_left", 0.0)) > 0.0:
		return "victory"
	if bool(f.get("guardian", false)):
		return "guardian_combat"
	return ambience_for(f)


static func ambience_for(f: Dictionary) -> String:
	if bool(f.get("underwater", false)):
		return "underwater"
	if bool(f.get("underground", false)):
		return "underground"
	if bool(f.get("ship", false)):
		return "ship_hub"
	match String(f.get("biome", "")):
		"biolum_wetlands", "spore_moon":
			return "wetlands"
		"crystal_highlands", "crater_plains":   # Sprint 12A: the open Crater Plains share the sparse, bright highland bed
			return "crystal_highlands"
	return "forest"


## Frontier biome at a surface position (the first band of chunks is fixed forest / wetlands / highlands);
## west of the Frontier gate is the home forest.
static func biome_at(frontier: FrontierState, pos: Vector3) -> String:
	if frontier == null or pos.x < FrontierState.ORIGIN.x:
		return "giant_root_forest"
	var c := FrontierState.world_to_chunk(pos)
	if c.y == 0 and c.x >= 0 and c.x <= 2:
		return ["giant_root_forest", "biolum_wetlands", "crystal_highlands"][c.x]
	var r := FrontierState.chunk_rect(c.x, c.y).get_center()
	return frontier.biome_at(r.x, r.y)


func facts() -> Dictionary:
	var f := {"victory_left": victory_left}
	if host == null or host.get("state") == null:
		return f
	var st = host.state
	var home: bool = st.planet_id == Phase2BState.HOME
	f.menu = host.menu_ui != null and host.menu_ui.is_open
	f.underground = home and (st.cave.in_cave or st.ug.is_underground() or st.in_dungeon())
	f.underwater = home and bool(st.uw.diving)
	f.ship = st.location == "ship"
	var ppos: Vector3 = host.player.global_position
	f.biome = biome_at(st.frontier, ppos) if home else "spore_moon"
	var boss = null
	if host.guardian_ctl != null and host.guardian_ctl.active_boss != null and is_instance_valid(host.guardian_ctl.active_boss):
		boss = host.guardian_ctl.active_boss
	elif f.underground and host.get("ug_ctl") != null and host.ug_ctl.aethron != null and is_instance_valid(host.ug_ctl.aethron):
		boss = host.ug_ctl.aethron
	f.guardian = boss != null and boss.is_engaged()
	if f.guardian:
		_watch(boss)
	return f


func _watch(boss: Node) -> void:
	if not boss.has_signal("defeated"):
		return
	var cb := Callable(self, "on_victory")
	if not boss.is_connected("defeated", cb):
		boss.connect("defeated", cb)
		_watched.append(weakref(boss))


func on_victory(_who: Variant = "") -> void:
	victory_left = VICTORY_S


# --- tick --------------------------------------------------------------------

func tick(delta: float) -> void:
	victory_left = maxf(0.0, victory_left - delta)
	var f := facts()
	f.victory_left = victory_left
	request_music(pick(f))
	request_ambience(ambience_for(f))
	_build_pending()
	_fade(delta)


func request_music(ctx: String) -> void:
	if ctx == context or not RECIPES.has(ctx):
		return
	context = ctx
	switches += 1
	_pending_music = ctx
	_try_start_music()


func request_ambience(id: String) -> void:
	if id == ambience or not AMB_RECIPES.has(id):
		return
	ambience = id
	_pending_amb = id
	_try_start_amb()


func _try_start_music() -> void:
	if _pending_music == "":
		return
	var key := "m:" + _pending_music
	var rate := 1.0 / (FADE_COMBAT_S if _pending_music == "guardian_combat" else FADE_S)
	if audible() and not _ensure_stream(key):
		return   # still building: the old context keeps playing until the loop is ready
	_pending_music = ""
	var old := _music_front
	_music_front = 1 - _music_front
	var p := music_players[_music_front]
	p.stream = _streams.get(key, null)
	if p.stream != null:
		p.play()
		p.stream_paused = paused_by_focus
	_gain_target[old] = 0.0
	_gain_target[_music_front] = 1.0
	_fade_rate[old] = rate
	_fade_rate[_music_front] = rate


func _try_start_amb() -> void:
	if _pending_amb == "":
		return
	var key := "a:" + _pending_amb
	if audible() and not _ensure_stream(key):
		return
	_pending_amb = ""
	var old := _amb_front
	_amb_front = 1 - _amb_front
	var p := amb_players[_amb_front]
	p.stream = _streams.get(key, null)
	if p.stream != null:
		p.play()
		p.stream_paused = paused_by_focus
	_gain_target[2 + old] = 0.0
	_gain_target[2 + _amb_front] = 1.0
	_fade_rate[2 + old] = 1.0 / FADE_S
	_fade_rate[2 + _amb_front] = 1.0 / FADE_S


func _fade(delta: float) -> void:
	for i in 4:
		_gain[i] = move_toward(_gain[i], _gain_target[i], _fade_rate[i] * delta)
		var p: AudioStreamPlayer = music_players[i] if i < 2 else amb_players[i - 2]
		var base := MUSIC_BASE_DB if i < 2 else AMB_BASE_DB
		p.volume_db = base + linear_to_db(maxf(0.0001, _gain[i]))
		if _gain[i] <= 0.0 and _gain_target[i] <= 0.0 and p.playing:
			p.stop()


# --- streams -----------------------------------------------------------------

## True when the stream for key is ready (delivered track, cached synth, or just finished building).
func _ensure_stream(key: String) -> bool:
	if _streams.has(key):
		return true
	var kind := key.substr(0, 1)
	var id := key.substr(2)
	var path := "res://assets/audio/%s/%s.ogg" % ["music_4v" if kind == "m" else "ambience_4v", id]
	if ResourceLoader.exists(path):
		_streams[key] = load(path)
		_sources[key] = "track"
		return true
	if not _gen.has(key):
		_gen[key] = _new_gen(kind, id)
	return false


## Builds pending loops under a per-frame time budget (one loop at a time, small slices), so a slow machine or
## a software-rendered browser never loses more than ~GEN_BUDGET_US per frame to placeholder synthesis.
func _build_pending() -> void:
	if not _gen.is_empty():
		var t0 := Time.get_ticks_usec()
		var key: String = _gen.keys()[0]
		var g: Dictionary = _gen[key]
		while int(g.i) < int(g.total) and Time.get_ticks_usec() - t0 < GEN_BUDGET_US:
			_gen_step(g, GEN_SLICE)
		if int(g.i) >= int(g.total):
			_streams[key] = _finish_gen(g)
			_sources[key] = "synth placeholder"
			_gen.erase(key)
	_try_start_music()
	_try_start_amb()


## Builds a whole loop immediately (QA / tools).
func build_now(key: String) -> AudioStreamWAV:
	var kind := key.substr(0, 1)
	var g := _new_gen(kind, key.substr(2))
	_gen_step(g, int(g.total))
	return _finish_gen(g)


func _new_gen(kind: String, id: String) -> Dictionary:
	var n := int(LOOP_S * RATE)
	var fx := int(XFADE_S * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = String(id).hash()
	var buf := PackedFloat32Array()
	buf.resize(n + fx)
	var g := {"kind": kind, "id": id, "n": n, "fx": fx, "total": n + fx, "i": 0,
		"buf": buf, "rng": rng, "lp": 0.0, "lp2": 0.0, "events": []}
	if kind == "a":
		var r: Dictionary = AMB_RECIPES[id]
		var ev: Array = []
		for k in int(r.drips):
			ev.append({"t": rng.randf_range(0.0, LOOP_S), "f": rng.randf_range(900.0, 1800.0), "k": "drip"})
		for k in int(r.chirps):
			ev.append({"t": rng.randf_range(0.0, LOOP_S), "f": rng.randf_range(2200.0, 4200.0), "k": "chirp"})
		g.events = ev
	return g


## Frequencies are snapped to whole cycles per loop so the pad repeats seamlessly.
static func _snap(freq: float) -> float:
	return roundf(freq * LOOP_S) / LOOP_S


func _gen_step(g: Dictionary, count: int) -> void:
	var buf: PackedFloat32Array = g.buf
	var rng: RandomNumberGenerator = g.rng
	var end := mini(int(g.total), int(g.i) + count)
	var is_music: bool = g.kind == "m"
	var r: Dictionary = RECIPES[g.id] if is_music else AMB_RECIPES[g.id]
	var freqs: Array = []
	if is_music:
		for semi in r.chord:
			freqs.append(_snap(float(r.root) * pow(2.0, float(semi) / 12.0)))
	var lp: float = g.lp
	var lp2: float = g.lp2
	for i in range(int(g.i), end):
		var t := float(i) / RATE
		var s := 0.0
		if is_music:
			# Slow breathing pad: each chord tone swells on its own whole-loop LFO.
			for k in freqs.size():
				var lfo := 0.55 + 0.45 * sin(TAU * float(k + 1) * t / LOOP_S + float(k))
				s += sin(TAU * float(freqs[k]) * t) * lfo / float(freqs.size())
			s *= 0.7
			var sh: float = r.shimmer
			if sh > 0.0:
				var bell_f := float(freqs[(int(t * 2.0)) % freqs.size()]) * 4.0
				var ph := fmod(t, 0.5)
				s += sin(TAU * bell_f * t) * exp(-ph * 7.0) * 0.12 * sh
			var dk: float = r.dark
			lp = lerpf(lp, s, 1.0 - dk * 0.85)
			s = lp
			if int(r.pulse) > 0:
				var beat := LOOP_S / float(r.pulse)
				var bp := fmod(t, beat)
				s += sin(TAU * float(freqs[0]) * 0.5 * t) * exp(-bp * 9.0) * 0.45
		else:
			var white := rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, white, 0.02 + 0.3 * float(r.bright))
			lp2 = lerpf(lp2, lp, 0.5)
			var gust := 0.6 + 0.4 * sin(TAU * 2.0 * t / LOOP_S)
			s = lp2 * float(r.noise) * gust * 3.0
			if float(r.hum) > 0.0:
				s += sin(TAU * _snap(float(r.hum)) * t) * 0.12 + sin(TAU * _snap(float(r.hum) * 2.0) * t) * 0.04
			var tw := fmod(t, LOOP_S)
			for e in g.events:
				var dt := tw - float(e.t)
				if dt >= 0.0 and dt < 0.25:
					if e.k == "drip":
						s += sin(TAU * (float(e.f) - 2400.0 * dt) * dt) * exp(-dt * 30.0) * 0.18
					else:
						s += sin(TAU * float(e.f) * dt) * (0.5 + 0.5 * sin(TAU * 40.0 * dt)) * exp(-dt * 14.0) * 0.07
		buf[i] = s
	g.buf = buf   # packed arrays are values: store the written copy back
	g.lp = lp
	g.lp2 = lp2
	g.i = end


## Folds the extra tail onto the start (equal-power crossfade) so the loop point is seamless.
func _finish_gen(g: Dictionary) -> AudioStreamWAV:
	var buf: PackedFloat32Array = g.buf
	var n: int = g.n
	var fx: int = g.fx
	var data := PackedByteArray()
	data.resize(n * 2)
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, absf(buf[i]))
	var norm := 0.7 / peak
	for i in n:
		var s := buf[i]
		if i < fx:
			var a := float(i) / float(fx)
			s = buf[i] * sqrt(a) + buf[n + i] * sqrt(1.0 - a)
		var v := int(clampf(s * norm, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func playing_count() -> int:
	var c := 0
	for p in music_players + amb_players:
		if p.playing:
			c += 1
	return c


func report() -> Dictionary:
	return {
		"context": context, "ambience": ambience, "switches": switches, "victory_left": snappedf(victory_left, 0.01),
		"players": music_players.size() + amb_players.size(), "playing": playing_count(),
		"music_gain": [snappedf(_gain[0], 0.01), snappedf(_gain[1], 0.01)],
		"amb_gain": [snappedf(_gain[2], 0.01), snappedf(_gain[3], 0.01)],
		"music_source": String(_sources.get("m:" + context, "pending" if audible() else "silent (headless)")),
		"ambience_source": String(_sources.get("a:" + ambience, "pending" if audible() else "silent (headless)")),
		"building": _gen.size(), "focus_paused": paused_by_focus,
	}
