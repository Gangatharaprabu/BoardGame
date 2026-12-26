extends SceneTree
## The hero dressed in every piece of gear, one image per piece. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var eng := GameEngine.new(GameEngine.load_data())
	var vp := SubViewport.new()
	vp.size = Vector2i(300, 420)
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
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(1.4, 1.5, 4.2), Vector3(0, 1.0, 0), Vector3.UP)
	var h: Dictionary = Models.hero()
	var hero: Node3D = h.node
	hero.rotation_degrees.y = 20
	vp.add_child(hero)
	var sets: Array = [[]]
	for g in eng.data.gear.gear:
		sets.append([g.id])
	sets.append(["g_h1", "g_a4", "g_b2", "g_n4"])
	sets.append(["g_h6", "g_a2", "g_b3", "g_n1"])
	var i := 0
	for ids in sets:
		var defs: Array = []
		for id in ids:
			defs.append(eng.gear_def(id))
		HeroGear.dress(hero, defs)
		for f in 5:
			await process_frame
		vp.get_texture().get_image().save_png("%s/hg_%02d.png" % [out, i])
		i += 1
	quit()
