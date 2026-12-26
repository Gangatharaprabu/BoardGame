extends SceneTree
## The calm (non-blast) effects at real speed. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var shot := func(name: String):
		root.get_viewport().get_texture().get_image().save_png(out + "/calm_" + name + ".png")
	# a card and a gig ticket flying to the top bar
	main._fly_to_hud(main.tile_pos(7) + Vector3(0, 1.2, 0), "res://assets/ui/icon_card.png", "profile")
	main._fly_to_hud(main.tile_pos(8) + Vector3(0, 1.2, 0), "res://assets/ui/icon_scroll.png", "scroll")
	await create_timer(0.75).timeout
	shot.call("fly")
	await create_timer(0.9).timeout
	# 2X over the hero, a heal, cracks, confetti, paint sweep
	main._twox_on()
	main.vfx.heal_mist(main.tile_pos(6) + Vector3(0, 1.6, 0))
	main.vfx.cracks(main.tile_pos(3), 1.8)
	main.vfx.confetti(main.tile_pos(12) + Vector3(0, 1, 0), 26)
	main.vfx.sparkles(main.tile_pos(12) + Vector3(0, 1.2, 0), Color("ff2d95"), 8, 1.3)
	main.vfx.paint_up(main.tile_pos(16) + Vector3(0, 0.1, 0), Color("ff5418"))
	main.vfx.eq_bars(main.tile_pos(18) + Vector3(0, 1.9, 0), Color("ffe03a"), 1.0)
	await create_timer(0.45).timeout
	shot.call("a")
	await create_timer(0.35).timeout
	shot.call("b")
	await create_timer(0.8).timeout
	shot.call("c")
	main._twox_off("expired")
	await create_timer(0.3).timeout
	shot.call("d")
	quit()
