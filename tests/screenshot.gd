extends SceneTree
## Saves a screenshot of the board. Needs a display (or xvfb-run). Run:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot.gd -- /path/out.png

func _init() -> void:
	var out := "/tmp/shot.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 5:
		await process_frame
	main.engine.state.gold = 400
	for t in [1, 3, 4, 7, 9]:
		main.press_pad(t)
	main.press_pad(3)
	main.do_roll(3)
	while main.busy:
		await process_frame
	main.do_roll(1)
	while main.busy:
		await process_frame
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out)
	quit()
