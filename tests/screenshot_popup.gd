extends SceneTree
## The "+N picks" popup over a chest at real speed. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main._reward_popup(main.tile_pos(7) + Vector3(0, 2.6, 0), "res://assets/ui/icon_coin.png", "+50", Color("ffd400"))
	await create_timer(0.45).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/popup_a.png")
	await create_timer(0.7).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/popup_b.png")
	quit()
