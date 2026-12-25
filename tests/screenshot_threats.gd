extends SceneTree
## A region level mid-fight: minions out, a damaged and a broken tower. Needs a display.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_threats.gd -- /out/dir level_id
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 6:
		await process_frame
	main._start_level(a[1], {})
	for i in 4:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	for pair in [[1, 3], [4, 1], [6, 5], [9, 2], [11, 4], [14, 3]]:
		main.engine.unlock_pad(pair[0], true)
		s.pads[pair[0]].level = pair[1]
	for i in 3:
		main.do_roll()
		while main.busy:
			await process_frame
		if s.status != "playing":
			break
	Threats.damage_pad(main.engine, 4, 1, "test", [])
	Threats.damage_pad(main.engine, 6, 9, "test", [])
	s.hero.frozen = 1
	s.hero.burn = 0
	s.hero.pos = 3
	main.hero.position = main.tile_pos(3)
	main.refresh()
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[0] + "/" + a[1] + ".png")
	quit()
