extends SceneTree
## Chests and rewards on the real board, plus opening-sequence frames for three chests. Needs a display.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_chests.gd -- /out/dir
var main: Node3D

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	main = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	for pair in [[1, 3], [4, 1], [6, 5], [9, 2], [11, 4], [14, 3]]:
		main.engine.unlock_pad(pair[0], true)
		s.pads[pair[0]].level = pair[1]
	main.refresh()
	for i in 20:
		await process_frame
	# 1. all three chests resting on tiles, and every reward in a row on the sand
	var spots := {"wood": 2, "rare": 4, "gold": 7}
	var chests := {}
	for k in spots:
		var c: Node3D = Models.chest(k)
		c.position = main.tile_pos(spots[k]) + Vector3(0, 0.0, 0)
		main.add_child(c)
		chests[k] = c
	var kinds := ["coins", "energy", "shield", "card", "fire", "gem"]
	for i in kinds.size():
		var rw: Node3D = Models.reward(kinds[i])
		rw.position = Vector3(-2.5 + i * 1.0, 0.1, 0.4)
		rw.scale = Vector3.ONE * 1.5
		rw.rotation_degrees.y = 25
		main.add_child(rw)
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/chest_board.png")
	print("board done")
	# 2. opening frames: wood chest gives coins, rare gives a card, gold gives a gem and coins
	var plan := [["wood", "coins"], ["gold", "gem"]]
	for pl in plan:
		var c: Node3D = chests[pl[0]]
		var lid: Node3D = c.get_meta("lid")
		var inner: MeshInstance3D = c.get_meta("inner")
		var rw: Node3D = Models.reward(pl[1])
		rw.visible = false
		main.add_child(rw)
		var extra: Array = []
		if pl[0] == "gold":
			for i in 7:
				var co: Node3D = Models.reward("coins")
				co.scale = Vector3.ONE * 0.45
				co.visible = false
				main.add_child(co)
				extra.append(co)
		var base: Vector3 = c.position
		var ctr: Vector2 = main.cam.unproject_position(base + Vector3(0, 1.2, 0))
		var n := 10
		for f in n:
			var t := float(f) / float(n - 1)
			c.rotation_degrees.z = sin(t * 80.0) * 2.5 if t < 0.2 else 0.0
			c.rotation_degrees.y = 200.0
			var open := clampf((t - 0.18) / 0.2, 0.0, 1.0)
			lid.rotation_degrees.x = open * 108.0
			inner.visible = open > 0.05
			var rt := clampf((t - 0.3) / 0.5, 0.0, 1.0)
			rw.visible = rt > 0.0 and t < 0.97
			var rise := ease(rt, 0.4)
			rw.position = base + Vector3(0, 0.4 + rise * 1.7, 0)
			var sc := (0.4 + rt * 1.3) * (1.0 - clampf((t - 0.88) / 0.1, 0.0, 1.0))
			rw.scale = Vector3.ONE * sc * 1.5
			rw.rotation_degrees.y = t * 540.0
			for i in extra.size():
				var co: Node3D = extra[i]
				var ang := float(i) / extra.size() * TAU + 0.4
				var ct := clampf((t - 0.34) / 0.5, 0.0, 1.0)
				co.visible = ct > 0.0 and ct < 1.0
				co.position = base + Vector3(cos(ang) * ct * 1.4, 0.45 + sin(ct * PI) * 1.4, sin(ang) * ct * 1.2)
				co.rotation_degrees.x = ct * 720.0
			for i in 3:
				await process_frame
			var img := root.get_viewport().get_texture().get_image()
			var x := int(ctr.x) - 110
			var y := int(ctr.y) - 150
			img.get_region(Rect2i(clampi(x, 0, 540 - 220), clampi(y, 0, 1170 - 260), 220, 260)).save_png("%s/open_%s_%02d.png" % [out, pl[0], f])
		rw.visible = false
		for co in extra:
			co.visible = false
		lid.rotation_degrees.x = 0
		inner.visible = false
		print("opened ", pl[0])
	quit()
