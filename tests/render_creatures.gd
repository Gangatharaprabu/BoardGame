extends SceneTree
## Renders every new minion and boss on a transparent background (for the design page).
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_creatures.gd -- /out/dir
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	for kind in Creatures.KINDS:
		var vp := SubViewport.new()
		vp.size = Vector2i(400, 400)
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
		sun.light_energy = 1.0
		vp.add_child(sun)
		var m: Dictionary = Creatures.build(kind)
		var n: Node3D = m.node
		n.rotation_degrees.y = 25
		vp.add_child(n)
		var big := ["ice_titan", "sand_wurm", "wind_wraith", "iron_colossus"].has(kind)
		var mid: bool = kind.begins_with("rakshasa")
		var hero: bool = kind == "hero"
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 6.0 if big else (4.6 if mid else (2.9 if hero else 2.7))
		vp.add_child(cam)
		var focus := Vector3(0, 1.9 if big else (1.2 if mid else (0.95 if hero else 0.75)), 0)
		cam.look_at_from_position(focus + Vector3(2.6, 2.0, 3.6), focus, Vector3.UP)
		for i in 8:
			await process_frame
		vp.get_texture().get_image().save_png("%s/c_%s.png" % [out, kind])
		vp.queue_free()
	quit()
