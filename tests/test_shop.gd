extends SceneTree
## Tests for the store rules.   godot --headless --path . -s tests/test_shop.gd

var passed := 0
var failed := 0


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", name)


func _init() -> void:
	var data := GameEngine.load_data()
	var e := GameEngine.new(data)
	e.new_game("meadow_1" if data.enemies.levels.any(func(l): return l.id == "meadow_1") else data.enemies.levels[0].id, 1)
	var s := Shop.new(data)
	e.state.gold = 0
	e.state.sundust = 0
	e.state.scrolls = 0

	# exchanges need spray and take it
	var r := s.exchange_gold(e, "gold_s")
	check(not r.ok and e.state.gold == 0, "no spray, no gold")
	e.state.sundust = 150
	r = s.exchange_gold(e, "gold_m")
	check(r.ok and e.state.gold == 11000 and e.state.sundust == 50, "100 spray buys 11000 gold")
	r = s.exchange_scrolls(e, "scr_s")
	check(r.ok and e.state.scrolls == 1 and e.state.sundust == 20, "30 spray buys 1 scroll")
	r = s.exchange_scrolls(e, "scr_m")
	check(not r.ok and e.state.scrolls == 1, "not enough spray for 5 scrolls")

	# currency packs
	r = s.buy_currency_pack(e, "sundust", "spray_m")
	check(r.ok and e.state.sundust == 1020, "spray pack adds 1000")
	r = s.buy_currency_pack(e, "scrolls", "scroll_l")
	check(r.ok and e.state.scrolls == 41, "scroll pack adds 40")

	# element pack: gold, spray and cards of that element, and it finds a locked tower
	var before := int(e.state.towers.w_tesla.level)
	var g0: int = e.state.gold
	r = s.buy_pack(e, "pack_shock")
	check(r.ok and e.state.gold == g0 + 3000 and e.state.sundust == 1170, "shock pack grants gold and spray")
	check(int(e.state.towers.w_tesla.level) >= 1 and before == 0 and int(e.state.towers.w_tesla.cards) == 4, "shock pack finds Tesla (1 card finds it, 4 left)")
	check(int(e.state.towers.w_shock.cards) >= 8, "shock pack gives shock cards")

	# starter deal is once only
	r = s.buy_pack(e, "starter")
	check(r.ok, "starter deal bought")
	r = s.buy_pack(e, "starter")
	check(not r.ok and r.error == "Already bought", "starter deal only once")

	# card offers: one per element, rotate by day, pay gold or spray, once a day
	var o1 := s.card_offers(100)
	var o2 := s.card_offers(101)
	check(o1.size() == 4 and o2.size() == 4, "four card offers")
	var changed := false
	for i in 4:
		if o1[i].id != o2[i].id:
			changed = true
	check(changed, "offers change with the day")
	var els := {}
	for o in s.card_offers(100):
		els[o.element] = true
	check(els.size() == 4, "one offer per element")
	var oid: String = s.card_offers(100)[0].id
	e.state.gold = 100
	r = s.buy_offer(e, 100, oid, false)
	check(not r.ok and e.state.gold == 100, "offer needs enough gold")
	e.state.gold = 5000
	var c0: int = e.state.towers[oid].cards
	var lv0: int = e.state.towers[oid].level
	r = s.buy_offer(e, 100, oid, false)
	check(r.ok and e.state.gold < 5000 and int(e.state.towers[oid].cards) == c0 + (5 if lv0 > 0 else 4), "offer paid with gold gives 5 cards")
	r = s.buy_offer(e, 100, oid, true)
	check(not r.ok and r.error == "Sold out today", "offer sold out after buying")
	check(s.card_offers(101)[0].bought == false, "offers reset on a new day")
	var oid2: String = s.card_offers(101)[1].id
	e.state.sundust = 10
	r = s.buy_offer(e, 101, oid2, true)
	check(not r.ok and e.state.sundust == 10, "offer needs enough spray")
	e.state.sundust = 500
	r = s.buy_offer(e, 101, oid2, true)
	check(r.ok and e.state.sundust < 500, "offer paid with spray")

	# bags: totals between min and max, every tower of the element at least once, cost taken
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok_range := true
	var ok_each := true
	for i in 50:
		var counts := s.roll_bag("fire", rng)
		var tot := 0
		for id in counts:
			tot += int(counts[id])
			if int(counts[id]) < 1:
				ok_each = false
		if tot < 12 or tot > 20:
			ok_range = false
		if counts.size() != 3:
			ok_each = false
	check(ok_range, "bag holds 12 to 20 cards")
	check(ok_each, "bag has every fire tower at least once")
	e.state.gold = 4000
	e.state.sundust = 0
	var f0: int = e.state.towers.w_fire.cards
	r = s.open_bag(e, "fire", false, rng)
	check(r.ok and e.state.gold == 0, "bag paid with gold")
	check(int(e.state.towers.w_fire.cards) > f0 or int(e.state.towers.w_fire.level) > 0, "bag adds fire cards")
	r = s.open_bag(e, "fire", false, rng)
	check(not r.ok and e.state.gold == 0, "bag needs gold")
	e.state.sundust = 100
	r = s.open_bag(e, "water", true, rng)
	check(r.ok and e.state.sundust == 0, "bag paid with spray")
	r = s.open_bag(e, "water", true, rng)
	check(not r.ok, "bag needs spray")

	# add_cards_to on a plain dictionary (a saved carry)
	var tw := {"w_x": {"level": 0, "cards": 0}}
	check(Shop.add_cards_to(tw, "w_x", 3) and tw.w_x.level == 1 and tw.w_x.cards == 2, "first card finds the tower")
	check(not Shop.add_cards_to(tw, "w_x", 2) and tw.w_x.cards == 4, "later cards add up")

	print("Shop tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
