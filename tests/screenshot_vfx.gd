extends SceneTree
## Captures a series of frames while a roll plays out, to look at the effects.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 540x960 -s tests/screenshot_vfx.gd -- /out/dir [roll1] [roll2]
## Unlocks pads on tiles 1 to 4 first, so rolling 3 lands on a weapon.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var rolls: Array = []
	for i in range(1, args.size()):
		rolls.append(int(args[i]))
	if rolls.is_empty():
		rolls = [3]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.engine.state.gold = 1000
	for t in [1, 2, 3, 4]:
		main.press_pad(t)
	var n := 0
	for r in rolls:
		main.do_roll(r)
		var elapsed := 0.0
		while main.busy and elapsed < 9.0:
			await create_timer(0.2).timeout
			elapsed += 0.2
			root.get_viewport().get_texture().get_image().save_png("%s/f%02d.png" % [out, n])
			n += 1
	print("frames ", n)
	quit()
