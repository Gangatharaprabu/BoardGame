extends SceneTree
## Renders the 3D hero model alone on a transparent background to a PNG (used for UI mockups).
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_hero.gd -- /out/hero.png
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/hero.png"
	var vp := SubViewport.new()
	vp.size = Vector2i(600, 760)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff4e0")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var h: Dictionary = Models.hero()
	var node: Node3D = h.node
	node.rotation_degrees.y = 25
	vp.add_child(node)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.9
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(2.2, 1.9, 4.4), Vector3(0, 1.0, 0), Vector3.UP)
	for i in 8:
		await process_frame
	vp.get_texture().get_image().save_png(out)
	quit()
