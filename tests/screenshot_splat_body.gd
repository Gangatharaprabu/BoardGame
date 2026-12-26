extends SceneTree
## Paint splats dripping down an enemy. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.vfx.body_splats(main.enemy_nodes[0].node, main.vfx.paint_of("water"), 3, 1.0)
	main.vfx.body_splats(main.enemy_nodes[0].node, main.vfx.paint_of("fire"), 2, 1.0)
	await create_timer(0.9).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/body_splat.png")
	quit()
