extends SceneTree
## Loads the playable scene and plays full games through the UI code path, to catch script errors.
## Run:  godot --headless --path . -s tests/test_ui_smoke.gd

func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	await process_frame
	await process_frame
	var played := 0
	var run: Array = []
	for l in main.data.enemies.levels:
		if l.region != "lab":
			run.append(l.id)
	for level in run.size():
		if level > 0:
			main._start_level(run[level], main.last_carry)
		var guard := 0
		while main.engine.state.status == "playing" and guard < 60:
			guard += 1
			# spend gold like a player would: tap pads and gear buttons
			for t in GameEngine.pad_tiles():
				main.press_pad(t)
			for slot in ["helmet", "armor", "bracelet", "anklet"]:
				main.press_gear(slot)
			if guard % 7 == 3:
				# open the Towers screen and use it like a player: swap a tower in, upgrade, filter
				main._show_panel("towers")
				var ts: TowerScreen = main.tower_screen
				main.engine.state.towers.w_water2.level = maxi(1, main.engine.state.towers.w_water2.level)
				main.engine.state.towers.w_water.cards += 5
				main.engine.state.gold += 400
				ts.refresh()
				ts._open_detail("w_water2")
				ts._do_equip()
				ts._on_slot_pressed(guard % 4)
				ts._open_detail("w_water")
				ts._do_upgrade()
				ts._set_el("fire")
				ts._set_el("all")
				ts._close_detail()
				var mover: String = main.engine.state.loadout[2]
				ts._begin_drag(ts.slot_cards[2])
				ts._drop(Vector2(-500, -500))
				assert(main.engine.state.loadout[2] == "" and not main.engine.loadout_full())
				main.refresh()
				main._on_roll_pressed()
				ts._begin_drag(ts.grid.get_child(0))
				ts._drop(ts.slot_cards[2].get_global_rect().get_center())
				main.engine.equip_tower(mover, 2)
				assert(main.engine.loadout_full())
				main.refresh()
				main._show_panel("board")
			main.do_roll()
			while main.busy:
				await process_frame
			played += 1
		print("level ", run[level], " ended: ", main.engine.state.status, " after ", main.engine.state.rolls_used, " rolls")
		main._on_end_pressed()
		await process_frame
	# regions open their nodes in order, independently of each other
	main.cleared.clear()
	assert(main.node_open("north_1") and not main.node_open("north_2") and main.node_open("south_1") and not main.node_open("south_3"))
	main.cleared["north_1"] = true
	assert(main.node_open("north_2") and not main.node_open("north_3") and not main.node_open("east_2"))
	# the lair sheets open for every node, with the briefing
	main._show_panel("map")
	for r in ["meadow", "north", "east", "south", "west"]:
		for i in 4:
			main.map_screen.show_lair_sheet(r, i)
			await process_frame
	# the Shop: every tab builds, and a pack, an exchange, a card offer and a bag all go through
	main._show_panel("shop")
	var sh: ShopScreen = main.shop_screen
	main.engine.state.gold = 9000
	main.engine.state.sundust = 400
	sh.rebuild()
	await process_frame
	await process_frame
	for tab in ["exchange", "bags", "packs"]:
		sh.jump(tab)
		await process_frame
	var g0: int = main.engine.state.gold
	sh._buy_pack("pack_fire")
	await process_frame
	assert(main.engine.state.gold == g0 + 3000)
	sh._show_result({"gain": {"gold": 5, "cards": [{"id": "w_fire", "n": 3, "found": true}]}, "spent": {}}, "TEST")
	await process_frame
	var sp0: int = main.engine.state.sundust
	sh._apply(main.shop.exchange_gold(main.engine, "gold_s"), false)
	assert(main.engine.state.sundust == sp0 - 20)
	sh._bag("water", false)
	await process_frame
	assert(main.engine.state.gold < g0 + 3000 + 2000)
	var ps: ProfileScreen = main.profile_screen
	main.profile.level = 4
	TopBar.profile_handler.call()
	await process_frame
	ps.rebuild(true)
	await process_frame
	await process_frame
	assert(ps.visible and ps.tree.get_child_count() == 11)
	main.top_bars[0]._update()
	assert(main.profile.unclaimed_count() == 3)
	var g0b: int = main.engine.state.gold
	ps._collect(4, ps)
	await process_frame
	ps._landed(main.profile.reward_for(4))
	assert(main.engine.state.gold == g0b + 1500 and main.profile.unclaimed_count() == 2)
	ps.edit_name()
	await process_frame
	assert(main.profile.set_name("Ace"))
	ps.rebuild()
	await process_frame
	main._show_panel("board")
	print("UI smoke test done, rolls played: ", played)
	quit()
