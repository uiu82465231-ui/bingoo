class_name BatteryStationModel
extends RefCounted
## Battery station production on gameplay time. Runs only while the pet is in
## Work. First unit after `first_unit_ms`, then one per `period_ms`, stored up
## to `capacity`. Pausing keeps the remaining time; resuming continues it.
## When full, the timer holds (no hidden overflow).

var station_id := "battery_station"
var first_unit_ms := 8000
var period_ms := 18000
var capacity := 3

var running := false
var stored := 0
## Remaining time until the next unit, or -1 if production never started.
var time_left_ms := -1.0


func configure(cfg: Dictionary) -> BatteryStationModel:
	station_id = String(cfg.get("id", station_id))
	first_unit_ms = int(cfg.get("first_unit_ms", first_unit_ms))
	period_ms = int(cfg.get("period_ms", period_ms))
	capacity = int(cfg.get("capacity", capacity))
	return self


func start() -> void:
	if running:
		return
	running = true
	if time_left_ms < 0.0:
		time_left_ms = float(first_unit_ms)


func pause() -> void:
	running = false


func is_full() -> bool:
	return stored >= capacity


## Advance by delta seconds. Returns how many units were produced.
func tick(delta: float) -> int:
	if not running or is_full():
		return 0
	var produced := 0
	time_left_ms -= delta * 1000.0
	while time_left_ms <= 0.0 and not is_full():
		stored += 1
		produced += 1
		time_left_ms += float(period_ms)
	if is_full():
		time_left_ms = float(period_ms)
	return produced


## Takes up to max_units. Returns the number taken.
func collect(max_units: int) -> int:
	var n := clampi(max_units, 0, stored)
	stored -= n
	return n


func progress() -> float:
	if time_left_ms < 0.0:
		return 0.0
	var span := float(period_ms if stored > 0 or time_left_ms > first_unit_ms else first_unit_ms)
	return clampf(1.0 - time_left_ms / maxf(span, 1.0), 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"station_id": station_id, "running": running, "stored": stored, "time_left_ms": int(round(time_left_ms))}


func load_dict(d: Dictionary) -> PackedStringArray:
	var errs := PackedStringArray()
	if String(d.get("station_id", "")) != station_id:
		errs.append("station id mismatch '%s'" % d.get("station_id"))
	var s := int(d.get("stored", -1))
	if s < 0 or s > capacity:
		errs.append("station stored %s outside 0..%d" % [d.get("stored"), capacity])
	var t := float(d.get("time_left_ms", -2))
	if t < -1.0 or t > float(maxi(first_unit_ms, period_ms)):
		errs.append("station time_left_ms %s out of range" % d.get("time_left_ms"))
	if typeof(d.get("running")) != TYPE_BOOL:
		errs.append("station running must be bool")
	if errs.is_empty():
		running = d.running
		stored = s
		time_left_ms = t
	return errs
