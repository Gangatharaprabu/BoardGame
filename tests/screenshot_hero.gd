extends SceneTree
## Saves screenshots of the Hero screen (browse, then the detail sheet). Needs a display:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_hero.gd -- /path/to/outdir

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	main.engine.state.gold = 200
	main.engine.state.scrolls = 3
	main.engine.equip("g_b2")
	main._show_panel("hero")
	for i in 12:
		await process_frame
	_shot(out + "/hero_browse.png")
	main.hero_screen._open_detail("g_b2")
	for i in 8:
		await process_frame
	_shot(out + "/hero_detail.png")
	main.hero_screen._close_detail()
	main.hero_screen.f_slot = "anklet"
	main.hero_screen.f_el = "fire"
	main.hero_screen.refresh()
	for i in 6:
		await process_frame
	_shot(out + "/hero_filter.png")
	quit()


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
