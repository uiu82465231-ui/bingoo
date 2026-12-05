class_name EconomyState
extends RefCounted
## Phase 4O dynamic economy (no nodes). SaveV3 optional block "economy_4o" (strict).
##   - Star Credits: one integer wallet (`credits`).
##   - Shops (data "shops"): stock per item with a max, restocked one unit per
##     `restock_ms` of game time (whole-ms timers, saved).
##   - Dynamic prices: each (shop, item) has an integer `pressure`. Buying from a shop
##     raises it (+1 per unit), selling to it lowers it (-1). Multiplier =
##     1 + pressure_step * pressure. Pressure decays one step toward 0 every
##     `pressure_decay_ms`.
##   - No arbitrage: buy multiplier is clamped to [price_min, price_max] = [0.60, 1.80]
##     AFTER the reputation factor; sell multiplier = sell_factor * m * rep, clamped to
##     [sell_min, sell_max] = [0.20, 0.55]. Buy = ceil(base * buy_mult), sell =
##     floor(base * sell_mult), so any sell price anywhere < any buy price anywhere.
##   - Transactions are atomic: a buy with too few credits or no bag room changes
##     nothing; a sell with too few items changes nothing.

const SAVE_KEYS := ["version", "credits", "shops", "earned", "spent"]

var cdb: CivDB
var credits := 0
var earned := 0            # lifetime credits in (stats)
var spent := 0             # lifetime credits out (stats)
## shop id -> {"stock": {item: int}, "timers": {item: ms}, "pressure": {item: int}, "decay_ms": int}
var shops: Dictionary = {}


func _init(p_cdb: CivDB = null) -> void:
	cdb = p_cdb if p_cdb != null else CivDB.load_default()
	reset()


func reset() -> void:
	credits = int(cdb.economy("start_credits", 40))
	earned = 0
	spent = 0
	shops.clear()
	for sid in cdb.shops():
		shops[sid] = _fresh_shop(sid)


func _fresh_shop(sid: String) -> Dictionary:
	var stock := {}
	var timers := {}
	for st in cdb.shop(sid).get("sells", []):
		stock[String(st.item_id)] = int(st.max)
		timers[String(st.item_id)] = int(st.restock_ms)
	return {"stock": stock, "timers": timers, "pressure": {}, "decay_ms": int(cdb.economy("pressure_decay_ms", 60000))}


func _sell_entry(sid: String, item_id: String) -> Dictionary:
	for st in cdb.shop(sid).get("sells", []):
		if String(st.item_id) == item_id:
			return st
	return {}


func sells(sid: String, item_id: String) -> bool:
	return not _sell_entry(sid, item_id).is_empty()


func buys(sid: String, item_id: String) -> bool:
	return (cdb.shop(sid).get("buys", []) as Array).has(item_id)


func stock(sid: String, item_id: String) -> int:
	return int((shops.get(sid, {}).get("stock", {}) as Dictionary).get(item_id, 0))


func pressure(sid: String, item_id: String) -> int:
	return int((shops.get(sid, {}).get("pressure", {}) as Dictionary).get(item_id, 0))


func market_mult(sid: String, item_id: String) -> float:
	return 1.0 + float(cdb.economy("pressure_step", 0.05)) * float(pressure(sid, item_id))


## Final buy multiplier (explorer pays), reputation applied, clamped 0.60..1.80.
func buy_mult(sid: String, item_id: String, rep_factors := Vector2.ONE) -> float:
	return clampf(market_mult(sid, item_id) * rep_factors.x, float(cdb.economy("price_min", 0.6)), float(cdb.economy("price_max", 1.8)))


## Final sell multiplier (explorer receives), clamped 0.20..0.55 (< the buy floor).
func sell_mult(sid: String, item_id: String, rep_factors := Vector2.ONE) -> float:
	var m := float(cdb.economy("sell_factor", 0.45)) * market_mult(sid, item_id) * rep_factors.y
	return clampf(m, float(cdb.economy("sell_min", 0.2)), float(cdb.economy("sell_max", 0.55)))


func buy_price(sid: String, item_id: String, rep_factors := Vector2.ONE) -> int:
	var base := cdb.price(item_id)
	return maxi(1, ceili(float(base) * buy_mult(sid, item_id, rep_factors) - 0.0001))


func sell_price(sid: String, item_id: String, rep_factors := Vector2.ONE) -> int:
	var base := cdb.price(item_id)
	return maxi(0, floori(float(base) * sell_mult(sid, item_id, rep_factors) + 0.0001))


func _bump(sid: String, item_id: String, delta: int) -> void:
	var p: Dictionary = shops[sid].pressure
	var v := clampi(int(p.get(item_id, 0)) + delta, -40, 40)
	if v == 0:
		p.erase(item_id)
	else:
		p[item_id] = v


## Buy `qty` of an item. Atomic. Returns {ok, reason?, paid, item_id, qty}.
func buy(sid: String, item_id: String, qty: int, bag: Inventory, rep_factors := Vector2.ONE) -> Dictionary:
	if not shops.has(sid) or not sells(sid, item_id):
		return {"ok": false, "reason": "Not sold here"}
	if qty <= 0:
		return {"ok": false, "reason": "Nothing to buy"}
	if rep_factors.x <= 0.0:
		return {"ok": false, "reason": "They refuse to trade with you"}
	if stock(sid, item_id) < qty:
		return {"ok": false, "reason": "Out of stock"}
	# Price for each unit at the pressure it is bought at (fair across quantities).
	var total := 0
	var saved: Dictionary = (shops[sid].pressure as Dictionary).duplicate()
	for i in qty:
		total += buy_price(sid, item_id, rep_factors)
		_bump(sid, item_id, 1)
	shops[sid].pressure = saved
	if total > credits:
		return {"ok": false, "reason": "Not enough Star Credits (%d needed)" % total}
	if bag.space_for(item_id) < qty:
		return {"ok": false, "reason": "Bag full"}
	var left := bag.add(item_id, qty)   # returns what did NOT fit
	if left != 0:
		# Inventory refused part of it: undo, nothing charged.
		if qty - left > 0:
			bag.remove({item_id: qty - left})
		return {"ok": false, "reason": "Bag full"}
	for i in qty:
		_bump(sid, item_id, 1)
	credits -= total
	spent += total
	shops[sid].stock[item_id] = stock(sid, item_id) - qty
	return {"ok": true, "paid": total, "item_id": item_id, "qty": qty}


## Sell `qty` of an item from the bag. Atomic. Returns {ok, reason?, got, item_id, qty}.
func sell(sid: String, item_id: String, qty: int, bag: Inventory, rep_factors := Vector2.ONE) -> Dictionary:
	if not shops.has(sid) or not buys(sid, item_id):
		return {"ok": false, "reason": "They do not buy that"}
	if qty <= 0:
		return {"ok": false, "reason": "Nothing to sell"}
	if rep_factors.y <= 0.0:
		return {"ok": false, "reason": "They refuse to trade with you"}
	if bag.count(item_id) < qty:
		return {"ok": false, "reason": "Not enough in the bag"}
	var total := 0
	var saved: Dictionary = (shops[sid].pressure as Dictionary).duplicate()
	for i in qty:
		total += sell_price(sid, item_id, rep_factors)
		_bump(sid, item_id, -1)
	shops[sid].pressure = saved
	if credits + total > int(cdb.economy("max_credits", 999999999)):
		return {"ok": false, "reason": "Wallet full"}
	if not bag.remove({item_id: qty}):
		return {"ok": false, "reason": "Not enough in the bag"}
	for i in qty:
		_bump(sid, item_id, -1)
	credits += total
	earned += total
	return {"ok": true, "got": total, "item_id": item_id, "qty": qty}


func add_credits(n: int) -> int:
	var before := credits
	credits = clampi(credits + n, 0, int(cdb.economy("max_credits", 999999999)))
	if credits > before:
		earned += credits - before
	return credits - before


func spend_credits(n: int) -> bool:
	if n < 0 or n > credits:
		return false
	credits -= n
	spent += n
	return true


## Game time: restock one unit per entry per restock_ms; pressure decays toward 0.
func tick_ms(dt_ms: int) -> void:
	if dt_ms <= 0:
		return
	for sid in shops:
		var sh: Dictionary = shops[sid]
		for st in cdb.shop(sid).get("sells", []):
			var iid := String(st.item_id)
			var mx := int(st.max)
			if int(sh.stock.get(iid, 0)) >= mx:
				sh.timers[iid] = int(st.restock_ms)
				continue
			var left := int(sh.timers.get(iid, int(st.restock_ms))) - dt_ms
			while left <= 0 and int(sh.stock.get(iid, 0)) < mx:
				sh.stock[iid] = int(sh.stock.get(iid, 0)) + 1
				left += int(st.restock_ms)
			sh.timers[iid] = maxi(1, left) if int(sh.stock[iid]) < mx else int(st.restock_ms)
		var dleft := int(sh.decay_ms) - dt_ms
		var period := int(cdb.economy("pressure_decay_ms", 60000))
		while dleft <= 0:
			for iid in (sh.pressure as Dictionary).keys():
				var v := int(sh.pressure[iid])
				v += -1 if v > 0 else 1
				if v == 0:
					sh.pressure.erase(iid)
				else:
					sh.pressure[iid] = v
			dleft += period
		sh.decay_ms = dleft


# --- Save --------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out := {}
	for sid in shops:
		var sh: Dictionary = shops[sid]
		out[sid] = {"stock": (sh.stock as Dictionary).duplicate(), "timers": (sh.timers as Dictionary).duplicate(),
			"pressure": (sh.pressure as Dictionary).duplicate(), "decay_ms": int(sh.decay_ms)}
	return {"version": 1, "credits": credits, "shops": out, "earned": earned, "spent": spent}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for key in d:
		if not SAVE_KEYS.has(key):
			return false
	for key in SAVE_KEYS:
		if not d.has(key):
			return false
	if not _whole(d.version) or int(d.version) != 1:
		return false
	var maxc := int(cdb.economy("max_credits", 999999999))
	for key in ["credits", "earned", "spent"]:
		if not _whole(d[key]) or int(d[key]) < 0 or int(d[key]) > maxc * 1000:
			return false
	if int(d.credits) > maxc or not d.shops is Dictionary:
		return false
	var out := {}
	for sid in cdb.shops():
		if not (d.shops as Dictionary).has(sid):
			return false
		var s = d.shops[sid]
		if not s is Dictionary or (s as Dictionary).size() != 4:
			return false
		if not s.get("stock") is Dictionary or not s.get("timers") is Dictionary or not s.get("pressure") is Dictionary:
			return false
		if not _whole(s.get("decay_ms")) or int(s.decay_ms) < 1 or int(s.decay_ms) > int(cdb.economy("pressure_decay_ms", 60000)):
			return false
		var fresh := _fresh_shop(sid)
		var stock_d := {}
		var timer_d := {}
		for st in cdb.shop(sid).get("sells", []):
			var iid := String(st.item_id)
			if not (s.stock as Dictionary).has(iid) or not (s.timers as Dictionary).has(iid):
				return false
			if not _whole(s.stock[iid]) or int(s.stock[iid]) < 0 or int(s.stock[iid]) > int(st.max):
				return false
			if not _whole(s.timers[iid]) or int(s.timers[iid]) < 1 or int(s.timers[iid]) > int(st.restock_ms):
				return false
			stock_d[iid] = int(s.stock[iid])
			timer_d[iid] = int(s.timers[iid])
		if (s.stock as Dictionary).size() != stock_d.size() or (s.timers as Dictionary).size() != timer_d.size():
			return false
		var pr := {}
		for iid in s.pressure:
			if not iid is String or cdb.price(iid) <= 0 or not _whole(s.pressure[iid]):
				return false
			var v := int(s.pressure[iid])
			if v == 0 or absi(v) > 40:
				return false
			pr[iid] = v
		fresh.stock = stock_d
		fresh.timers = timer_d
		fresh.pressure = pr
		fresh.decay_ms = int(s.decay_ms)
		out[sid] = fresh
	if (d.shops as Dictionary).size() != out.size():
		return false
	credits = int(d.credits)
	earned = int(d.earned)
	spent = int(d.spent)
	shops = out
	return true
