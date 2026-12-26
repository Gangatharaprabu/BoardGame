class_name HeroGear
extends RefCounted
## Shows the equipped gear on the 3D hero: each piece has its own shape, drawn in the element's colour, and glows
## brighter the rarer it is. Headgear replaces the hero's goggles. `dress` can be called again at any time.

const METAL := Color("a9b2c4")
const DARK := Color("22222a")
const WHITE := Color("f2f0e6")
const DRESS := "gear_dress"
const SWAPPED := ["goggles", "goggle_lens", "strap", "mohawk", "jacket", "sleeves", "hands", "boots"]
const SHAPE := {
	"g_h1": "flamecap", "g_h2": "beanie", "g_h3": "helmet", "g_h4": "bandana", "g_h5": "band", "g_h6": "crown",
	"g_a1": "hoodie", "g_a2": "vest", "g_a3": "wind", "g_a4": "storm",
	"g_b1": "wristband", "g_b2": "thunder", "g_b3": "wavewrist", "g_b4": "ember",
	"g_n1": "steeltoe", "g_n2": "hitop", "g_n3": "skate", "g_n4": "lava",
}
const HEAD_SHAPES := ["flamecap", "beanie", "helmet", "bandana", "band", "crown"]


## The definitions of what the hero wears now, and a short text that changes whenever they do.
static func worn(engine: GameEngine) -> Array:
	var out: Array = []
	for slot in engine.state.hero.gear:
		out.append(engine.gear_def(engine.state.hero.gear[slot].id))
	return out


static func dress_if_changed(hero: Node3D, engine: GameEngine) -> void:
	var defs := worn(engine)
	var sig := ""
	for d in defs:
		sig += d.id + ","
	if hero.has_meta("gear_sig") and hero.get_meta("gear_sig") == sig:
		return
	hero.set_meta("gear_sig", sig)
	dress(hero, defs)


## `defs` are the equipped gear definitions from data/gear.json (any number of slots, may be empty).
static func dress(hero: Node3D, defs: Array) -> void:
	var skin := hero.find_child("skin", true, false)
	if skin == null:
		return
	var model := skin.get_parent() as Node3D
	var old := model.get_node_or_null(DRESS)
	if old != null:
		model.remove_child(old)
		old.queue_free()
	for n in SWAPPED:
		var mi := model.find_child(n, true, false) as MeshInstance3D
		if mi == null:
			continue
		if mi.has_meta("orig_mat"):
			mi.material_override = mi.get_meta("orig_mat")
		else:
			mi.set_meta("orig_mat", mi.material_override)
		mi.visible = true
	var root := Node3D.new()
	root.name = DRESS
	model.add_child(root)
	for d in defs:
		var shape: String = SHAPE.get(d.id, "")
		if shape == "":
			continue
		var col: Color = Models.ELEMENT_COLORS.get(d.element, Models.ELEMENT_COLORS.water)
		var k := 0.5 + 0.25 * float(d.rarity)
		if shape in HEAD_SHAPES:
			for n in ["goggles", "goggle_lens", "strap"]:
				_hide(model, n)
		_build(model, root, shape, col, k)


static func _hide(model: Node3D, n: String) -> void:
	var m := model.find_child(n, true, false) as Node3D
	if m != null:
		m.visible = false


static func _tint(model: Node3D, n: String, c: Color, glow := 0.0) -> void:
	var mi := model.find_child(n, true, false) as MeshInstance3D
	if mi == null or not mi.has_meta("orig_mat"):
		return
	var m := (mi.get_meta("orig_mat") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = false
	m.albedo_color = c
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	mi.material_override = m


static func _a(root: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, glow := 0.0) -> MeshInstance3D:
	var mi := Models.add(root, mesh, Models.pv(c, glow, 0.6), pos, rot)
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build(m: Node3D, r: Node3D, shape: String, c: Color, k: float) -> void:
	var d := c.darkened(0.4)
	var l := c.lightened(0.35)
	var S := Models.sphere
	var B := Models.box
	var C := Models.cyl
	var T := Models.torus
	match shape:
		"band":
			_a(r, T.call(0.5, 0.58), c, Vector3(0, 1.8, 0), Vector3.ZERO, Vector3(1.05, 2.0, 1.05), 0.4 * k)
			_a(r, B.call(Vector3(0.18, 0.16, 0.05)), l, Vector3(0, 1.8, 0.6), Vector3.ZERO, Vector3.ONE, 0.6 * k)
		"crown":
			_a(r, T.call(0.46, 0.54), METAL, Vector3(0, 1.98, 0), Vector3.ZERO, Vector3(1.05, 1.8, 1.05))
			for i in 6:
				var a := TAU * i / 6.0
				_a(r, C.call(0.0, 0.06, 0.24, 8), c, Vector3(cos(a) * 0.5, 2.14, sin(a) * 0.5), Vector3.ZERO, Vector3.ONE, 1.0 * k)
			_a(r, S.call(0.07), l, Vector3(0, 2.0, 0.54), Vector3.ZERO, Vector3.ONE, 1.4 * k)
		"beanie":
			_hide(m, "mohawk")
			_a(r, S.call(0.5), c.darkened(0.15), Vector3(0, 1.82, -0.02), Vector3.ZERO, Vector3(1, 0.8, 1))
			_a(r, T.call(0.43, 0.52), d, Vector3(0, 1.72, 0), Vector3.ZERO, Vector3(1, 1.6, 1))
			_a(r, S.call(0.1), l, Vector3(0, 2.2, 0))
		"helmet":
			_hide(m, "mohawk")
			_a(r, S.call(0.52), METAL, Vector3(0, 1.8, -0.02), Vector3.ZERO, Vector3(1, 0.85, 1.02))
			_a(r, B.call(Vector3(0.92, 0.1, 0.1)), c, Vector3(0, 1.74, 0.5), Vector3.ZERO, Vector3.ONE, 0.6 * k)
			_a(r, B.call(Vector3(0.1, 0.5, 0.9)), c, Vector3(0, 2.2, 0), Vector3.ZERO, Vector3.ONE, 0.5 * k)
		"flamecap":
			_hide(m, "mohawk")
			_a(r, S.call(0.48), d, Vector3(0, 1.8, -0.02), Vector3.ZERO, Vector3(1, 0.75, 1))
			for i in 5:
				var h: float = 0.5 + 0.18 * (1.0 - absf(i - 2) / 2.0)
				_a(r, C.call(0.0, 0.1, h, 8), c.lightened(0.1 * (i % 2)), Vector3((i - 2) * 0.13, 2.2 + h * 0.2, -0.05), Vector3(0, 0, (i - 2) * -8), Vector3.ONE, 1.6 * k)
		"bandana":
			_a(r, T.call(0.5, 0.6), c, Vector3(0, 1.8, 0), Vector3.ZERO, Vector3(1.05, 2.6, 1.05))
			# a big knot on the side with two tails, so it reads as a bandana from the front too
			_a(r, S.call(0.15), c.darkened(0.1), Vector3(0.6, 1.8, 0.05))
			_a(r, B.call(Vector3(0.12, 0.42, 0.05)), c, Vector3(0.66, 1.55, 0.1), Vector3(0, 0, -22))
			_a(r, B.call(Vector3(0.12, 0.36, 0.05)), c.darkened(0.2), Vector3(0.56, 1.58, 0.1), Vector3(0, 0, 18))
		"hoodie":
			_tint(m, "jacket", c.darkened(0.3))
			_tint(m, "sleeves", c.darkened(0.3))
			_a(r, S.call(0.3), c.darkened(0.4), Vector3(0, 1.2, -0.28), Vector3.ZERO, Vector3(1.4, 0.8, 0.8))
			_a(r, B.call(Vector3(0.42, 0.2, 0.05)), c.darkened(0.45), Vector3(0, 0.55, 0.31))
			for x in [-0.1, 0.1]:
				_a(r, C.call(0.015, 0.015, 0.3, 6), l, Vector3(x, 1.0, 0.32))
		"vest":
			_tint(m, "jacket", METAL.darkened(0.25))
			_tint(m, "sleeves", Color("d8d2c0"))
			for y in [0.62, 0.76, 0.9, 1.04]:
				_a(r, B.call(Vector3(0.86, 0.045, 0.62)), METAL, Vector3(0, y, 0))
			for x in [-0.2, 0.2]:
				_a(r, B.call(Vector3(0.06, 0.7, 0.64)), c, Vector3(x, 0.82, 0), Vector3.ZERO, Vector3.ONE, 0.5 * k)
		"wind":
			_tint(m, "jacket", c.darkened(0.2))
			_tint(m, "sleeves", c.darkened(0.2))
			_a(r, B.call(Vector3(0.9, 0.04, 0.62)), WHITE, Vector3(0, 0.95, 0))
			for s in [-1.0, 1.0]:
				_a(r, B.call(Vector3(0.05, 0.62, 0.36)), WHITE, Vector3(s * 0.64, 0.82, 0.0), Vector3(0, 0, s * -25))
			_a(r, T.call(0.26, 0.36), c.lightened(0.2), Vector3(0, 1.13, 0), Vector3.ZERO, Vector3(1.3, 0.7, 1.0))
		"storm":
			_tint(m, "jacket", DARK)
			_tint(m, "sleeves", DARK)
			for s in [-1.0, 1.0]:
				_a(r, S.call(0.2), METAL, Vector3(s * 0.5, 1.12, 0), Vector3.ZERO, Vector3(1.2, 0.7, 1.2))
				for i in 3:
					_a(r, C.call(0.0, 0.05, 0.22, 6), c, Vector3(s * (0.42 + i * 0.1), 1.3 - i * 0.04, 0), Vector3(0, 0, s * -(30 + i * 25)), Vector3.ONE, 1.2 * k)
			_a(r, B.call(Vector3(0.12, 0.7, 0.04)), c, Vector3(0.0, 0.82, 0.31), Vector3(0, 0, 10), Vector3.ONE, 1.4 * k)
		"wristband":
			for s in [-1.0, 1.0]:
				_a(r, T.call(0.11, 0.17), c, Vector3(s * 0.55, 0.52, 0.12), Vector3(0, 0, 90 + s * 15), Vector3(1, 1.8, 1), 0.3 * k)
		"thunder":
			_tint(m, "hands", DARK)
			for s in [-1.0, 1.0]:
				_a(r, B.call(Vector3(0.26, 0.28, 0.3)), DARK, Vector3(s * 0.66, 0.5, 0.14))
				_a(r, B.call(Vector3(0.05, 0.3, 0.1)), c, Vector3(s * 0.66, 0.5, 0.3), Vector3(0, 0, 20), Vector3.ONE, 1.6 * k)
		"wavewrist":
			for s in [-1.0, 1.0]:
				for i in 3:
					_a(r, T.call(0.11, 0.15), c.lightened(0.1 * i), Vector3(s * (0.52 + i * 0.045), 0.52, 0.12), Vector3(0, 0, 90), Vector3(1, 1.3, 1), 0.4 * k)
		"ember":
			_tint(m, "hands", d)
			for s in [-1.0, 1.0]:
				_a(r, B.call(Vector3(0.26, 0.26, 0.3)), d, Vector3(s * 0.66, 0.5, 0.14))
				for i in 3:
					_a(r, C.call(0.0, 0.05, 0.24, 6), c, Vector3(s * (0.6 + i * 0.06), 0.7, 0.14), Vector3(0, 0, s * -(i * 20)), Vector3.ONE, 1.8 * k)
		"steeltoe":
			for s in [-1.0, 1.0]:
				_a(r, S.call(0.2), METAL, Vector3(s * 0.2, 0.15, 0.2), Vector3.ZERO, Vector3(1, 0.75, 1.2))
				_a(r, B.call(Vector3(0.34, 0.06, 0.32)), c, Vector3(s * 0.2, 0.26, 0.0), Vector3.ZERO, Vector3.ONE, 0.5 * k)
		"hitop":
			for s in [-1.0, 1.0]:
				_a(r, C.call(0.2, 0.22, 0.4, 14), c.darkened(0.1), Vector3(s * 0.2, 0.42, -0.02))
				_a(r, B.call(Vector3(0.05, 0.36, 0.04)), WHITE, Vector3(s * 0.2, 0.42, 0.2))
				_a(r, T.call(0.18, 0.24), WHITE, Vector3(s * 0.2, 0.62, -0.02), Vector3.ZERO, Vector3(1, 0.8, 1))
		"skate":
			for s in [-1.0, 1.0]:
				_a(r, B.call(Vector3(0.38, 0.1, 0.6)), WHITE, Vector3(s * 0.2, 0.06, 0.04))
				_a(r, B.call(Vector3(0.34, 0.24, 0.24)), c, Vector3(s * 0.2, 0.22, 0.16))
				_a(r, B.call(Vector3(0.3, 0.08, 0.1)), Color("0e0e12"), Vector3(s * 0.2, 0.36, 0.05))
		"lava":
			for s in [-1.0, 1.0]:
				_a(r, C.call(0.22, 0.24, 0.34, 12), d, Vector3(s * 0.2, 0.4, -0.02))
				for i in 4:
					_a(r, C.call(0.0, 0.05, 0.22, 6), c, Vector3(s * 0.2 + (i - 1.5) * 0.08, 0.64, -0.02), Vector3.ZERO, Vector3.ONE, 1.8 * k)
				_a(r, B.call(Vector3(0.42, 0.07, 0.62)), c, Vector3(s * 0.2, 0.03, 0.05), Vector3.ZERO, Vector3.ONE, 1.6 * k)
