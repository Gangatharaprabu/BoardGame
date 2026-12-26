extends SceneTree
## Paint splats running down an enemy, three moments. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.vfx.body_splats(main.enemy_nodes[0].node, main.vfx.paint_of("fire"), 3, 1.0)
	for n in ["a", "b", "c"]:
		await create_timer(0.7).timeout
		root.get_viewport().get_texture().get_image().save_png(out + "/body_splat_" + n + ".png")
	quit()
