class_name HabitatRules4U
extends RefCounted
## Phase 4U wildlife habitats: what a calm (not fleeing, not fighting) animal does for the current
## Planet Clock / weather / light. Pure and deterministic: the same inputs give the same behaviour,
## and nothing here is saved (it is re-derived from the saved world clock + weather every frame).
##
## ctx keys (all optional, default false): raining, windy, mist, night, flashlight_near, water_rough.
## Result: {} when the species keeps its older behaviour, else
##   {state: String, goal: "home"|"anchor"|"shelter"|"wander"|"deep"|"away", speed: float (x base),
##    radius: float (wander radius, m)}.
## Species ids are the registry ids in `creatures_4l.json` (WildlifeBody.species_id).

const SPECIES := ["moss_shellback", "shard_strider", "root_weaver", "hollow_grazer", "glowfin", "lantern_stalker"]


static func decide(species: String, ctx: Dictionary) -> Dictionary:
	var rain := bool(ctx.get("raining", false))
	var wind := bool(ctx.get("windy", false))
	var mist := bool(ctx.get("mist", false))
	var night := bool(ctx.get("night", false))
	var lamp := bool(ctx.get("flashlight_near", false))
	match species:
		"moss_shellback":
			# 4N/4T rule kept: rain -> shelter (feature habitat when there is one).
			if rain:
				return {"state": "sheltering", "goal": "shelter", "speed": 1.0, "radius": 0.0}
			return {}
		"shard_strider":
			# Shifts its hunting ground: rain sends it under cover, crystal mist out to the far edge.
			if rain:
				return {"state": "sheltering_in_habitat", "goal": "shelter", "speed": 0.9, "radius": 0.0}
			if mist:
				return {"state": "ranging_in_mist", "goal": "anchor", "speed": 1.2, "radius": 3.0}
			return {}
		"root_weaver":
			# Pulls back into the roots while rain soaks the network; weaves at night, rests by day.
			if rain:
				return {"state": "retreating_to_roots", "goal": "home", "speed": 0.7, "radius": 0.4}
			if night:
				return {"state": "weaving", "goal": "anchor", "speed": 0.9, "radius": 1.6}
			return {"state": "resting_in_roots", "goal": "home", "speed": 0.5, "radius": 0.8}
		"hollow_grazer":
			# Grazes in the day, beds down at night, huddles in rain.
			if rain:
				return {"state": "huddling", "goal": "home", "speed": 0.6, "radius": 0.5}
			if night:
				return {"state": "resting", "goal": "home", "speed": 0.4, "radius": 0.6}
			return {"state": "grazing", "goal": "wander", "speed": 0.8, "radius": 2.6}
		"glowfin":
			# Rain-churned shallows: the school drops deeper and slows; spore wind: rides the current;
			# night: a tight glowing school.
			if rain or bool(ctx.get("water_rough", false)):
				return {"state": "sheltering_deep", "goal": "deep", "speed": 0.6, "radius": 1.2}
			if wind:
				return {"state": "riding_current", "goal": "wander", "speed": 1.5, "radius": 3.2}
			if night:
				return {"state": "glowing_school", "goal": "home", "speed": 0.8, "radius": 1.0}
			return {}
		"lantern_stalker":
			# Light-averse: backs off from a lamp; lurks near its den in the dark.
			if lamp:
				return {"state": "recoiling_from_light", "goal": "away", "speed": 1.0, "radius": 0.0}
			if night:
				return {"state": "lurking", "goal": "home", "speed": 0.6, "radius": 1.0}
			return {}
	return {}


## Context from the saved Planet Clock / weather (`PlanetState`), plus the flashlight test.
static func context(pl, flashlight_on: bool, lamp_dist: float, lamp_range := 6.0) -> Dictionary:
	var ctx := {"raining": false, "windy": false, "mist": false, "night": false,
		"flashlight_near": flashlight_on and lamp_dist <= lamp_range}
	if pl != null:
		ctx.raining = pl.is_raining()
		ctx.windy = pl.spore_wind_blowing()
		ctx.mist = pl.mist_active()
		ctx.night = pl.light_phase() == PlanetState.LIGHT_NIGHT
	return ctx


## Goal point for a decided behaviour. `phase` keeps animals of one group out of step.
static func goal_point(hb: Dictionary, home: Vector3, anchor: Vector3, shelter: Vector3, away_from: Vector3,
		pos: Vector3, elapsed: float, phase: float) -> Vector3:
	var r := float(hb.get("radius", 0.0))
	var ang := elapsed * 0.5 + phase
	match String(hb.get("goal", "home")):
		"anchor":
			return anchor + Vector3(cos(ang) * r, 0.0, sin(ang) * r * 0.7)
		"shelter":
			return shelter if shelter.is_finite() else home
		"wander":
			var t := 0.5 + 0.5 * sin(elapsed * 0.35 + phase)
			return home.lerp(anchor, t) + Vector3(cos(ang) * r, 0.0, sin(ang * 1.3) * r * 0.6)
		"deep":
			return home + Vector3(cos(ang) * r, -0.35, sin(ang) * r)
		"away":
			var d := Vector3(pos.x - away_from.x, 0.0, pos.z - away_from.z)
			if d.length() < 0.05:
				d = Vector3(1, 0, 0)
			return pos + d.normalized() * 2.0
	return home + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
