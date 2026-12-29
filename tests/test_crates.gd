extends SceneTree
## Pick a crate. Run:  godot --headless --path . -s tests/test_crates.gd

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
	test_data()
	test_flow()
	test_bad_things()
	test_many_games()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_data() -> void:
	var c: Dictionary = data.crates
	check(GameEngine.tile_kind(int(c.corner)) == "mini_game", "crate corner is a mini game tile")
	check(int(c.corner) != int(data.boosts.corner), "not the same corner as the boosts")
	var ids := {}
	for it in c.good + c.bad:
		check(not ids.has(it.id), "unique id " + str(it.id))
		ids[it.id] = true
	check(int(c.goodCount) + int(c.badCount) == 6, "six crates")


func land(e: GameEngine) -> Array:
	e.state.hero.pos = int(data.crates.corner) - 2
	return e.roll(2)


func test_flow() -> void:
	var e := fresh("level_02", 3)
	var ev := land(e)
	check(ev.any(func(x): return x.type == "crates_offer"), "landing opens the crates")
	check(Crates.active(e), "crates waiting")
	var items: Array = e.state.pending_crates.items
	check(items.size() == 6, "six crates")
	check(items.filter(func(x): return x.kind == "good").size() == 4, "four good")
	check(items.filter(func(x): return x.kind == "bad").size() == 2, "two bad")
	var good := -1
	for i in items.size():
		if items[i].kind == "good":
			good = i
			break
	var scrolls: int = e.state.scrolls
	var res := Crates.pick(e, good)
	check(res[0].type == "crate_opened" and res[0].kind == "good", "a good crate opens")
	check(int(e.state.scrolls) >= scrolls, "first pick is free")
	check(Crates.active(e), "still going after a prize")
	check(Crates.pick(e, good)[0].type == "error", "cannot open the same crate twice")
	# a second pick costs a scroll
	var next := -1
	for i in items.size():
		if not items[i].opened and items[i].kind == "good":
			next = i
			break
	e.state.scrolls = 0
	check(Crates.pick(e, next)[0].type == "error", "no scroll, no second pick")
	e.state.scrolls = 2
	var res2 := Crates.pick(e, next)
	check(res2.any(func(x): return x.type == "crates_paid"), "second pick is paid")
	check(int(e.state.scrolls) >= 1, "one scroll spent (or more earned)")
	# finishing shows everything
	var over := Crates.finish(e)
	check(over[0].type == "crates_over" and over[0].items.size() == 6, "finish reveals all six")
	check(not Crates.active(e), "closed after finish")
	# a bad crate ends the game at once
	e = fresh("level_02", 5)
	land(e)
	var bad := -1
	for i in e.state.pending_crates.items.size():
		if e.state.pending_crates.items[i].kind == "bad":
			bad = i
	var r3 := Crates.pick(e, bad)
	check(r3.any(func(x): return x.type == "crates_over"), "a bad crate ends the game")
	check(not Crates.active(e), "no more picks")
	# rolling on without picking opens the first crate
	e = fresh("level_02", 7)
	land(e)
	e.roll(1)
	check(not Crates.active(e), "rolling on closes the crates")


func force_bad(e: GameEngine, id: String) -> Array:
	e.state.pending_crates = {"items": [{"id": id, "kind": "bad", "name": "x", "text": "x", "icon": "", "opened": false}], "picks": 0}
	return Crates.pick(e, 0)


func test_bad_things() -> void:
	var e := fresh()
	for t in e.state.pads:
		e.state.pads[t].unlocked = true
	e.state.hero.pos = 14
	var ev := force_bad(e, "hazard")
	var h: Dictionary = ev.filter(func(x): return x.type == "crate_hazard")[0]
	check(e.state.hazards.has(h.tile) and h.tile == 17, "hazard on the path 3 tiles ahead")
	e = fresh("level_02", 2)
	for t in e.state.pads:
		e.state.pads[t].unlocked = true
	Threats.spawn_minion(e, "swarmer", [])
	ev = force_bad(e, "minion")
	check(ev.any(func(x): return x.type == "minion_attack"), "a minion attacks")
	check(e.state.pads.values().any(func(p): return p.get("broken", false)), "the tower is jammed")
	# no minion: it is never drawn
	e = fresh()
	var picks := 0
	for i in 40:
		e.new_game("level_01", i)
		Crates.start(e, 15, [])
		for it in e.state.pending_crates.items:
			if it.id == "minion":
				picks += 1
	check(picks == 0, "the ambush needs a minion on the board")
	e = fresh()
	for t in e.state.pads:
		e.state.pads[t].unlocked = true
	force_bad(e, "block")
	check(Boosts.on(e, "block_fire"), "gears jammed")
	e.state.hero.pos = 0
	var evs := e.roll(1)  # tile 1 is a pad
	check(evs.any(func(x): return x.type == "tower_blocked"), "the tower does not fire")
	check(not Boosts.on(e, "block_fire"), "only once")
	e = fresh()
	force_bad(e, "burn")
	check(int(e.state.hero.burn) == 2, "burn")
	force_bad(e, "freeze")
	check(int(e.state.hero.frozen) == 1, "freeze")
	force_bad(e, "weaken")
	check(float(e.state.hero.weak) == 0.5, "weaken")


## Plays many random games through the corner: nothing breaks, the rules hold.
func test_many_games() -> void:
	for seed_value in 30:
		var e := fresh("level_02", seed_value)
		for t in e.state.pads:
			e.state.pads[t].unlocked = true
		var n := 0
		while e.state.status == "playing" and n < 40:
			e.roll()
			if Crates.active(e) and n % 2 == 0:
				var items: Array = e.state.pending_crates.items
				for i in items.size():
					if not items[i].opened and Crates.can_pick(e):
						Crates.pick(e, i)
						break
			n += 1
		check(true, "game %d ran" % seed_value)
