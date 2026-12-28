extends SceneTree
## Plays real rolls through the UI on levels with minions and reports any roll that never finishes. (headless is fine)
##   godot --headless --path . -s tests/hang_probe.gd -- 30
func _init() -> void:
	var rolls_per := 30
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		rolls_per = int(a[0])
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.anim_speed = float(a[1]) if a.size() > 1 else 8.0
	var hangs := 0
	for lid in ["level_02", "level_03", "level_04", "east_4", "south_1", "south_3", "west_2"]:
		for rep in 3:
			main._start_level(lid, {})
			main._show_panel("board")
			await create_timer(0.2).timeout
			for r in rolls_per:
				if main.engine.state.status != "playing":
					break
				Bot.spend(main.engine)
				main.refresh()
				main.do_roll()
				var t0 := Time.get_ticks_msec()
				while main.busy and Time.get_ticks_msec() - t0 < 20000:
					await process_frame
				if main.busy:
					hangs += 1
					print("HANG %s rep %d roll %d last_event=%s minions=%s" % [lid, rep, r, main.dbg_event, str(main.minion_nodes.keys())])
					break
	print("hang probe done, hangs: %d" % hangs)
	quit()
