extends RefCounted

enum Relation { NEUTRAL, FRIENDLY, HOSTILE }

var relation := Relation.NEUTRAL
var powered := false
var reward_taken := false
var inventory := {"scrap": 4, "cells": 0}

func repair() -> String:
	if powered:
		return "Generator already running."
	if relation == Relation.HOSTILE:
		return "Camp refuses assistance."
	if inventory.scrap < 2:
		return "Repair requires 2 scrap."
	inventory.scrap -= 2
	powered = true
	relation = Relation.FRIENDLY
	return "Power restored. Shortcut open."

func claim() -> String:
	if relation != Relation.FRIENDLY or not powered:
		return "Reward unavailable."
	if reward_taken:
		return "Reward already collected."
	reward_taken = true
	inventory.cells += 2
	return "Received 2 cells."

func trade() -> String:
	if relation != Relation.FRIENDLY:
		return "Trade requires friendly standing."
	if inventory.scrap < 1:
		return "Trade requires 1 scrap."
	inventory.scrap -= 1
	inventory.cells += 1
	return "Traded 1 scrap for 1 cell."

func raid() -> String:
	if relation == Relation.HOSTILE:
		return "Cache already empty."
	relation = Relation.HOSTILE
	inventory.cells += 3
	return "Took 3 cells. Camp is hostile."
