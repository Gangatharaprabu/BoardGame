extends SceneTree
## One picture of every tower: 4 elements (rows) x 5 pad levels (columns).
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_towers.gd -- /out/dir [tier]
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var tier := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 1
	var vp := SubViewport.new()
	vp.size = Vector2i(1000, 900)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("5a9a52")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff4e0")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var els := ["water", "air", "shock", "fire"]
	for r in 4:
		for lv in 5:
			var w: Node3D = Models.weapon(els[r], lv + 1, tier)
			w.position = Vector3((lv - 2) * 2.0, 0, (r - 1.5) * 2.2)
			vp.add_child(w)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.5
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(6, 8, 9), Vector3(0, 1.0, 0), Vector3.UP)
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png("%s/towers_t%d.png" % [out, tier])
	quit()
