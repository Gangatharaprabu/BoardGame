class_name Threats
extends RefCounted
## Tower roles, minions, tower damage and repair, hazard variants and boss powers.
## Static helpers that work on a GameEngine's `state` and return events, so the main engine stays small.
## Everything here is data-driven: which threats a level uses comes from the level in data/enemies.json,
## so every region can teach its own threats in its own order, whichever regions the player opened first.

## Snipers go for the dangerous small targets. Swarmers are left to sweepers (and scatter on their own).
const SNIPER_ORDER := ["shielder", "healer", "biter", "bomber", "flyer", "blocker"]


# ---------------------------------------------------------------- setup

static func new_pad(e: GameEngine, weapon: String) -> Dictionary:
	var hp := int(e.data.board.get("padHp", 3))
	return {"weapon": weapon, "unlocked": false, "level": 0, "hp": hp, "max_hp": hp}


static func minion_def(e: GameEngine, kind: String) -> Dictionary:
	return e.data.enemies.get("minions", {}).get(kind, {})


static func has_threat(e: GameEngine, name: String) -> bool:
	return (e.state.get("threats", []) as Array).has(name)


## Called by new_game once the base state exists: scales enemies for the level and prepares boss powers.
static func setup(e: GameEngine, level: Dictionary) -> void:
	var s := e.state
	s.minions = []
	s.next_uid = 1
	s.threats = level.get("threats", []).duplicate()
	s.level_cfg = {"minions": level.get("minions", []), "hazardKinds": level.get("hazardKinds", []),
		"boulderChance": float(level.get("boulderChance", e.data.board.get("boulderChance", 0.35)))}
	s.life_scale = float(level.get("lifeScale", 1.0))
	s.damage_scale = float(level.get("damageScale", 1.0))
	for en in s.enemies:
		var d := e.enemy_def(en.id)
		en.life = int(round(float(d.life) * s.life_scale))
		en.max_life = en.life
		var demon: Dictionary = level.get("demon", {})
		en.boss = bool(demon.get("boss", d.get("boss", false)))
		en.stage = int(demon.get("stage", 0))
		en.title = str(demon.get("title", ""))
		en.scale = float(demon.get("scale", 1.0))
		# the level decides which powers this demon has learned by now
		var pw: Dictionary = (d.get("powers", {}) as Dictionary).duplicate(true)
		pw.merge(demon.get("powers", {}), true)
		en.powers = pw
		if pw.has("plates"):
			en.plates = {}
			for el in pw.plates:
				en.plates[el] = int(round(float(pw.plates[el]) * s.life_scale))
			en.max_plates = en.plates.duplicate()
		if pw.has("burrow"):
			en.burrowed = false
		if pw.has("airborne"):
			en.max_altitude = int(round(float(pw.airborne.altitude) * s.life_scale))
			en.altitude = en.max_altitude
			en.grounded = 0
		if pw.has("phases"):
			en.phase = 1
			en.cycle = "fire"
		if pw.has("cycle"):
			en.cycle = "fire"
		en.charge = {}


# ---------------------------------------------------------------- pads: damage and repair

static func live_pads(e: GameEngine) -> Array:
	var out := []
	for t in e.state.pads:
		var p: Dictionary = e.state.pads[t]
		if p.unlocked and not p.get("broken", false):
			out.append(t)
	return out


## A pad that was wrecked for good this level: nothing can be placed on it any more.
static func pad_destroyed(e: GameEngine, tile: int) -> bool:
	return e.state.pads.has(tile) and bool(e.state.pads[tile].get("destroyed", false))


## Pads an attacker may pick: any built tower (jammed or not) that was not already attacked this turn.
static func attackable_pads(e: GameEngine) -> Array:
	var out := []
	for t in e.state.pads:
		var p: Dictionary = e.state.pads[t]
		if p.unlocked and not p.get("destroyed", false) and int(p.get("hit_roll", -1)) != int(e.state.rolls_used):
			out.append(t)
	return out


## When a slot is rebuilt (towers swapped in the loadout) a destroyed pad stays destroyed.
static func rebuilt_pad(e: GameEngine, tile: int, weapon: String) -> Dictionary:
	var old: Dictionary = e.state.pads.get(tile, {})
	if old.get("destroyed", false):
		return old
	return new_pad(e, weapon)


## Any attack on a tower. The first one jams it (it cannot shoot until it is repaired). A second one, on a later turn,
## while it is still jammed, destroys the pad for good. A tower can only be attacked once per turn, whoever attacks:
## a second attacker in the same turn does nothing. `amount` is kept for older callers and is ignored.
static func damage_pad(e: GameEngine, tile: int, _amount: int, source: String, ev: Array) -> void:
	var p: Dictionary = e.state.pads[tile]
	if not p.unlocked or p.get("destroyed", false):
		return
	if int(p.get("hit_roll", -1)) == int(e.state.rolls_used):
		return
	if Boosts.guards(e, tile, source, ev):
		return
	p["hit_roll"] = int(e.state.rolls_used)
	if p.get("broken", false):
		p.hp = 0
		p["destroyed"] = true
		ev.append({"type": "pad_damaged", "tile": tile, "hp": 0, "max_hp": p.max_hp, "amount": 1, "source": source})
		ev.append({"type": "pad_destroyed", "tile": tile, "source": source})
	else:
		p.hp = maxi(0, int(p.max_hp) - 1)
		p.broken = true
		ev.append({"type": "pad_damaged", "tile": tile, "hp": p.hp, "max_hp": p.max_hp, "amount": 1, "source": source})
		ev.append({"type": "pad_broken", "tile": tile, "source": source})


static func repair_cost(e: GameEngine, tile: int) -> int:
	var p: Dictionary = e.state.pads[tile]
	return int(e.data.board.get("repairBase", 30)) + int(e.data.board.get("repairPerLevel", 12)) * int(p.level)


static func pad_needs_repair(e: GameEngine, tile: int) -> bool:
	if not e.state.pads.has(tile):
		return false
	var p: Dictionary = e.state.pads[tile]
	return p.unlocked and not p.get("destroyed", false) and (p.get("broken", false) or int(p.hp) < int(p.max_hp))


static func repair_pad(e: GameEngine, tile: int) -> Array:
	if e.state.status != "playing" or not pad_needs_repair(e, tile):
		return [e._err("Nothing to repair")]
	var cost := repair_cost(e, tile)
	if e.state.gold < cost:
		return [e._err("Need %d gold" % cost)]
	e.state.gold -= cost
	var p: Dictionary = e.state.pads[tile]
	p.hp = p.max_hp
	p.broken = false
	return [{"type": "pad_repaired", "tile": tile, "cost": cost}]


## Effective level of a pad for damage: a rust hazard on its tile takes one level away.
static func effective_level(e: GameEngine, tile: int) -> int:
	var lv := int(e.state.pads[tile].level)
	var h: Dictionary = e.state.hazards.get(tile, {})
	if h.get("kind", "") == "rust":
		lv -= 1
	return maxi(1, lv)


# ---------------------------------------------------------------- minions

static func alive_minions(e: GameEngine, kind := "") -> Array:
	return e.state.minions.filter(func(m): return m.life > 0 and (kind == "" or m.kind == kind))


static func spawn_minion(e: GameEngine, kind: String, ev: Array) -> Dictionary:
	var d := minion_def(e, kind)
	var s := e.state
	var life := int(round(float(d.life) * float(s.life_scale)))
	var m := {"uid": s.next_uid, "kind": kind, "life": life, "max_life": life, "tile": -1, "pad": -1, "fuse": int(d.get("fuse", 0)), "age": 0}
	s.next_uid += 1
	var pads := live_pads(e)
	if kind in ["biter", "bomber"] and not pads.is_empty():
		m.pad = pads[e.rng.randi_range(0, pads.size() - 1)]
	if kind == "blocker":
		var taken: Array = s.minions.filter(func(x): return x.kind == "blocker" and x.life > 0).map(func(x): return x.tile)
		var free: Array = GameEngine.step_tiles().filter(func(t): return not taken.has(t) and t != s.hero.pos and t > 2)
		m.tile = free[e.rng.randi_range(0, free.size() - 1)]
	s.minions.append(m)
	ev.append({"type": "minion_spawned", "uid": m.uid, "kind": kind, "life": life, "tile": m.tile, "pad": m.pad})
	return m


static func spawn_wave(e: GameEngine, ev: Array) -> void:
	var s := e.state
	for cfg in s.level_cfg.minions:
		var first := int(cfg.get("first", 1))
		var every := maxi(1, int(cfg.get("every", 5)))
		if s.rolls_used < first or (s.rolls_used - first) % every != 0:
			continue
		var pool: Array = cfg.get("pool", [cfg.get("kind", "swarmer")])
		var count_range: Array = cfg.get("count", [1, 1])
		var n := e.rng.randi_range(int(count_range[0]), int(count_range[1]))
		for i in n:
			var kind: String = pool[e.rng.randi_range(0, pool.size() - 1)]
			var cap := int(cfg.get("maxAlive", 5))
			if alive_minions(e, kind).size() >= cap:
				continue
			spawn_minion(e, kind, ev)


static func random_live_pad(e: GameEngine) -> int:
	var pads := attackable_pads(e)
	if pads.is_empty():
		return -1
	return pads[e.rng.randi_range(0, pads.size() - 1)]


## Minions act once per roll, after the demons.
static func minions_act(e: GameEngine, ev: Array) -> void:
	var s := e.state
	for m in s.minions:
		if m.life <= 0:
			continue
		m.age += 1
		if int(m.get("stripped", 0)) > 0:
			m.stripped -= 1
		if int(m.get("frozen", 0)) > 0 or int(m.get("stun", 0)) > 0:
			var why := "frozen" if int(m.get("frozen", 0)) > 0 else "stunned"
			if why == "frozen":
				m.frozen -= 1
			else:
				m.stun -= 1
			ev.append({"type": "minion_" + why, "uid": m.uid})
			continue
		var d := minion_def(e, m.kind)
		match m.kind:
			"swarmer":
				if e.rng.randf() < float(d.get("chipChance", 0.25)):
					var t := random_live_pad(e)
					if t >= 0:
						ev.append({"type": "minion_attack", "uid": m.uid, "tile": t})
						damage_pad(e, t, 1, "swarmer", ev)
			"biter":
				if m.pad < 0 or not attackable_pads(e).has(m.pad):
					m.pad = random_live_pad(e)
				if m.pad >= 0:
					ev.append({"type": "minion_attack", "uid": m.uid, "tile": m.pad})
					damage_pad(e, m.pad, 1, "biter", ev)
			"bomber":
				m.fuse -= 1
				if m.fuse > 0:
					ev.append({"type": "minion_fuse", "uid": m.uid, "fuse": m.fuse})
				else:
					if m.pad < 0 or not attackable_pads(e).has(m.pad):
						m.pad = random_live_pad(e)
					m.life = 0
					ev.append({"type": "minion_exploded", "uid": m.uid, "tile": m.pad})
					if m.pad >= 0:
						damage_pad(e, m.pad, int(d.get("blast", 2)), "bomber", ev)
			"flyer":
				if m.age % 2 == 0:
					var t2 := random_live_pad(e)
					if t2 >= 0:
						ev.append({"type": "minion_attack", "uid": m.uid, "tile": t2})
						damage_pad(e, t2, 1, "flyer", ev)
			"healer":
				if Boosts.on(e, "mute_healer"):
					continue
				for en in e._alive_enemies():
					var heal := int(ceil(float(en.max_life) * float(d.get("healPct", 0.05))))
					en.life = mini(en.max_life, en.life + heal)
					ev.append({"type": "enemy_healed", "enemy": s.enemies.find(en), "amount": heal, "life": en.life, "uid": m.uid})
					break
	# some minions scatter after a while
	for m in s.minions:
		var span := int(minion_def(e, m.kind).get("lifespan", 0))
		if m.life > 0 and span > 0 and m.age >= span:
			m.life = 0
			ev.append({"type": "minion_left", "uid": m.uid, "kind": m.kind})
	s.minions = s.minions.filter(func(m): return m.life > 0)


## A blocker on the tile the hero steps onto hurts the hero until it is destroyed.
static func on_step(e: GameEngine, tile: int, ev: Array) -> void:
	for m in alive_minions(e, "blocker"):
		if m.tile == tile:
			if not Boosts.use(e, "dodge_blocker", ev).is_empty():
				ev.append({"type": "blocker_dodged", "uid": m.uid, "tile": tile})
				continue
			var dmg := int(round(float(minion_def(e, "blocker").get("hitDamage", 10)) * float(e.state.damage_scale)))
			e.state.hero.life = maxi(0, e.state.hero.life - dmg)
			ev.append({"type": "blocker_hit", "uid": m.uid, "tile": tile, "amount": dmg, "life": e.state.hero.life})


# ---------------------------------------------------------------- tower roles and targeting

static func role_of(e: GameEngine, weapon_id: String) -> String:
	return str(e.weapon_def(weapon_id).get("role", "striker"))


static func anti_air(e: GameEngine, weapon_id: String) -> bool:
	return bool(e.weapon_def(weapon_id).get("antiAir", false))


static func _reachable_minions(e: GameEngine, aa: bool) -> Array:
	return e.state.minions.filter(func(m): return m.life > 0 and (m.kind != "flyer" or aa))


## Who a tower shoots at, by role. Enemy entries are the enemy dictionaries, minion entries the minion dictionaries.
static func pick_targets(e: GameEngine, role: String, aa: bool, combo: Dictionary) -> Array:
	var mains := e._alive_enemies()
	var near := _reachable_minions(e, aa)
	var out := []
	match role:
		"sweeper":
			out = mains + near
		"sniper":
			for kind in SNIPER_ORDER:
				var found := near.filter(func(m): return m.kind == kind)
				if not found.is_empty():
					out = [found[0]]
					break
			if out.is_empty():
				out = [mains[0]]
		"breaker":
			var sh := near.filter(func(m): return m.kind == "shielder")
			out = [sh[0]] if not sh.is_empty() else [mains[0]]
		_:
			var bl := near.filter(func(m): return m.kind == "blocker")
			out = [bl[0]] if not bl.is_empty() else [mains[0]]
	if combo.get("hitsAll", false):
		for m in mains:
			if not out.has(m):
				out.append(m)
	return out


static func _is_minion(t: Dictionary) -> bool:
	return t.has("uid")


static func idx_of(e: GameEngine, t: Dictionary) -> int:
	for i in e.state.enemies.size():
		if is_same(e.state.enemies[i], t):
			return i
	return -1


## One tower shot at one target, with role bonuses, immunities and boss powers applied.
static func hit(e: GameEngine, t: Dictionary, base: float, element: String, role: String, aa: bool, combo: Dictionary, many: bool, ev: Array) -> void:
	var s := e.state
	var crit: bool = e.rng.randf() < float(e.data.board.get("critChance", 0.0))
	var crit_mult: float = float(e.data.board.get("critMultiplier", 2.0)) if crit else 1.0
	var rolecfg: Dictionary = e.data.towers.get("roles", {}).get(role, {})
	if _is_minion(t):
		var raw := base * crit_mult * float(combo.damageMultiplier)
		if int(t.get("stun", 0)) > 0:
			raw *= 1.0 + Boosts.sumv(e, "stunned_dmg")
		if role == "breaker" and t.kind == "shielder":
			raw *= maxf(float(rolecfg.get("shieldFactor", 3.0)), Boosts.maxv(e, "breaker_factor"))
		var dmg := maxi(1, int(round(raw)))
		t.life = maxi(0, t.life - dmg)
		ev.append({"type": "minion_hit", "uid": t.uid, "kind": t.kind, "damage": dmg, "life": t.life, "crit": crit})
		if t.life <= 0:
			var gold := int(round(float(minion_def(e, t.kind).get("gold", 5)) * Boosts.mult(e, "minion_gold_mult")))
			s.gold += gold
			ev.append({"type": "minion_defeated", "uid": t.uid, "kind": t.kind, "gold": gold, "tile": t.tile})
		return
	# a main enemy
	var mult := e.matchup(element, t.element)
	if s.get("strong_now", false):
		mult = maxf(mult, float(e.data.elements.multipliers.strong))
	var raw2 := base * mult * crit_mult * float(combo.damageMultiplier) * (1.0 + e.gear_hunt(t.element))
	raw2 *= 1.0 + Boosts.sumv(e, "boss_dmg")
	if int(t.stun) > 0:
		raw2 *= 1.0 + Boosts.sumv(e, "stunned_dmg")
	if role == "sweeper" and many and not Boosts.on(e, "sweep_full"):
		raw2 *= float(rolecfg.get("manyFactor", 0.7))
	if role == "striker" and t.get("boss", false):
		raw2 *= float(rolecfg.get("bossFactor", 1.15))
	var immune := ""
	var plate_el := ""
	var altitude_hit := false
	if t.get("burrowed", false):
		immune = "burrowed"
	elif not _shielders(e).is_empty() and not s.get("ignore_shield_now", false):
		immune = "shield"
	elif t.has("altitude") and t.altitude > 0 and not aa:
		immune = "airborne"
	elif t.has("plates") and int(t.plates.get(element, 0)) > 0:
		plate_el = element
	elif t.get("phase", 1) >= 3 and t.has("cycle") and t.cycle == element:
		immune = "element"
	elif t.has("cycle") and t.get("phase", 0) == 0 and t.powers.has("cycle") and t.cycle == element:
		immune = "element"
	if immune == "" and plate_el == "" and t.has("altitude") and t.altitude > 0 and aa:
		altitude_hit = true
	if immune == "" and t.get("phase", 1) == 2 and role != "breaker":
		raw2 *= float(t.powers.get("armour", 0.6))
	var dmg2 := maxi(1, int(round(raw2)))
	t["hit_ok"] = false
	var ev_hit := {"type": "enemy_hit", "enemy": idx_of(e, t), "damage": 0, "life": t.life, "stunned": t.stun > 0, "crit": crit,
		"effect": "strong" if mult > 1.0 else ("weak" if mult < 1.0 else ""), "immune": immune}
	if immune != "":
		ev.append(ev_hit)
		return
	if plate_el != "":
		var pd := dmg2 * (maxi(int(rolecfg.get("plateFactor", 3)), int(Boosts.maxv(e, "breaker_factor"))) if role == "breaker" else 1)
		t.plates[plate_el] = maxi(0, int(t.plates[plate_el]) - pd)
		ev_hit.plate = plate_el
		ev_hit.plate_hp = t.plates[plate_el]
		ev.append(ev_hit)
		if t.plates[plate_el] <= 0:
			ev.append({"type": "plate_broken", "enemy": idx_of(e, t), "element": plate_el})
		return
	if altitude_hit:
		dmg2 = int(round(float(dmg2) * (1.0 + Boosts.sumv(e, "flak"))))
		t.altitude = maxi(0, int(t.altitude) - dmg2)
		ev_hit.altitude = t.altitude
		ev_hit.damage = dmg2
		ev.append(ev_hit)
		if t.altitude <= 0:
			t.grounded = int(t.powers.airborne.get("groundRolls", 4))
			ev.append({"type": "boss_fall", "enemy": idx_of(e, t), "rolls": t.grounded})
		return
	t.life = maxi(0, t.life - dmg2)
	t["hit_ok"] = true
	if combo.get("stunRolls", 0) > 0:
		t.stun = int(combo.stunRolls)
		ev_hit.stunned = true
	ev_hit.damage = dmg2
	ev_hit.life = t.life
	ev.append(ev_hit)
	if t.life > 0 and t.powers.has("phases"):
		_check_phase(e, t, ev)
	if t.life <= 0:
		var dust := int(e.data.board.sundustPerKill)
		s.sundust += dust
		ev.append({"type": "enemy_defeated", "enemy": idx_of(e, t), "sundust": dust})


## Shielders whose shield is up (a stripped shield is down for a few rolls).
static func _shielders(e: GameEngine) -> Array:
	return alive_minions(e, "shielder").filter(func(m): return int(m.get("stripped", 0)) <= 0)


static func _lv(arr: Array, level: int) -> float:
	if arr.is_empty():
		return 0.0
	return float(arr[clampi(level - 1, 0, arr.size() - 1)])


## The special effect of the towers that have one (burn, freeze and slow, stun, push), applied after their hit.
static func weapon_effects(e: GameEngine, weapon_id: String, level: int, targets: Array, hit_damage: float, aa: bool, ev: Array) -> void:
	var fx: Dictionary = e.weapon_def(weapon_id).get("effect", {})
	if fx.is_empty():
		return
	var minions := _reachable_minions(e, aa)
	var mains := targets.filter(func(t): return not _is_minion(t))
	match str(fx.kind):
		"burn":
			var turns := int(_lv(fx.turns, level)) + int(Boosts.sumv(e, "burn_extra"))
			var tick := maxi(1, int(round(hit_damage * float(fx.pct))))
			var burning: Array = []
			for t in targets:
				if _is_minion(t) or t.get("hit_ok", false):
					burning.append(t)
			if _lv(fx.get("spread", []), level) > 0:
				for m in minions:
					if not burning.has(m):
						burning.append(m)
			for t in burning:
				t["burn"] = {"turns": turns, "tick": tick}
				_status(e, t, "burn", turns, ev)
		"freeze":
			for t in mains:
				if t.get("hit_ok", false):
					t["slow"] = int(_lv(fx.slow, level))
					_status(e, t, "slow", int(t.slow), ev)
			var fz := int(_lv(fx.freeze, level))
			if fz > 0:
				fz += int(Boosts.sumv(e, "freeze_extra"))
				for m in minions:
					m["frozen"] = fz
					_status(e, m, "freeze", fz, ev)
		"stun":
			var chance := _lv(fx.bossChance, level)
			for t in mains:
				if t.get("hit_ok", false) and e.rng.randf() < chance:
					t.stun = maxi(int(t.stun), 1)
					_status(e, t, "stun", 1, ev)
			var n := int(_lv(fx.minions, level))
			var order := minions.duplicate()
			order.sort_custom(func(a, b): return SNIPER_ORDER.find(a.kind) < SNIPER_ORDER.find(b.kind))
			for i in mini(n, order.size()):
				order[i]["stun"] = 1
				_status(e, order[i], "stun", 1, ev)
		"push":
			if _lv(fx.delay, level) > 0:
				for en in e._alive_enemies():
					if not en.charge.is_empty() and not en.charge.get("delayed", false):
						en.charge.roll = int(en.charge.roll) + 1 + int(Boosts.use(e, "push_extra", ev).get("value", 0))
						en.charge["delayed"] = true
						_status(e, en, "push", 1, ev)
			if _lv(fx.minions, level) > 0:
				for m in minions:
					m["stun"] = 1
					_status(e, m, "push", 1, ev)
			var strip := int(_lv(fx.get("strip", []), level))
			if strip > 0:
				for m in alive_minions(e, "shielder"):
					m["stripped"] = strip
					_status(e, m, "strip", strip, ev)


static func _status(e: GameEngine, t: Dictionary, status: String, turns: int, ev: Array) -> void:
	var item := {"type": "status", "status": status, "turns": turns}
	if _is_minion(t):
		item["uid"] = t.uid
	else:
		item["enemy"] = idx_of(e, t)
	ev.append(item)


## Burning enemies and minions take their damage at the start of the demons' turn. Returns true if that ended the level.
static func tick_burns(e: GameEngine, ev: Array) -> void:
	var s := e.state
	for m in s.minions:
		if m.life > 0 and m.has("burn"):
			var b: Dictionary = m.burn
			m.life = maxi(0, m.life - int(b.tick))
			b.turns -= 1
			ev.append({"type": "foe_burn", "uid": m.uid, "damage": int(b.tick), "life": m.life, "left": b.turns})
			if b.turns <= 0:
				m.erase("burn")
			if m.life <= 0:
				var gold := int(round(float(minion_def(e, m.kind).get("gold", 5)) * Boosts.mult(e, "minion_gold_mult")))
				s.gold += gold
				ev.append({"type": "minion_defeated", "uid": m.uid, "kind": m.kind, "gold": gold, "tile": m.tile})
	s.minions = s.minions.filter(func(m): return m.life > 0)
	for i in s.enemies.size():
		var en: Dictionary = s.enemies[i]
		if en.life > 0 and en.has("burn"):
			var b2: Dictionary = en.burn
			en.life = maxi(0, en.life - int(b2.tick))
			b2.turns -= 1
			ev.append({"type": "foe_burn", "enemy": i, "damage": int(b2.tick), "life": en.life, "left": b2.turns})
			if b2.turns <= 0:
				en.erase("burn")
			if en.life > 0 and en.powers.has("phases"):
				_check_phase(e, en, ev)
			if en.life <= 0:
				var dust := int(e.data.board.sundustPerKill)
				s.sundust += dust
				ev.append({"type": "enemy_defeated", "enemy": i, "sundust": dust})
	if e._alive_enemies().is_empty() and s.status == "playing":
		s.status = "won"
		s.minions = []
		ev.append({"type": "game_won", "rolls_used": s.rolls_used})


static func _check_phase(e: GameEngine, t: Dictionary, ev: Array) -> void:
	var frac := float(t.life) / float(t.max_life)
	var want := 1
	if frac <= 0.25:
		want = 4
	elif frac <= 0.5:
		want = 3
	elif frac <= 0.75:
		want = 2
	if want > int(t.phase):
		t.phase = want
		ev.append({"type": "boss_phase", "enemy": idx_of(e, t), "phase": want})


# ---------------------------------------------------------------- the demons' extra turn

## Runs after the demons place their hazards: boulders, boss powers, minions, then new arrivals.
static func after_demons(e: GameEngine, ev: Array) -> void:
	var s := e.state
	for i in s.enemies.size():
		var en2: Dictionary = s.enemies[i]
		if en2.life > 0:
			_boss_turn(e, en2, i, ev)
	minions_act(e, ev)
	spawn_wave(e, ev)


## A boss turn is either a tower attack or a hazard throw, never both. This does the tower attacks that take the
## whole turn (a charged strike landing, a boulder) and returns true when one happened, so no hazards are thrown.
static func tower_attack(e: GameEngine, en: Dictionary, idx: int, ev: Array) -> bool:
	var s := e.state
	var pw: Dictionary = en.powers
	# a charged strike lands the roll after it was wound up
	if not en.charge.is_empty() and s.rolls_used > int(en.charge.roll):
		var tile := int(en.charge.tile)
		en.charge = {}
		ev.append({"type": "charge_hit", "enemy": idx, "tile": tile})
		if s.pads.has(tile):
			damage_pad(e, tile, 1, "charge", ev)
		return true
	if has_threat(e, "boulders") and e.rng.randf() < float(s.level_cfg.boulderChance):
		var t := random_live_pad(e)
		if t >= 0:
			ev.append({"type": "boulder_strike", "enemy": idx, "tile": t})
			damage_pad(e, t, 1, "boulder", ev)
			return true
	return false


static func _boss_turn(e: GameEngine, en: Dictionary, idx: int, ev: Array) -> void:
	var s := e.state
	var pw: Dictionary = en.powers
	if pw.has("burrow"):
		if s.rolls_used % 2 == 1:
			en.burrowed = true
		else:
			en.burrowed = false
		ev.append({"type": "boss_burrow", "enemy": idx, "burrowed": en.burrowed})
		if not en.burrowed and pw.has("charge"):
			_start_charge(e, en, idx, ev)
	elif pw.has("charge") and s.rolls_used % int(pw.charge.get("every", 3)) == 0:
		_start_charge(e, en, idx, ev)
	if pw.has("airborne") and int(en.grounded) > 0:
		en.grounded -= 1
		if en.grounded <= 0:
			en.altitude = en.max_altitude
			ev.append({"type": "boss_rise", "enemy": idx, "altitude": en.altitude})
	if (pw.has("phases") and int(en.phase) >= 3) or pw.has("cycle"):
		if s.rolls_used % int(pw.get("cycleEvery", 3)) == 0:
			var order: Array = ["fire", "water", "shock", "air"]
			en.cycle = order[(order.find(en.cycle) + 1) % order.size()]
			ev.append({"type": "boss_cycle", "enemy": idx, "element": en.cycle})


static func _start_charge(e: GameEngine, en: Dictionary, idx: int, ev: Array) -> void:
	var t := random_live_pad(e)
	if t < 0:
		return
	en.charge = {"tile": t, "roll": e.state.rolls_used + int(Boosts.sumv(e, "charge_delay"))}
	ev.append({"type": "charge_start", "enemy": idx, "tile": t})


# ---------------------------------------------------------------- briefing

const BRIEF := {
	"plates": ["breaker", "Armour plates: a Breaker cracks them 3x faster."],
	"shields": ["sniper", "A shield rig protects the boss: Snipers and Breakers take it out."],
	"flyers": ["air", "Drones dive on your towers: only Air and Shock towers can hit them."],
	"airborne": ["air", "The boss hovers: Air and Shock towers bring it down."],
	"swarmers": ["sweeper", "Gremlin swarms: a Sweeper hits them all at once."],
	"waves": ["sweeper", "Waves of minions: Sweepers earn their place."],
	"healers": ["sniper", "A weld medic mends the boss: a Sniper silences it."],
	"biters": ["sniper", "A rust chomper gnaws one tower: a Sniper finds it first."],
	"bombers": ["sniper", "Pipe bombers: shoot them before the fuse ends."],
	"blockers": ["striker", "A guardian on the path: a Striker smashes it."],
	"cycle": ["two", "The element keeps changing: carry two different elements."],
}
const TIPS := {
	"frost": "Frozen tiles take your gold: spend carefully.",
	"scorch": "Scorch burns you for two rolls: avoid the orange tiles.",
	"burrow": "It hides underground every other roll: save your big hits for when it is up.",
	"charge": "A red ring warns of a slam: repair the tower afterwards.",
	"boulders": "Boulders and attacks damage towers: keep gold for repairs.",
	"rust": "Rust and poison: land beside a tower to scrape it off.",
	"poison": "Poison clouds: land beside a tower to cleanse it.",
	"phases": "Three phases, the last one enraged: bring your best towers.",
}


## What to bring to a node: [{ok, text}] where ok says whether the loadout already covers it.
static func briefing(data: Dictionary, level: Dictionary, loadout: Array) -> Array:
	var roles := {}
	var aa := false
	var els := {}
	for id in loadout:
		for w in data.weapons.weapons:
			if w.id == id:
				roles[str(w.get("role", "striker"))] = true
				aa = aa or bool(w.get("antiAir", false))
				els[str(w.element)] = true
	var out := []
	var seen := {}
	for t in level.get("threats", []):
		if BRIEF.has(t):
			var need: String = BRIEF[t][0]
			if seen.has(need):
				continue
			seen[need] = true
			var ok := false
			match need:
				"air": ok = aa
				"two": ok = els.size() >= 2
				"sniper": ok = roles.has("sniper") or roles.has("breaker")
				_: ok = roles.has(need)
			out.append({"ok": ok, "text": BRIEF[t][1]})
	for t in level.get("threats", []):
		if TIPS.has(t):
			out.append({"ok": true, "text": TIPS[t], "tip": true})
	# the demon's element: which of your elements is strong against it
	for en_id in level.get("enemies", []):
		for en in data.enemies.enemies:
			if en.id == en_id:
				var strong := []
				for el in data.elements.matchups:
					if (data.elements.matchups[el].strongAgainst as Array).has(en.element):
						strong.append(el)
				if not strong.is_empty():
					var have := strong.any(func(x): return els.has(x))
					out.push_front({"ok": have, "text": "%s is %s: %s is strong against it." % [en.name, en.element, " / ".join(strong)]})
	return out
