extends SceneTree
## Renders each element's weapon tower at levels 1, 3 and 5. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(1500, 1000)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("454e49")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff0dc")
	e.ambient_light_energy = 0.5
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var els := ["fire", "water", "shock", "air"]
	for i in 4:
		for j in 3:
			var w: Node3D = Models.weapon(els[i], [1, 3, 5][j], 1)
			w.position = Vector3((i - 1.5) * 2.6, 0, (j - 1) * 2.6)
			w.rotation_degrees.y = 160
			vp.add_child(w)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.4
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 7, 7.5), Vector3(0, 0.8, 0), Vector3.UP)
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png(out + "/towers.png")
	quit()
