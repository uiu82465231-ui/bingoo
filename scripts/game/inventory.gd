class_name Inventory
extends RefCounted
## Stack-based container keyed by stable item IDs. `slots` limits the number
## of stacks (0 = unlimited, used by the ship locker). All mutations are
## atomic: a remove that cannot be satisfied changes nothing, and add() reports
## what did not fit instead of dropping it.

var slots := 0
var stacks: Array[Dictionary] = []   # [{item_id, count}]
var _db: ContentDB


func _init(p_db: ContentDB = null, p_slots := 0) -> void:
	_db = p_db
	slots = p_slots


func _max_stack(item_id: String) -> int:
	if _db == null:
		return 99
	return maxi(1, _db.max_stack(item_id))


func count(item_id: String) -> int:
	var n := 0
	for s in stacks:
		if s.item_id == item_id:
			n += int(s.count)
	return n


func total() -> int:
	var n := 0
	for s in stacks:
		n += int(s.count)
	return n


func is_empty() -> bool:
	return stacks.is_empty()


## How many of item_id would fit right now.
func space_for(item_id: String) -> int:
	var cap := _max_stack(item_id)
	var room := 0
	for s in stacks:
		if s.item_id == item_id:
			room += cap - int(s.count)
	if slots <= 0:
		return 1 << 30
	room += (slots - stacks.size()) * cap
	return room


## Adds up to `amount`; returns the amount that did NOT fit.
func add(item_id: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var cap := _max_stack(item_id)
	var left := amount
	for s in stacks:
		if left == 0:
			break
		if s.item_id == item_id and int(s.count) < cap:
			var put := mini(cap - int(s.count), left)
			s.count = int(s.count) + put
			left -= put
	while left > 0 and (slots <= 0 or stacks.size() < slots):
		var put := mini(cap, left)
		stacks.append({"item_id": item_id, "count": put})
		left -= put
	return left


## Exchange a cost for an item, including the slot freed by the cost.
func exchange(cost: Dictionary, item_id: String, amount: int) -> bool:
	if amount <= 0 or not can_remove(cost):
		return false
	var trial := Inventory.new(_db, slots)
	trial.stacks = stacks.duplicate(true)
	trial.remove(cost)
	if trial.add(item_id, amount) != 0:
		return false
	stacks = trial.stacks
	return true


func can_remove(requirements: Dictionary) -> bool:
	for item_id: String in requirements:
		if int(requirements[item_id]) < 0 or count(item_id) < int(requirements[item_id]):
			return false
	return true


## Removes all requirements or nothing. Returns true on success.
func remove(requirements: Dictionary) -> bool:
	if not can_remove(requirements):
		return false
	for item_id: String in requirements:
		var need := int(requirements[item_id])
		for i in range(stacks.size() - 1, -1, -1):
			if need == 0:
				break
			var s := stacks[i]
			if s.item_id != item_id:
				continue
			var take := mini(int(s.count), need)
			s.count = int(s.count) - take
			need -= take
			if int(s.count) == 0:
				stacks.remove_at(i)
	return true


## Phase 4Q QOL: merge partial stacks of the same item up to max_stack (exact conservation).
func merge_stacks() -> void:
	var totals: Dictionary = {}
	var order: Array[String] = []
	for s in stacks:
		var iid := String(s.item_id)
		var c := int(s.count)
		if c <= 0:
			continue
		if not totals.has(iid):
			order.append(iid)
			totals[iid] = 0
		totals[iid] = int(totals[iid]) + c
	stacks.clear()
	for iid in order:
		add(iid, int(totals[iid]))


## Phase 4Q QOL: deterministic sort by item_id (merges first, exact conservation).
func sort_stacks() -> void:
	merge_stacks()
	stacks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.item_id) < String(b.item_id)
	)


## Phase 4Q QOL: split a stack of >= 2 items into two stacks if a slot is available.
func split_stack(index: int) -> bool:
	if index < 0 or index >= stacks.size():
		return false
	if slots > 0 and stacks.size() >= slots:
		return false
	var c := int(stacks[index].count)
	if c < 2:
		return false
	var half := c / 2
	stacks[index].count = c - half
	stacks.insert(index + 1, {"item_id": String(stacks[index].item_id), "count": half})
	return true


## Phase 4Q QOL: move selected item count into target inventory (returns actual moved count).
func transfer_item_to(item_id: String, amount: int, target: Inventory) -> int:
	if target == null or amount <= 0 or item_id in HabitatStateS14.PARTS:
		return 0
	var avail := mini(amount, count(item_id))
	var room := target.space_for(item_id)
	var move := mini(avail, room)
	if move <= 0:
		return 0
	if remove({item_id: move}):
		var leftover := target.add(item_id, move)
		if leftover > 0:
			add(item_id, leftover)
			return move - leftover
		return move
	return 0


## Phase 4Q QOL: deposit all transferable items into target (returns total items moved).
func deposit_all_to(target: Inventory) -> int:
	if target == null:
		return 0
	var moved := 0
	var ids: Array[String] = []
	for s in stacks:
		var iid := String(s.item_id)
		if not ids.has(iid):
			ids.append(iid)
	for iid in ids:
		moved += transfer_item_to(iid, count(iid), target)
	return moved


## Removes every stack and returns them (used when dropping field loot).
func take_all() -> Array[Dictionary]:
	var out := stacks.duplicate(true)
	stacks.clear()
	return out


func to_array() -> Array:
	var out := []
	for s in stacks:
		out.append({"item_id": String(s.item_id), "count": int(s.count)})
	return out


## Rebuilds from saved stacks. Returns errors (empty on success); on error the
## inventory is left unchanged.
func load_array(list: Array) -> PackedStringArray:
	var errs := PackedStringArray()
	var rebuilt: Array[Dictionary] = []
	for s in list:
		if typeof(s) != TYPE_DICTIONARY or not s.has("item_id") or not s.has("count"):
			errs.append("bad stack %s" % [s])
			continue
		var id := String(s.item_id)
		var n := int(s.count)
		if _db != null and not _db.has_item(id):
			errs.append("unknown item id '%s'" % id)
		if n < 1 or n > _max_stack(id) or float(s.count) != float(n):
			errs.append("bad count %s for %s" % [s.count, id])
		rebuilt.append({"item_id": id, "count": n})
	if slots > 0 and rebuilt.size() > slots:
		errs.append("%d stacks exceed %d slots" % [rebuilt.size(), slots])
	if errs.is_empty():
		stacks = rebuilt
	return errs
