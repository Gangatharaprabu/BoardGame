class_name Boosts
extends RefCounted
## The "pick one of three" corner mini game. Boosts live in data/boosts.json (edit them there).
## This file offers three that fit the board, applies the one you pick, remembers how long it lasts,
## and answers the questions the rest of the rules ask ("is a damage boost on?", "is this hit blocked?").
## Everything works on a GameEngine's `state`, like Threats, and returns events for the view to play.

const MINIONS := ["swarmer", "biter", "bomber", "flyer"]


# ---------------------------------------------------------------- the list

static func all(e: GameEngine) -> Array:
	return e.data.get("boosts", {}).get("boosts", [])


static func def_of(e: GameEngine, id: String) -> Dictionary:
	for b in all(e):
		if str(b.id) == id:
			return b
	return {}


static func active(e: GameEngine) -> Array:
	return e.state.get("boosts", [])


static func is_active(e: GameEngine, id: String) -> bool:
	return active(e).any(func(a): return a.id == id)


static func category_name(e: GameEngine, cat: String) -> String:
	return str(e.data.get("boosts", {}).get("categories", {}).get(cat, cat))


## "NEXT 3 ROLLS", "NEXT SHOT", "WHOLE LEVEL", "INSTANT": the words on the card.
static func duration_text(d: Dictionary) -> String:
	var n := int(d.get("n", 1))
	match str(d.get("kind", "instant")):
		"rolls": return "NEXT ROLL" if n == 1 else "NEXT %d ROLLS" % n
		"uses": return "NEXT USE" if n == 1 else "NEXT %d USES" % n
		"shots": return "NEXT SHOT" if n == 1 else "NEXT %d SHOTS" % n
		"level": return "WHOLE LEVEL"
	return "INSTANT"


# ---------------------------------------------------------------- when a boost fits the board

static func _owned_weapons(e: GameEngine) -> Array:
	var out := []
	for id in e.state.loadout:
		if str(id) != "":
			out.append(e.weapon_def(str(id)))
	return out


static func level_hazard_kinds(e: GameEngine) -> Array:
	var kinds: Array = (e.state.level_cfg.hazardKinds as Array).duplicate()
	for en in e.state.enemies:
		for k in e.enemy_def(en.id).get("attack", {}).get("kinds", []):
			if not kinds.has(k):
				kinds.append(k)
	for t in e.state.threats:
		if t in ["rust", "poison"] and not kinds.has(t):
			kinds.append(t)
	return kinds


static func level_minion_kinds(e: GameEngine) -> Array:
	var out := []
	for cfg in e.state.level_cfg.minions:
		for k in cfg.get("pool", [cfg.get("kind", "swarmer")]):
			if not out.has(k):
				out.append(k)
	return out


## The same condition words, for other mini games.
static func clause(e: GameEngine, c: String) -> bool:
	return _clause(e, c)


static func _clause(e: GameEngine, clause: String) -> bool:
	var s := e.state
	var parts := clause.split(":")
	var arg := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"always":
			return true
		"owns_element":
			return _owned_weapons(e).any(func(w): return str(w.element) == arg)
		"owns_role":
			return _owned_weapons(e).any(func(w): return str(w.get("role", "striker")) == arg)
		"foes_min":
			return e._alive_enemies().size() + Threats.alive_minions(e).size() >= int(arg)
		"gold_below":
			return int(s.gold) < int(arg)
		"life_below":
			return float(s.hero.life) < float(arg) * float(e.max_life())
		"minions_alive":
			return not Threats.alive_minions(e).is_empty()
		"minion_alive":
			return not Threats.alive_minions(e, arg).is_empty()
		"minion_count":
			return Threats.alive_minions(e, arg).size() >= int(parts[2])
		"level_minion":
			return level_minion_kinds(e).has(arg)
		"level_has_minions":
			return not level_minion_kinds(e).is_empty()
		"level_threat":
			return Threats.has_threat(e, arg)
		"level_threat_any":
			return Array(arg.split(",")).any(func(t): return Threats.has_threat(e, t))
		"level_hazard_any":
			var kinds := level_hazard_kinds(e)
			return Array(arg.split(",")).any(func(k): return kinds.has(k))
		"level_hazards":
			return not level_hazard_kinds(e).is_empty()
		"hazard_ahead":
			return e._forward_tiles().any(func(t): return s.hazards.has(t))
		"pad_jammed":
			return s.pads.values().any(func(p): return p.unlocked and p.get("broken", false) and not p.get("destroyed", false))
		"pad_destroyed":
			return s.pads.values().any(func(p): return p.get("destroyed", false))
		"boss_has":
			return e._alive_enemies().any(func(en): return _boss_has(en, arg))
		"boss_stun_free":
			return e._alive_enemies().any(func(en): return int(en.stun) <= 0)
		"rolls_left_below":
			return int(s.round_limit) - int(s.rolls_used) < int(arg)
		"no_scroll":
			return int(s.scroll_tile) < 0
	return false


static func _boss_has(en: Dictionary, what: String) -> bool:
	match what:
		"charge":
			return en.powers.has("charge")
		"plates":
			return en.has("plates") and (en.plates as Dictionary).values().any(func(v): return int(v) > 0)
		"airborne":
			return en.has("altitude") and int(en.altitude) > 0
	return false


static func fits(e: GameEngine, b: Dictionary) -> bool:
	if is_active(e, str(b.id)):
		return false
	for c in b.get("when", []):
		if not _clause(e, str(c)):
			return false
	return true


static func shortlist(e: GameEngine) -> Array:
	return all(e).filter(func(b): return fits(e, b))


# ---------------------------------------------------------------- offering and picking

static func weight_of(e: GameEngine, b: Dictionary) -> float:
	if b.has("weight"):
		return float(b.weight)
	return float(e.data.boosts.get("rarityWeights", {}).get(str(b.get("rarity", "common")), 10))


## Three random boosts from the shortlist, by weight, from different categories where possible.
static func offer(e: GameEngine) -> Array:
	var pool := shortlist(e)
	var want := int(e.data.boosts.get("offerCount", 3))
	var out := []
	while out.size() < want and not pool.is_empty():
		var total := 0.0
		for b in pool:
			total += weight_of(e, b)
		var pick := e.rng.randf() * total
		var chosen: Dictionary = pool[0]
		for b in pool:
			pick -= weight_of(e, b)
			if pick <= 0.0:
				chosen = b
				break
		out.append(chosen)
		var cat := str(chosen.get("category", ""))
		var other := pool.filter(func(b): return b.id != chosen.id and str(b.get("category", "")) != cat)
		# keep same-category boosts only when there is nothing else to fill the cards with
		if other.size() >= want - out.size():
			pool = other
		else:
			pool = pool.filter(func(b): return b.id != chosen.id)
	return out


static func card(e: GameEngine, b: Dictionary) -> Dictionary:
	return {"id": b.id, "name": b.name, "text": b.text, "category": b.get("category", ""),
		"category_name": category_name(e, str(b.get("category", ""))), "rarity": b.get("rarity", "common"),
		"duration": duration_text(b.get("duration", {})), "element": str(b.effect.get("element", ""))}


## Called when the hero lands on the boost corner.
static func start_offer(e: GameEngine, tile: int, ev: Array) -> void:
	var picks := offer(e)
	if picks.is_empty():
		return
	e.state.pending_boost = {"options": picks.map(func(b): return str(b.id))}
	ev.append({"type": "boost_offer", "tile": tile, "cards": picks.map(func(b): return card(e, b))})


static func has_offer(e: GameEngine) -> bool:
	return not (e.state.get("pending_boost", {}) as Dictionary).is_empty()


static func pick(e: GameEngine, index: int) -> Array:
	var ev: Array = []
	if not has_offer(e) or e.state.status != "playing":
		return [e._err("No boost to pick")]
	var options: Array = e.state.pending_boost.options
	if index < 0 or index >= options.size():
		return [e._err("Pick one of the cards")]
	var b := def_of(e, str(options[index]))
	e.state.pending_boost = {}
	var d: Dictionary = b.get("duration", {"kind": "instant"})
	var info := card(e, b)
	info["type"] = "boost_picked"
	if str(d.kind) == "instant":
		_apply_instant(e, b, info, ev)
	else:
		var before := e.max_life()
		e.state.boosts = active(e) + [{"id": b.id, "name": b.name, "dur": str(d.kind), "left": int(d.get("n", 1)),
			"effect": (b.effect as Dictionary).duplicate(true), "category": b.get("category", ""), "element": str(b.effect.get("element", ""))}]
		if str(b.effect.kind) == "max_life":
			e.state.hero.life += e.max_life() - before
	ev.insert(0, info)
	return ev


## An instant boost does its thing now and is not kept.
static func _apply_instant(e: GameEngine, b: Dictionary, info: Dictionary, ev: Array) -> void:
	var s := e.state
	var fx: Dictionary = b.effect
	match str(fx.kind):
		"gold":
			s.gold += int(fx.value)
			info["gold"] = int(fx.value)
		"heal":
			var amt := int(round(float(fx.value) * float(e.max_life())))
			var before := int(s.hero.life)
			s.hero.life = mini(e.max_life(), before + amt)
			info["heal"] = int(s.hero.life) - before
		"repair_all":
			for t in s.pads:
				var p: Dictionary = s.pads[t]
				if p.unlocked and not p.get("destroyed", false) and (p.get("broken", false) or int(p.hp) < int(p.max_hp)):
					p.hp = p.max_hp
					p.broken = false
					ev.append({"type": "pad_repaired", "tile": t, "cost": 0})
		"revive_pad":
			for t in s.pads:
				var p2: Dictionary = s.pads[t]
				if p2.get("destroyed", false):
					p2.destroyed = false
					p2.broken = true
					p2.hp = maxi(0, int(p2.max_hp) - 1)
					ev.append({"type": "pad_revived", "tile": t})
					break
		"strip_plates":
			for en in e._alive_enemies():
				if not en.has("plates"):
					continue
				var best := ""
				for el in en.plates:
					if int(en.plates[el]) > 0 and (best == "" or int(en.plates[el]) > int(en.plates[best])):
						best = el
				if best != "":
					en.plates[best] = 0
					ev.append({"type": "plate_broken", "enemy": Threats.idx_of(e, en), "element": best})
		"stun_boss":
			for en in e._alive_enemies():
				en.stun = maxi(int(en.stun), int(fx.value))
				ev.append({"type": "status", "status": "stun", "turns": int(fx.value), "enemy": Threats.idx_of(e, en)})
		"clear_hazards":
			for t in e._forward_tiles().slice(0, int(fx.value)):
				if s.hazards.has(t):
					s.hazards.erase(t)
					ev.append({"type": "hazard_expired", "tile": t})
		"extra_rolls":
			s.round_limit += int(fx.value)
		"spawn_scroll":
			var free := GameEngine.step_tiles().filter(func(t): return t != s.hero.pos and not e.multiplier_tiles().has(t))
			s.scroll_tile = free[e.rng.randi() % free.size()]
			ev.append({"type": "scroll_spawned", "tile": s.scroll_tile})
		"fuse_extra":
			for m in Threats.alive_minions(e, "bomber"):
				m.fuse += int(fx.value)
		"halve_minions":
			for m in Threats.alive_minions(e, str(fx.minion)):
				m.life = maxi(1, int(ceil(float(m.life) / 2.0)))
		"kill_minions":
			for m in Threats.alive_minions(e, str(fx.minion)):
				m.life = 0
				var gold := int(Threats.minion_def(e, m.kind).get("gold", 5))
				s.gold += gold
				ev.append({"type": "minion_defeated", "uid": m.uid, "kind": m.kind, "gold": gold, "tile": m.tile})
			s.minions = s.minions.filter(func(m): return m.life > 0)


# ---------------------------------------------------------------- how long they last

## Called once at the end of every roll: boosts that last N rolls count down.
static func tick(e: GameEngine, ev: Array) -> void:
	var keep := []
	for a in active(e):
		if str(a.dur) == "rolls":
			a.left = int(a.left) - 1
			if int(a.left) <= 0:
				ev.append({"type": "boost_expired", "id": a.id, "name": a.name})
				continue
		keep.append(a)
	e.state.boosts = keep


## A tower fired: shot-limited boosts that apply to this role are used up.
static func after_fire(e: GameEngine, role: String, ev: Array) -> void:
	var keep := []
	for a in active(e):
		if str(a.dur) == "shots":
			var roles: Array = a.effect.get("roles", [])
			if roles.is_empty() or roles.has(role):
				a.left = int(a.left) - 1
				if int(a.left) <= 0:
					ev.append({"type": "boost_expired", "id": a.id, "name": a.name})
					continue
		keep.append(a)
	e.state.boosts = keep


# ---------------------------------------------------------------- questions from the rules

static func peek(e: GameEngine, kind: String) -> Dictionary:
	for a in active(e):
		if str(a.effect.kind) == kind:
			return a.effect
	return {}


static func on(e: GameEngine, kind: String) -> bool:
	return not peek(e, kind).is_empty()


## Same as peek, but a "uses" boost spends one use (and is removed at zero).
static func use(e: GameEngine, kind: String, ev: Array = []) -> Dictionary:
	var list := active(e)
	for i in list.size():
		var a: Dictionary = list[i]
		if str(a.effect.kind) != kind:
			continue
		if str(a.dur) == "uses":
			a.left = int(a.left) - 1
			if int(a.left) <= 0:
				list.remove_at(i)
				ev.append({"type": "boost_expired", "id": a.id, "name": a.name})
			e.state.boosts = list
		return a.effect
	return {}


static func sumv(e: GameEngine, kind: String) -> float:
	var t := 0.0
	for a in active(e):
		if str(a.effect.kind) == kind:
			t += float(a.effect.get("value", 0.0))
	return t


static func maxv(e: GameEngine, kind: String, base := 0.0) -> float:
	var t := base
	for a in active(e):
		if str(a.effect.kind) == kind:
			t = maxf(t, float(a.effect.get("value", 0.0)))
	return t


static func mult(e: GameEngine, kind: String) -> float:
	var t := 1.0
	for a in active(e):
		if str(a.effect.kind) == kind:
			t *= float(a.effect.get("value", 1.0))
	return t


## Damage from element and role boosts for one tower shot.
static func dmg_mult(e: GameEngine, element: String, role: String) -> float:
	var t := 1.0
	for a in active(e):
		var fx: Dictionary = a.effect
		if str(fx.kind) != "dmg":
			continue
		if fx.has("element") and str(fx.element) != element:
			continue
		if fx.has("role") and str(fx.role) != role:
			continue
		t += float(fx.value)
	return t


static func ignores_shield(e: GameEngine, role: String) -> bool:
	var fx := peek(e, "ignore_shield")
	return not fx.is_empty() and (fx.get("roles", []) as Array).has(role)


## Is this attack on a tower stopped by a boost? Spends a use or the armour when it is.
static func guards(e: GameEngine, tile: int, source: String, ev: Array) -> bool:
	var list := active(e)
	for i in list.size():
		var a: Dictionary = list[i]
		if str(a.effect.kind) != "shield_sources":
			continue
		var src: Array = a.effect.sources
		if src.has("*") or src.has(source):
			if str(a.dur) == "uses":
				a.left = int(a.left) - 1
				if int(a.left) <= 0:
					list.remove_at(i)
					ev.append({"type": "boost_expired", "id": a.id, "name": a.name})
				e.state.boosts = list
			ev.append({"type": "pad_shielded", "tile": tile, "source": source, "boost": a.name})
			return true
	if on(e, "armour"):
		var p: Dictionary = e.state.pads[tile]
		if not p.get("armour_used", false):
			p["armour_used"] = true
			ev.append({"type": "pad_shielded", "tile": tile, "source": source, "boost": "Armour plating"})
			return true
	return false


## "NEXT 3" or "LEVEL": the little label on the strip.
static func chip_text(a: Dictionary) -> String:
	match str(a.dur):
		"rolls", "uses", "shots":
			return str(int(a.left))
	return "LVL"
