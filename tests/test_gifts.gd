extends SceneTree
## Pass the parcel and the gift inbox. Run:  godot --headless --path . -s tests/test_gifts.gd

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
	test_corner()
	test_pass_and_answer()
	test_inbox()
	test_expiry_and_cap()
	test_carry_over()
	test_many_games()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func land(e: GameEngine) -> Array:
	e.state.hero.pos = int(data.gifts.corner) - 2
	return e.roll(2)


func test_data() -> void:
	var c: Dictionary = data.gifts
	check(GameEngine.tile_kind(int(c.corner)) == "mini_game", "gift corner is a mini game tile")
	check(int(c.corner) != int(data.boosts.corner) and int(c.corner) != int(data.crates.corner), "three different corners")
	check(c.friends.size() >= 3, "at least three friends")
	check((c.keepChance as Array).size() >= int(c.maxPasses) - 1, "a keep chance for every pass but the last")
	var ids := {}
	for f in c.friends:
		check(not ids.has(f.id), "unique friend " + str(f.id))
		ids[f.id] = true


func test_corner() -> void:
	var e := fresh()
	var ev := land(e)
	check(ev.any(func(x): return x.type == "gifts_offer"), "landing offers a parcel")
	check(Gifts.active(e), "a parcel is waiting")
	var prize := int(e.state.gifts.pending.prize)
	var lad: Array = Gifts.ladder(e, prize)
	check(lad.size() == 4 and lad[1] == int(round(prize * 1.5)), "the ladder grows by 50%")
	var gold: int = e.state.gold
	var res := Gifts.keep(e)
	check(res[0].type == "gift_collected" and e.state.gold == gold + prize, "keeping pays the prize")
	check(not Gifts.active(e), "nothing waits after keeping")
	# rolling on without choosing keeps it
	e = fresh("level_01", 2)
	land(e)
	var p2 := int(e.state.gifts.pending.prize)
	var g2: int = e.state.gold
	e.roll(1)
	check(not Gifts.active(e) and e.state.gold >= g2 + p2, "a roll without choosing keeps the parcel")


func test_pass_and_answer() -> void:
	var e := fresh()
	land(e)
	var prize := int(e.state.gifts.pending.prize)
	check(Gifts.pass_to(e, "nobody")[0].type == "error", "unknown friend")
	var mia := Gifts.friend(e, "mia")
	var want := int(round(prize * (1.0 + 0.5 + 0.05 * 2)))
	var res := Gifts.pass_to(e, "mia")
	check(res[0].type == "parcel_sent" and res[0].prize == want, "a level 3 friend adds a bonus")
	check(not Gifts.active(e), "the parcel left")
	check(Gifts.blocked(e, "mia"), "mia now holds your parcel")
	land(e)
	check(Gifts.pass_to(e, "mia")[0].type == "error", "a friend who holds a parcel cannot take another")
	Gifts.keep(e)
	# let time pass until the answer comes: it is either a cut, or a parcel for you, or on to someone else
	var seen_cut := false
	for seed_value in 60:
		var f := fresh("level_01", 100 + seed_value)
		f.state.hero.pos = 3
		land(f)
		var pz := int(f.state.gifts.pending.prize)
		var sent := Gifts.pass_to(f, "jo")
		var value: int = sent[0].prize
		for i in 40:
			f.roll(1)
			if f.state.status != "playing":
				break
		var cuts: Array = f.state.gifts.inbox.filter(func(x): return x.kind == "cut")
		for cut in cuts:
			seen_cut = true
			check(cut.amount == int(round(cut.prize * 0.1)), "a cut is 10% of the final value")
			check(cut.prize >= value, "the final value is at least what was sent")
	check(seen_cut, "somebody kept a parcel and paid a cut")


func test_inbox() -> void:
	var e := fresh()
	var ev := []
	Gifts._add(e, {"kind": "cut", "from": "JO", "color": "ff7a1a", "amount": 56, "prize": 560}, ev)
	Gifts._add(e, {"kind": "thanks", "from": "MIA", "color": "19d3c5", "amount": 20}, ev)
	Gifts._add(e, {"kind": "parcel", "from": "REX", "color": "8a4dff", "prize": 375, "passes": 1, "chain": ["REX"]}, ev)
	check(Gifts.inbox_count(e) == 3, "three gifts in the inbox")
	check(ev.filter(func(x): return x.type == "gift_arrived").size() == 3, "each arrival is announced")
	var gold: int = e.state.gold
	var cut_id := int(e.state.gifts.inbox[0].id)
	var res := Gifts.collect(e, cut_id)
	check(res[0].gold == 56 and e.state.gold == gold + 56 and Gifts.inbox_count(e) == 2, "a cut is collected with one tap")
	check(Gifts.collect(e, cut_id)[0].type == "error", "collected twice")
	var parcel_id := int(e.state.gifts.inbox[1].id)
	check(Gifts.collect(e, parcel_id)[0].type == "error", "a parcel needs a decision, not a collect")
	var kept := Gifts.keep_item(e, parcel_id)
	check(kept[0].gold == 375, "keeping an inbox parcel pays its prize")
	# pass one on: it grows and the chain remembers you
	Gifts._add(e, {"kind": "parcel", "from": "JO", "color": "ff7a1a", "prize": 250, "passes": 1, "chain": ["JO"]}, [])
	var pid := int(e.state.gifts.inbox[e.state.gifts.inbox.size() - 1].id)
	var sent := Gifts.pass_item(e, pid, "jo")
	check(sent[0].type == "parcel_sent" and sent[0].prize == int(round(250 * 1.5)), "passing on grows it")
	check(e.state.gifts.out[e.state.gifts.out.size() - 1].chain == ["JO", "you"], "the chain remembers who passed it")
	# a parcel at the last stop cannot be passed
	Gifts._add(e, {"kind": "parcel", "from": "REX", "color": "8a4dff", "prize": 840, "passes": 3, "chain": ["a", "b", "c"]}, [])
	var last := int(e.state.gifts.inbox[e.state.gifts.inbox.size() - 1].id)
	check(Gifts.pass_item(e, last, "mia")[0].type == "error", "no pass left at the last stop")


func test_expiry_and_cap() -> void:
	var e := fresh()
	e.state.gifts.inbox.clear()
	Gifts._add(e, {"kind": "parcel", "from": "REX", "color": "8a4dff", "prize": 300, "passes": 1, "chain": ["REX"]}, [])
	e.state.gifts.inbox[0].left = 1
	var gold: int = e.state.gold
	var ev := []
	# no random arrivals for this check
	e.data.gifts.spawnChance = 0.0
	Gifts.tick(e, ev)
	check(Gifts.inbox_count(e) == 0 and e.state.gold == gold + 300, "an unopened parcel is kept for you")
	check(ev.any(func(x): return x.type == "gift_expired"), "expiry is announced")
	for i in 12:
		Gifts._add(e, {"kind": "thanks", "from": "MIA", "color": "19d3c5", "amount": 20}, [])
	check(Gifts.inbox_count(e) == int(data.gifts.inboxCap), "the inbox is capped")
	e.data.gifts.spawnChance = 0.12


func test_carry_over() -> void:
	var e := fresh()
	Gifts._add(e, {"kind": "thanks", "from": "MIA", "color": "19d3c5", "amount": 20}, [])
	land(e)
	check(Gifts.active(e), "a parcel is being decided")
	var carry := e.carry_over()
	var f := GameEngine.new(data)
	f.new_game("level_01", 9, carry)
	check(Gifts.inbox_count(f) >= 1, "the inbox carries into the next level")
	check(not Gifts.active(f), "the undecided parcel does not")
	var g := GameEngine.new(data)
	g.new_game("level_01", 9)
	check(Gifts.inbox_count(g) == 0, "a fresh game starts with an empty inbox")


func test_many_games() -> void:
	for seed_value in 25:
		var e := fresh("level_02", seed_value)
		for t in e.state.pads:
			e.state.pads[t].unlocked = true
		var n := 0
		while e.state.status == "playing" and n < 60:
			e.roll()
			if Gifts.active(e):
				if n % 2 == 0:
					Gifts.pass_to(e, ["mia", "jo", "rex"][n % 3])
				else:
					Gifts.keep(e)
			for it in (e.state.gifts.inbox as Array).duplicate():
				if it.kind == "parcel":
					if n % 3 == 0:
						Gifts.pass_item(e, int(it.id), ["mia", "jo", "rex"][n % 3])
					else:
						Gifts.keep_item(e, int(it.id))
				else:
					Gifts.collect(e, int(it.id))
			n += 1
		check(e.state.gold >= 0 and Gifts.inbox_count(e) <= int(data.gifts.inboxCap), "game %d ran" % seed_value)
