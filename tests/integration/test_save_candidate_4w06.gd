extends RefCounted
## 4W-06 candidate gate: every shipped SaveV1/V2/V3 fixture loads through SaveService, loads again after a snapshot round trip with the
## Guardian / Core / reward blocks intact (Guardian block is read before Industry), and the corrupt / unsupported fixtures are still rejected.
## Files go through user://test_saves/ only. Fixture saves are FIXTURES (written by earlier builds), not a played-through game.

const DIR := "user://test_saves/candidate_4w06"
const FIX := "res://tests/fixtures/saves/"
const BAD := ["save_v1_corrupt.json", "save_v2_unsupported.json"]
var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	var names: Array = []
	for f in DirAccess.get_files_at(FIX):
		if f.ends_with(".json"):
			names.append(f)
	names.sort()
	t.check(names.size() >= 15, "fixture sweep sees every shipped save fixture (%d)" % names.size())
	var loaded := 0
	for f in names:
		var gs := GameState1B.new(ContentDB.load_default())
		var path: String = DIR + "/fx_" + String(f)
		var out := FileAccess.open(path, FileAccess.WRITE)
		out.store_string(FileAccess.get_file_as_string(FIX + String(f)))
		out.close()
		var svc := SaveService.new(path)
		var st := svc.load_into(gs)
		if BAD.has(f):
			t.check(st != SaveService.Status.OK, "%s is still rejected" % f, svc.last_error)
			continue
		if not t.check(st == SaveService.Status.OK, "%s loads" % f, svc.last_error):
			continue
		loaded += 1
		var snap := svc.snapshot(gs)
		var gs2 := GameState1B.new(ContentDB.load_default())
		var rt := _roundtrip(snap, gs2, String(f))
		t.check(rt, "%s: snapshot loads again" % f)
		if rt:
			t.check(gs2.guardians.cores == gs.guardians.cores and gs2.guardian4r.attuned == gs.guardian4r.attuned
				and gs2.guardian4r.first_loot_claimed == gs.guardian4r.first_loot_claimed,
				"%s: Cores, attunement and first-clear flags survive the round trip" % f)
	t.check(loaded >= 15, "at least 15 fixtures loaded and round-tripped (%d)" % loaded)
	_one_time_rewards()


func _roundtrip(snap: Dictionary, gs: GameState1B, fname: String) -> bool:
	var path: String = DIR + "/rt_" + fname
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(JSON.stringify(snap))
	out.close()
	var svc := SaveService.new(path)
	return svc.load_into(gs) == SaveService.Status.OK


## A Guardian reward / first-clear grant is one-time even through save + load.
func _one_time_rewards() -> void:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.guardians.mark_defeated("vespara")
	var first: Dictionary = gs.guardians.claim_reward("vespara", gs.bag, gs.locker)
	gs.guardian4r.on_first_clear_claimed("vespara", gs.bag, gs.locker)
	t.check(bool(first.ok) and gs.guardians.cores.size() == 1, "reward claim grants the Core once")
	var path := DIR + "/rewards.json"
	var svc := SaveService.new(path)
	t.check(svc.save(gs), "save with a claimed Guardian")
	var gs2 := GameState1B.new(ContentDB.load_default())
	t.check(SaveService.new(path).load_into(gs2) == SaveService.Status.OK, "reload")
	var again: Dictionary = gs2.guardians.claim_reward("vespara", gs2.bag, gs2.locker)
	var before: int = gs2.bag.count("guardian_shard") + gs2.locker.count("guardian_shard")
	var grants: Dictionary = gs2.guardian4r.on_first_clear_claimed("vespara", gs2.bag, gs2.locker)
	t.check(not bool(again.ok) and gs2.guardians.cores.size() == 1, "after reload the claim is refused and the Core is not duplicated")
	t.check(grants.is_empty() and gs2.bag.count("guardian_shard") + gs2.locker.count("guardian_shard") == before, "after reload the first-clear loot is not granted again")
