extends SceneTree
## The finale: bursts, KILL button, blast, skulls, then the win panel. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var e = main.engine
	Threats_spawn(e, main)
	await create_timer(0.8).timeout
	e.state.gold += 300
	e.state.sundust += 5
	e.state.enemies[0].life = 0
	e.state.status = "won"
	var ev := [{"type": "enemy_defeated", "enemy": 0, "sundust": 5}]
	main.busy = true
	await main._play(ev)
	main.busy = false
	main.refresh()
	main._check_end()
	await create_timer(1.6).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/fin_burst.png" % out)
	print("kill visible: ", main.kill_button.visible)
	main.kill_button.pressed.emit()
	await create_timer(0.5).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/fin_drop.png" % out)
	await create_timer(0.45).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/fin_skull.png" % out)
	await create_timer(0.8).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/fin_skull2.png" % out)
	print("panel before pause: ", main.end_panel.visible)
	await create_timer(4.5).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/fin_win.png" % out)
	print("panel after: ", main.end_panel.visible)
	quit()


func Threats_spawn(e, main) -> void:
	for k in ["swarmer", "biter", "blocker"]:
		var ev := []
		var m = load("res://src/engine/threats.gd").spawn_minion(e, k, ev)
		for x in ev:
			if x.type == "minion_spawned":
				main._spawn_minion_node(x)
