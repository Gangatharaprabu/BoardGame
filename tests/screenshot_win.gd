extends SceneTree
## The win panel with some rewards, and the fly-out to the top bar. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var e = main.engine
	e.state.gold += 410
	e.state.sundust += 5
	e.state.scrolls += 2
	e._note_card("w_water", false)
	e.state.towers["w_water"].cards = 3
	e._note_card("w_frost", true)
	e.state.towers["w_frost"].level = 1
	e.state.enemies[0].life = 0
	e.state.status = "won"
	main._check_end()
	await create_timer(1.6).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/win_panel.png" % out)
	main._on_end_pressed(false)
	await create_timer(0.9).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/win_fly.png" % out)
	await create_timer(3.0).timeout
	print("panel after: ", main.end_panel.visible, " gold ", main.gold_label.text, " expected ", e.state.gold)
	quit()
