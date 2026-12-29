class_name Crates
extends RefCounted
## The "pick a crate" corner mini game. Six crates: a few prizes and a few bad things, all listed in data/crates.json.
## Tap one to open it. A prize is yours at once; you may pay scrolls to open more. A bad crate ends the game.
## Works on a GameEngine's `state` like Boosts and Threats, and returns events for the view to play.


static func cfg(e: GameEngine) -> Dictionary:
	return e.data.get("crates", {})


static func active(e: GameEngine) -> bool:
	return not (e.state.get("pending_crates", {}) as Dictionary).is_empty()


static func again_cost(e: GameEngine) -> int:
	return int(cfg(e).get("againScrolls", 1))


static func _eligible(e: GameEngine, list: Array) -> Array:
	return list.filter(func(it):
		for w in it.get("when", []):
			if not _clause(e, str(w)):
				return false
		return true)


## The conditions are the boost ones, plus two about towers.
static func _clause(e: GameEngine, w: String) -> bool:
	match w:
		"pad_hittable":
			return not Threats.attackable_pads(e).is_empty()
		"pad_ready":
			return not Threats.live_pads(e).is_empty()
	return Boosts.clause(e, w)


static func _draw(e: GameEngine, list: Array, n: int) -> Array:
	var pool := _eligible(e, list)
	var out := []
	while out.size() < n and not pool.is_empty():
		var total := 0.0
		for it in pool:
			total += float(it.get("weight", 10))
		var pick := e.rng.randf() * total
		var chosen: Dictionary = pool[0]
		for it in pool:
			pick -= float(it.get("weight", 10))
			if pick <= 0.0:
				chosen = it
				break
		out.append(chosen)
		pool = pool.filter(func(it): return it.id != chosen.id)
	return out


static func _item(it: Dictionary, kind: String) -> Dictionary:
	return {"id": it.id, "kind": kind, "name": it.name, "text": it.text, "icon": it.get("icon", ""), "opened": false}


## Called when the hero lands on the crate corner.
static func start(e: GameEngine, tile: int, ev: Array) -> void:
	var c := cfg(e)
	var items := []
	for it in _draw(e, c.good, int(c.get("goodCount", 4))):
		items.append(_item(it, "good"))
	for it in _draw(e, c.bad, int(c.get("badCount", 2))):
		items.append(_item(it, "bad"))
	if items.size() < 2:
		return
	# shuffle with the game's own random numbers so a saved game replays the same
	for i in range(items.size() - 1, 0, -1):
		var j := e.rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
	e.state.pending_crates = {"items": items, "picks": 0}
	ev.append({"type": "crates_offer", "tile": tile, "count": items.size(), "again_cost": again_cost(e)})


static func can_pick(e: GameEngine) -> bool:
	if not active(e) or e.state.status != "playing":
		return false
	var p: Dictionary = e.state.pending_crates
	return int(p.picks) == 0 or int(e.state.scrolls) >= again_cost(e)


## Opens crate `index`. The first pick is free; each later one costs scrolls.
static func pick(e: GameEngine, index: int) -> Array:
	if not active(e):
		return [e._err("No crates to open")]
	var p: Dictionary = e.state.pending_crates
	var items: Array = p.items
	if index < 0 or index >= items.size() or items[index].opened:
		return [e._err("Pick a closed crate")]
	if not can_pick(e):
		return [e._err("Need %d scroll" % again_cost(e))]
	var ev: Array = []
	if int(p.picks) > 0:
		e.state.scrolls -= again_cost(e)
		ev.append({"type": "crates_paid", "cost": again_cost(e), "scrolls": e.state.scrolls})
	p.picks = int(p.picks) + 1
	var it: Dictionary = items[index]
	it.opened = true
	var def := _def(e, it)
	var info := {"type": "crate_opened", "index": index, "kind": it.kind, "id": it.id, "name": it.name, "text": it.text, "icon": it.icon}
	var fx: Dictionary = def.effect
	var bad: bool = it.kind == "bad"
	if bad:
		_apply_bad(e, fx, info, ev)
	else:
		_apply_good(e, fx, info, ev)
	ev.insert(0, info)
	if bad or items.all(func(x): return x.opened or x.kind == "bad"):
		ev.append_array(finish(e))
	return ev


static func _def(e: GameEngine, it: Dictionary) -> Dictionary:
	for d in cfg(e).good + cfg(e).bad:
		if d.id == it.id:
			return d
	return {"effect": {}}


## Ends the game and shows what every crate held.
static func finish(e: GameEngine) -> Array:
	if not active(e):
		return []
	var items: Array = e.state.pending_crates.items
	e.state.pending_crates = {}
	return [{"type": "crates_over", "items": items.map(func(x): return {"kind": x.kind, "name": x.name, "icon": x.icon, "opened": x.opened})}]


static func _apply_good(e: GameEngine, fx: Dictionary, info: Dictionary, ev: Array) -> void:
	var s := e.state
	match str(fx.kind):
		"gold":
			s.gold += int(fx.value)
			info["gold"] = int(fx.value)
		"scroll":
			s.scrolls += int(fx.value)
			info["scrolls"] = int(fx.value)
		"sundust":
			s.sundust += int(fx.value)
			info["sundust"] = int(fx.value)
		"heal":
			var before := int(s.hero.life)
			s.hero.life = mini(e.max_life(), before + int(round(float(fx.value) * float(e.max_life()))))
			info["heal"] = int(s.hero.life) - before
		"repair_all":
			for t in s.pads:
				var pad: Dictionary = s.pads[t]
				if Threats.pad_needs_repair(e, t):
					pad.hp = pad.max_hp
					pad.broken = false
					ev.append({"type": "pad_repaired", "tile": t, "cost": 0})
		"card":
			var pool: Array = e.data.weapons.weapons.filter(func(w): return int(w.get("tier", 1)) == 1)
			var id: String = pool[e.rng.randi() % pool.size()].id
			var t2: Dictionary = s.towers[id]
			var found := int(t2.level) <= 0
			if found:
				t2.level = 1
			else:
				t2.cards = int(t2.cards) + 1
			e._note_card(id, found)
			info["tower"] = id
			info["found"] = found
			info["name"] = ("New tower: " if found else "Card: ") + str(e.weapon_def(id).name)


static func _apply_bad(e: GameEngine, fx: Dictionary, info: Dictionary, ev: Array) -> void:
	var s := e.state
	match str(fx.kind):
		"hazard":
			var tile := _free_tile_ahead(e, int(fx.get("ahead", 3)))
			if tile >= 0:
				var en: Dictionary = e._alive_enemies()[0] if not e._alive_enemies().is_empty() else s.enemies[0]
				var atk: Dictionary = e.enemy_def(en.id).attack
				var tier := 1
				var dmg := int(round(float(atk.damage) * float(e.data.board.hazardTierMultipliers[tier]) * float(s.damage_scale)))
				s.hazards[tile] = {"element": en.element, "kind": "damage", "tier": tier, "damage": dmg, "weaken": 0.5, "remaining": 1}
				ev.append({"type": "crate_hazard", "tile": tile, "element": en.element, "kind": "damage", "tier": tier})
				info["tile"] = tile
		"minion_attack":
			var minions := Threats.alive_minions(e)
			var pads := Threats.attackable_pads(e)
			if not minions.is_empty() and not pads.is_empty():
				var m: Dictionary = minions[e.rng.randi() % minions.size()]
				var t3: int = pads[e.rng.randi() % pads.size()]
				ev.append({"type": "minion_attack", "uid": m.uid, "tile": t3})
				Threats.damage_pad(e, t3, 1, str(m.kind), ev)
		"block_fire":
			s.boosts = Boosts.active(e) + [{"id": "crate_block", "name": "Jammed gears", "dur": "uses", "left": 1,
				"effect": {"kind": "block_fire"}, "category": "curse", "element": ""}]
		"freeze":
			s.hero.frozen = 1
		"burn":
			s.hero.burn = int(fx.get("value", 2))
		"weaken":
			s.hero.weak = float(fx.get("value", 0.5))


static func _free_tile_ahead(e: GameEngine, ahead: int) -> int:
	var hero_pos := int(e.state.hero.pos)
	for d in [ahead, ahead - 1, ahead + 1, ahead - 2, ahead + 2]:
		var t: int = (hero_pos + d) % GameEngine.RING
		if GameEngine.tile_kind(t) == "step" and not e.state.hazards.has(t):
			return t
	return -1
