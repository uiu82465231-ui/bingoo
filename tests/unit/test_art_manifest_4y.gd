extends RefCounted
## 4Y pre-art lock: docs/art_slots_manifest.json covers exactly the 131 stable slots, every path is the slot's own target, the three waves
## partition them, and nothing in it counts a placeholder as delivered art. Read-only: the slot data and the art are not touched.

const MANIFEST := "res://docs/art_slots_manifest.json"
const SLOTS := "res://data/definitions/asset_slots_4v.json"


func run(t) -> void:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SLOTS))
	t.check(m is Dictionary and d is Dictionary, "manifest and slot data parse")
	if not (m is Dictionary and d is Dictionary):
		return
	var rows: Array = m.slots
	var slots: Array = d.slots
	t.check(rows.size() == 131 and slots.size() == 131 and int(m.total) == 131, "131 slots in both (%d / %d)" % [rows.size(), slots.size()])
	var by_id := {}
	for s in slots:
		by_id[String(s.id)] = s
	var seen := {}
	var bad := PackedStringArray()
	var wave_n := {1: 0, 2: 0, 3: 0}
	var fields := ["slot_id", "wave", "category", "asset_path", "scene_or_script_consumer", "target_px", "pivot_or_anchor", "animated", "notes"]
	for r in rows:
		var sid := String(r.slot_id)
		if seen.has(sid):
			bad.append("duplicate " + sid)
		seen[sid] = true
		if not by_id.has(sid):
			bad.append("unknown " + sid)
			continue
		var s: Dictionary = by_id[sid]
		for f in fields:
			if not r.has(f):
				bad.append("%s missing %s" % [sid, f])
		if String(r.asset_path) != String(s.target) or not String(r.asset_path).begins_with("res://assets/sprites/"):
			bad.append("%s path" % sid)
		var want := "%dx%d" % [int(s.frame[0]) * int(s.cols), int(s.frame[1]) * int(s.rows)]
		if String(r.target_px) != want:
			bad.append("%s target_px %s != %s" % [sid, r.target_px, want])
		var w := int(r.wave)
		if not wave_n.has(w):
			bad.append("%s wave %d" % [sid, w])
		else:
			wave_n[w] += 1
		var frames := 0
		for st in s.states:
			frames += int(st.frames)
		if bool(r.animated.animated) != (s.states.size() > 0) or int(r.animated.frames) != maxi(1, frames):
			bad.append("%s animation" % sid)
		if FileAccess.file_exists(String(r.asset_path)):
			bad.append("%s: a file already exists at the target (manifest says pending)" % sid)
	t.check(bad.is_empty(), "every row matches its slot (path, size, animation, fields)", "; ".join(bad.slice(0, 5)))
	t.check(seen.size() == 131 and wave_n[1] + wave_n[2] + wave_n[3] == 131, "the waves partition the 131 slots (%s)" % str(wave_n))
	t.check(wave_n[1] >= 20 and wave_n[1] <= 25, "Wave 1 is 20-25 slots (%d)" % wave_n[1])
	t.check(int(m.delivered) == 0, "0 delivered: placeholders never count")
	var wave1_ids := []
	for r in rows:
		if int(r.wave) == 1:
			wave1_ids.append(String(r.slot_id))
	for must in ["player.explorer", "companion.lumen", "ship.room_1", "env.forest.giant_tree_1", "env.wetland.lily_1"]:
		t.check(wave1_ids.has(must), "Wave 1 holds %s" % must)
	for gid in ["vespara", "kryolith", "neravoss"]:
		var all2 := true
		for r in rows:
			if String(r.slot_id).begins_with("guardian.%s." % gid) and int(r.wave) != 2:
				all2 = false
		t.check(all2, "all %s poses are Wave 2" % gid)
	var evo3 := true
	for r in rows:
		if String(r.slot_id).begins_with("evolution.") and int(r.wave) != 3:
			evo3 = false
	t.check(evo3, "the 36 evolutions are Wave 3")
	t.check(FileAccess.file_exists("res://docs/ART-WAVE-PLAN.md") and FileAccess.get_file_as_string("res://docs/ART-WAVE-PLAN.md").contains("Wave 1"), "ART-WAVE-PLAN.md exists")
