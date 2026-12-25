extends SceneTree
## One image per tower type (4 elements x 2 tiers) at level 4, transparent background.
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	for el in ["water", "air", "shock", "fire"]:
		for tier in [1, 2]:
			var vp := SubViewport.new()
			vp.size = Vector2i(300, 360)
			vp.transparent_bg = true
			vp.msaa_3d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var env := WorldEnvironment.new()
			var e := Environment.new()
			e.background_mode = Environment.BG_CLEAR_COLOR
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color("fff4e0")
			e.ambient_light_energy = 0.75
			e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.environment = e
			vp.add_child(env)
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = Vector3(-50, 35, 0)
			vp.add_child(sun)
			var n: Node3D = Models.weapon(el, 4, tier)
			n.rotation_degrees.y = -30
			vp.add_child(n)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 3.9
			vp.add_child(cam)
			var f := Vector3(0, 1.55, 0)
			cam.look_at_from_position(f + Vector3(2.4, 1.6, 3.4), f, Vector3.UP)
			for i in 6:
				await process_frame
			vp.get_texture().get_image().save_png("%s/t_%s_%d.png" % [out, el, tier])
			vp.queue_free()
	quit()
