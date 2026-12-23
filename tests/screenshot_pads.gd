extends SceneTree
## Shots of all four sides of the board, to check the pad labels. xvfb-run ... -s tests/screenshot_pads.gd -- /out/dir
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 6:
		await process_frame
	for k in 4:
		main.hero.position = main.tile_pos([2, 7, 12, 17][k])
		main.rig.position = main.hero.position * 0.8
		for i in 10:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/side%d.png" % k)
	quit()
