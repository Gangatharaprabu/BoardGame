extends SceneTree
## Renders sculpted GLB models. -- outdir name [name...]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for nm in args.slice(1):
		var vp := SubViewport.new()
		vp.size = Vector2i(600, 600)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("fff0dc")
		e.ambient_light_energy = 0.45
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.environment = e
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 25, 0)
		sun.light_energy = 0.9
		vp.add_child(sun)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-20, -140, 0)
		fill.light_energy = 0.4
		vp.add_child(fill)
		var scene: Node3D = (load("res://assets/models/%s.glb" % nm) as PackedScene).instantiate()
		for c in scene.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.78
			m.metallic_specular = 0.25
			m.rim_enabled = true
			m.rim = 0.2
			if c.name.begins_with("eye"):
				m.roughness = 0.15
			(c as MeshInstance3D).material_override = m
		vp.add_child(scene)
		scene.rotation_degrees.y = 18
		var box := AABB()
		var first := true
		for c in scene.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (c as MeshInstance3D).get_aabb()
			bb = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(18), 0)), Vector3.ZERO) * bb
			box = bb if first else box.merge(bb)
			first = false
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(box.size.y, box.size.x * 0.9) * 1.1
		vp.add_child(cam)
		var focus := box.get_center()
		cam.look_at_from_position(focus + Vector3(0.0, 0.5, 6.0), focus, Vector3.UP)
		for i in 8:
			await process_frame
		vp.get_texture().get_image().save_png("%s/%s.png" % [args[0], nm])
		vp.queue_free()
	quit()
