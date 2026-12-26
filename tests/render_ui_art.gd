extends SceneTree
## Renders the 3D portraits and tower cards used in the UI into assets/ui. Needs a display.
func _shoot(path: String, node: Node3D, size: Vector2i, cam_pos: Vector3, look: Vector3, cam_size: float) -> void:
	var vp := SubViewport.new()
	vp.size = size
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
	e.ambient_light_energy = 0.55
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
	vp.add_child(node)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	vp.add_child(cam)
	cam.look_at_from_position(cam_pos, look, Vector3.UP)
	for i in 8:
		await process_frame
	vp.get_texture().get_image().save_png(path)
	vp.queue_free()


func _init() -> void:
	var h: Node3D = Models.toon("res://assets/models/p_hero.glb")
	await _shoot("res://assets/ui/avatar_hero.png", h, Vector2i(172, 168), Vector3(0.3, 2.3, 4.0), Vector3(0, 2.0, 0), 2.0)
	var w: Node3D = Models.toon("res://assets/models/p_warden_fire.glb")
	await _shoot("res://assets/ui/avatar_enemy.png", w, Vector2i(172, 168), Vector3(0.3, 2.3, 4.0), Vector3(0, 2.05, 0), 2.0)
	var els := {"fire": 3, "water": 3, "shock": 3, "air": 3}
	for el in els:
		var t: Node3D = Models.weapon(el, 3, 1)
		t.rotation_degrees.y = 25
		await _shoot("res://assets/ui/towers/tw_%s.png" % el, t, Vector2i(264, 320), Vector3(0, 4.5, -5.5), Vector3(0, 1.05, 0), 2.7)
	var t2: Node3D = Models.weapon("water", 5, 2)
	t2.rotation_degrees.y = 25
	await _shoot("res://assets/ui/towers/tw_water2.png", t2, Vector2i(312, 320), Vector3(0, 4.5, -5.5), Vector3(0, 1.1, 0), 3.0)
	quit()
