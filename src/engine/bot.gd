class_name Bot
extends RefCounted
## A simple player used by the balance simulator and tests.
## It only uses the engine's public actions, like a human would.


static func spend(engine: GameEngine) -> void:
	var guard := 0
	while guard < 50:
		guard += 1
		if not _spend_once(engine):
			return


static func _ahead(engine: GameEngine, tile: int) -> int:
	return (tile - engine.state.hero.pos + GameEngine.RING) % GameEngine.RING


static func _spend_once(engine: GameEngine) -> bool:
	var s := engine.state
	var reach := []  # step tiles the hero can land on next roll (1 to 6 ahead)
	for t in GameEngine.pad_tiles():
		var d := _ahead(engine, t)
		if d >= 1 and d <= 6:
			reach.append(t)

	# 0. Mend broken towers first, then damaged ones.
	var worst := -1
	for t in s.pads:
		if Threats.pad_needs_repair(engine, t) and s.gold >= Threats.repair_cost(engine, t):
			if worst == -1 or (s.pads[t].get("broken", false) and not s.pads[worst].get("broken", false)):
				worst = t
	if worst != -1 and (s.pads[worst].get("broken", false) or s.pads[worst].hp <= 1):
		return engine.repair_pad(worst)[0].type != "error"

	# 1. Weapons can only be unlocked by standing on their tile: do it as soon as we can afford it.
	var here: int = s.hero.pos
	if s.pads.has(here) and not s.pads[here].unlocked and s.gold >= engine.pad_unlock_cost(here):
		return engine.unlock_pad(here)[0].type != "error"

	# 2. Upgrade the best weapon in reach.
	var up := -1
	for t in reach:
		var pad: Dictionary = s.pads[t]
		if pad.unlocked and pad.level < engine.pad_max_level(t) and s.gold >= engine.pad_upgrade_cost(t):
			if up == -1 or pad.level < s.pads[up].level:
				up = t
	if up != -1:
		return engine.upgrade_pad(up)[0].type != "error"

	# 3. Towers: spend cards where the next level is affordable (their level caps the pads).
	for id in s.towers:
		if s.towers[id].level > 0 and s.towers[id].level < engine.tower_max_level(id) \
				and s.towers[id].cards >= engine.tower_card_cost(id) and s.gold >= engine.tower_gold_cost(id) * 2:
			return engine.upgrade_tower(id)[0].type != "error"

	# 4. Gear when there is spare gold.
	var cheapest := ""
	for slot in s.hero.gear:
		if s.hero.gear[slot].level < engine.gear_max_level(slot) and s.gold >= engine.gear_upgrade_cost(slot) and s.scrolls >= 1:
			if cheapest == "" or engine.gear_upgrade_cost(slot) < engine.gear_upgrade_cost(cheapest):
				cheapest = slot
	if cheapest != "":
		return engine.upgrade_gear(cheapest)[0].type != "error"
	return false


static func play_level(engine: GameEngine, level_id: String, seed_value: int, carry: Dictionary = {}) -> Dictionary:
	engine.new_game(level_id, seed_value, carry)
	var doubles := 0
	while engine.state.status == "playing":
		spend(engine)
		for e in engine.roll():
			if e.type == "weapon_fire" and e.double:
				doubles += 1
	return {"status": engine.state.status, "rolls": engine.state.rolls_used,
		"life": engine.state.hero.life, "max_life": engine.max_life(), "doubles": doubles}
