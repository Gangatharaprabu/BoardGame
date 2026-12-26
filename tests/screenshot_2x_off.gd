extends SceneTree
## A 2X tile switched off by a hazard. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var t: int = main.engine_multiplier_tiles[0]
	main._add_hazard_node(t, "fire", "damage", true, 0)
	await create_timer(0.8).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/x2_off.png")
	main._remove_hazard(t)
	await create_timer(0.1).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/x2_back.png")
	quit()
