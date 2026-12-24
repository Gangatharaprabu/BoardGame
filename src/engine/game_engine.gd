class_name GameEngine
extends RefCounted
## Pure rules engine. No graphics, no scene tree.
## Actions change `state` and return an Array of event Dictionaries that the
## view layer plays back. See design/01-core-loop.md and design/03-weapons-and-combat.md.

const RING := 20
const DATA_FILES := ["board", "weapons", "enemies", "gear", "elements"]

var data: Dictionary
var rng := RandomNumberGenerator.new()
var state: Dictionary = {}


static func load_data(base: String = "res://data/") -> Dictionary:
	var d := {}
	for n in DATA_FILES:
		var f := FileAccess.open(base + n + ".json", FileAccess.READ)
		assert(f != null, "Missing data file: " + base + n + ".json")
		d[n] = JSON.parse_string(f.get_as_text())
	return d


func _init(game_data: Dictionary = {}) -> void:
	data = game_data if not game_data.is_empty() else load_data()


# ---------------------------------------------------------------- board layout

static func tile_kind(i: int) -> String:
	if i == 0:
		return "start"
	if i % 5 == 0:
		return "mini_game"
	return "step"


static func step_tiles() -> Array:
	var out := []
	for i in RING:
		if tile_kind(i) == "step":
			out.append(i)
	return out


## Only these step tiles (next to the corners) have a weapon pad beside them.
static func pad_tiles() -> Array:
	return [1, 4, 6, 9, 11, 14, 16, 19]


# ---------------------------------------------------------------- data helpers

func weapon_def(weapon_id: String) -> Dictionary:
	for w in data.weapons.weapons:
		if w.id == weapon_id:
			return w
	return {}


func enemy_def(enemy_id: String) -> Dictionary:
	for e in data.enemies.enemies:
		if e.id == enemy_id:
			return e
	return {}


func gear_def(gear_id: String) -> Dictionary:
	for g in data.gear.gear:
		if g.id == gear_id:
			return g
	return {}


func level_def(level_id: String) -> Dictionary:
	for l in data.enemies.levels:
		if l.id == level_id:
			return l
	return {}


func level_ids() -> Array:
	var out := []
	for l in data.enemies.levels:
		out.append(l.id)
	return out


static func _scaled(spec: Dictionary, level: int) -> float:
	return float(spec.base) + float(spec.perLevel) * float(level - 1)


static func _cost(spec: Dictionary, level: int) -> int:
	return int(round(float(spec.base) * pow(float(spec.growth), float(level - 1))))


# ---------------------------------------------------------------- new game

func new_game(level_id: String, seed_value: int, carry: Dictionary = {}) -> void:
	rng.seed = seed_value
	var level := level_def(level_id)
	assert(not level.is_empty(), "Unknown level " + level_id)

	# every piece is owned from the start for now (how players get new ones is not designed yet)
	var inventory := {}
	var carried_inv: Dictionary = carry.get("inventory", {})
	for g in data.gear.gear:
		inventory[g.id] = int(carried_inv.get(g.id, 1))
	var equipped: Dictionary = carry.get("equipped", data.gear.startingGear)
	var gear := {}
	for slot in data.gear.slots:
		var gid: String = equipped.get(slot, "")
		if gid != "" and inventory.has(gid):
			gear[slot] = {"id": gid, "level": inventory[gid]}

	var pads := {}
	var weapon_ids: Array = data.board.padWeapons
	var idx := 0
	for t in pad_tiles():
		pads[t] = {"weapon": weapon_ids[idx % weapon_ids.size()], "unlocked": false, "level": 0}
		idx += 1

	var enemies := []
	for eid in level.enemies:
		var d := enemy_def(eid)
		enemies.append({"id": eid, "name": d.name, "element": d.element,
			"life": int(d.life), "max_life": int(d.life), "stun": 0})

	state = {
		"level": level_id,
		"status": "playing",
		"rolls_used": 0,
		"round_limit": int(level.roundLimit),
		"gold": int(carry.get("gold", data.board.startGold)),
		"scrolls": int(carry.get("scrolls", data.board.startScrolls)),
		"sundust": int(carry.get("sundust", 0)),
		"scroll_tile": -1,
		"inventory": inventory,
		"hero": {"pos": 0, "life": 0, "weak": 0.0, "gear": gear},
		"pads": pads,
		"enemies": enemies,
		"hazards": {},
		"last_weapon_element": "",
		"weak_now": 0.0,
	}
	state.hero.life = max_life()


func carry_over() -> Dictionary:
	var eq := {}
	for slot in state.hero.gear:
		eq[slot] = state.hero.gear[slot].id
	return {"gold": state.gold, "scrolls": state.scrolls, "sundust": state.sundust,
		"inventory": state.inventory.duplicate(), "equipped": eq}


# ---------------------------------------------------------------- hero stats

func gear_stat(slot: String, stat: String) -> float:
	var piece: Dictionary = state.hero.gear[slot]
	var d := gear_def(piece.id)
	return _scaled(d[stat], piece.level)


func max_life() -> int:
	var total := float(data.gear.hero.baseLife)
	for slot in state.hero.gear:
		total += gear_stat(slot, "life")
	return int(round(total))


func gear_attack_bonus(_element := "") -> float:
	## Flat damage added to every weapon hit by the equipped gear.
	var total := 0.0
	for slot in state.hero.gear:
		total += gear_stat(slot, "attack")
	return total


func _trait_total(kind: String, element: String) -> float:
	var total := 0.0
	for slot in state.hero.gear:
		var piece: Dictionary = state.hero.gear[slot]
		for t in gear_def(piece.id).traits:
			if t.kind == kind and t.element == element and piece.level >= int(t.get("unlockLevel", 1)):
				total += float(t.pct) / 100.0
	return total


## Fraction of damage from this element's splashes that the hero ignores (capped).
func gear_ward(element: String) -> float:
	return minf(_trait_total("ward", element), float(data.gear.wardCap))


## Extra weapon damage (as a fraction) against enemies of this element.
func gear_hunt(element: String) -> float:
	return _trait_total("hunt", element)


func item_level(gear_id: String) -> int:
	return int(state.inventory.get(gear_id, 0))


func slot_of(gear_id: String) -> String:
	return gear_def(gear_id).slot


func item_stat(gear_id: String, stat: String, level := -1) -> float:
	return _scaled(gear_def(gear_id)[stat], level if level > 0 else item_level(gear_id))


func item_upgrade_cost(gear_id: String) -> int:
	return _cost(gear_def(gear_id).upgradeCost, item_level(gear_id))


func item_max_level(gear_id: String) -> int:
	return int(gear_def(gear_id).maxLevel)


func is_equipped(gear_id: String) -> bool:
	var slot := slot_of(gear_id)
	return state.hero.gear.has(slot) and state.hero.gear[slot].id == gear_id


# ---------------------------------------------------------------- costs

func pad_unlock_cost(tile: int) -> int:
	return int(weapon_def(state.pads[tile].weapon).unlockCost)


func pad_upgrade_cost(tile: int) -> int:
	var pad: Dictionary = state.pads[tile]
	return _cost(weapon_def(pad.weapon).upgradeCost, pad.level)


func pad_max_level(tile: int) -> int:
	return int(weapon_def(state.pads[tile].weapon).maxLevel)


func weapon_damage(tile: int) -> float:
	var pad: Dictionary = state.pads[tile]
	return _scaled(weapon_def(pad.weapon).damage, pad.level)


func gear_upgrade_cost(slot: String) -> int:
	return item_upgrade_cost(state.hero.gear[slot].id)


func gear_max_level(slot: String) -> int:
	return int(gear_def(state.hero.gear[slot].id).maxLevel)


# ---------------------------------------------------------------- prepare actions

## A weapon can only be unlocked while the hero is standing on its tile (`force` is for tests and tools).
func unlock_pad(tile: int, force := false) -> Array:
	if state.status != "playing" or not state.pads.has(tile):
		return [_err("No pad there")]
	var pad: Dictionary = state.pads[tile]
	if pad.unlocked:
		return [_err("Already unlocked")]
	if not force and state.hero.pos != tile:
		return [_err("Land on this tile to unlock it")]
	var cost := pad_unlock_cost(tile)
	if state.gold < cost:
		return [_err("Need %d gold" % cost)]
	state.gold -= cost
	pad.unlocked = true
	pad.level = 1
	return [{"type": "pad_unlocked", "tile": tile, "weapon": pad.weapon, "cost": cost}]


func upgrade_pad(tile: int) -> Array:
	if state.status != "playing" or not state.pads.has(tile):
		return [_err("No pad there")]
	var pad: Dictionary = state.pads[tile]
	if not pad.unlocked:
		return [_err("Unlock it first")]
	if pad.level >= pad_max_level(tile):
		return [_err("Max level")]
	var cost := pad_upgrade_cost(tile)
	if state.gold < cost:
		return [_err("Need %d gold" % cost)]
	state.gold -= cost
	pad.level += 1
	return [{"type": "pad_upgraded", "tile": tile, "level": pad.level, "cost": cost}]


func upgrade_gear(slot: String) -> Array:
	if not state.hero.gear.has(slot):
		return [_err("Nothing equipped there")]
	return upgrade_item(state.hero.gear[slot].id)


func upgrade_item(gear_id: String) -> Array:
	if state.status != "playing" or not state.inventory.has(gear_id):
		return [_err("No such piece")]
	if item_level(gear_id) >= item_max_level(gear_id):
		return [_err("Max level")]
	var cost := item_upgrade_cost(gear_id)
	var scroll_cost := int(data.board.gearScrollCost)
	if state.gold < cost:
		return [_err("Need %d gold" % cost)]
	if state.scrolls < scroll_cost:
		return [_err("Need %d scroll" % scroll_cost)]
	var before := max_life()
	state.gold -= cost
	state.scrolls -= scroll_cost
	state.inventory[gear_id] += 1
	var slot := slot_of(gear_id)
	if is_equipped(gear_id):
		state.hero.gear[slot].level = state.inventory[gear_id]
	state.hero.life += max_life() - before
	return [{"type": "gear_upgraded", "slot": slot, "id": gear_id, "level": state.inventory[gear_id], "cost": cost, "scrolls": scroll_cost}]


## Puts an owned piece on the hero, replacing whatever is in its slot.
func equip(gear_id: String) -> Array:
	if state.status != "playing" or not state.inventory.has(gear_id):
		return [_err("No such piece")]
	var slot := slot_of(gear_id)
	var before := max_life()
	state.hero.gear[slot] = {"id": gear_id, "level": state.inventory[gear_id]}
	_refit_life(before)
	return [{"type": "gear_equipped", "slot": slot, "id": gear_id}]


func unequip(slot: String) -> Array:
	if state.status != "playing" or not state.hero.gear.has(slot):
		return [_err("Nothing equipped there")]
	var before := max_life()
	var gid: String = state.hero.gear[slot].id
	state.hero.gear.erase(slot)
	_refit_life(before)
	return [{"type": "gear_unequipped", "slot": slot, "id": gid}]


func _refit_life(before: int) -> void:
	var now := max_life()
	if now > before:
		state.hero.life += now - before
	state.hero.life = clampi(state.hero.life, 1, now)


# ---------------------------------------------------------------- the roll

func roll(forced: int = 0) -> Array:
	var ev: Array = []
	if state.status != "playing":
		return ev
	var hero: Dictionary = state.hero

	var r := forced
	if r <= 0:
		r = 0
		for i in int(data.board.dice.count):
			r += rng.randi_range(1, int(data.board.dice.faces))
	# A weakening splash only lasts for the next roll: weapons that fire during it deal less damage.
	state.weak_now = float(hero.weak)
	hero.weak = 0.0
	var move := r
	state.rolls_used += 1
	ev.append({"type": "roll", "value": r, "move": move, "weakened": state.weak_now > 0.0})

	# Move one tile at a time. Gold is paid on every step tile crossed or landed on.
	# Hazards do NOT trigger while crossing: only when the hero lands on the tile (see _land).
	for s in move:
		hero.pos = (hero.pos + 1) % RING
		ev.append({"type": "step", "tile": hero.pos})
		if tile_kind(hero.pos) == "step":
			var g := int(data.board.goldPerStepTile)
			state.gold += g
			ev.append({"type": "gold", "amount": g, "tile": hero.pos})

	_land(hero.pos, ev)
	if state.status != "playing":
		return ev

	_enemy_phase(ev)
	if state.status != "playing":
		return ev

	_maybe_spawn_scroll(ev)

	if state.rolls_used >= state.round_limit:
		_lose("Out of rounds.", ev)
	return ev


## A scroll sometimes appears on a step tile: never two at once, never on the hero.
func _maybe_spawn_scroll(ev: Array) -> void:
	if state.scroll_tile >= 0 or rng.randf() >= float(data.board.scrollChance):
		return
	var free := step_tiles().filter(func(t): return t != state.hero.pos)
	state.scroll_tile = free[rng.randi() % free.size()]
	ev.append({"type": "scroll_spawned", "tile": state.scroll_tile})


func _land(tile: int, ev: Array) -> void:
	if tile == state.scroll_tile:
		state.scroll_tile = -1
		state.scrolls += 1
		ev.append({"type": "scroll_collected", "tile": tile, "scrolls": state.scrolls})
	if state.hazards.has(tile):
		_trigger_hazard(tile, ev)
		if state.hero.life <= 0:
			_lose("Your hero fell.", ev)
			return
	var kind := tile_kind(tile)
	if kind == "step" and state.pads.has(tile):
		var pad: Dictionary = state.pads[tile]
		if pad.unlocked:
			_fire(tile, ev)
			return
	elif kind == "mini_game":
		var reward := int(data.board.miniGamePlaceholderReward)
		state.gold += reward
		ev.append({"type": "mini_game", "tile": tile, "reward": reward})
	state.last_weapon_element = ""


func _combo_for(a: String, b: String) -> Dictionary:
	for c in data.weapons.combos:
		var p: Array = c.pair
		if (p[0] == a and p[1] == b) or (p[0] == b and p[1] == a):
			return c
	return data.weapons.defaultCombo


func matchup(attacker: String, defender: String) -> float:
	var m: Dictionary = data.elements.matchups
	var mult: Dictionary = data.elements.multipliers
	if m.has(attacker) and defender in m[attacker].strongAgainst:
		return float(mult.strong)
	if m.has(defender) and attacker in m[defender].strongAgainst:
		return float(mult.weak)
	return 1.0


func _fire(tile: int, ev: Array) -> void:
	var pad: Dictionary = state.pads[tile]
	var w := weapon_def(pad.weapon)
	var element: String = w.element
	var prev: String = state.last_weapon_element
	var double := prev != ""
	var combo := {"name": "", "damageMultiplier": 1.0, "hitsAll": false, "stunRolls": 0}
	if double:
		combo = _combo_for(prev, element)

	var base := weapon_damage(tile) + gear_attack_bonus(element)
	var weakened: bool = state.get("weak_now", 0.0) > 0.0
	if weakened:
		base *= float(state.weak_now)
	var alive := _alive_enemies()
	var targets: Array = alive if combo.get("hitsAll", false) else [alive[0]]

	ev.append({"type": "weapon_fire", "tile": tile, "weapon": w.id, "element": element,
		"double": double, "weakened": weakened, "prev_element": prev, "combo": combo.name, "targets": targets.map(func(t): return state.enemies.find(t))})

	for t in targets:
		var mult := matchup(element, t.element)
		var dmg := maxi(1, int(round(base * mult * float(combo.damageMultiplier) * (1.0 + gear_hunt(t.element)))))
		t.life = maxi(0, t.life - dmg)
		if combo.get("stunRolls", 0) > 0:
			t.stun = int(combo.stunRolls)
		ev.append({"type": "enemy_hit", "enemy": state.enemies.find(t), "damage": dmg,
			"life": t.life, "stunned": t.stun > 0,
			"effect": "strong" if mult > 1.0 else ("weak" if mult < 1.0 else "")})
		if t.life <= 0:
			var dust := int(data.board.sundustPerKill)
			state.sundust += dust
			ev.append({"type": "enemy_defeated", "enemy": state.enemies.find(t), "sundust": dust})

	state.last_weapon_element = "" if double else element
	if _alive_enemies().is_empty():
		state.status = "won"
		ev.append({"type": "game_won", "rolls_used": state.rolls_used})


func _alive_enemies() -> Array:
	return state.enemies.filter(func(e): return e.life > 0)


# ---------------------------------------------------------------- enemies and hazards

func _enemy_phase(ev: Array) -> void:
	# Existing hazards age first, so a hazard placed this roll lasts its full duration.
	for tile in state.hazards.keys():
		state.hazards[tile].remaining -= 1
		if state.hazards[tile].remaining <= 0:
			state.hazards.erase(tile)
			ev.append({"type": "hazard_expired", "tile": tile})

	for i in state.enemies.size():
		var e: Dictionary = state.enemies[i]
		if e.life <= 0:
			continue
		if e.stun > 0:
			e.stun -= 1
			ev.append({"type": "enemy_stunned", "enemy": i})
			continue
		var atk: Dictionary = enemy_def(e.id).attack
		var placed := []
		for n in int(atk.tilesPerRoll):
			var free := step_tiles().filter(func(t): return not state.hazards.has(t))
			if free.is_empty():
				break
			var tile: int = free[rng.randi_range(0, free.size() - 1)]
			var kinds: Array = atk.kinds
			var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			# damage splashes come in three strengths: the darker the shade, the harder it hits
			var mults: Array = data.board.hazardTierMultipliers
			var tier := rng.randi_range(0, mults.size() - 1) if kind == "damage" else 0
			state.hazards[tile] = {"element": e.element, "kind": kind, "tier": tier,
				"damage": int(round(float(atk.damage) * float(mults[tier]))),
				"weaken": float(atk.get("weakenFactor", 0.5)),
				"remaining": int(atk.durationRolls)}
			placed.append({"tile": tile, "kind": kind, "element": e.element, "tier": tier})
		ev.append({"type": "enemy_attack", "enemy": i, "hazards": placed})


func _trigger_hazard(tile: int, ev: Array) -> void:
	var h: Dictionary = state.hazards[tile]
	state.hazards.erase(tile)
	if h.kind == "damage":
		var dmg := maxi(1, int(round(float(h.damage) * (1.0 - gear_ward(h.element)))))
		state.hero.life = maxi(0, state.hero.life - dmg)
		ev.append({"type": "hazard_hit", "tile": tile, "kind": "damage", "element": h.element,
			"tier": int(h.get("tier", 0)), "amount": dmg, "life": state.hero.life})
	else:
		state.hero.weak = float(h.weaken)
		ev.append({"type": "hazard_hit", "tile": tile, "kind": "weaken", "element": h.element,
			"tier": 0, "amount": 0, "factor": float(h.weaken), "life": state.hero.life})


func _lose(reason: String, ev: Array) -> void:
	state.status = "lost"
	ev.append({"type": "game_lost", "reason": reason})


func _err(msg: String) -> Dictionary:
	return {"type": "error", "message": msg}


# ---------------------------------------------------------------- save / load

func to_save() -> String:
	return var_to_str({"state": state, "rng_state": rng.state, "rng_seed": rng.seed})


func load_save(text: String) -> void:
	var d: Dictionary = str_to_var(text)
	state = d.state
	rng.seed = d.rng_seed
	rng.state = d.rng_state
