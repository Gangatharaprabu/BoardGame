extends SceneTree
## The board with a gig ticket, a tower card and the mystery cases on it. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 10:
		await process_frame
	var t := Models.scroll()
	t.position = main.tile_pos(3) + Vector3(0, 0.1, 0)
	main.add_child(t)
	var c := Models.tower_card("fire")
	c.position = main.tile_pos(8) + Vector3(0, 0.1, 0)
	main.add_child(c)
	main.engine.state.gold = 99999
	main.engine.unlock_pad(1, true)
	main.engine.unlock_pad(9, true)
	main.refresh()
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/board_items.png")
	quit()
