extends SceneTree
## Saves screenshots of the board and menus. Needs a display (or xvfb-run). Run:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot.gd -- /path/to/outdir

func _init() -> void:
	var out := "/tmp"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	main.engine.state.gold = 600
	for t in [1, 4, 6, 9]:
		main.press_pad(t)
	main.press_pad(4)
	main.engine.state.scroll_tile = 13
	main._sync_scroll(false)
	main.do_roll(4)
	while main.busy:
		await process_frame
	for i in 20:
		await process_frame
	_shot(out + "/board.png")
	main._show_panel("hero")
	for i in 4:
		await process_frame
	_shot(out + "/hero.png")
	main._show_panel("map")
	for i in 4:
		await process_frame
	_shot(out + "/map.png")
	quit()


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
