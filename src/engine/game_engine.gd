class_name GameEngine
extends RefCounted
## Pure rules engine. No graphics, no scene tree.
## Actions change `state` and return an Array of event Dictionaries that the
## view layer plays back. See design/01-core-loop.md and design/03-weapons-and-combat.md.

const RING := 20
const DATA_FILES := ["board", "weapons", "enemies", "gear", "elements", "towers", "shop", "boosts", "crates", "gifts"]
const LOADOUT_SIZE := 4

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


## Step tiles that double the next weapon attack (JSON numbers are floats, so convert).
func multiplier_tiles() -> Array:
	return (data.board.get("multiplierTiles", []) as Array).map(func(t): return int(t))


## Step tiles with a mystery chest beside them (outside the ring, like the tower pads).
func mystery_tiles() -> Array:
	return (data.board.get("mysteryTiles", []) as Array).map(func(t): return int(t))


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

	# towers: level 0 means not found yet; cards are what you hold toward the next level
	var towers := {}
	var carried_towers: Dictionary = carry.get("towers", {})
	for w in data.weapons.weapons:
		var start: Dictionary = {"level": int(data.towers.startLevels.get(w.id, 0)), "cards": 0}
		towers[w.id] = carried_towers.get(w.id, start).duplicate()
	var loadout: Array = carry.get("loadout", data.towers.startLoadout).duplicate()

	# four towers fill the eight pads: slot n stands on pad n and pad n + 4
	var pads := {}
	var idx := 0
	for t in pad_tiles():
		pads[t] = Threats.new_pad(self, loadout[idx % LOADOUT_SIZE])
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
		"card_tile": -1,
		"card_tower": "",
		"towers": towers,
		"loadout": loadout,
		"inventory": inventory,
		"hero": {"pos": 0, "life": 0, "weak": 0.0, "gear": gear},
		"pads": pads,
		"enemies": enemies,
		"hazards": {},
		"last_weapon_element": "",
		"weak_now": 0.0,
		"attack_mult": 1.0,
		"chest_ready_at": {},
		"run_start": {"gold": int(carry.get("gold", data.board.startGold)), "scrolls": int(carry.get("scrolls", data.board.startScrolls)), "sundust": int(carry.get("sundust", 0))},
		"run_cards": {},
		"boosts": [],
		"pending_boost": {},
		"pending_crates": {},
		"gifts": _carried_gifts(carry),
	}
	state.hero.life = max_life()
	state.hero.frozen = 0
	state.hero.burn = 0
	Threats.setup(self, level)


func carry_over() -> Dictionary:
	var eq := {}
	for slot in state.hero.gear:
		eq[slot] = state.hero.gear[slot].id
	return {"gold": state.gold, "scrolls": state.scrolls, "sundust": state.sundust,
		"inventory": state.inventory.duplicate(), "equipped": eq,
		"towers": state.towers.duplicate(true), "loadout": state.loadout.duplicate(),
		"gifts": state.gifts.duplicate(true)}


## The gift inbox and the parcels in flight survive from level to level; a parcel you were deciding about does not.
func _carried_gifts(carry: Dictionary) -> Dictionary:
	var gs: Dictionary = (carry.gifts as Dictionary).duplicate(true) if carry.has("gifts") else Gifts.fresh(data)
	gs.pending = {}
	return gs


# ---------------------------------------------------------------- hero stats

func gear_stat(slot: String, stat: String) -> float:
	var piece: Dictionary = state.hero.gear[slot]
	var d := gear_def(piece.id)
	return _scaled(d[stat], piece.level)


## The hero bonus from the player level (0.09 = +9% attack and life). Set before a level starts, or with set_level_bonus.
var level_bonus := 0.0


## Changes the bonus mid-level: current life moves with the maximum.
func set_level_bonus(b: float) -> void:
	var before := max_life()
	level_bonus = b
	if state.has("hero"):
		state.hero.life += max_life() - before


func max_life() -> int:
	var total := float(data.gear.hero.baseLife)
	for slot in state.hero.gear:
		total += gear_stat(slot, "life")
	return int(round(total * (1.0 + level_bonus + (Boosts.sumv(self, "max_life") if state.has("boosts") else 0.0))))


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

## Each tower you have already built makes the next one dearer, so you cannot afford everything at once.
## The price table of the current level's region (board.json regionCosts).
func region_costs() -> Dictionary:
	var rc: Dictionary = data.board.get("regionCosts", {})
	return rc.get(str(level_def(str(state.level)).get("region", "")), {})


func pad_unlock_cost(tile: int) -> int:
	var built := 0
	for t in state.pads:
		if state.pads[t].unlocked:
			built += 1
	var rc := region_costs()
	return int(round(float(rc.padBase) * (1.0 + float(rc.padGrowth) * built)))


func pad_upgrade_cost(tile: int) -> int:
	var pad: Dictionary = state.pads[tile]
	var rc := region_costs()
	return _cost({"base": rc.upgradeBase, "growth": rc.upgradeGrowth}, pad.level)


func pad_max_level(tile: int) -> int:
	if state.pads[tile].weapon == "":
		return 0
	var w := weapon_def(state.pads[tile].weapon)
	return mini(int(w.maxLevel), tower_level(w.id))


# ---------------------------------------------------------------- towers

func tower_level(id: String) -> int:
	return int(state.towers[id].level)


func tower_cards(id: String) -> int:
	return int(state.towers[id].cards)


func tower_max_level(id: String) -> int:
	return int(weapon_def(id).maxLevel)


func _tower_mult(id: String) -> float:
	return float(data.towers.tier2Multiplier) if int(weapon_def(id).get("tier", 1)) > 1 else 1.0


## Cards needed for the next level (1 to find a tower that is not found yet).
func tower_card_cost(id: String) -> int:
	var lvl := tower_level(id)
	if lvl <= 0:
		return 1
	var arr: Array = data.towers.cardsPerLevel
	return int(round(float(arr[mini(lvl, arr.size()) - 1]) * _tower_mult(id)))


func tower_gold_cost(id: String) -> int:
	var lvl := maxi(1, tower_level(id))
	var arr: Array = data.towers.goldPerLevel
	return int(round(float(arr[mini(lvl, arr.size()) - 1]) * _tower_mult(id)))


func in_loadout(id: String) -> bool:
	return id != "" and state.loadout.has(id)


## The board needs all four towers: an empty slot ("") means the player took one off and has not chosen another.
func loadout_full() -> bool:
	return not state.loadout.has("")


func unequip_tower(slot: int) -> Array:
	if state.status != "playing" or slot < 0 or slot >= LOADOUT_SIZE:
		return [_err("Can't do that")]
	var id: String = state.loadout[slot]
	if id == "":
		return []
	state.loadout[slot] = ""
	var tiles := pad_tiles()
	for j in [slot, slot + LOADOUT_SIZE]:
		state.pads[tiles[j]] = Threats.rebuilt_pad(self, tiles[j], "")
	return [{"type": "tower_unequipped", "id": id, "slot": slot}]


func upgrade_tower(id: String) -> Array:
	if state.status != "playing" or not state.towers.has(id):
		return [_err("No such tower")]
	var t: Dictionary = state.towers[id]
	if int(t.level) <= 0:
		return [_err("Find its first card on the board")]
	if int(t.level) >= tower_max_level(id):
		return [_err("Max level")]
	var cards := tower_card_cost(id)
	var gold := tower_gold_cost(id)
	if int(t.cards) < cards:
		return [_err("Need %d cards" % cards)]
	if state.gold < gold:
		return [_err("Need %d gold" % gold)]
	t.cards = int(t.cards) - cards
	state.gold -= gold
	t.level = int(t.level) + 1
	return [{"type": "tower_upgraded", "id": id, "level": t.level, "cards": cards, "cost": gold}]


## Puts an owned tower into loadout slot 0 to 3, swapping if it is already on the board.
## The two pads of the slot start again locked, since they now hold a different weapon.
func equip_tower(id: String, slot: int) -> Array:
	if state.status != "playing" or not state.towers.has(id) or slot < 0 or slot >= LOADOUT_SIZE:
		return [_err("Can't do that")]
	if tower_level(id) <= 0:
		return [_err("Find this tower first")]
	var from: int = state.loadout.find(id)
	if from == slot:
		return []
	var other: String = state.loadout[slot]
	state.loadout[slot] = id
	if from >= 0:
		state.loadout[from] = other
	for k in [slot, from]:
		if k < 0:
			continue
		var tiles := pad_tiles()
		for j in [k, k + LOADOUT_SIZE]:
			state.pads[tiles[j]] = Threats.rebuilt_pad(self, tiles[j], state.loadout[k])
	return [{"type": "tower_equipped", "id": id, "slot": slot, "replaced": other if from < 0 else ""}]


func weapon_damage(tile: int) -> float:
	var pad: Dictionary = state.pads[tile]
	return _scaled(weapon_def(pad.weapon).damage, Threats.effective_level(self, tile))


func gear_upgrade_cost(slot: String) -> int:
	return item_upgrade_cost(state.hero.gear[slot].id)


func gear_max_level(slot: String) -> int:
	return int(gear_def(state.hero.gear[slot].id).maxLevel)


# ---------------------------------------------------------------- prepare actions

## Any weapon pad can be unlocked from anywhere with gold (`force` is kept so older tests and tools still call it).
func unlock_pad(tile: int, force := false) -> Array:
	if state.status != "playing" or not state.pads.has(tile):
		return [_err("No pad there")]
	var pad: Dictionary = state.pads[tile]
	if pad.get("destroyed", false):
		return [_err("This pad was destroyed")]
	if pad.weapon == "":
		return [_err("Choose a tower for this slot in the Towers tab")]
	if pad.unlocked:
		return [_err("Already unlocked")]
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
	if pad.get("destroyed", false):
		return [_err("This pad was destroyed")]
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

func _draw_die() -> int:
	var r := 0
	for i in int(data.board.dice.count):
		r += rng.randi_range(1, int(data.board.dice.faces))
	var floor_v := int(Boosts.maxv(self, "min_roll", 0.0))
	if floor_v > 0 and int(data.board.dice.count) == 1:
		r = rng.randi_range(floor_v, int(data.board.dice.faces))
	return r


## The value the next roll will use. The player may pay sundust to throw again before the hero moves.
func begin_roll() -> int:
	if state.status != "playing" or not loadout_full():
		return 0
	if int(state.get("pending_roll", 0)) <= 0:
		state.pending_roll = _draw_die()
		state.rerolls_this_roll = 0
	return int(state.pending_roll)


func reroll_cost() -> int:
	return int(data.board.get("rerollBase", 2)) + int(data.board.get("rerollStep", 1)) * int(state.get("rerolls_used", 0))


func can_reroll() -> bool:
	return state.status == "playing" and int(state.get("pending_roll", 0)) > 0 \
		and int(state.get("rerolls_this_roll", 0)) < 1 and state.sundust >= reroll_cost()


func reroll() -> Array:
	if not can_reroll():
		return [_err("Can't re-roll")]
	var cost := reroll_cost()
	state.sundust -= cost
	state.rerolls_used = int(state.get("rerolls_used", 0)) + 1
	state.rerolls_this_roll = 1
	state.pending_roll = _draw_die()
	return [{"type": "rerolled", "value": state.pending_roll, "cost": cost, "sundust": state.sundust}]


func roll(forced: int = 0) -> Array:
	var ev: Array = []
	if state.status != "playing" or not loadout_full():
		return ev
	var hero: Dictionary = state.hero
	if Boosts.has_offer(self):
		ev.append_array(Boosts.pick(self, 0))  # a roll without choosing takes the first card
	if Gifts.active(self):
		ev.append_array(Gifts.keep(self))  # a roll without choosing keeps the parcel
	if Crates.active(self):
		if Crates.can_pick(self) and int(state.pending_crates.picks) == 0:
			ev.append_array(Crates.pick(self, 0))  # a roll without opening a crate opens the first one
		ev.append_array(Crates.finish(self))
		if state.status != "playing":
			return ev

	var r := forced
	if r <= 0 and int(state.get("pending_roll", 0)) > 0:
		r = int(state.pending_roll)
	state.pending_roll = 0
	state.rerolls_this_roll = 0
	if r <= 0:
		r = _draw_die()
	# A weakening splash only lasts for the next roll: weapons that fire during it deal less damage.
	state.weak_now = float(hero.weak)
	hero.weak = 0.0
	var move := r
	state.rolls_used += 1
	ev.append({"type": "roll", "value": r, "move": move, "weakened": state.weak_now > 0.0})
	if int(hero.get("burn", 0)) > 0:
		hero.burn -= 1
		var burn := maxi(1, int(round(float(data.board.get("burnDamage", 5)) * float(state.damage_scale))))
		hero.life = maxi(0, hero.life - burn)
		ev.append({"type": "burn_tick", "amount": burn, "life": hero.life})
		if hero.life <= 0 and _lose("Your hero burned.", ev):
			return ev

	# Move one tile at a time. Gold is paid on every step tile crossed or landed on.
	# Hazards do NOT trigger while crossing: only when the hero lands on the tile (see _land).
	for s in move:
		hero.pos = (hero.pos + 1) % RING
		ev.append({"type": "step", "tile": hero.pos})
		if hero.pos == 0:
			ev.append({"type": "start_passed"})
		if tile_kind(hero.pos) == "step":
			if int(hero.get("frozen", 0)) > 0:
				hero.frozen = 0
				ev.append({"type": "gold_skipped", "tile": hero.pos})
			else:
				var g := int(round(float(data.board.goldPerStepTile) * Boosts.mult(self, "step_gold_mult")))
				state.gold += g
				ev.append({"type": "gold", "amount": g, "tile": hero.pos})
		Threats.on_step(self, hero.pos, ev)
		if hero.life <= 0 and _lose("Your hero fell.", ev):
			return ev

	state["mult_fresh"] = false
	_land(hero.pos, ev)
	if state.status != "playing":
		return ev
	# a 2X lasts for one turn only: if this roll did not reach a tower, the bonus fizzles out
	if float(state.get("attack_mult", 1.0)) > 1.0 and not state.get("mult_fresh", false):
		state.attack_mult = 1.0
		ev.append({"type": "multiplier_expired"})

	_enemy_phase(ev)
	if state.status != "playing":
		return ev

	_maybe_spawn_scroll(ev)
	_maybe_spawn_card(ev)
	Boosts.tick(self, ev)
	Gifts.tick(self, ev)

	if state.rolls_used >= state.round_limit:
		_lose("Out of rounds.", ev)
	return ev


## A scroll sometimes appears on a step tile: never two at once, never on the hero.
func _maybe_spawn_scroll(ev: Array) -> void:
	if state.scroll_tile >= 0 or rng.randf() >= float(data.board.scrollChance):
		return
	var free := step_tiles().filter(func(t): return t != state.hero.pos and not multiplier_tiles().has(t))
	state.scroll_tile = free[rng.randi() % free.size()]
	ev.append({"type": "scroll_spawned", "tile": state.scroll_tile})


## A tower card sometimes appears too, on its own tile; it is one card for one random tower.
func _maybe_spawn_card(ev: Array) -> void:
	if state.card_tile >= 0 or rng.randf() >= float(data.towers.cardChance) * Boosts.mult(self, "card_chance_mult"):
		return
	var free := step_tiles().filter(func(t): return t != state.hero.pos and t != state.scroll_tile and not multiplier_tiles().has(t))
	state.card_tile = free[rng.randi() % free.size()]
	var tier2 := rng.randf() < float(data.towers.tier2CardShare)
	var pool: Array = data.weapons.weapons.filter(func(w): return (int(w.get("tier", 1)) > 1) == tier2)
	state.card_tower = pool[rng.randi() % pool.size()].id
	ev.append({"type": "card_spawned", "tile": state.card_tile, "tower": state.card_tower})


func _chest_rarity(kind: String) -> String:
	return {"coins": "wood", "scroll": "wood", "card": "rare", "fire": "rare", "gem": "gold"}.get(kind, "wood")


## Landing beside a chest opens it every time (set chestCooldown above 0 to make it recharge). One reward, nothing to choose.
func _open_chest(tile: int, ev: Array) -> void:
	if int(state.chest_ready_at.get(tile, 0)) > state.rolls_used:
		return
	state.chest_ready_at[tile] = state.rolls_used + int(data.board.get("chestCooldown", 0))
	var table: Array = data.board.chestRewards
	var total := 0.0
	for r in table:
		total += float(r.weight)
	var pick := rng.randf() * total
	var chosen: Dictionary = table[0]
	for r in table:
		pick -= float(r.weight)
		if pick <= 0.0:
			chosen = r
			break
	if not Boosts.use(self, "chest_good", ev).is_empty():
		for r in table:
			if r.kind == "gem":
				chosen = r
	var kind: String = chosen.kind
	var unlocked: Array = state.pads.keys().filter(func(t): return state.pads[t].unlocked)
	if kind == "fire" and unlocked.is_empty():
		kind = "coins"
	var info := {"type": "chest_opened", "tile": tile, "reward": kind, "rarity": _chest_rarity(kind)}
	match kind:
		"coins", "gem":
			var amount := int(chosen.get("gold", 100))
			state.gold += amount
			info["gold"] = amount
		"scroll":
			state.scrolls += 1
			info["scrolls"] = state.scrolls
		"card":
			var pool: Array = data.weapons.weapons.filter(func(w): return int(w.get("tier", 1)) == 1)
			var id: String = pool[rng.randi() % pool.size()].id
			var t: Dictionary = state.towers[id]
			var found := int(t.level) <= 0
			if found:
				t.level = 1
			else:
				t.cards = int(t.cards) + 1
			info["tower"] = id
			info["found"] = found
			_note_card(id, found)
		"fire":
			info["pad"] = unlocked[rng.randi() % unlocked.size()]
	if kind == "gem":
		state.scrolls += 1
		info["scrolls"] = state.scrolls
	ev.append(info)
	if kind == "fire":
		_fire(int(info.pad), ev)


## Remembers a card found this run so the win screen can list it.
func _note_card(id: String, found: bool) -> void:
	var c: Dictionary = state.run_cards.get(id, {"n": 0, "found": false})
	c.n = int(c.n) + 1
	c.found = bool(c.found) or found
	state.run_cards[id] = c


## What this run earned, for the win screen: gold, spray paint and tickets gained, and the cards found per tower
## (with the tower's current cards and the cards its next level needs).
func run_gains() -> Dictionary:
	var rs: Dictionary = state.run_start
	var cards := []
	for id in state.run_cards:
		var t: Dictionary = state.towers[id]
		cards.append({"id": id, "n": int(state.run_cards[id].n), "found": bool(state.run_cards[id].found),
			"have": int(t.cards), "need": tower_card_cost(id), "max": int(t.level) >= tower_max_level(id)})
	return {"gold": maxi(0, int(state.gold) - int(rs.gold)), "scrolls": maxi(0, int(state.scrolls) - int(rs.scrolls)),
		"sundust": maxi(0, int(state.sundust) - int(rs.sundust)), "cards": cards}


func _land(tile: int, ev: Array) -> void:
	if mystery_tiles().has(tile):
		_open_chest(tile, ev)
	if tile == state.card_tile:
		var id: String = state.card_tower
		state.card_tile = -1
		state.card_tower = ""
		var t: Dictionary = state.towers[id]
		var found := int(t.level) <= 0
		if found:
			t.level = 1
		else:
			t.cards = int(t.cards) + 1
		_note_card(id, found)
		ev.append({"type": "card_collected", "tile": tile, "tower": id, "found": found, "cards": t.cards})
	if tile == state.scroll_tile:
		state.scroll_tile = -1
		state.scrolls += 1
		ev.append({"type": "scroll_collected", "tile": tile, "scrolls": state.scrolls})
	var tile_blocked: bool = state.hazards.has(tile)  # a hazard sitting on a 2X tile switches its bonus off
	if state.hazards.has(tile):
		if not Boosts.use(self, "negate_hazard", ev).is_empty():
			state.hazards.erase(tile)
			tile_blocked = false
			ev.append({"type": "hazard_negated", "tile": tile})
		else:
			_trigger_hazard(tile, ev)
		if state.hero.life <= 0 and _lose("Your hero fell.", ev):
			return
	var kind := tile_kind(tile)
	if kind == "step" and multiplier_tiles().has(tile) and tile_blocked:
		ev.append({"type": "multiplier_blocked", "tile": tile})
	elif kind == "step" and multiplier_tiles().has(tile):
		state.attack_mult = float(data.board.attackMultiplier)
		var bonus := Boosts.use(self, "mult_2x", ev)
		if not bonus.is_empty():
			state.attack_mult = maxf(state.attack_mult, float(bonus.value))
		state["mult_fresh"] = true
		ev.append({"type": "multiplier_armed", "tile": tile, "value": state.attack_mult})
	if kind == "step" and state.pads.has(tile):
		var pad: Dictionary = state.pads[tile]
		if pad.unlocked and pad.get("broken", false):
			ev.append({"type": "pad_skipped", "tile": tile, "destroyed": bool(pad.get("destroyed", false))})
			state.last_weapon_element = ""
			return
		if pad.unlocked and not Boosts.use(self, "block_fire", ev).is_empty():
			ev.append({"type": "tower_blocked", "tile": tile})
			state.last_weapon_element = ""
			return
		if pad.unlocked:
			_fire(tile, ev)
			return
	elif kind == "mini_game":
		if tile == int(data.get("gifts", {}).get("corner", -1)):
			Gifts.start(self, tile, ev)
			ev.append({"type": "mini_game", "tile": tile, "reward": 0, "game": "gifts"})
		elif tile == int(data.get("crates", {}).get("corner", -1)):
			Crates.start(self, tile, ev)
			ev.append({"type": "mini_game", "tile": tile, "reward": 0, "game": "crates"})
		elif tile == int(data.get("boosts", {}).get("corner", -1)):
			Boosts.start_offer(self, tile, ev)
			ev.append({"type": "mini_game", "tile": tile, "reward": 0, "game": "boost"})
		else:
			var reward := int(data.board.miniGamePlaceholderReward)
			state.gold += reward
			ev.append({"type": "mini_game", "tile": tile, "reward": reward, "game": "placeholder"})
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

	var role := Threats.role_of(self, pad.weapon)
	var aa := Threats.anti_air(self, pad.weapon)
	var base := (weapon_damage(tile) + gear_attack_bonus(element)) * (1.0 + level_bonus) * Boosts.dmg_mult(self, element, role)
	var weakened: bool = state.get("weak_now", 0.0) > 0.0
	if weakened:
		base *= float(state.weak_now)
	var boost: float = float(state.get("attack_mult", 1.0))
	base *= boost
	state.attack_mult = 1.0
	state["strong_now"] = Boosts.on(self, "strong_next")
	state["ignore_shield_now"] = Boosts.ignores_shield(self, role)
	var targets: Array = Threats.pick_targets(self, role, aa, combo)
	var enemy_targets := targets.filter(func(t): return not t.has("uid"))
	ev.append({"type": "weapon_fire", "tile": tile, "weapon": w.id, "element": element, "level": int(pad.level), "multiplier": boost,
		"double": double, "weakened": weakened, "prev_element": prev, "combo": combo.name, "role": role,
		"targets": enemy_targets.map(func(t): return Threats.idx_of(self, t)),
		"minion_targets": targets.filter(func(t): return t.has("uid")).map(func(t): return t.uid)})
	var many := targets.size() > 1
	var shots := 2 if (role == "sniper" and Boosts.on(self, "double_shot")) else 1
	for shot in shots:
		for t in targets:
			if t.get("life", 1) > 0:
				Threats.hit(self, t, base, element, role, aa, combo, many, ev)
	var pick_gold := int(Boosts.sumv(self, "hit_gold"))
	if pick_gold > 0 and targets.any(func(t): return not t.has("uid") and t.get("hit_ok", false)):
		state.gold += pick_gold
		ev.append({"type": "boost_gold", "amount": pick_gold, "tile": tile})
	state["strong_now"] = false
	state["ignore_shield_now"] = false
	Boosts.after_fire(self, role, ev)
	Threats.weapon_effects(self, w.id, Threats.effective_level(self, tile), targets, base, aa, ev)
	state.minions = state.minions.filter(func(m): return m.life > 0)

	state.last_weapon_element = "" if double else element
	if _alive_enemies().is_empty():
		state.status = "won"
		state.minions = []
		ev.append({"type": "game_won", "rolls_used": state.rolls_used})


func _alive_enemies() -> Array:
	return state.enemies.filter(func(e): return e.life > 0)


# ---------------------------------------------------------------- enemies and hazards

func _enemy_phase(ev: Array) -> void:
	# Existing hazards age first, so a hazard placed this roll lasts its full duration.
	for tile in state.hazards.keys():
		var hz: Dictionary = state.hazards[tile]
		hz.remaining -= 1
		if hz.remaining <= 0 and (hz.kind == "poison" or hz.kind == "rust") and state.pads.has(tile):
			# nobody cleansed it in time: the tower pays for it
			Threats.damage_pad(self, tile, 1, hz.kind, ev)
		if hz.remaining <= 0:
			state.hazards.erase(tile)
			ev.append({"type": "hazard_expired", "tile": tile})

	Threats.tick_burns(self, ev)
	if state.status != "playing":
		return
	for i in state.enemies.size():
		var e: Dictionary = state.enemies[i]
		if e.life <= 0:
			continue
		if e.stun > 0:
			e.stun -= 1
			ev.append({"type": "enemy_stunned", "enemy": i})
			continue
		# A boss attacks a tower OR throws hazards in one turn, never both: boulders and charged strikes
		# take the whole turn, and so does a rust or poison throw (those hit towers, not the hero's path).
		if Threats.tower_attack(self, e, i, ev):
			continue
		var atk: Dictionary = enemy_def(e.id).attack
		var kinds: Array = atk.kinds.duplicate()
		kinds.append_array(state.level_cfg.hazardKinds)
		var pad_kinds := ["rust", "poison"]
		var tower_kinds: Array = kinds.filter(func(k): return pad_kinds.has(k))
		var path_kinds: Array = kinds.filter(func(k): return not pad_kinds.has(k))
		if not tower_kinds.is_empty() and (path_kinds.is_empty() or rng.randf() < 0.5):
			kinds = tower_kinds
		elif not path_kinds.is_empty():
			kinds = path_kinds
		var count := int(atk.tilesPerRoll) * (2 if int(e.get("phase", 1)) >= 4 else 1)
		var was_slowed := int(e.get("slow", 0)) > 0
		if was_slowed:
			# a slowed demon throws one hazard fewer this roll
			e.slow -= 1
			count = maxi(0, count - 1)
			ev.append({"type": "enemy_slowed", "enemy": i, "left": e.slow})
		var placed := []
		for n in count:
			var h := _place_hazard(e, atk, kinds)
			if not h.is_empty():
				placed.append(h)
		if not (was_slowed and count == 0):
			ev.append({"type": "enemy_attack", "enemy": i, "hazards": placed})
	Threats.after_demons(self, ev)


## Hazards only land on the next HAZARD_REACH tiles ahead of the hero, so the very next roll can reach them.
const HAZARD_REACH := 6


func _forward_tiles() -> Array:
	var n := RING
	var out: Array = []
	for d in range(1, HAZARD_REACH + 1):
		out.append((int(state.hero.pos) + d) % n)
	return out


## Puts one hazard on the board; returns its description for the event, or {} when there was no room.
func _place_hazard(e: Dictionary, atk: Dictionary, kinds: Array) -> Dictionary:
	var pad_kinds := ["rust", "poison"]
	var fwd := _forward_tiles()
	var tile := -1
	var kind := ""
	if kinds.any(func(k): return pad_kinds.has(k)):
		kind = kinds[rng.randi_range(0, kinds.size() - 1)]
		var pool: Array
		if pad_kinds.has(kind):
			pool = Threats.live_pads(self).filter(func(t): return not state.hazards.has(t) and fwd.has(t))
		else:
			pool = step_tiles().filter(func(t): return not state.hazards.has(t) and fwd.has(t))
		if pool.is_empty():
			return {}
		tile = pool[rng.randi_range(0, pool.size() - 1)]
	else:
		var free := step_tiles().filter(func(t): return not state.hazards.has(t) and fwd.has(t))
		if free.is_empty():
			return {}
		tile = free[rng.randi_range(0, free.size() - 1)]
		kind = kinds[rng.randi_range(0, kinds.size() - 1)]
	# damage splashes come in three strengths: the darker the shade, the harder it hits
	var mults: Array = data.board.hazardTierMultipliers
	var tier := rng.randi_range(0, mults.size() - 1) if kind == "damage" else 0
	var dmg_mult: float = float(mults[tier]) * (0.5 if kind == "scorch" else 1.0)
	var life := 1  # every hazard lasts only the hero's next roll
	state.hazards[tile] = {"element": e.element, "kind": kind, "tier": tier,
		"damage": int(round(float(atk.damage) * dmg_mult * float(state.damage_scale))),
		"weaken": float(atk.get("weakenFactor", 0.5)),
		"remaining": life}
	return {"tile": tile, "kind": kind, "element": e.element, "tier": tier}


func _trigger_hazard(tile: int, ev: Array) -> void:
	var h: Dictionary = state.hazards[tile]
	state.hazards.erase(tile)
	match h.kind:
		"damage", "scorch":
			var dmg := maxi(1, int(round(float(h.damage) * (1.0 - gear_ward(h.element)) * (1.0 - Boosts.sumv(self, "hazard_cut")))))
			state.hero.life = maxi(0, state.hero.life - dmg)
			if h.kind == "scorch":
				state.hero.burn = 2
			ev.append({"type": "hazard_hit", "tile": tile, "kind": h.kind, "element": h.element,
				"tier": int(h.get("tier", 0)), "amount": dmg, "life": state.hero.life})
		"freeze":
			state.hero.frozen = 1
			ev.append({"type": "hazard_hit", "tile": tile, "kind": "freeze", "element": h.element,
				"tier": 0, "amount": 0, "life": state.hero.life})
		"rust", "poison":
			# landing next to the tower cleans the hazard off it
			ev.append({"type": "hazard_hit", "tile": tile, "kind": h.kind, "element": h.element,
				"tier": 0, "amount": 0, "cleansed": true, "life": state.hero.life})
		_:
			state.hero.weak = float(h.weaken)
			ev.append({"type": "hazard_hit", "tile": tile, "kind": "weaken", "element": h.element,
				"tier": 0, "amount": 0, "factor": float(h.weaken), "life": state.hero.life})


## Returns true when the level is really lost. A "Second wind" boost saves a hero who would die, once.
func _lose(reason: String, ev: Array) -> bool:
	if state.hero.life <= 0 and not Boosts.use(self, "second_wind", ev).is_empty():
		state.hero.life = 1
		var left: Array = Boosts.active(self).filter(func(a): return a.effect.kind != "second_wind")
		state.boosts = left
		ev.append({"type": "second_wind", "life": 1})
		return false
	state.status = "lost"
	ev.append({"type": "game_lost", "reason": reason})
	return true


## Mends a damaged or broken tower for gold (one tap in the game).
func repair_pad(tile: int) -> Array:
	return Threats.repair_pad(self, tile)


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
