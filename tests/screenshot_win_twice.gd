extends SceneTree
## Two wins in a row (the second popup must look like the first), plus a region clear. Needs a display. -- outdir
func _win(main: Node3D, tag: String, out: String, cards := true) -> void:
	var e = main.engine
	e.state.gold += 300
	e.state.sundust += 5
	e.state.scrolls += 1
	if cards:
		e._note_card("w_water", false)
		e.state.towers["w_water"].cards = 2
	e.state.enemies[0].life = 0
	e.state.status = "won"
	main.busy = true
	await main._play([{"type": "enemy_defeated", "enemy": 0, "sundust": 5}])
	main.busy = false
	main.refresh()
	main._check_end()
	await create_timer(0.6).timeout
	main.kill_button.pressed.emit()
	await create_timer(11.0).timeout
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])
	print(tag, " banner=", main.end_banner.visible, " pos=", main.end_banner.global_position, " size=", main.end_banner.size, " panel=", main.end_panel.global_position, " ", main.end_panel.size, " scale=", main.end_panel.scale, " label=", main.end_label.text)


func _case(main: Node3D, tag: String, out: String, cards: Array, region_clear := false, lose := false) -> void:
	main._start_level(main.level_id, main.last_carry if not main.last_carry.is_empty() else {})
	main._show_panel("board")
	await create_timer(0.8).timeout
	var e = main.engine
	if region_clear:
		for l in main.region_levels(main.level_info(main.level_id).region):
			main.cleared[l.id] = true
	e.state.gold += 300
	e.state.sundust += 5
	e.state.scrolls += 1
	for id in cards:
		e._note_card(id, id == "w_frost")
		e.state.towers[id].cards = 2
	e.state.enemies[0].life = 0
	e.state.status = "lost" if lose else "won"
	if lose:
		main.busy = false
		main._check_end()
	else:
		main.busy = true
		await main._play([{"type": "enemy_defeated", "enemy": 0, "sundust": 5}])
		main.busy = false
		main.refresh()
		main._check_end()
		await create_timer(0.6).timeout
		main.kill_button.pressed.emit()
		await create_timer(11.0).timeout
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])
	print(tag, " banner=", main.end_banner.visible, " bpos=", main.end_banner.global_position, " panel=", main.end_panel.global_position, " ", main.end_panel.size, " label=", main.end_label.text, " dim=", main.end_dim.visible)


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	await _case(main, "c1", out, ["w_water"])
	await _case(main, "c2", out, ["w_water", "w_air", "w_shock", "w_fire", "w_frost", "w_torch", "w_tesla"])
	await _case(main, "c3", out, [], true)
	await _case(main, "c4", out, [], false, true)
	quit()
