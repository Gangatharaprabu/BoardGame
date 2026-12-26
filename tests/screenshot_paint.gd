extends SceneTree
## Frames of the paint-style tower shots. Needs a display. -- outdir
var out := ""
func shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/paint_%s.png" % [out, n])
func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 12:
		await process_frame
	var from: Vector3 = main.tile_pos(4) + Vector3(0, 1.0, 0)
	var to: Vector3 = main.tile_pos(12) + Vector3(0, 1.2, 0)
	for w in ["w_fire", "w_water", "w_shock", "w_air", "w_fire2"]:
		var landed := {"v": false}
		main.wfx.shoot(w, from, to, func():
			landed.v = true
			main.wfx.impact(w, to))
		await create_timer(0.3).timeout
		shot(w + "_fly")
		var t := 0.0
		while not landed.v and t < 3.0:
			await process_frame
			t += 0.016
		await create_timer(0.35).timeout
		shot(w + "_hit")
		await create_timer(1.2).timeout
	main.vfx.dust(main.tile_pos(10) + Vector3(0, 0.3, 0), 2.4, Color("b9a78a"), 14)
	main.vfx.ring(main.tile_pos(10) + Vector3(0, 0.2, 0), Color("a89478"), 2.8, 0.6)
	await create_timer(0.4).timeout
	shot("slam")
	quit()
