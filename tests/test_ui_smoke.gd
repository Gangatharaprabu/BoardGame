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
	for level in 3:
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
				main._show_panel("board")
			main.do_roll()
			while main.busy:
				await process_frame
			played += 1
		print("level ", level + 1, " ended: ", main.engine.state.status, " after ", main.engine.state.rolls_used, " rolls")
		if main.engine.state.status == "won" and level < 2:
			main.choose_node(level + 1)
		else:
			main._on_end_pressed()
		await process_frame
	print("UI smoke test done, rolls played: ", played)
	quit()
