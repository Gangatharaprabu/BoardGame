extends SceneTree
## Frames of the four hazard reactions. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 12:
		await process_frame
	main.hero.position = main.tile_pos(3)
	for k in [["damage", "water", 0.7], ["scorch", "fire", 0.6], ["freeze", "water", 0.9], ["weaken", "air", 0.55]]:
		var done := {"v": false}
		(func():
			await main.hazard_fx.play(k[0], k[1], 3, Color("2a8cff"), 0)
			done.v = true).call()
		await create_timer(float(k[2])).timeout
		root.get_viewport().get_texture().get_image().save_png("%s/hz_%s.png" % [out, k[0]])
		var t := 0.0
		while not done.v and t < 6.0:
			await process_frame
			t += 0.016
		await create_timer(0.3).timeout
		print(k[0], " finished: ", done.v, " rot ", main.hero.rotation, " pos ", main.hero.position, " scale ", main.hero.scale)
	quit()
