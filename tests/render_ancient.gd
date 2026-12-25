extends SceneTree
## Renders the detailed models next to the simple ones for comparison.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_ancient.gd -- /out/dir [names...]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var jobs := [
		["hero", func(): return Ancient.hero(), func(): return Creatures.build("hero"), 2.9, 0.95],
		["rakshasa_fire", func(): return Ancient.rakshasa("fire"), func(): return Creatures.build("rakshasa_fire"), 5.0, 1.4],
		["bomber", func(): return Ancient.pot_bomber(), func(): return Creatures.build("bomber"), 2.7, 0.75],
		["tower3", func(): return {"node": Ancient.tower("air", 3), "body": null}, func(): return {"node": Models.weapon("air", 3), "body": null}, 3.9, 1.3],
		["bow", func(): return {"node": Ancient.tower("air", 4), "body": null}, func(): return {"node": Models.weapon("air", 4), "body": null}, 2.4, 2.1],
		["tower1", func(): return {"node": Ancient.tower("air", 1), "body": null}, func(): return {"node": Models.weapon("air", 1), "body": null}, 3.9, 1.3],
		["tower5", func(): return {"node": Ancient.tower("air", 5), "body": null}, func(): return {"node": Models.weapon("air", 5), "body": null}, 3.9, 1.3],
		["naga", func(): return Ancient.sand_naga(), func(): return Creatures.build("sand_wurm"), 6.2, 1.9],
	]
	for j in jobs:
		if args.size() > 1 and not args.slice(1).has(j[0]):
			continue
		for variant in [["a", j[1]], ["o", j[2]]]:
			var vp := SubViewport.new()
			vp.size = Vector2i(420, 420)
			vp.transparent_bg = true
			vp.msaa_3d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var env := WorldEnvironment.new()
			var e := Environment.new()
			e.background_mode = Environment.BG_CLEAR_COLOR
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color("fff4e0")
			e.ambient_light_energy = 0.7
			e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.environment = e
			vp.add_child(env)
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = Vector3(-50, 35, 0)
			sun.light_energy = 1.0
			vp.add_child(sun)
			var m: Dictionary = variant[1].call()
			var n: Node3D = m.node
			n.rotation_degrees.y = 25
			vp.add_child(n)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = j[3]
			vp.add_child(cam)
			var focus := Vector3(0, j[4], 0)
			cam.look_at_from_position(focus + Vector3(2.6, 2.0, 3.6), focus, Vector3.UP)
			for i in 8:
				await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, variant[0], j[0]])
			vp.queue_free()
	quit()
