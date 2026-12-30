extends SceneTree
## Tests for tower roles, minions, tower damage and repair, hazard variants and boss powers.
##   godot --headless --path . -s tests/test_threats.gd

var passed := 0
var failed := 0
var data: Dictionary


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", name)


## A game on `level` where the demons place no hazards of their own and every pad in `pads` is ready.
func arena(level: String, pads := {}, seed_value := 1) -> GameEngine:
	var d := data.duplicate(true)
	for en in d.enemies.enemies:
		en.attack.tilesPerRoll = 0
	var e := GameEngine.new(d)
	e.new_game(level, seed_value)
	e.state.gold = 5000
	for t in pads:
		e.state.pads[t].unlocked = true
		e.state.pads[t].level = 1
		e.state.pads[t].weapon = pads[t]
	e.state.hero.pos = 0
	return e


func types(ev: Array, t: String) -> Array:
	return ev.filter(func(x): return x.type == t)


func fire(e: GameEngine, tile: int) -> Array:
	var ev := []
	e._fire(tile, ev)
	return ev


func _init() -> void:
	data = GameEngine.load_data()
	test_data()
	test_roles()
	test_pad_damage_and_repair()
	test_boulders()
	test_one_attack_per_turn()
	test_new_towers()
	test_minions_spawn()
	test_minion_behaviour()
	test_swarmers_scatter()
	test_phase_one_and_two()
	test_targeting_by_role()
	test_hazard_variants()
	test_plates()
	test_burrow_and_charge()
	test_airborne()
	test_phases()
	test_every_level()
	test_regions_are_independent()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_data() -> void:
	var levels: Array = data.enemies.levels.filter(func(l): return l.region != "lab")
	check(levels.size() == 20, "20 levels: 5 regions x 4 nodes")
	for rid in ["meadow", "north", "east", "south", "west"]:
		var mine := levels.filter(func(l): return l.region == rid)
		check(mine.size() == 4, "%s has 4 nodes" % rid)
		for i in 4:
			check(mine.any(func(l): return int(l.index) == i), "%s has node %d" % [rid, i])
	var ids := {}
	for l in levels:
		check(not ids.has(l.id), "level id %s is unique" % l.id)
		ids[l.id] = true
		for eid in l.enemies:
			check(not GameEngine.new(data).enemy_def(eid).is_empty(), "%s: enemy %s exists" % [l.id, eid])
		for m in l.get("minions", []):
			for k in m.get("pool", [m.get("kind", "")]):
				check(data.enemies.minions.has(k), "%s: minion %s is defined" % [l.id, k])


func test_roles() -> void:
	var e := GameEngine.new(data)
	var roles := {"w_water": "striker", "w_water2": "sweeper", "w_air": "sniper", "w_air2": "sweeper",
		"w_shock": "sniper", "w_shock2": "striker", "w_fire": "striker", "w_fire2": "breaker"}
	for id in roles:
		check(Threats.role_of(e, id) == roles[id], "%s is a %s" % [id, roles[id]])
	for w in data.weapons.weapons:
		check(Threats.anti_air(e, w.id) == (w.element in ["air", "shock"]), "%s anti-air matches its element" % w.id)


func test_pad_damage_and_repair() -> void:
	var e := arena("level_01", {1: "w_water"})
	var hp := int(data.board.padHp)
	check(e.state.pads[1].hp == hp and not e.state.pads[1].get("broken", false), "pads start with full health")
	var ev := []
	e.state.rolls_used = 1
	Threats.damage_pad(e, 1, 1, "test", ev)
	check(e.state.pads[1].broken and types(ev, "pad_broken").size() == 1 and types(ev, "pad_damaged").size() == 1, "one attack jams a tower")
	Threats.damage_pad(e, 1, 5, "test", ev)
	check(not e.state.pads[1].get("destroyed", false) and types(ev, "pad_destroyed").is_empty(), "a second attack in the same turn does nothing")
	Threats.damage_pad(e, 4, 1, "test", ev)
	check(types(ev, "pad_damaged").size() == 1, "a locked pad cannot be hurt")
	e.state.rolls_used = 2
	Threats.damage_pad(e, 1, 1, "test", ev)
	check(e.state.pads[1].destroyed and types(ev, "pad_destroyed").size() == 1, "an attack on a still-jammed tower on a later turn destroys the pad")
	check(not Threats.pad_needs_repair(e, 1) and e.repair_pad(1)[0].type == "error", "a destroyed pad cannot be repaired")
	check(e.upgrade_pad(1)[0].type == "error" and e.unlock_pad(1)[0].type == "error", "a destroyed pad cannot be built on or upgraded")
	check(not Threats.attackable_pads(e).has(1) and not Threats.live_pads(e).has(1), "attackers leave a destroyed pad alone")
	var keep := Threats.rebuilt_pad(e, 1, "w_fire")
	check(keep.get("destroyed", false), "swapping towers does not rebuild a destroyed pad")
	# start over for the repair checks below
	e = arena("level_01", {1: "w_water"})
	e.state.rolls_used = 1
	Threats.damage_pad(e, 1, 1, "test", [])
	check(not Threats.attackable_pads(e).has(1), "a tower already attacked this turn is not picked again")
	e.state.rolls_used = 2
	check(Threats.attackable_pads(e).has(1), "a jammed tower can still be attacked on a later turn")
	ev = []
	# a broken tower does not fire
	e.state.hero.pos = 0
	var land := e.roll(1)
	check(types(land, "pad_skipped").size() == 1 and types(land, "weapon_fire").is_empty(), "landing on a broken tower does not fire it")
	# repair
	var gold: int = e.state.gold
	var cost := Threats.repair_cost(e, 1)
	var rep := e.repair_pad(1)
	check(rep[0].type == "pad_repaired" and e.state.gold == gold - cost, "repair costs gold")
	check(e.state.pads[1].hp == hp and not e.state.pads[1].broken, "repair restores full health")
	check(e.repair_pad(1)[0].type == "error", "a healthy tower cannot be repaired")
	e.state.pads[1].hp = 1
	check(Threats.pad_needs_repair(e, 1), "a damaged tower can be mended before it breaks")
	e.state.gold = 0
	check(e.repair_pad(1)[0].type == "error", "no gold, no repair")
	# repaired tower fires again
	e.state.gold = 500
	e.repair_pad(1)
	e.state.hero.pos = 0
	check(not types(e.roll(1), "weapon_fire").is_empty(), "a repaired tower fires again")


func test_boulders() -> void:
	var e := arena("level_03", {1: "w_water", 4: "w_shock"})
	e.state.level_cfg.boulderChance = 1.0
	e.state.level_cfg.minions = []
	var ev := e.roll(2)
	check(not types(ev, "boulder_strike").is_empty(), "boulders fall in level 3")
	check(not types(ev, "pad_damaged").is_empty(), "a boulder hurts a tower")
	var calm := arena("level_01", {1: "w_water"})
	calm.state.level_cfg.boulderChance = 1.0
	check(types(calm.roll(2), "boulder_strike").is_empty(), "no boulders in level 1")
	var none := arena("level_03")
	none.state.level_cfg.boulderChance = 1.0
	check(types(none.roll(2), "boulder_strike").is_empty(), "boulders need an unlocked tower to hit")


func test_one_attack_per_turn() -> void:
	# a boulder takes the boss's whole turn: no hazards are thrown on the same roll
	var e := arena("level_03", {1: "w_water", 4: "w_shock"})
	e.state.level_cfg.boulderChance = 1.0
	e.state.level_cfg.minions = []
	var ev := e.roll(2)
	check(not types(ev, "boulder_strike").is_empty() and types(ev, "enemy_attack").is_empty(), "a boulder turn throws no hazards")
	# with no boulders the boss throws hazards and nothing hits a tower
	var f := arena("level_03", {1: "w_water", 4: "w_shock"})
	f.state.level_cfg.boulderChance = 0.0
	f.state.level_cfg.minions = []
	var fv := f.roll(2)
	check(not types(fv, "enemy_attack").is_empty() and types(fv, "boulder_strike").is_empty(), "a hazard turn has no boulder")
	# a charged strike landing also takes the turn
	var h := arena("east_4", {1: "w_water", 4: "w_shock"})
	h.state.level_cfg.minions = []
	h.state.enemies[0].charge = {"tile": 4, "roll": 0}
	h.state.hero.pos = 10
	var hv := h.roll(1)
	check(not types(hv, "charge_hit").is_empty() and types(hv, "enemy_attack").is_empty(), "a charge landing throws no hazards")
	# rust and poison go to towers and never mix with hazards on the hero's path in one turn
	var r := arena("level_03", {1: "w_water", 4: "w_shock"})
	r.state.level_cfg.boulderChance = 0.0
	r.state.level_cfg.minions = []
	r.state.level_cfg.hazardKinds = ["rust", "poison"]
	var mixed := false
	for i in 12:
		r.state.hero.pos = 10
		for a in types(r.roll(1), "enemy_attack"):
			var pads := 0
			for hz in a.hazards:
				if hz.kind == "rust" or hz.kind == "poison":
					pads += 1
			if pads != 0 and pads != a.hazards.size():
				mixed = true
	check(not mixed, "one turn is either tower hazards or path hazards, never both")


func set_level(e: GameEngine, tile: int, lv: int) -> void:
	e.state.pads[tile].level = lv


func test_new_towers() -> void:
	# Torch Pit: burn ticks for a few rolls and then stops; at level 4 it spreads to minions
	var e := arena("level_03", {1: "w_torch", 4: "w_water"})
	e.state.level_cfg.minions = []
	set_level(e, 1, 3)
	var boss: Dictionary = e.state.enemies[0]
	fire(e, 1)
	check(boss.has("burn") and int(boss.burn.turns) == 3, "the torch sets the demon on fire for 3 rolls at level 3")
	var life0: int = boss.life
	var tv := []
	Threats.tick_burns(e, tv)
	check(boss.life < life0 and not types(tv, "foe_burn").is_empty(), "a burning demon loses life each roll")
	Threats.tick_burns(e, tv)
	Threats.tick_burns(e, tv)
	check(not boss.has("burn"), "the fire goes out after its rolls")
	var sp := arena("level_03", {1: "w_torch"})
	var m1 := Threats.spawn_minion(sp, "swarmer", [])
	set_level(sp, 1, 3)
	fire(sp, 1)
	check(not m1.has("burn"), "level 3 burn stays on the target")
	set_level(sp, 1, 4)
	fire(sp, 1)
	check(m1.has("burn"), "level 4 burn spreads to the minions")
	# Frost Pump: slows the demon (one hazard fewer) and freezes minions from level 3
	var d := data.duplicate(true)
	var fz := GameEngine.new(d)
	fz.new_game("level_03", 1)
	fz.state.pads[1].unlocked = true
	fz.state.pads[1].level = 1
	fz.state.pads[1].weapon = "w_frost"
	fz.state.level_cfg.minions = []
	fz.state.level_cfg.boulderChance = 0.0
	fz.state.hero.pos = 10
	var normal := 0
	for a in types(fz.roll(1), "enemy_attack"):
		normal += (a.hazards as Array).size()
	fire(fz, 1)
	check(int(fz.state.enemies[0].slow) == 1, "the frost pump slows the demon")
	fz.state.hero.pos = 10
	var slowed := 0
	var sev := fz.roll(1)
	for a in types(sev, "enemy_attack"):
		slowed += (a.hazards as Array).size()
	check(slowed == maxi(0, normal - 1) and not types(sev, "enemy_slowed").is_empty(), "a slowed demon throws one hazard fewer")
	var fr := arena("level_03", {1: "w_frost", 4: "w_water"})
	var bm := Threats.spawn_minion(fr, "biter", [])
	bm.pad = 4
	set_level(fr, 1, 3)
	fire(fr, 1)
	check(int(bm.frozen) == 1, "level 3 frost freezes the minions")
	var hp: int = fr.state.pads[4].hp
	var fev := []
	Threats.minions_act(fr, fev)
	check(fr.state.pads[4].hp == hp and not types(fev, "minion_frozen").is_empty(), "a frozen minion does not attack")
	# Tesla Coil: stuns minions, sometimes the demon
	var te := arena("level_03", {1: "w_tesla"})
	set_level(te, 1, 4)
	var tm: Array = []
	for i in 4:
		tm.append(Threats.spawn_minion(te, "swarmer", []))
	fire(te, 1)
	var stunned := tm.filter(func(m): return int(m.get("stun", 0)) > 0).size()
	check(stunned == 3, "level 4 tesla stuns three minions")
	var boss_stuns := 0
	te.state.enemies[0].life = 1000000
	te.state.enemies[0].max_life = 1000000
	for i in 40:
		te.state.enemies[0].stun = 0
		fire(te, 1)
		boss_stuns += 1 if te.state.enemies[0].stun > 0 else 0
	check(boss_stuns > 5 and boss_stuns < 40, "the tesla stuns the demon only some of the time")
	# Fan Cannon: delays a charged strike once, shoves minions and strips shields
	var fa := arena("level_03", {1: "w_fan", 4: "w_water"})
	fa.state.enemies[0].charge = {"tile": 4, "roll": 0}
	fire(fa, 1)
	check(int(fa.state.enemies[0].charge.roll) == 1, "the fan delays a charged strike")
	fire(fa, 1)
	check(int(fa.state.enemies[0].charge.roll) == 1, "a charge can only be delayed once")
	var sh := arena("level_03", {1: "w_fan", 4: "w_water"})
	var shield := Threats.spawn_minion(sh, "shielder", [])
	set_level(sh, 1, 1)
	fire(sh, 1)
	check(int(shield.get("stripped", 0)) == 0, "level 1 fan leaves the shield up")
	set_level(sh, 1, 4)
	fire(sh, 1)
	check(int(shield.get("stripped", 0)) == 1, "level 4 fan strips the shield")
	var hit := fire(sh, 4)
	check(types(hit, "enemy_hit").size() > 0 and types(hit, "enemy_hit")[0].immune == "", "the demon can be hurt while its shield is stripped")


func test_minions_spawn() -> void:
	var e := arena("level_02", {1: "w_water"})
	var seen := []
	for i in 3:
		seen += types(e.roll(1), "minion_spawned")
	check(not seen.is_empty() and seen.size() <= 5, "swarmers arrive from the second roll, up to the cap")
	check(seen.all(func(m): return m.kind == "swarmer"), "level 2 brings only swarmers")
	var calm := arena("level_01", {1: "w_water"})
	var s2 := []
	for i in 6:
		s2 += types(calm.roll(1), "minion_spawned")
	check(s2.is_empty(), "level 1 has no minions")
	# mixed waves draw from their pool
	var w := arena("west_2", {1: "w_water"})
	var got := {}
	for i in 30:
		for m in types(w.roll(1), "minion_spawned"):
			got[m.kind] = true
		w.state.hero.life = 9999
		w.state.round_limit = 999
		w.state.minions = []
	check(got.size() >= 2 and got.keys().all(func(k): return k in ["swarmer", "bomber", "biter"]), "waves mix the pool kinds")


func test_minion_behaviour() -> void:
	var e := arena("level_04", {1: "w_water", 4: "w_shock"})
	e.state.level_cfg.minions = []
	e.state.level_cfg.boulderChance = 0.0
	# biter bites its tower every roll and breaks it in three
	var ev := []
	var b := Threats.spawn_minion(e, "biter", ev)
	b.pad = 1
	var broke := false
	for i in 2:
		broke = not types(e.roll(1), "pad_broken").is_empty() or broke
		e.state.hero.pos = 10
	check(broke and e.state.pads[1].destroyed, "a biter jams a tower on its first bite and destroys it on the next")
	# bomber explodes after its fuse
	var f := arena("east_1", {1: "w_water", 4: "w_shock"})
	f.state.level_cfg.minions = []
	var bm := Threats.spawn_minion(f, "bomber", [])
	bm.pad = 4
	var e1 := f.roll(1)
	check(not types(e1, "minion_fuse").is_empty() and f.state.pads[4].hp == int(data.board.padHp), "the bomber counts down first")
	f.state.hero.pos = 10
	var e2 := f.roll(1)
	check(not types(e2, "minion_exploded").is_empty() and f.state.pads[4].broken and not f.state.pads[4].get("destroyed", false), "then explodes and jams the tower")
	check(Threats.alive_minions(f, "bomber").is_empty(), "an exploded bomber is gone")
	# flyers dive every second roll
	var g := arena("south_1", {1: "w_water", 4: "w_shock"})
	g.state.level_cfg.minions = []
	Threats.spawn_minion(g, "flyer", [])
	var dives := 0
	for i in 4:
		g.state.hero.pos = 10
		dives += types(g.roll(1), "minion_attack").size()
	check(dives == 2, "a flyer dives on every second roll")
	# healer mends the demon
	var h := arena("south_2", {1: "w_water"})
	h.state.level_cfg.minions = []
	Threats.spawn_minion(h, "healer", [])
	h.state.enemies[0].life = 10
	h.state.hero.pos = 10
	var hv := h.roll(1)
	check(not types(hv, "enemy_healed").is_empty() and h.state.enemies[0].life > 10, "a healer restores the demon's life")
	# blocker hurts the hero who walks through it
	var k := arena("east_3", {})
	k.state.level_cfg.minions = []
	var bl := Threats.spawn_minion(k, "blocker", [])
	bl.tile = 3
	k.state.hero.pos = 0
	var life: int = k.state.hero.life
	var kv := k.roll(4)
	check(not types(kv, "blocker_hit").is_empty() and k.state.hero.life < life, "walking through a blocker costs life")
	k.state.hero.pos = 0
	var k2 := arena("east_3", {})
	k2.state.level_cfg.minions = []
	k2.state.hero.pos = 0
	check(types(k2.roll(4), "blocker_hit").is_empty(), "no blocker, no damage")


func test_phase_one_and_two() -> void:
	# one demon in every region level, growing from node to node
	for rid in ["meadow", "north", "east", "south", "west"]:
		var nodes: Array = data.enemies.levels.filter(func(l): return l.region == rid)
		nodes.sort_custom(func(a, b): return int(a.index) < int(b.index))
		var same := nodes.all(func(l): return l.enemies.size() == 1 and l.enemies[0] == nodes[0].enemies[0])
		check(same, "%s: one demon at every node" % rid)
		var life_up := true
		var prev := 0.0
		for n in nodes:
			var f := GameEngine.new(data)
			f.new_game(n.id, 1)
			var life := float(f.state.enemies[0].max_life)
			life_up = life_up and life > prev
			prev = life
			check(int(f.state.enemies[0].stage) == int(n.index) + 1, "%s has a stage" % n.id)
		check(life_up, "%s: the demon's health rises at every node" % rid)
		check(bool(nodes[3].demon.boss), "%s node 4 is a boss" % rid)
	# powers are learned at the node that adds them
	var n2 := GameEngine.new(data)
	n2.new_game("east_2", 1)
	check(n2.state.enemies[0].powers.has("burrow") and not n2.state.enemies[0].powers.has("charge"), "the naga burrows at node 2 but does not charge yet")
	var n3 := GameEngine.new(data)
	n3.new_game("east_3", 1)
	check(n3.state.enemies[0].powers.has("charge"), "the naga charges at node 3")
	# rising tower prices
	var pr := GameEngine.new(data)
	pr.new_game("level_01", 1)
	pr.state.gold = 99999
	var tiles := GameEngine.pad_tiles()
	var c0 := pr.pad_unlock_cost(tiles[0])
	pr.unlock_pad(tiles[0], true)
	var base0 := int(pr.region_costs().padBase)
	check(pr.pad_unlock_cost(tiles[1]) > base0, "each tower built makes the next dearer")
	check(c0 == base0 and base0 == 40, "the first tower is the region's base price, whatever the tower")
	check(pr.pad_unlock_cost(tiles[1]) == pr.pad_unlock_cost(tiles[2]), "the price does not depend on the tower type")
	check(pr.pad_unlock_cost(tiles[1]) == 44, "one pad built: 40 plus 10%")
	var pw := GameEngine.new(data)
	pw.new_game("west_1", 1)
	check(int(pw.region_costs().padBase) == 120 and pw.pad_unlock_cost(tiles[0]) == 120, "later regions start higher")
	pw.state.gold = 99999
	pw.unlock_pad(tiles[0], true)
	pw.unlock_pad(tiles[1], true)
	check(pw.pad_upgrade_cost(tiles[0]) == 100 and pw.pad_upgrade_cost(tiles[1]) == 100, "upgrade price is set by the region, not the tower")
	# re-roll costs sundust, once per roll, dearer each time
	var rr := GameEngine.new(data)
	rr.new_game("level_01", 5)
	rr.state.sundust = 0
	rr.begin_roll()
	check(not rr.can_reroll(), "no sundust, no re-roll")
	rr.state.sundust = 20
	var v1 := rr.begin_roll()
	check(rr.begin_roll() == v1, "the pending die value stays until the roll")
	var c1 := rr.reroll_cost()
	var evr := rr.reroll()
	check(types(evr, "rerolled").size() == 1 and rr.state.sundust == 20 - c1, "a re-roll costs sundust")
	check(not rr.can_reroll(), "only one re-roll per roll")
	var shown: int = rr.state.pending_roll
	var ev_roll := rr.roll()
	check(types(ev_roll, "roll")[0].value == shown, "the roll uses the re-rolled value")
	rr.begin_roll()
	check(rr.reroll_cost() == c1 + 1, "the next re-roll costs a little more")
	# the briefing says what to bring, and whether your towers cover it
	var lv_n3: Dictionary = data.enemies.levels.filter(func(l): return l.id == "north_3")[0]
	var br := Threats.briefing(data, lv_n3, ["w_water", "w_air", "w_shock", "w_fire"])
	check(br.any(func(b): return "plates" in b.text.to_lower() or "Armour" in b.text and not b.ok), "north_3 asks for a breaker you do not have")
	br = Threats.briefing(data, lv_n3, ["w_fire2", "w_air", "w_shock", "w_water"])
	check(br.any(func(b): return "Armour" in b.text and b.ok), "with a breaker in the loadout the plates line is covered")


func test_swarmers_scatter() -> void:
	var e := arena("level_02", {})
	e.state.level_cfg.minions = []
	var m := Threats.spawn_minion(e, "swarmer", [])
	var left := false
	for i in 7:
		e.state.hero.pos = 10
		for ev in e.roll(1):
			left = left or ev.type == "minion_left"
	check(left and Threats.alive_minions(e, "swarmer").is_empty(), "swarmers scatter after six rolls")


func test_targeting_by_role() -> void:
	var e := arena("level_02", {1: "w_water", 4: "w_shock", 6: "w_fire2", 9: "w_water2"})
	e.state.level_cfg.minions = []
	var combo := {"hitsAll": false, "damageMultiplier": 1.0, "stunRolls": 0}
	var sw := Threats.spawn_minion(e, "swarmer", [])
	var bi := Threats.spawn_minion(e, "biter", [])
	var sh := Threats.spawn_minion(e, "shielder", [])
	var fl := Threats.spawn_minion(e, "flyer", [])
	var t_striker := Threats.pick_targets(e, "striker", false, combo)
	check(t_striker.size() == 1 and not t_striker[0].has("uid"), "a striker shoots the demon, not minions")
	var t_sniper := Threats.pick_targets(e, "sniper", true, combo)
	check(t_sniper[0].uid == sh.uid, "a sniper picks the shield bearer first")
	sh.life = 0
	e.state.minions = e.state.minions.filter(func(m): return m.life > 0)
	check(Threats.pick_targets(e, "sniper", true, combo)[0].uid == bi.uid, "then the tower biter")
	var t_sweep := Threats.pick_targets(e, "sweeper", false, combo)
	check(t_sweep.any(func(t): return t.has("uid") and t.uid == sw.uid) and not t_sweep.any(func(t): return t.has("uid") and t.uid == fl.uid), "a ground sweeper hits every ground enemy but not flyers")
	var t_air_sweep := Threats.pick_targets(e, "sweeper", true, combo)
	check(t_air_sweep.any(func(t): return t.has("uid") and t.uid == fl.uid), "an anti-air sweeper also reaches flyers")
	var t_snip_sw := Threats.pick_targets(arena("level_02", {1: "w_water"}), "sniper", true, combo)
	check(not t_snip_sw[0].has("uid"), "a sniper with only swarmers around shoots the demon")
	var t_snip_ground := Threats.pick_targets(e, "sniper", false, combo)
	check(t_snip_ground[0].uid != fl.uid, "a ground sniper skips flyers")
	# a sweeper's shot on several targets is weaker against the demon than a lone shot
	var lone := arena("level_01", {9: "w_water2", 6: "w_fire2"})
	var before: int = lone.state.enemies[0].life
	fire(lone, 9)
	var single: int = before - lone.state.enemies[0].life
	var crowd := arena("level_02", {9: "w_water2"})
	crowd.state.level_cfg.minions = []
	var d2: int = crowd.state.enemies[0].max_life
	Threats.spawn_minion(crowd, "swarmer", [])
	var tgt: Dictionary = crowd.state.enemies[0]
	var life0: int = tgt.life
	fire(crowd, 9)
	check(life0 - tgt.life < single * 1.05 + 1 and life0 - tgt.life > 0, "a sweeper deals less to the demon when it hits several things")
	check(Threats.alive_minions(crowd, "swarmer").is_empty(), "and it clears the swarmer")
	# breaker cracks a shield bearer at triple damage
	var br := arena("north_1", {6: "w_fire2", 1: "w_fire"})
	br.state.level_cfg.minions = []
	var s1 := Threats.spawn_minion(br, "shielder", [])
	s1.life = 1000
	var s_life: int = s1.life
	fire(br, 6)
	var breaker_dmg: int = s_life - s1.life
	var st := arena("north_1", {1: "w_water2"})
	st.state.level_cfg.minions = []
	var s2 := Threats.spawn_minion(st, "shielder", [])
	s2.life = 1000
	var s2_life: int = s2.life
	fire(st, 1)
	check(breaker_dmg >= 2 * (s2_life - s2.life), "a breaker hits a shield bearer much harder")
	# a shield bearer protects the demon from strikers
	var sg := arena("north_1", {1: "w_water"})
	sg.state.level_cfg.minions = []
	Threats.spawn_minion(sg, "shielder", [])
	var ev := fire(sg, 1)
	var hit: Array = types(ev, "enemy_hit")
	check(hit.is_empty() or (hit[0].immune == "shield" and hit[0].damage == 0), "a striker's shot is blocked while the shield bearer lives")
	# blockers draw striker fire
	var bk := arena("east_3", {1: "w_water"})
	bk.state.level_cfg.minions = []
	var blk := Threats.spawn_minion(bk, "blocker", [])
	var ev2 := fire(bk, 1)
	check(not types(ev2, "minion_hit").is_empty() and blk.life < blk.max_life, "a striker takes on a blocker first")


func test_hazard_variants() -> void:
	# frozen tile: the next step tile pays no gold
	var e := arena("north_2", {})
	e.state.hazards[3] = {"element": "water", "kind": "freeze", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 4}
	e.state.level_cfg.minions = []
	e.state.hero.pos = 0
	var land := e.roll(3)
	check(not types(land, "hazard_hit").is_empty() and e.state.hero.frozen == 1, "landing on a frozen tile chills the hero")
	var gold: int = e.state.gold
	var next := e.roll(1)
	check(not types(next, "gold_skipped").is_empty() and e.state.gold == gold, "the next step earns no gold")
	var after := e.roll(2)
	check(types(after, "gold_skipped").is_empty() and e.state.gold > gold, "and then gold flows again")
	# scorch: damage now, then burn for two rolls
	var f := arena("east_2", {})
	f.state.level_cfg.minions = []
	f.state.hazards[3] = {"element": "fire", "kind": "scorch", "tier": 0, "damage": 10, "weaken": 0.5, "remaining": 4}
	f.state.hero.pos = 0
	f.roll(3)
	check(f.state.hero.burn == 2, "a scorched tile sets the hero burning")
	var life: int = f.state.hero.life
	var b1 := f.roll(1)
	var b2 := f.roll(1)
	var b3 := f.roll(1)
	check(not types(b1, "burn_tick").is_empty() and not types(b2, "burn_tick").is_empty() and types(b3, "burn_tick").is_empty(), "the burn lasts two rolls")
	check(f.state.hero.life < life, "burning costs life")
	# poison on a tower tile hurts the tower, landing on it cleans it
	var g := arena("south_3", {1: "w_water"})
	g.state.level_cfg.minions = []
	g.state.hazards[1] = {"element": "shock", "kind": "poison", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 1}
	g.state.hero.pos = 10
	g.roll(1)
	check(g.state.pads[1].hp < int(data.board.padHp) and not g.state.hazards.has(1), "an uncleansed poison cloud hurts the tower when it fades")
	g.state.hazards[1] = {"element": "shock", "kind": "poison", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 1}
	g.state.hero.pos = 0
	var gv := g.roll(1)
	check(not g.state.hazards.has(1) and not types(gv, "hazard_hit").is_empty(), "landing beside the tower clears the cloud")
	# rust takes a level from the tower until it is cleaned
	var r := arena("west_1", {1: "w_water"})
	r.state.pads[1].level = 3
	var normal := r.weapon_damage(1)
	r.state.hazards[1] = {"element": "shock", "kind": "rust", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 5}
	check(r.weapon_damage(1) < normal, "rust weakens the tower")
	# hazards of new kinds are really placed by the demons on levels that ask for them
	var d := data.duplicate(true)
	var p := GameEngine.new(d)
	p.new_game("west_1", 5)
	p.state.pads[1].unlocked = true
	p.state.pads[4].unlocked = true
	var kinds := {}
	for i in 12:
		p.state.hazards.clear()
		p.state.hero.life = 9999
		p.state.round_limit = 999
		for ev in p.roll(2):
			if ev.type == "enemy_attack":
				for h in ev.hazards:
					kinds[h.kind] = true
	check(kinds.has("rust"), "west_1 demons place rust")
	# every hazard lasts one roll and lands within six tiles ahead of the hero
	var q := GameEngine.new(data.duplicate(true))
	q.new_game("north_2", 3)
	var ahead_ok := true
	var life_ok := true
	var any := false
	for i in 25:
		q.state.hazards.clear()
		q.state.hero.life = 9999
		q.state.round_limit = 999
		q.state.hero.pos = (i * 3) % GameEngine.RING
		var pos0: int = q.state.hero.pos
		var evs := q.roll(1)
		for ev in evs:
			if ev.type == "enemy_attack":
				for h in ev.hazards:
					any = true
					var dist: int = (int(h.tile) - (pos0 + 1) + GameEngine.RING) % GameEngine.RING
					ahead_ok = ahead_ok and dist >= 1 and dist <= 6
		for tile in q.state.hazards:
			life_ok = life_ok and int(q.state.hazards[tile].remaining) == 1
	check(any and ahead_ok, "hazards land only 1-6 tiles ahead of the hero")
	check(life_ok, "a new hazard has one roll to live")


func test_plates() -> void:
	var e := arena("north_4", {1: "w_water", 6: "w_fire2"})
	e.state.level_cfg.minions = []
	var t: Dictionary = e.state.enemies[0]
	check(t.plates.size() == 3, "the Hima Rakshasa has three plates")
	var life: int = t.life
	var ev := fire(e, 1)  # water shot at the water plate
	var hit: Dictionary = types(ev, "enemy_hit")[0]
	check(t.life == life and hit.plate == "water" and hit.plate_hp < t.max_plates.water, "water hits the water plate, not the demon")
	# a breaker shatters the plate far faster
	var plate_before: int = t.plates.fire
	fire(e, 6)  # fire II is a breaker
	check(t.plates.fire < plate_before and t.life == life, "fire hits the fire plate")
	t.plates.water = 1
	var ev2 := fire(e, 1)
	check(not types(ev2, "plate_broken").is_empty() and t.plates.water == 0, "a plate breaks")
	var ev3 := fire(e, 1)
	check(t.life < life, "once the plate is gone water hurts the demon")
	e.state.pads[4].unlocked = true
	e.state.pads[4].level = 1
	e.state.pads[4].weapon = "w_air"
	var l2: int = t.life
	fire(e, 4)
	check(t.life < l2, "an unplated element always hurts")


func test_burrow_and_charge() -> void:
	var e := arena("east_4", {1: "w_water", 4: "w_shock"})
	e.state.level_cfg.minions = []
	var n: Dictionary = e.state.enemies[0]
	var life: int = n.life
	var burrowed_rolls := []
	var charged := false
	for i in 8:
		e.state.hero.pos = 10
		var ev := e.roll(1)
		burrowed_rolls.append(n.burrowed)
		charged = charged or not types(ev, "charge_start").is_empty()
	check(burrowed_rolls[0] == true and burrowed_rolls[1] == false and burrowed_rolls[2] == true, "the naga dives and surfaces on alternate rolls")
	check(charged, "the naga winds up a charged strike when it surfaces")
	# hitting it while burrowed does nothing
	n.burrowed = true
	var ev2 := fire(e, 1)
	check(types(ev2, "enemy_hit")[0].immune == "burrowed" and n.life == life, "a burrowed naga cannot be hurt")
	n.burrowed = false
	fire(e, 1)
	check(n.life < life, "a surfaced naga can")
	# the charge lands on its target the roll after
	var h := arena("east_4", {1: "w_water", 4: "w_shock"})
	h.state.level_cfg.minions = []
	var hn: Dictionary = h.state.enemies[0]
	hn.charge = {"tile": 4, "roll": 0}
	h.state.hero.pos = 10
	var hv := h.roll(1)
	check(not types(hv, "charge_hit").is_empty() and h.state.pads[4].broken, "the charged strike jams the tower")
	# a plain demon with a charge power winds up every few rolls
	var c := arena("east_3", {1: "w_water"})
	c.state.level_cfg.minions = []
	var starts := 0
	for i in 6:
		c.state.hero.pos = 10
		starts += types(c.roll(1), "charge_start").size()
	check(starts >= 1, "the dune rakshasa winds up a charged strike")


func test_airborne() -> void:
	var e := arena("south_4", {1: "w_water", 4: "w_shock"})
	e.state.level_cfg.minions = []
	var v: Dictionary = e.state.enemies[0]
	check(v.altitude == v.max_altitude and v.altitude > 0, "the Vetala starts in the air")
	var life: int = v.life
	var ev := fire(e, 1)
	check(types(ev, "enemy_hit")[0].immune == "airborne" and v.life == life, "ground towers cannot reach it")
	var alt: int = v.altitude
	var ev2 := fire(e, 4)
	check(v.altitude < alt and v.life == life and types(ev2, "enemy_hit")[0].altitude == v.altitude, "anti-air towers wear down its altitude")
	v.altitude = 1
	var ev3 := fire(e, 4)
	check(v.altitude == 0 and not types(ev3, "boss_fall").is_empty() and v.grounded > 0, "at zero altitude it crashes down")
	fire(e, 1)
	check(v.life < life, "a grounded Vetala can be hit by any tower")
	var rolls := 0
	while v.grounded > 0 and rolls < 10:
		e.state.hero.pos = 10
		e.roll(1)
		rolls += 1
	check(v.altitude == v.max_altitude and v.grounded == 0, "it rises again after a few rolls")


func test_phases() -> void:
	var e := arena("west_4", {1: "w_water", 6: "w_fire2", 4: "w_shock"})
	e.state.level_cfg.minions = []
	var t: Dictionary = e.state.enemies[0]
	check(t.phase == 1, "the Lohasura starts in phase 1")
	t.life = int(t.max_life * 0.76)
	fire(e, 6)
	check(t.phase == 2, "below 75 percent it enters phase 2")
	# armour: a striker deals less than in phase 1; a breaker ignores it
	var tp := arena("west_4", {1: "w_water"})
	tp.state.level_cfg.minions = []
	var t1: Dictionary = tp.state.enemies[0]
	var a: int = t1.life
	fire(tp, 1)
	var phase1_dmg: int = a - t1.life
	var te := arena("west_4", {1: "w_water"})
	te.state.level_cfg.minions = []
	var t2: Dictionary = te.state.enemies[0]
	t2.phase = 2
	var b: int = t2.life
	fire(te, 1)
	check(b - t2.life < phase1_dmg, "phase 2 armour blunts a striker")
	t.life = int(t.max_life * 0.49)
	fire(e, 6)
	check(t.phase == 3, "below 50 percent: phase 3")
	t.phase = 3
	t.cycle = "water"
	var l: int = t.life
	var ev := fire(e, 1)
	check(types(ev, "enemy_hit")[0].immune == "element" and t.life == l, "phase 3 shrugs off the element it is attuned to")
	t.life = int(t.max_life * 0.2)
	t.phase = 3
	t.cycle = "fire"
	fire(e, 4)
	check(t.phase == 4, "below 25 percent: enrage")
	# enrage doubles the demon's hazards
	var d := data.duplicate(true)
	var enr := GameEngine.new(d)
	enr.new_game("west_4", 3)
	enr.state.level_cfg.minions = []
	enr.state.level_cfg.hazardKinds = []
	var normal := 0
	for ev2 in enr.roll(1):
		if ev2.type == "enemy_attack":
			normal = ev2.hazards.size()
	enr.state.enemies[0].phase = 4
	var enraged := 0
	for ev3 in enr.roll(1):
		if ev3.type == "enemy_attack":
			enraged = ev3.hazards.size()
	check(enraged == normal * 2, "the enraged giant places twice as many hazards")
	# cycling mini boss
	var c := arena("west_3", {1: "w_water"})
	c.state.level_cfg.minions = []
	var cy: Dictionary = c.state.enemies[0]
	var first: String = cy.cycle
	var changed := false
	for i in 4:
		c.state.hero.pos = 10
		for ev4 in c.roll(1):
			changed = changed or ev4.type == "boss_cycle"
	check(changed, "the Storm Warden cycles its element")


func test_every_level() -> void:
	for lid in GameEngine.new(data).level_ids().filter(func(x): return not str(x).begins_with("lab_")):
		var ok := true
		for s in 3:
			var e := GameEngine.new(data)
			var r := Bot.play_level(e, lid, s + 1)
			ok = ok and r.status in ["won", "lost"]
		check(ok, "%s plays to the end" % lid)
	# determinism with minions and bosses
	var a := GameEngine.new(data)
	var b := GameEngine.new(data)
	var ra := Bot.play_level(a, "south_4", 7)
	var rb := Bot.play_level(b, "south_4", 7)
	check(ra.rolls == rb.rolls and ra.life == rb.life, "same seed, same game, even with minions and bosses")
	var save := a.to_save()
	var c := GameEngine.new(data)
	c.load_save(save)
	check(c.state.rolls_used == a.state.rolls_used and c.state.minions.size() == a.state.minions.size(), "saves keep minions")


func test_regions_are_independent() -> void:
	# any region's first node needs nothing from another region
	var levels: Array = data.enemies.levels.filter(func(l): return l.region != "lab")
	for rid in ["north", "east", "south", "west"]:
		var first: Dictionary = levels.filter(func(l): return l.region == rid and int(l.index) == 0)[0]
		var th: Array = first.get("threats", [])
		check(not th.has("boulders") and not th.has("swarmers") and not th.has("biters"), "%s node 1 does not assume Old Estate's threats" % rid)
	# each region only uses threats of its own: no region's levels mention another region's minions
	var own := {"north": ["shielder"], "east": ["bomber", "blocker"], "south": ["flyer", "healer"], "west": ["swarmer", "bomber", "biter"]}
	for l in levels:
		if l.region == "meadow":
			continue
		for m in l.get("minions", []):
			for k in m.get("pool", [m.get("kind", "")]):
				check(own[l.region].has(k), "%s uses only its region's minions (%s)" % [l.id, k])
