class_name MiningAction
extends RefCounted
## One swing of the mining tool, driven by gameplay time.
## t=0 start pose; t=hit_ms the strike lands (spark + ore, exactly once);
## t=total_ms the pose ends. Before the hit the swing can be cancelled (damage,
## leaving range, moving); after the hit nothing can grant ore again.

enum Result { RUNNING, HIT, DONE, CANCELLED }

var node_id := ""
var hit_ms := 250.0
var total_ms := 510.0
var elapsed_ms := 0.0
var has_hit := false
var finished := false
var cancelled := false


func _init(p_node_id := "", p_hit_ms := 250.0, p_total_ms := 510.0) -> void:
	node_id = p_node_id
	hit_ms = p_hit_ms
	total_ms = p_total_ms


func is_active() -> bool:
	return not finished and not cancelled


## Cancel before the hit. Returns true if this actually cancelled the swing.
func cancel() -> bool:
	if has_hit or finished or cancelled:
		return false
	cancelled = true
	return true


## Advance by delta seconds. Returns HIT on the tick the strike lands (once),
## DONE when the pose finishes, CANCELLED if cancelled, else RUNNING.
func tick(delta: float) -> Result:
	if cancelled:
		return Result.CANCELLED
	if finished:
		return Result.DONE
	elapsed_ms += delta * 1000.0
	if not has_hit and elapsed_ms >= hit_ms:
		has_hit = true
		if elapsed_ms >= total_ms:
			finished = true
		return Result.HIT
	if elapsed_ms >= total_ms:
		finished = true
		return Result.DONE
	return Result.RUNNING
