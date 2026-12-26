extends SceneTree
## The two floor-stain styles on real tiles. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 12:
		await process_frame
	main.vfx.splat(main.tile_pos(3), Color("ff5418"), 0.6, 9.0)
	main.vfx.splat(main.tile_pos(8), Color("2a8cff"), 0.7, 9.0)
	main.vfx.splat(main.tile_pos(12), Color("ffd400"), 0.5, 9.0)
	main.vfx.splat(main.tile_pos(16), Color("22dccd"), 0.5, 9.0, "puddle")
	main.vfx.paint_burst(main.tile_pos(6) + Vector3(0, 1, 0), Color("ff2d95"), 1.4)
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/splats.png")
	quit()
