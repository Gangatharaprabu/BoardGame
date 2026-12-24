extends SceneTree
## Saves screenshots of the Towers screen (browse, the detail sheet, a locked tower). Needs a display:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_towers.gd -- /path/to/outdir

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 330
	s.towers.w_water.level = 2
	s.towers.w_water.cards = 3
	s.towers.w_fire.cards = 2
	s.towers.w_shock.level = 1
	s.towers.w_shock.cards = 1
	s.towers.w_air.level = 1
	s.towers.w_water2.level = 1
	s.towers.w_water2.cards = 2
	main._show_panel("towers")
	for i in 12:
		await process_frame
	_shot(out + "/towers_browse.png")
	main.tower_screen._open_detail("w_water2")
	for i in 8:
		await process_frame
	_shot(out + "/towers_detail.png")
	main.tower_screen._open_detail("w_fire2")
	for i in 8:
		await process_frame
	_shot(out + "/towers_locked.png")
	quit()


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
