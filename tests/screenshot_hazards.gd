extends SceneTree
## One of each hazard on grey tiles and on a 2X tile, plus one caught mid-landing. Needs a display.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_hazards.gd -- /out/dir
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 1.0
	root.add_child(main)
	for i in 6:
		await process_frame
	main._start_level("level_01", {})
	for i in 10:
		await process_frame
	main._add_hazard_node(1, "shock", "weaken", false, 0)
	main._add_hazard_node(3, "fire", "scorch", false, 0)
	main._add_hazard_node(4, "water", "freeze", false, 0)
	main._add_hazard_node(6, "air", "poison", false, 0)
	main._add_hazard_node(9, "fire", "damage", false, 2)
	main._add_hazard_node(12, "water", "damage", false, 2)
	main._add_hazard_node(13, "shock", "damage", false, 2)
	main._add_hazard_node(2, "air", "damage", false, 2)
	main._add_hazard_node(7, "fire", "rust", false, 0)
	await create_timer(1.6).timeout
	root.get_viewport().get_texture().get_image().save_png(a[0] + "/hz_still.png")
	main._add_hazard_node(11, "water", "freeze", true, 0)
	await create_timer(0.14).timeout
	root.get_viewport().get_texture().get_image().save_png(a[0] + "/hz_pop.png")
	quit()
