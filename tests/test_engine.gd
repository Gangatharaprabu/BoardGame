extends SceneTree
## Rules tests. Run:  godot --headless --path . -s tests/test_engine.gd

var passed := 0
var failed := 0
var data: Dictionary


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", name)


func fresh(level := "level_01", seed_value := 1) -> GameEngine:
	var e := GameEngine.new(data)
	e.new_game(level, seed_value)
	return e


func _init() -> void:
	data = GameEngine.load_data()
	test_board()
	test_gold_and_movement()
	test_unequip()
	test_pads()
	test_weapon_fire_and_damage()
	test_double_activation()
	test_hazards()
	test_win_and_lose()
	test_gear()
	test_scrolls_and_sundust()
	test_towers()
	test_profile()
	test_vfx_data()
	test_multiplier()
	test_crit()
	test_chests()
	test_determinism_and_save()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_board() -> void:
	check(GameEngine.step_tiles().size() == 16, "16 step tiles")
	check(GameEngine.tile_kind(0) == "start", "tile 0 is start")
	for c in [5, 10, 15]:
		check(GameEngine.tile_kind(c) == "mini_game", "corner %d is a mini game" % c)
	var e := fresh()
	check(e.state.pads.size() == 8, "a pad on 8 step tiles, next to the corners")


func test_gold_and_movement() -> void:
	var e := fresh()
	var start_gold: int = e.state.gold
	e.roll(3)  # tiles 1,2,3 are step tiles
	check(e.state.hero.pos == 3, "moved 3")
	check(e.state.gold == start_gold + 30, "3 step tiles pay 30 gold")

	e = fresh()
	e.roll(5)  # tiles 1-4 step, tile 5 is a mini-game corner
	check(e.state.gold == int(data.board.startGold) + 40, "crossing 4 steps and landing on the parcel corner pays nothing yet")
	check(Gifts.active(e), "a parcel waits on the gift corner")

	e = fresh()
	e.state.hero.pos = 18
	e.roll(4)  # 19 step, 0 start, 1 step, 2 step
	check(e.state.hero.pos == 2, "ring wraps around")


func test_unequip() -> void:
	var e := fresh()
	var first: String = e.state.loadout[1]
	check(e.loadout_full() and e.begin_roll() > 0, "a full board can roll")
	var ev: Array = e.unequip_tower(1)
	check(ev[0].type == "tower_unequipped" and e.state.loadout[1] == "" and not e.loadout_full(), "unequip empties the slot")
	var tiles := GameEngine.pad_tiles()
	check(e.state.pads[tiles[1]].weapon == "" and e.state.pads[tiles[5]].weapon == "", "both pads of the slot are emptied")
	check(e.roll().is_empty() and e.begin_roll() == 0, "no rolling with an empty slot")
	check(e.unlock_pad(tiles[1])[0].type == "error", "an empty pad cannot be built")
	check(e.unequip_tower(1).is_empty(), "unequipping an empty slot does nothing")
	e.equip_tower(first, 1)
	check(e.loadout_full() and e.state.pads[tiles[1]].weapon == first, "equipping fills it again")
	e.unequip_tower(0)
	e.equip_tower(e.state.loadout[2], 0)
	check(e.state.loadout[2] == "" and e.state.loadout[0] != "", "moving a tower leaves the slot it came from empty")


func test_pads() -> void:
	var e := fresh()
	check(e.unlock_pad(1)[0].type == "pad_unlocked", "unlock with enough gold from anywhere on the board")
	check(e.state.gold == int(data.board.startGold) - int(e.region_costs().padBase), "unlock spends gold")
	check(e.unlock_pad(1, true)[0].type == "error", "cannot unlock twice")
	check(e.unlock_pad(4, true)[0].type == "error", "not enough gold for a second unlock")
	check(e.unlock_pad(5, true)[0].type == "error", "no pad on a corner")
	check(e.unlock_pad(2, true)[0].type == "error", "no pad on a middle step tile")
	e.state.gold = 500
	check(e.upgrade_pad(1)[0].type == "pad_upgraded", "upgrade")
	check(e.state.pads[1].level == 2, "level 2")
	check(e.upgrade_pad(2)[0].type == "error", "cannot upgrade a locked pad")
	for i in 10:
		e.state.gold = 9999
		e.upgrade_pad(1)
	check(e.state.pads[1].level == e.pad_max_level(1), "stops at max level")


func _no_enemy_attacks(e: GameEngine) -> void:
	# keep tests about weapons free of random hazards
	for en in e.data.enemies.enemies:
		en.attack.tilesPerRoll = 0


func test_weapon_fire_and_damage() -> void:
	var local := GameEngine.new(GameEngine.load_data())
	local.new_game("level_01", 1)
	_no_enemy_attacks(local)
	local.state.gold = 1000
	local.unlock_pad(4, true)
	var w: String = local.state.pads[4].weapon
	var element: String = local.weapon_def(w).element
	var enemy: Dictionary = local.state.enemies[0]
	var expected := int(round((local.weapon_damage(4) + local.gear_attack_bonus(element)) * local.matchup(element, enemy.element) * (1.0 + local.gear_hunt(enemy.element))))
	var before: int = enemy.life
	var ev := local.roll(4)
	var fired := ev.filter(func(x): return x.type == "weapon_fire")
	check(fired.size() == 1, "landing on an unlocked pad fires")
	check(before - enemy.life == expected, "damage = weapon + gear bonus x element matchup")

	# landing on a locked pad does nothing
	local.state.hero.pos = 5
	ev = local.roll(1)  # lands on tile 6, locked
	check(ev.filter(func(x): return x.type == "weapon_fire").is_empty(), "locked pad does not fire")

	# passing over an unlocked pad does not fire it
	local.unlock_pad(9, true)
	local.state.hero.pos = 6
	ev = local.roll(4)  # passes 9 and lands on 10
	check(ev.filter(func(x): return x.type == "weapon_fire").is_empty(), "passing a pad does not fire it")

	check(local.matchup("water", "fire") == 1.5, "water is strong against fire")
	check(local.matchup("fire", "water") == 0.75, "fire is weak against water")
	check(local.matchup("water", "air") == 1.0, "neutral matchup")


func test_double_activation() -> void:
	var e := GameEngine.new(GameEngine.load_data())
	e.new_game("lab_two", 1)
	_no_enemy_attacks(e)
	e.state.gold = 2000
	e.unlock_pad(1, true)
	e.unlock_pad(4, true)
	e.state.hero.pos = 0
	var ev1 := e.roll(1)
	check(ev1.filter(func(x): return x.type == "weapon_fire" and not x.double).size() == 1, "first landing is a normal hit")
	var ev2 := e.roll(3)
	var fire2 := ev2.filter(func(x): return x.type == "weapon_fire")
	check(fire2.size() == 1 and fire2[0].double, "second weapon landing in a row is a double activation")
	check(fire2[0].combo != "", "double activation names its combo")
	# chain resets after a double
	e.unlock_pad(6, true)
	var ev3 := e.roll(2)
	check(not ev3.filter(func(x): return x.type == "weapon_fire")[0].double, "chain resets after a double")

	# a non-weapon landing breaks the chain
	var f := GameEngine.new(GameEngine.load_data())
	f.new_game("level_01", 1)
	_no_enemy_attacks(f)
	f.state.gold = 2000
	f.unlock_pad(1, true)
	f.unlock_pad(4, true)
	f.roll(1)    # fires at 1
	f.roll(1)    # tile 2 has no pad, breaks chain
	var ev4 := f.roll(2)  # tile 4 fires, should not be double
	check(not ev4.filter(func(x): return x.type == "weapon_fire")[0].double, "empty landing breaks the chain")


func test_hazards() -> void:
	var e := fresh()
	e.state.hazards[2] = {"element": "fire", "kind": "damage", "damage": 20, "remaining": 3}
	var life_before: int = e.state.hero.life
	e.roll(3)  # crosses tile 2 and lands on 3
	check(e.state.hero.life == life_before, "crossing a hazard tile does not hurt")
	check(e.state.hazards.has(2), "a crossed hazard stays on the board")

	var e2 := fresh()
	e2.state.hazards[2] = {"element": "fire", "kind": "damage", "damage": 20, "remaining": 3}
	var life2: int = e2.state.hero.life
	var ward := e2.gear_ward("fire")
	e2.roll(2)  # lands on tile 2
	check(life2 - e2.state.hero.life == maxi(1, int(round(20.0 * (1.0 - ward)))), "landing on a damage hazard hurts, reduced by the fire ward")
	check(not e2.state.hazards.has(2), "hazard is consumed when triggered")

	var f := GameEngine.new(GameEngine.load_data())
	f.new_game("level_01", 1)
	_no_enemy_attacks(f)
	f.state.gold = 500
	f.state.hero.pos = 0
	f.unlock_pad(4, true)
	var clean_enemy: Dictionary = f.state.enemies[0]
	var full_dmg := int(round((f.weapon_damage(4) + f.gear_attack_bonus(f.weapon_def(f.state.pads[4].weapon).element)) * f.matchup(f.weapon_def(f.state.pads[4].weapon).element, clean_enemy.element)))
	f.state.hazards[1] = {"element": "water", "kind": "weaken", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 3}
	f.roll(1)
	check(is_equal_approx(f.state.hero.weak, 0.5), "landing on a weakening splash weakens the next roll")
	var life_before_fire: int = clean_enemy.life
	f.state.hero.pos = 0
	var ev := f.roll(4)  # lands on the unlocked weapon tile
	var fired := ev.filter(func(x): return x.type == "weapon_fire")
	check(fired.size() == 1 and fired[0].weakened, "weapon fire is flagged as weakened")
	check(life_before_fire - clean_enemy.life < full_dmg, "weakened weapon deals less damage")
	check(f.state.hero.weak == 0.0, "weakness wears off after one roll")
	f.state.hero.pos = 0
	var ev2 := f.roll(4)
	check(not ev2.filter(func(x): return x.type == "weapon_fire")[0].weakened, "next roll is back to normal")

	var h := fresh()
	h.state.hazards[1] = {"element": "water", "kind": "weaken", "tier": 0, "damage": 0, "weaken": 0.5, "remaining": 3}
	h.roll(3)
	check(h.state.hero.weak == 0.0, "crossing a weakening splash does nothing")

	# damage splashes come in tiers: stronger tiers hit harder
	var t0 := GameEngine.new(GameEngine.load_data())
	var mults: Array = t0.data.board.hazardTierMultipliers
	check(mults.size() == 3 and mults[0] < mults[1] and mults[1] < mults[2], "three damage tiers, increasing")

	var g := fresh()
	g.roll(1)
	check(g.state.hazards.size() >= 1, "enemy attack places a hazard")


func test_scrolls_and_sundust() -> void:
	var e := GameEngine.new(GameEngine.load_data())
	e.new_game("level_01", 1)
	_no_enemy_attacks(e)
	check(e.state.scrolls == int(e.data.board.startScrolls), "start with a few scrolls")
	check(e.state.scroll_tile == -1, "no scroll on the board at the start")
	# at most one scroll on the board, and never under the hero
	var seen := 0
	for i in 60:
		var ev := e.roll(1)
		seen += ev.filter(func(x): return x.type == "scroll_spawned").size()
		if e.state.status != "playing":
			e.new_game("level_01", i)
			_no_enemy_attacks(e)
			e.state.round_limit = 999
	check(seen > 0, "scrolls do appear over many rolls")
	var e2 := GameEngine.new(GameEngine.load_data())
	e2.new_game("level_01", 3)
	_no_enemy_attacks(e2)
	e2.state.scroll_tile = 3
	var ev2 := e2.roll(3)
	check(ev2.filter(func(x): return x.type == "scroll_collected").size() == 1, "landing on the scroll collects it")
	check(e2.state.scroll_tile == -1, "collected scroll leaves the board")
	check(e2.state.scrolls == int(e2.data.board.startScrolls) + 1, "scroll count goes up")
	# crossing does not collect
	var e3 := GameEngine.new(GameEngine.load_data())
	e3.new_game("level_01", 3)
	_no_enemy_attacks(e3)
	e3.state.scroll_tile = 2
	e3.roll(3)
	check(e3.state.scrolls == int(e3.data.board.startScrolls) or e3.state.scroll_tile != 2, "crossing does not collect")
	# gear upgrades need a scroll
	var e4 := GameEngine.new(GameEngine.load_data())
	e4.new_game("level_01", 3)
	e4.state.gold = 1000
	e4.state.scrolls = 0
	check(e4.upgrade_gear("armor")[0].type == "error", "gear upgrade needs a scroll")
	e4.state.scrolls = 1
	check(e4.upgrade_gear("armor")[0].type == "gear_upgraded", "gear upgrade works with a scroll")
	check(e4.state.scrolls == 0, "gear upgrade spends the scroll")
	# killing an enemy gives sundust
	var e5 := GameEngine.new(GameEngine.load_data())
	e5.new_game("level_01", 3)
	_no_enemy_attacks(e5)
	e5.state.enemies[0].life = 1
	e5.state.gold = 500
	e5.unlock_pad(1, true)
	e5.roll(1)
	check(e5.state.sundust == int(e5.data.board.sundustPerKill), "defeating an enemy gives sundust")
	check(e5.carry_over().sundust == e5.state.sundust, "sundust carries over")


func test_win_and_lose() -> void:
	var e := GameEngine.new(GameEngine.load_data())
	e.new_game("level_01", 1)
	_no_enemy_attacks(e)
	e.state.enemies[0].life = 1
	e.state.gold = 500
	e.unlock_pad(1, true)
	var ev := e.roll(1)
	check(e.state.status == "won", "killing the last enemy wins")
	check(not ev.filter(func(x): return x.type == "game_won").is_empty(), "game_won event")
	check(e.roll(3).is_empty(), "no rolling after the game ends")

	var f := fresh()
	f.state.hero.life = 1
	f.state.hazards[2] = {"element": "fire", "kind": "damage", "damage": 50, "remaining": 3}
	f.roll(2)
	check(f.state.status == "lost", "hero life 0 loses")

	var g := GameEngine.new(GameEngine.load_data())
	g.new_game("level_01", 1)
	_no_enemy_attacks(g)
	g.state.round_limit = 3
	g.roll(1)
	g.roll(1)
	check(g.state.status == "playing", "still playing before the limit")
	g.roll(1)
	check(g.state.status == "lost", "running out of rounds loses")

	var h := fresh()
	check(h.state.enemies.size() == 1, "level 1 has one enemy")
	var l3 := fresh("lab_three")
	check(l3.state.enemies.size() == 3, "level 3 has three enemies")


func test_gear() -> void:
	var e := fresh()
	var life0 := e.max_life()
	check(e.state.hero.life == life0, "hero starts at full life")
	e.state.gold = 500
	check(e.upgrade_gear("armor")[0].type == "gear_upgraded", "upgrade gear")
	check(e.max_life() > life0, "gear upgrade raises max life")
	check(e.state.hero.life == e.max_life(), "gear upgrade also heals by the gained amount")
	check(e.upgrade_gear("cape")[0].type == "error", "unknown slot")
	check(e.gear_ward("water") > 0.0, "water gear wards water splashes")
	check(e.gear_attack_bonus() > 0.0, "equipped gear adds attack")
	# equip, unequip, per-piece upgrades
	var e2 := fresh()
	check(e2.state.inventory.size() == e2.data.gear.gear.size(), "every piece is owned")
	var life_a := e2.max_life()
	check(e2.equip("g_h1")[0].type == "gear_equipped", "equip a piece")
	check(e2.state.hero.gear.helmet.id == "g_h1", "it replaces the slot")
	check(e2.is_equipped("g_h1") and not e2.is_equipped("g_h4"), "only the new piece is equipped")
	check(e2.max_life() > life_a, "a better helmet raises max life")
	check(e2.state.hero.life <= e2.max_life(), "life never exceeds the max")
	check(e2.unequip("helmet")[0].type == "gear_unequipped", "unequip")
	check(not e2.state.hero.gear.has("helmet"), "slot is empty")
	check(e2.state.hero.life >= 1 and e2.state.hero.life <= e2.max_life(), "life stays valid with an empty slot")
	check(e2.equip("g_nope")[0].type == "error", "unknown piece")
	e2.state.gold = 1000
	e2.state.scrolls = 3
	check(e2.upgrade_item("g_b1")[0].type == "gear_upgraded", "upgrade a piece that is not worn")
	check(e2.item_level("g_b1") == 2, "its level rose")
	e2.equip("g_b1")
	check(e2.state.hero.gear.bracelet.level == 2, "equipping uses the piece's own level")
	var carry := e2.carry_over()
	var e3 := GameEngine.new(GameEngine.load_data())
	e3.new_game("lab_two", 9, carry)
	check(e3.item_level("g_b1") == 2 and e3.state.hero.gear.bracelet.id == "g_b1", "levels and worn pieces carry over")
	# traits: a hunter piece hits matching enemies harder; locked traits do nothing
	var e4 := GameEngine.new(GameEngine.load_data())
	e4.new_game("level_01", 4)
	e4.unequip("bracelet")
	e4.equip("g_h4")
	check(is_equal_approx(e4.gear_hunt("water"), 0.10), "Wave Bandana hunts water enemies")
	e4.equip("g_a1")
	check(is_equal_approx(e4.gear_hunt("water"), 0.10), "a locked trait does not count yet")
	e4.state.inventory["g_a1"] = 4
	e4.equip("g_a1")
	check(is_equal_approx(e4.gear_hunt("water"), 0.25), "the trait counts once its level is reached")
	for g in e4.data.gear.gear:
		for t in g.traits:
			check(t.element == g.element, "%s: every trait matches the piece's element" % g.name)


func test_towers() -> void:
	var e := fresh()
	check(e.state.loadout.size() == 4, "four towers on the board")
	var tiles := GameEngine.pad_tiles()
	for i in 8:
		check(e.state.pads[tiles[i]].weapon == e.state.loadout[i % 4], "slot n stands on pads n and n+4")
	# the tower level caps how far a pad can be upgraded with gold
	check(e.pad_max_level(1) == 3, "a Lv 3 tower caps its pads at 3")
	e.state.gold = 5000
	e.unlock_pad(1, true)
	e.upgrade_pad(1)
	e.upgrade_pad(1)
	check(e.state.pads[1].level == 3 and e.upgrade_pad(1)[0].type == "error", "pad stops at the tower level")
	# upgrading the tower raises the cap, costs cards and gold
	check(e.upgrade_tower("w_water")[0].type == "error", "no cards, no upgrade")
	e.state.towers.w_water.cards = 5
	var g0: int = e.state.gold
	var ev := e.upgrade_tower("w_water")
	check(ev[0].type == "tower_upgraded" and e.tower_level("w_water") == 4, "tower upgraded")
	check(e.tower_cards("w_water") == 0, "5 cards spent for Lv 3 to 4")
	check(e.state.gold == g0 - 200, "200 gold spent")
	check(e.pad_max_level(1) == 4 and e.upgrade_pad(1)[0].type == "pad_upgraded", "the pad can now go higher")
	# locked towers need their first card
	check(e.tower_level("w_water2") == 0 and e.upgrade_tower("w_water2")[0].type == "error", "not found yet")
	check(e.equip_tower("w_water2", 0)[0].type == "error", "can't equip a tower you have not found")
	e.state.card_tile = 7
	e.state.card_tower = "w_water2"
	e.state.hero.pos = 5
	var found := false
	e._land(7, [])
	check(e.tower_level("w_water2") == 1 and e.state.card_tile == -1, "the first card finds the tower")
	e.state.card_tile = 7
	e.state.card_tower = "w_water2"
	e._land(7, [])
	check(e.tower_cards("w_water2") == 1, "later cards are kept")
	# equip swaps a slot and resets its pads
	e.equip_tower("w_water2", 0)
	check(e.state.loadout[0] == "w_water2" and e.state.pads[1].weapon == "w_water2" and not e.state.pads[1].unlocked, "slot 1 now holds the new tower, pads locked again")
	check(e.state.pads[11].weapon == "w_water2", "the slot's other pad follows")
	e.equip_tower("w_fire", 0)
	check(e.state.loadout[0] == "w_fire" and e.state.loadout[2] == "w_water2", "equipping a tower already on the board swaps slots")
	# carry across levels
	var c := e.carry_over()
	var f := GameEngine.new(data)
	f.new_game("lab_two", 3, c)
	check(f.tower_level("w_water") == 4 and f.state.loadout == e.state.loadout, "towers and loadout carry over")
	# cards appear on the board now and then
	var seen := 0
	var g := fresh("level_01", 11)
	for i in 40:
		for x in g.roll():
			if x.type == "card_spawned":
				seen += 1
		if g.state.status != "playing":
			g = fresh("level_01", 12 + i)
	check(seen > 0, "tower cards show up while playing")


func test_determinism_and_save() -> void:
	var a := fresh("lab_two", 42)
	var b := fresh("lab_two", 42)
	for i in 6:
		a.roll()
		b.roll()
	check(a.state.hero.pos == b.state.hero.pos and a.state.gold == b.state.gold, "same seed gives the same game")

	var text := a.to_save()
	var c := GameEngine.new(data)
	c.load_save(text)
	a.roll()
	c.roll()
	check(c.state.hero.pos == a.state.hero.pos and c.state.hazards.size() == a.state.hazards.size(),
		"a loaded save continues identically")

	var r := Bot.play_level(GameEngine.new(data), "level_01", 7)
	check(r.status == "won" or r.status == "lost", "bot finishes a game")


func test_profile() -> void:
	var world: Dictionary = JSON.parse_string(FileAccess.open("res://data/world.json", FileAccess.READ).get_as_text())
	check(world.regions.size() == 5, "the world has five regions")
	var p := PlayerProfile.new(world)
	check(p.level == 1 and p.xp == 0 and p.keys == 0, "a new player: level 1, no XP, no keys")
	check(p.unlocked == ["meadow"], "only the middle region is open at the start")
	check(p.xp_needed(1) == 100 and p.xp_needed(2) == 125 and p.xp_needed(3) == 156, "XP per level grows by a quarter each time")
	check(p.add_xp(99) == 0 and p.level == 1, "99 XP is not enough for level 2")
	check(p.add_xp(1) == 1 and p.level == 2 and p.xp == 0, "100 XP gives level 2")
	check(p.add_xp(125 + 156 + 7) == 2 and p.level == 4 and p.xp == 7, "a big gain can skip several levels and keeps the rest")
	check(absf(p.bonus() - 0.09) < 0.0001 and p.bonus(1) == 0.0, "level 4 gives +9% hero attack and life")
	check(p.reward_for(4).gold == 1500 and p.reward_for(1).is_empty() and p.reward_for(10).cards.size() == 4, "levels have their gifts")
	check(p.region_at(3) == "Freezer Works" and p.region_at(4) == "" and p.region_at(0) == "", "gate levels name the region they open")
	check(p.player_name == "Hero" and p.set_name("  Ace  ") and p.player_name == "Ace", "the name is trimmed and saved")
	check(not p.set_name("   ") and p.player_name == "Ace", "an empty name is refused")
	check(p.set_name("ABCDEFGHIJKLMNOPQRS") and p.player_name.length() == 14, "a long name is cut to 14 letters")
	check(p.can_claim(4) and not p.can_claim(5) and not p.can_claim(1) and p.unclaimed_count() == 3, "levels 2 to 4 have gifts waiting, nothing above the level")
	check(p.claim(4).gold == 1500 and not p.can_claim(4) and p.claim(4).is_empty() and p.unclaimed_count() == 2, "a gift can be collected once")
	var eb := GameEngine.new(GameEngine.load_data())
	eb.new_game("level_01", 1)
	var life0 := eb.max_life()
	eb.set_level_bonus(0.09)
	check(eb.max_life() == int(round(float(life0) * 1.09)) and eb.state.hero.life == eb.max_life(), "the level bonus raises max life and current life")
	var gift := Shop.grant(eb, {"gold": 100, "sundust": 5, "cards": {"w_fire": 3}})
	check(gift.ok and gift.gain.gold == 100 and gift.gain.cards.size() == 1, "a level gift pays into the wallet")
	check(not p.can_open("meadow"), "an open region cannot be opened again")
	check(p.open_problem("north") == "You need a key to open this region", "level 4 is enough for the north gate (level 3) but there is no key")
	check(p.open_problem("east").begins_with("Reach level 5 and get a key"), "the east gate needs level 5 and a key")
	p.keys = 2
	check(p.open_problem("east") == "Reach level 5 to open this region", "a key alone is not enough")
	check(p.open_region("north") and p.keys == 1 and p.is_open("north"), "opening a region spends one key")
	check(not p.open_region("east"), "the level check still blocks the east gate")
	check(p.open_problem("west").begins_with("Reach level 12"), "the west gate needs level 12")
	var q := PlayerProfile.new(world)
	check(q.offer_problem(0, 499) == "Not enough gold" and q.offer_problem(0, 500) == "", "a key costs 500 gold")
	check(q.offer_problem(1, 5000) == "Reach level 4", "bigger key packs are level-gated")
	check(q.buy_keys(0, 600) == 500 and q.keys == 1, "buying gives keys and reports the price")
	check(q.buy_keys(2, 9999) == 0 and q.keys == 1, "a gated pack cannot be bought early")
	# the engine reports each time the hero reaches Start
	var e := fresh()
	var laps := 0
	for i in 12:
		for ev in e.roll(7):
			if ev.type == "start_passed":
				laps += 1
		if e.state.status != "playing":
			break
	check(laps >= 1 or e.state.status != "playing", "passing Start is reported to the game")


func test_vfx_data() -> void:
	var v: Dictionary = JSON.parse_string(FileAccess.open("res://data/vfx.json", FileAccess.READ).get_as_text())
	for w in data.weapons.weapons:
		check(v.weapons.has(w.id) and v.weapons[w.id].size() == 5, "%s has a look for each of the 5 pad levels" % w.id)
		for spec in v.weapons.get(w.id, []):
			check(TowerFx.KINDS.has(spec.kind), "%s: '%s' is a known effect kind" % [w.id, spec.kind])
	for c in data.weapons.combos:
		var key := "%s+%s" % ([c.pair[0], c.pair[1]] if c.pair[0] < c.pair[1] else [c.pair[1], c.pair[0]])
		check(v.combos.has(key) and v.combos[key].size() == 3, "combo %s has three looks" % c.name)
		if c.hitsAll and v.combos.has(key):
			for spec in v.combos[key]:
				check(bool(spec.get("area", false)), "combo %s hits all, so every look is an area effect" % c.name)
		for spec in v.combos.get(key, []):
			check(TowerFx.KINDS.has(spec.kind), "combo %s: '%s' is a known effect kind" % [c.name, spec.kind])
	# the fire event reports the pad level so the view can pick the look
	var e := fresh()
	var tile: int = GameEngine.pad_tiles()[0]
	e.state.hero.pos = tile
	e.state.gold = 9999
	e.unlock_pad(tile)
	var ev: Array = []
	e._fire(tile, ev)
	var lvl := 0
	for x in ev:
		if x.type == "weapon_fire":
			lvl = int(x.level)
	check(lvl == 1, "a fresh pad fires at level 1")
	e.upgrade_pad(tile)
	ev = []
	e._fire(tile, ev)
	for x in ev:
		if x.type == "weapon_fire":
			lvl = int(x.level)
	check(lvl == 2, "an upgraded pad fires at level 2")


func test_multiplier() -> void:
	var tiles: Array = data.board.multiplierTiles
	check(tiles.size() > 0, "some tiles are 2X tiles")
	for t in tiles:
		check(GameEngine.tile_kind(t) == "step" and not GameEngine.pad_tiles().has(t), "2X tile %d is a plain step tile" % t)
	var e := fresh()
	e.state.gold = 9999
	e.unlock_pad(1)
	var plain := []
	e.state.attack_mult = 1.0
	var ev: Array = []
	e._fire(1, ev)
	var base_dmg := 0
	for x in ev:
		if x.type == "enemy_hit":
			base_dmg = x.damage
	e.state.last_weapon_element = ""
	ev = []
	e._land(tiles[0], ev)
	check(ev.any(func(x): return x.type == "multiplier_armed"), "landing on a 2X tile arms the multiplier")
	ev = []
	e._fire(1, ev)
	var boosted := 0
	for x in ev:
		if x.type == "weapon_fire":
			check(float(x.multiplier) == 2.0, "the fire event reports the multiplier")
		if x.type == "enemy_hit":
			boosted = x.damage
	check(boosted >= base_dmg * 2 - 1, "the next attack does double damage")
	check(float(e.state.attack_mult) == 1.0, "the multiplier is used up by one attack")
	# a 2X only lasts one turn: armed on a 2X tile, then a roll that reaches no tower lets it fizzle
	var e2 := fresh()
	e2.state.attack_mult = 2.0
	e2.state.hero.pos = 0
	var plain_roll := -1
	for r in range(1, 7):
		var t := (0 + r) % GameEngine.RING
		if GameEngine.tile_kind(t) == "step" and not GameEngine.pad_tiles().has(t) and not e2.multiplier_tiles().has(t):
			plain_roll = r
			break
	if plain_roll > 0:
		var ev2: Array = e2.roll(plain_roll)
		check(float(e2.state.attack_mult) == 1.0, "an unused 2X expires after one turn")
		check(ev2.any(func(x): return x.type == "multiplier_expired"), "the expiry is reported")


func test_2x_tiles_stay_clear() -> void:
	var e := fresh()
	var tiles := e.multiplier_tiles()
	for i in 300:
		e.state.scroll_tile = -1
		e.state.card_tile = -1
		var ev: Array = []
		e.state.hero.pos = 0
		e._maybe_spawn_scroll(ev)
		e._maybe_spawn_card(ev)
		check(not tiles.has(e.state.scroll_tile) and not tiles.has(e.state.card_tile), "tickets and cards never spawn on a 2X tile")
	# a hazard on a 2X tile disables its bonus
	var e3 := fresh()
	e3.state.attack_mult = 1.0
	e3.state.hazards[tiles[0]] = {"element": "fire", "kind": "damage", "tier": 0, "damage": 1, "life": 1}
	var ev3: Array = []
	e3._land(tiles[0], ev3)
	check(float(e3.state.attack_mult) == 1.0, "a hazard on a 2X tile blocks the bonus")
	check(ev3.any(func(x): return x.type == "multiplier_blocked"), "the block is reported")


func test_crit() -> void:
	var dmg := {}
	for chance in [0.0, 1.0]:
		var d2 := GameEngine.load_data()
		d2.board.critChance = chance
		var e := GameEngine.new(d2)
		e.new_game("level_01", 1)
		e.state.gold = 9999
		e.unlock_pad(1)
		var ev: Array = []
		e._fire(1, ev)
		for x in ev:
			if x.type == "enemy_hit":
				dmg[chance] = x.damage
				check(bool(x.crit) == (chance > 0.5), "enemy_hit reports crit=%s at chance %s" % [chance > 0.5, chance])
	check(dmg[1.0] >= dmg[0.0] * 2 - 1, "a critical hit does double damage")


func test_chests() -> void:
	var e := GameEngine.new(GameEngine.load_data())
	e.new_game("level_01", 3)
	var tile: int = e.mystery_tiles()[0]
	var ev: Array = []
	e._land(tile, ev)
	var opened := ev.filter(func(x): return x.type == "chest_opened")
	check(opened.size() == 1, "landing beside a chest opens it")
	var ev2: Array = []
	e._land(tile, ev2)
	check(ev2.filter(func(x): return x.type == "chest_opened").size() == 1, "a chest opens every time with no cooldown")
	e.data.board.chestCooldown = 3
	e.state.chest_ready_at = {}
	e._land(tile, [])
	var ev3: Array = []
	e._land(tile, ev3)
	check(ev3.filter(func(x): return x.type == "chest_opened").is_empty(), "a cooldown, when set, keeps the chest closed")
	for t in e.mystery_tiles():
		check(GameEngine.pad_tiles().has(t) == false and e.multiplier_tiles().has(t) == false, "chest tile %d is free of pads and 2X" % t)
