extends SceneTree
## Renders one icon per piece of gear: the piece on a plain stand-in (head, jacket, hands or boots), transparent background.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/render_gear_icons.gd -- /out/dir
## The outline and resize are done afterwards by tools/outline_icons.py.
const CAM := {"helmet": [Vector3(1.0, 2.2, 3.4), Vector3(0, 1.95, 0), 2.0], "armor": [Vector3(1.3, 1.4, 3.6), Vector3(0, 0.82, 0), 2.0],
	"bracelet": [Vector3(1.7, 0.9, 3.4), Vector3(0.62, 0.52, 0), 0.9], "anklet": [Vector3(1.3, 0.9, 3.4), Vector3(0, 0.38, 0), 1.7]}

func two(mesh: Mesh, offs: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for o in offs:
		var arr := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nv := PackedVector3Array()
		for p in v:
			nv.append(p + (o as Vector3))
		arr[Mesh.ARRAY_VERTEX] = nv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func part(model: Node3D, n: String, mesh: Mesh, col: Color, pos := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	mi.material_override = m
	mi.set_meta("orig_mat", m)
	mi.position = pos
	model.add_child(mi)

func stand_in(slot: String) -> Node3D:
	var model := Node3D.new()
	var skin := Color("e8b48a")
	var dark := Color("2a2a33")
	# the head stays for headgear; for the others it is a tiny hidden stub (the gear code looks for a node named skin)
	# only the objects: no head and no body, just the piece itself (on a plain jacket, hands or boots where the piece is
	# a colour change of that garment). The gear code looks for a node named skin, so a hidden stub stays.
	part(model, "skin", Models.sphere(0.01), skin, Vector3(0, -5.0, 0))
	if slot == "armor":
		part(model, "jacket", Models.box(Vector3(0.84, 0.76, 0.6)), dark, Vector3(0, 0.82, 0))
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.1
		cyl.bottom_radius = 0.09
		cyl.height = 0.6
		part(model, "sleeves", two(cyl, [Vector3(-0.52, 0.0, 0.0), Vector3(0.52, 0.0, 0.0)]), dark, Vector3(0, 0.82, 0))
	if slot == "bracelet":
		part(model, "hands", two(Models.sphere(0.11), [Vector3(-0.66, 0, 0.1), Vector3(0.66, 0, 0.1)]), skin, Vector3(0, 0.5, 0))
	if slot == "anklet":
		part(model, "boots", two(Models.box(Vector3(0.34, 0.24, 0.5)), [Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0)]), dark, Vector3(0, 0.13, 0.04))
	return model

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var eng := GameEngine.new(GameEngine.load_data())
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff4e0")
	e.ambient_light_energy = 0.6
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	for g in eng.data.gear.gear:
		var model := stand_in(g.slot)
		# gear pieces are built for the hero's model, so give the stand-in the same node layout
		var holder := Node3D.new()
		holder.add_child(model)
		vp.add_child(holder)
		HeroGear.dress(holder, [g])
		var cc: Array = CAM[g.slot]
		cam.size = cc[2]
		cam.look_at_from_position(cc[0], cc[1], Vector3.UP)
		for i in 5:
			await process_frame
		vp.get_texture().get_image().save_png("%s/%s.png" % [out, g.id])
		holder.queue_free()
		await process_frame
	quit()
