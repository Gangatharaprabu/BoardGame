class_name TowerModels
extends RefCounted
## Towers that read at a glance: the COLOUR is the element, the SHAPE of the head is the role, and a white radar dish
## beside the tower (with the barrel tilted up) means it can hit flyers. The punk flight-case base is the shared one
## from Ancient.tower_body. Every head faces -Z and sets a "muzzle" meta node where shots leave.

const IRON := Color("2c3039")
const STEEL := Color("a6abb8")


static func _v(c: Color, glow := 0.0, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	return Models.vivid(c, glow, rough, metal)


static func build(element: String, role: String, aa: bool, tier := 1, level := 3) -> Node3D:
	var root := Node3D.new()
	var col: Color = Models.ELEMENT_COLORS[element]
	var top: Node3D = Ancient.tower_body(root, element, level, tier)
	# a thick band of the element colour round the flight case, so the colour shows from far away
	Models.add(root, Models.box(Vector3(1.05, 0.12, 0.93), 0.3, 0.03), _v(col, 0.5, 0.45), Vector3(0, 0.36, 0))
	match role:
		"striker": _striker(top, col, aa)
		"sweeper": _sweeper(top, col, aa)
		"sniper": _sniper(top, col, aa)
		"breaker": _breaker(top, col)
		"burner": _burner(top, col)
		"controller": _controller(top, col)
		"stunner": _stunner(top, col)
		"pusher": _pusher(top, col)
	if aa:
		_dish(root)
	if tier >= 2:
		Models.add(root, Models.torus(0.82, 0.9), _v(Color("ffd23f"), 0.3, 0.4), Vector3(0, 0.04, 0))
	if level >= 5:
		var halo := Models.add(top, Models.sphere(0.8), _v(col.lightened(0.3), 1.0, 1.0), Vector3(0, 0.6, 0))
		(halo.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(halo.material_override as StandardMaterial3D).albedo_color.a = 0.14
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("role", role)
	root.set_meta("aa", aa)
	root.set_meta("kind", role)
	root.set_meta("element_col", col)
	return root


static func _muzzle(parent: Node3D, pos: Vector3, root_for_meta: Node3D = null) -> Node3D:
	var mz := Node3D.new()
	mz.position = pos
	parent.add_child(mz)
	return mz


static func _barrel(parent: Node3D, col: Color, r: float, length: float, z0: float) -> void:
	# a barrel lying along -Z starting at z0, with iron bands and a black muzzle brake
	Models.add(parent, Models.cyl(r, r * 1.15, length, 18), _v(col, 0.25, 0.4, 0.2), Vector3(0, 0, z0 - length * 0.5), Vector3(90, 0, 0))
	for k in [0.25, 0.6]:
		Models.add(parent, Models.torus(r * 1.0, r * 1.3), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0, z0 - length * k), Vector3(90, 0, 0))
	Models.add(parent, Models.cyl(r * 1.35, r * 1.35, 0.14, 18), _v(Color("0d0d10"), 0.0, 0.9), Vector3(0, 0, z0 - length), Vector3(90, 0, 0))
	Models.add(parent, Models.box(Vector3(r * 0.5, 0.02, length * 0.8), 0.2, 0.01), _v(Color("ffffff"), 0.0, 0.6), Vector3(0, r * 1.02, z0 - length * 0.5))


static func _striker(h: Node3D, col: Color, aa: bool) -> void:
	Models.add(h, Models.box(Vector3(0.7, 0.24, 0.74), 0.25, 0.05), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.12, 0.05))
	var p := Node3D.new()
	p.position = Vector3(0, 0.42, 0.1)
	p.rotation_degrees.x = 38.0 if aa else 4.0
	h.add_child(p)
	Models.add(p, Models.box(Vector3(0.46, 0.34, 0.5), 0.3, 0.06), _v(col, 0.25, 0.4, 0.2), Vector3(0, 0, 0.05))
	_barrel(p, col, 0.17, 1.0, -0.2)
	h.get_parent().set_meta("muzzle", _muzzle(p, Vector3(0, 0, -1.25)))
	h.get_parent().set_meta("recoil", [p])


static func _sweeper(h: Node3D, col: Color, aa: bool) -> void:
	Models.add(h, Models.cyl(0.46, 0.5, 0.3, 22), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.15, 0))
	Models.add(h, Models.cyl(0.4, 0.4, 0.1, 22), _v(col, 0.3, 0.4, 0.2), Vector3(0, 0.34, 0))
	var first: Node3D = null
	var all: Array = []
	for yaw in [-30.0, 0.0, 30.0]:
		var p := Node3D.new()
		p.position = Vector3(0, 0.5, 0)
		p.rotation_degrees = Vector3(40.0 if aa else 6.0, yaw, 0)
		h.add_child(p)
		Models.add(p, Models.box(Vector3(0.24, 0.22, 0.3), 0.3, 0.04), _v(col, 0.25, 0.4, 0.2), Vector3(0, 0, -0.05))
		_barrel(p, col, 0.1, 0.72, -0.1)
		all.append(p)
		if yaw == 0.0:
			first = p
	h.get_parent().set_meta("muzzle", _muzzle(first, Vector3(0, 0, -0.95)))
	h.get_parent().set_meta("recoil", all)


static func _sniper(h: Node3D, col: Color, aa: bool) -> void:
	Models.add(h, Models.box(Vector3(0.4, 0.3, 0.5), 0.25, 0.05), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.15, 0.05))
	for sx in [-1.0, 1.0]:
		Models.add(h, Models.box(Vector3(0.05, 0.4, 0.05), 0.2, 0.01), _v(IRON), Vector3(sx * 0.2, 0.2, -0.28), Vector3(-18, 0, sx * 10))
	var p := Node3D.new()
	p.position = Vector3(0, 0.4, 0.1)
	p.rotation_degrees.x = 32.0 if aa else 2.0
	h.add_child(p)
	Models.add(p, Models.box(Vector3(0.22, 0.2, 0.5), 0.3, 0.04), _v(col, 0.25, 0.4, 0.2), Vector3(0, 0, 0.05))
	_barrel(p, col, 0.065, 1.55, -0.2)
	Models.add(p, Models.cyl(0.075, 0.075, 0.42, 14), _v(IRON, 0.0, 0.4, 0.3), Vector3(0, 0.2, -0.35), Vector3(90, 0, 0))
	Models.add(p, Models.sphere(0.07), _v(Color("ffffff"), 2.0, 0.2), Vector3(0, 0.2, -0.58))
	h.get_parent().set_meta("muzzle", _muzzle(p, Vector3(0, 0, -1.8)))
	h.get_parent().set_meta("recoil", [p])


static func _breaker(h: Node3D, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		Models.add(h, Models.box(Vector3(0.1, 1.05, 0.1), 0.2, 0.02), _v(IRON, 0.0, 0.5, 0.3), Vector3(sx * 0.4, 0.52, 0))
	Models.add(h, Models.box(Vector3(0.9, 0.1, 0.14), 0.2, 0.02), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 1.05, 0))
	var ram := Node3D.new()
	ram.position = Vector3(0, 0.62, 0)
	h.add_child(ram)
	Models.add(ram, Models.cyl(0.07, 0.07, 0.6, 10), _v(STEEL, 0.0, 0.3, 0.5), Vector3(0, 0.3, 0))
	Models.add(ram, Models.box(Vector3(0.86, 0.34, 0.5), 0.2, 0.05), _v(col, 0.25, 0.4, 0.2), Vector3(0, 0, 0))
	for sx in [-0.28, 0.0, 0.28]:
		Models.add(ram, Models.cone_up(0.1, 0.22), _v(STEEL, 0.0, 0.3, 0.5), Vector3(sx, -0.26, 0), Vector3(180, 0, 0))
	Models.add(ram, Models.box(Vector3(0.7, 0.04, 0.3), 0.2, 0.01), _v(Color("ffffff")), Vector3(0, 0.18, 0))
	Models.loop_prop(ram, "position:y", 0.62, 0.34, 0.7)
	h.get_parent().set_meta("muzzle", _muzzle(ram, Vector3(0, -0.4, 0)))
	h.get_parent().set_meta("ram", ram)


static func _burner(h: Node3D, col: Color) -> void:
	Models.add(h, Models.cyl(0.32, 0.28, 0.5, 16), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.25, 0))
	for y in [0.1, 0.4]:
		Models.add(h, Models.torus(0.28, 0.34), _v(col, 0.3, 0.5), Vector3(0, y, 0), Vector3(90, 0, 0))
	var fl := Models.add(h, Models.cone_up(0.24, 0.62), _v(Color("ff6a12"), 2.2, 0.4), Vector3(0, 0.82, 0))
	Models.add(h, Models.cone_up(0.13, 0.42), _v(Color("ffd23f"), 2.6, 0.4), Vector3(0, 0.76, 0))
	Models.loop_prop(fl, "scale", Vector3(0.9, 0.85, 0.9), Vector3(1.1, 1.2, 1.1), 0.35)
	Models.add(h, Models.cyl(0.06, 0.06, 0.6, 8), _v(STEEL, 0.0, 0.3, 0.5), Vector3(0, 0.5, -0.36), Vector3(80, 0, 0))
	h.get_parent().set_meta("muzzle", _muzzle(h, Vector3(0, 0.6, -0.7)))


static func _controller(h: Node3D, col: Color) -> void:
	Models.add(h, Models.cyl(0.3, 0.3, 0.62, 18), _v(col, 0.5, 0.3), Vector3(0, 0.34, 0.08))
	Models.add(h, Models.sphere(0.3), _v(col.lightened(0.3), 0.6, 0.25), Vector3(0, 0.66, 0.08))
	Models.add(h, Models.torus(0.29, 0.35), _v(IRON), Vector3(0, 0.3, 0.08), Vector3(90, 0, 0))
	var handle := Models.add(h, Models.box(Vector3(0.52, 0.05, 0.05), 0.2), _v(IRON), Vector3(0, 1.02, 0.08))
	Models.add(h, Models.cyl(0.03, 0.03, 0.3, 6), _v(IRON), Vector3(0, 0.9, 0.08))
	Models.loop_prop(handle, "position:y", 0.98, 1.06, 0.6)
	Models.add(h, Models.cyl(0.07, 0.07, 0.6, 10), _v(STEEL, 0.0, 0.3, 0.5), Vector3(0, 0.4, -0.4), Vector3(90, 0, 0))
	Models.add(h, Models.cyl(0.1, 0.1, 0.1, 10), _v(IRON), Vector3(0, 0.4, -0.72), Vector3(90, 0, 0))
	h.get_parent().set_meta("muzzle", _muzzle(h, Vector3(0, 0.4, -0.8)))


static func _stunner(h: Node3D, col: Color) -> void:
	Models.add(h, Models.cyl(0.14, 0.22, 0.22, 12), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.11, 0))
	Models.add(h, Models.cyl(0.08, 0.08, 0.8, 8), _v(Color("3a3a42")), Vector3(0, 0.55, 0))
	for i in 6:
		Models.add(h, Models.torus(0.1 + 0.02 * (5 - i) * 0.5 + 0.02, 0.17 + 0.03 * (5 - i) * 0.5 + 0.02), _v(col, 0.6, 0.35, 0.2), Vector3(0, 0.28 + i * 0.11, 0), Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]:
		Models.add(h, Models.cyl(0.02, 0.02, 0.35, 6), _v(STEEL, 0.0, 0.3, 0.5), Vector3(sx * 0.14, 1.07, 0), Vector3(0, 0, sx * -14))
	var orb := Models.add(h, Models.sphere(0.2), _v(Color("fff2a8"), 2.6, 0.2), Vector3(0, 1.2, 0))
	Models.loop_prop(orb, "scale", Vector3.ONE * 0.9, Vector3.ONE * 1.14, 0.3)
	h.get_parent().set_meta("muzzle", _muzzle(h, Vector3(0, 1.2, -0.1)))


static func _pusher(h: Node3D, col: Color) -> void:
	Models.add(h, Models.box(Vector3(0.18, 0.4, 0.18), 0.2), _v(IRON, 0.0, 0.5, 0.3), Vector3(0, 0.2, 0.05))
	var duct := Node3D.new()
	duct.position = Vector3(0, 0.66, 0)
	duct.rotation_degrees.x = 10.0
	h.add_child(duct)
	Models.add(duct, Models.cyl(0.4, 0.4, 0.5, 22), _v(IRON, 0.0, 0.4, 0.3), Vector3(0, 0, 0), Vector3(90, 0, 0))
	Models.add(duct, Models.torus(0.36, 0.45), _v(col, 0.3, 0.4, 0.2), Vector3(0, 0, -0.27), Vector3(90, 0, 0))
	var blades := Node3D.new()
	blades.position = Vector3(0, 0, -0.1)
	duct.add_child(blades)
	for i in 4:
		Models.add(blades, Models.box(Vector3(0.74, 0.14, 0.03), 0.1), _v(col.lightened(0.2), 0.8, 0.4), Vector3.ZERO, Vector3(0, 0, i * 45))
	Models.add(blades, Models.cyl(0.07, 0.07, 0.1, 10), _v(STEEL, 0.0, 0.3, 0.5), Vector3.ZERO, Vector3(90, 0, 0))
	Models.loop_prop(blades, "rotation_degrees:z", 0.0, 360.0, 0.5)
	h.get_parent().set_meta("muzzle", _muzzle(duct, Vector3(0, 0, -0.55)))


## The radar dish that says "this tower can hit flyers": a white dish on a mast beside the case, with a red light.
static func _dish(root: Node3D) -> void:
	var mast := Node3D.new()
	mast.position = Vector3(-0.72, 0, 0.1)
	root.add_child(mast)
	Models.add(mast, Models.cyl(0.04, 0.05, 1.0, 8), _v(STEEL, 0.0, 0.4, 0.4), Vector3(0, 0.5, 0))
	Models.add(mast, Models.cyl(0.14, 0.18, 0.1, 12), _v(IRON), Vector3(0, 0.05, 0))
	var dish := Node3D.new()
	dish.position = Vector3(0, 1.02, 0)
	dish.rotation_degrees = Vector3(-35, 0, 0)
	mast.add_child(dish)
	Models.add(dish, Models.cyl(0.34, 0.04, 0.14, 20), _v(Color("f4f4f4"), 0.0, 0.4), Vector3(0, 0, 0), Vector3(90, 0, 0))
	Models.add(dish, Models.cyl(0.03, 0.03, 0.34, 6), _v(STEEL), Vector3(0, 0, -0.22), Vector3(90, 0, 0))
	var led := Models.add(dish, Models.sphere(0.05), _v(Color("ff3b3b"), 3.0, 0.3), Vector3(0, 0, -0.4))
	Models.loop_prop(led, "scale", Vector3.ONE * 0.7, Vector3.ONE * 1.3, 0.5)
	Models.loop_prop(dish, "rotation_degrees:y", -50.0, 50.0, 2.2)
