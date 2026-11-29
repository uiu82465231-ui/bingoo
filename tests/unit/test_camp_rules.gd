extends RefCounted
const Rules := preload("res://experiments/phase_2c/camp_rules.gd")

func run(t) -> void:
	var camp := Rules.new()
	camp.claim()
	camp.trade()
	t.check(camp.relation == Rules.Relation.NEUTRAL and camp.inventory == {"scrap":4,"cells":0}, "neutral visitor cannot claim or trade")
	camp.inventory.scrap = 1
	camp.repair()
	t.check(not camp.powered and camp.inventory.scrap == 1, "insufficient repair materials preserved")
	camp.inventory.scrap = 4
	camp.repair()
	camp.repair()
	t.check(camp.powered and camp.relation == Rules.Relation.FRIENDLY and camp.inventory.scrap == 2, "repair powers shortcut and charges once")
	camp.claim()
	camp.claim()
	t.check(camp.reward_taken and camp.inventory.cells == 2, "friendly repair reward paid once")
	for i in 3:
		camp.trade()
	t.check(camp.inventory == {"scrap":0,"cells":4}, "trades require one scrap each")
	camp.raid()
	camp.raid()
	t.check(camp.powered and camp.relation == Rules.Relation.HOSTILE and camp.inventory.cells == 7, "betrayal leaves power on and raid pays once")
	camp = Rules.new()
	camp.raid()
	camp.raid()
	camp.repair()
	camp.trade()
	camp.claim()
	t.check(camp.relation == Rules.Relation.HOSTILE and not camp.powered and camp.inventory == {"scrap":4,"cells":3}, "hostile camp denies repairs, rewards and trade after neutral raid")
