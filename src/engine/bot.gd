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

	var unlocked_in_reach := 0
	for t in reach:
		if s.pads[t].unlocked:
			unlocked_in_reach += 1

	# 1. Keep at least two weapons within reach.
	if unlocked_in_reach < 2:
		var best := -1
		for t in reach:
			if not s.pads[t].unlocked and s.gold >= engine.pad_unlock_cost(t):
				if best == -1 or engine.pad_unlock_cost(t) < engine.pad_unlock_cost(best):
					best = t
		if best != -1:
			return engine.unlock_pad(best)[0].type != "error"

	# 2. Upgrade the best weapon in reach.
	var up := -1
	for t in reach:
		var pad: Dictionary = s.pads[t]
		if pad.unlocked and pad.level < engine.pad_max_level(t) and s.gold >= engine.pad_upgrade_cost(t):
			if up == -1 or pad.level < s.pads[up].level:
				up = t
	if up != -1:
		return engine.upgrade_pad(up)[0].type != "error"

	# 3. Unlock a third weapon in reach.
	for t in reach:
		if not s.pads[t].unlocked and s.gold >= engine.pad_unlock_cost(t):
			return engine.unlock_pad(t)[0].type != "error"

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
