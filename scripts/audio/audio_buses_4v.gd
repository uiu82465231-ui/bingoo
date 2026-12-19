class_name AudioBuses4V
extends RefCounted
## Phase 4V audio buses. The project ships no bus layout, so the 8 buses are created at runtime (idempotent):
##   Master <- Music, Ambient, SFX, UI ; SFX <- Combat, Creature, Industrial.
## Every SfxSynth kind is routed by `bus_for_kind`; volumes come from SettingsState (0..100 per bus).

const BUSES := ["Master", "Music", "Ambient", "SFX", "Combat", "UI", "Creature", "Industrial"]
const SENDS := {"Music": "Master", "Ambient": "Master", "SFX": "Master", "UI": "Master",
	"Combat": "SFX", "Creature": "SFX", "Industrial": "SFX"}
## Voices allowed at once per bus (SfxSynth). Music / Ambient players are owned by MusicDirector4V (2 each).
const VOICE_LIMITS := {"SFX": 4, "Combat": 5, "UI": 2, "Creature": 2, "Industrial": 2, "Ambient": 2}

const CREATURE_KINDS := [&"lumen_work", &"lumen_chime", &"capture", &"creature_call"]
const INDUSTRIAL_KINDS := [&"machine_hum", &"lift_whir", &"shipyard_weld", &"switch_clack", &"blueprint_stamp", &"craft_done", &"ship_startup", &"ship_ignition", &"ship_departure"]


static func ensure() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for b in SENDS:
		AudioServer.set_bus_send(AudioServer.get_bus_index(b), SENDS[b])


static func bus_for_kind(kind: StringName) -> String:
	var k := String(kind)
	if k.begins_with("wpn_") or k.begins_with("gdn_") or k.begins_with("hit_") or k == "ore_hit" or k == "raid_alarm":
		return "Combat"
	if k.begins_with("ui_"):
		return "UI"
	if k.begins_with("ambient_"):
		return "Ambient"
	if kind in CREATURE_KINDS:
		return "Creature"
	if kind in INDUSTRIAL_KINDS:
		return "Industrial"
	return "SFX"


## Sets every bus volume from the settings (0 % mutes the bus). Returns {bus: db} for QA.
static func apply(settings: SettingsState) -> Dictionary:
	ensure()
	var out := {}
	for b in BUSES:
		var pct := settings.volume_for(b)
		var idx := AudioServer.get_bus_index(b)
		AudioServer.set_bus_mute(idx, pct <= 0)
		var db := linear_to_db(maxf(0.001, float(pct) / 100.0))
		AudioServer.set_bus_volume_db(idx, db)
		out[b] = db
	return out
