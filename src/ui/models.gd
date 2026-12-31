class_name Models
extends RefCounted
## Procedural low-poly 3D objects built from primitives, so the game has real 3D
## things to look at before any artist-made models exist. Each builder returns a
## Node3D (or a Dictionary with a "node" and a "body" mesh that can flash when hit).
## Swap these for imported .glb models later without touching the game rules.

const ELEMENT_COLORS := {
	"water": Color("1f6bff"), "air": Color("14c4bb"),
	"shock": Color("ffb800"), "fire": Color("ff4a12"),
}


## Colours of an element's splash on the board. The board is dark, so every splash is bright. For damage
## splashes the shade tells how hard it hits (index = tier): stronger tiers get more vivid, never darker.
const HAZARD_SHADES := {
	"water": [Color("7cc4ff"), Color("4aa8ff"), Color("2a8cff")],
	"fire": [Color("ffa060"), Color("ff7a32"), Color("ff5418")],
	"shock": [Color("fff07a"), Color("ffe03a"), Color("ffcc00")],
	"air": [Color("9af2ea"), Color("5ee8dc"), Color("22dccd")],
}
const WEAKEN_COLOR := Color("c58cff")
const KIND_COLORS := {"freeze": Color("8fe6ff"), "scorch": Color("ffc21a"), "poison": Color("86ff4a"), "rust": Color("ff9a52")}


static func hazard_color(element: String, kind: String, tier: int) -> Color:
	if kind == "weaken":
		return WEAKEN_COLOR
	if KIND_COLORS.has(kind):
		return KIND_COLORS[kind]
	var shades: Array = HAZARD_SHADES.get(element, HAZARD_SHADES.water)
	return shades[clampi(tier, 0, shades.size() - 1)]


# ------------------------------------------------------------------ small helpers

## Every material colour goes through this, so the whole world can be made calmer in one place.
const SATURATION := 0.92


static func soft(c: Color, k := SATURATION) -> Color:
	var o := c
	o.s *= k
	return o



static func mat(c: Color, glow := 0.0, rough := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = soft(c)
	m.roughness = rough
	m.metallic_specular = 0.15
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = soft(c)
		m.emission_energy_multiplier = glow
	return m


static func unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = soft(c)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func add(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static var _rbox_cache := {}


## A box with soft, rounded edges and corners and smooth shading. `rounding` is the radius as a fraction of the
## thinnest side, capped so big slabs do not get blobby.
static func box(size: Vector3, rounding := 0.45, max_radius := 0.18) -> ArrayMesh:
	var r := minf(minf(size.x, minf(size.y, size.z)) * rounding, max_radius)
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.5 - 0.001)
	var key := "%.3f_%.3f_%.3f_%.3f" % [size.x, size.y, size.z, r]
	if _rbox_cache.has(key):
		return _rbox_cache[key]
	var h := size / 2.0
	var inner := h - Vector3(r, r, r)
	# grid coordinates along one axis: the flat middle plus a few steps through each rounded end
	var steps := 4
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],       # normal +X: u=Y, v=Z  (u x v = +X)
		[Vector3.LEFT, Vector3.BACK, Vector3.UP],        # -X
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT],       # +Y
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],     # -Y
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP],       # +Z
		[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],    # -Z
	]
	for f in faces:
		var n: Vector3 = f[0]
		var ua: Vector3 = f[1]
		var va: Vector3 = f[2]
		var uh: float = absf(ua.dot(h))
		var vh: float = absf(va.dot(h))
		var ui: float = absf(ua.dot(inner))
		var vi: float = absf(va.dot(inner))
		var us := _grid(uh, ui, steps)
		var vs := _grid(vh, vi, steps)
		var base := verts.size()
		for vv in vs:
			for uu in us:
				var p: Vector3 = n * absf(n.dot(h)) + ua * uu + va * vv
				var q := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var d := p - q
				var nn := d.normalized() if d.length() > 0.00001 else n
				verts.append(q + nn * r)
				norms.append(nn)
				uvs.append(Vector2((uu + uh) / (2.0 * uh), (vv + vh) / (2.0 * vh)))
		var w := us.size()
		for j in vs.size() - 1:
			for i in w - 1:
				var a := base + j * w + i
				var b := a + 1
				var c := a + w
				var d2 := c + 1
				idx.append_array([a, c, b, b, c, d2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rbox_cache[key] = mesh
	return mesh


## Sample positions from -half to +half: dense through the rounded ends, sparse across the flat middle.
static func _grid(half: float, inner: float, steps: int) -> Array:
	var out: Array = []
	for i in steps + 1:
		out.append(-half + (half - inner) * float(i) / steps)
	for i in range(steps + 1):
		out.append(inner + (half - inner) * float(i) / steps)
	return out


static func cyl(r_top: float, r_bottom: float, h: float, sides := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 10
	return t


## A gold coin embossed flat on a tile.
static func coin(radius := 0.34) -> Node3D:
	# a guitar pick: a yellow rounded triangle with a dark rim, lying flat
	var root := Node3D.new()
	add(root, cyl(radius * 1.25, radius * 1.25, 0.03, 3), mat(Color("0e0e12"), 0.0, 0.8), Vector3(0, 0.015, 0), Vector3(0, 60, 0))
	add(root, cyl(radius * 1.05, radius * 1.05, 0.06, 3), mat(Color("ffd400"), 0.3, 0.4), Vector3(0, 0.05, 0), Vector3(0, 60, 0))
	add(root, cyl(radius * 0.55, radius * 0.55, 0.03, 3), mat(Color("ffe866"), 0.3, 0.35), Vector3(0, 0.085, 0), Vector3(0, 60, 0))
	return root


static var _shadow_tex: GradientTexture2D


## A soft round falloff (white in the middle, clear at the edge): shadows and dust puffs use it.
static func soft_tex() -> GradientTexture2D:
	if _shadow_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_shadow_tex = GradientTexture2D.new()
		_shadow_tex.gradient = g
		_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_shadow_tex.fill_to = Vector2(1.0, 0.5)
		_shadow_tex.width = 64
		_shadow_tex.height = 64
	return _shadow_tex


## A soft dark blob under an object so it sits on the ground instead of floating. It fades out to nothing at the edge.
static func shadow(radius: float, strength := 0.35, y := 0.03) -> MeshInstance3D:
	var tex := soft_tex()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(0.0, 0.0, 0.02, minf(1.0, strength * 1.3))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_receive_shadows = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 5  # draw after the sand patch and tile emblems, which are transparent too
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A tile with a darker base and a lighter, slightly inset top: reads as a chunky bevelled block.
static func tile_block(parent: Node3D, size: float, color: Color, pos: Vector3) -> MeshInstance3D:
	var base := add(parent, box(Vector3(size, 0.3, size)), mat(color.darkened(0.4), 0.0, 0.8), pos)
	add(base, box(Vector3(size - 0.14, 0.1, size - 0.14)), mat(color.darkened(0.08), 0.0, 0.7), Vector3(0, 0.12, 0))
	return base


## A fluffy cloud made of a few spheres.
static func cloud(size := 1.0) -> Node3D:
	var root := Node3D.new()
	var white := mat(Color("7396ad"), 0.0, 1.0)  # a lighter shade of the sky, so clouds stand out gently
	for p in [Vector3(0, 0, 0), Vector3(0.9, -0.1, 0.1), Vector3(-0.9, -0.1, -0.1), Vector3(0.4, 0.25, 0), Vector3(-0.4, 0.2, 0.1)]:
		var b := add(root, sphere(0.7), white, p)
		b.scale = Vector3(1.0, 0.7, 1.0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.scale = Vector3.ONE * size
	return root


## Run `build` once the node is in the scene tree, so tweens can be created safely.
static func _when_ready(node: Node, build: Callable) -> void:
	if node.is_inside_tree():
		build.call()
	else:
		node.tree_entered.connect(build, CONNECT_ONE_SHOT)


static func loop_prop(node: Node3D, prop: String, a: Variant, b: Variant, seconds: float, delay := 0.0) -> void:
	_when_ready(node, func():
		var tw := node.create_tween().set_loops()
		if delay > 0.0:
			tw.tween_interval(delay)
		tw.tween_property(node, prop, b, seconds).from(a).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(node, prop, a, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))


static func spin(node: Node3D, seconds: float, axis := Vector3.UP) -> void:
	_when_ready(node, func():
		var tw := node.create_tween().set_loops()
		tw.tween_property(node, "rotation_degrees", axis * 360.0, seconds).from(Vector3.ZERO))


static func flicker(light: Light3D, low: float, high: float) -> void:
	_when_ready(light, func():
		var tw := light.create_tween().set_loops()
		tw.tween_property(light, "light_energy", high, 0.13)
		tw.tween_property(light, "light_energy", low, 0.17)
		tw.tween_property(light, "light_energy", high * 0.9, 0.11)
		tw.tween_property(light, "light_energy", low * 1.1, 0.19))


# ------------------------------------------------------------------ the hero

## Sculpted chibi models (assets/models/*.glb). Every part is one flat colour, painted into the mesh, and gets
## a soft matte material here. Returns a node whose children are the parts; the first MeshInstance3D named
## `main` is used for the hit flash and all parts flash with it.
static var _glb_cache := {}


static func toon(path: String) -> Node3D:
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path)
	var node: Node3D = (_glb_cache[path] as PackedScene).instantiate()
	var parts: Array = []
	for c in node.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(0.88, 0.88, 0.88)
		m.roughness = 0.78
		m.metallic_specular = 0.25
		m.rim_enabled = true
		m.rim = 0.2
		if mi.name.begins_with("flame"):
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif mi.name.begins_with("eyes"):
			m.roughness = 0.4
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parts.append(mi)
	for c in parts:
		(c as MeshInstance3D).set_meta("flash_all", parts)
	node.set_meta("parts", parts)
	return node


static func _first_mesh(node: Node3D) -> MeshInstance3D:
	var p := _part(node, "skin")
	if p != null:
		return p
	var all := node.find_children("*", "MeshInstance3D", true, false)
	return all[0] as MeshInstance3D if not all.is_empty() else null


static func _part(node: Node3D, part_name: String) -> MeshInstance3D:
	return node.find_child(part_name, true, false) as MeshInstance3D


static func hero() -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var model := toon("res://assets/models/p_hero.glb")
	model.scale = Vector3.ONE * 0.8
	rig.add_child(model)
	# the shawl-cape sways from its top edge
	var cape := _part(model, "cape")
	if cape != null:
		var pivot := Node3D.new()
		pivot.name = "cape"
		pivot.position = Vector3(0, 1.1, -0.4)
		model.add_child(pivot)
		cape.reparent(pivot, false)
		cape.position = -pivot.position
		loop_prop(pivot, "rotation_degrees:x", 4.0, 14.0, 0.9)
	loop_prop(rig, "position:y", 0.0, 0.07, 0.6)
	loop_prop(rig, "scale", Vector3.ONE, Vector3(1.02, 0.98, 1.02), 0.6)
	root.add_child(shadow(0.5, 1.0, 0.125))
	return {"node": root, "body": _part(model, "skin")}


# ------------------------------------------------------------------ enemies

## Bosses have their own sculpt: id -> [file, scale]
const BOSS_MODELS := {"d_north": ["p_warden_north", 1.2], "d_east": ["p_warden_east", 1.2], "d_south": ["p_warden_south", 1.15], "d_west": ["p_warden_west", 1.2], "e_ice_titan": ["p_warden_north", 1.35], "e_sand_naga": ["p_warden_east", 1.3], "e_vetala": ["p_warden_south", 1.25], "e_lohasura": ["p_warden_west", 1.45]}
const MINION_MODELS := {"swarmer": ["p_cadet", 0.62], "biter": ["p_brute", 0.62], "blocker": ["p_barricade", 0.62], "bomber": ["p_bomber", 0.62],
	"healer": ["p_medic", 0.62], "shielder": ["p_shield", 0.66], "flyer": ["p_drone", 0.62]}


static func minion(kind: String) -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var spec: Array = MINION_MODELS.get(kind, MINION_MODELS.swarmer)
	var model := toon("res://assets/models/%s.glb" % spec[0])
	model.scale = Vector3.ONE * float(spec[1])
	rig.add_child(model)
	root.add_child(shadow(0.5, 1.0, 0.125))
	loop_prop(rig, "position:y", 0.0, 0.1, 0.9)
	return {"node": root, "body": _first_mesh(model)}


static func enemy(element: String, id := "", stage_scale := 1.0) -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var col: Color = ELEMENT_COLORS.get(element, ELEMENT_COLORS.water)
	var boss: Array = BOSS_MODELS.get(id, [])
	var model := toon("res://assets/models/%s.glb" % (boss[0] if not boss.is_empty() else "p_warden_" + (element if element != "air" else "water")))
	model.scale = Vector3.ONE * (float(boss[1]) if not boss.is_empty() else 1.17) * stage_scale
	rig.add_child(model)
	if not boss.is_empty():
		root.add_child(shadow(0.85, 1.0, 0.125))
		loop_prop(rig, "position:y", 0.0, 0.18, 1.1)
		return {"node": root, "body": _first_mesh(model), "rig": rig}
	root.add_child(shadow(0.85, 1.0, 0.125))
	loop_prop(rig, "position:y", 0.0, 0.18, 1.1)
	loop_prop(rig, "scale", Vector3.ONE, Vector3(1.04, 0.96, 1.04), 0.8)
	return {"node": root, "body": _part(model, "skin"), "rig": rig}


# ------------------------------------------------------------------ weapons

# ------------------------------------------------------------------ painted textures

static var _tex_cache := {}


## A material that uses one of the small procedural textures below.
static func tex_mat(kind: String, uv := Vector2.ONE, tint := Color.WHITE) -> StandardMaterial3D:
	if not _tex_cache.has(kind):
		_tex_cache[kind] = _make_texture(kind)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex_cache[kind]
	m.albedo_color = tint
	m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	m.roughness = 0.9
	m.metallic_specular = 0.1
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


static func _make_texture(kind: String) -> ImageTexture:
	const N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = 3
	nz.frequency = 0.07
	var fine := FastNoiseLite.new()
	fine.seed = 8
	fine.frequency = 0.35
	for y in N:
		for x in N:
			var n1 := nz.get_noise_2d(x, y)
			var n2 := fine.get_noise_2d(x, y)
			var c := Color.WHITE
			match kind:
				"stone":  # grey-blue blocks with dark mortar joints, laid in staggered rows
					var row := y / 32
					var xo := (x + (16 if row % 2 == 1 else 0)) % 32
					var yo := y % 32
					c = Color("8d99a8").lightened(0.10 * n1 + 0.06 * n2)
					if xo < 2 or yo < 2:
						c = Color("57616f")
					elif xo < 4 or yo < 4:
						c = c.lightened(0.12)  # lit top-left bevel of each block
				"wood":  # warm vertical planks with grain
					var plank := x / 32
					var px := x % 32
					c = Color("8a5a34").lightened(0.10 * nz.get_noise_2d(x * 0.15, y * 1.5 + plank * 40.0) + 0.05 * n2)
					if px < 2:
						c = Color("5e3b20")
				"shingle":  # rows of overlapping teal scales, like the roofs in the reference
					var sw := 24
					var rowh := 12
					var r := y / rowh
					var xx := (x + (sw / 2 if r % 2 == 1 else 0)) % sw
					var yy := y % rowh
					var d := Vector2(xx - sw / 2.0, yy - 2.0).length()
					c = Color("2f7478").lightened(0.06 * n1 + 0.04 * n2)
					if d > sw * 0.5 - 1.0 and yy > 3:
						c = Color("173d44")
					elif yy < 3:
						c = c.lightened(0.14)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The shared platform under every weapon: stone blocks, a plank deck, gold caps, a blue pennant and a tiny
## teal-roofed crate, after the fortress look in the style reference.
static func _weapon_base(root: Node3D) -> void:
	var stone := tex_mat("stone", Vector2(2.0, 1.0))
	var wood := tex_mat("wood", Vector2(1.5, 1.0))
	var gold := mat(Color("e6b23a"), 0.0, 0.35)
	add(root, box(Vector3(1.12, 0.26, 1.12)), stone, Vector3(0, 0.13, 0))
	add(root, box(Vector3(0.92, 0.06, 0.92)), wood, Vector3(0, 0.29, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add(root, box(Vector3(0.14, 0.1, 0.14)), stone, Vector3(sx * 0.52, 0.31, sz * 0.52))
			add(root, box(Vector3(0.1, 0.04, 0.1)), gold, Vector3(sx * 0.52, 0.38, sz * 0.52))
	# a blue pennant on a short post
	add(root, cyl(0.025, 0.03, 0.8, 6), wood, Vector3(-0.46, 0.7, -0.46))
	var flag := add(root, box(Vector3(0.34, 0.16, 0.02)), mat(Color("2e62b0"), 0.0, 0.8), Vector3(-0.3, 1.0, -0.46))
	loop_prop(flag, "rotation_degrees:y", -14.0, 14.0, 1.3)
	# a little crate with a teal shingle roof
	add(root, box(Vector3(0.24, 0.2, 0.24)), wood, Vector3(0.4, 0.42, 0.4))
	var roof := tex_mat("shingle", Vector2(1.0, 1.0))
	for side in [-1, 1]:
		add(root, box(Vector3(0.3, 0.04, 0.17)), roof, Vector3(0.4, 0.58, 0.4 + side * 0.07), Vector3(side * -28, 0, 0))


## Round tower materials by pad level. Level 1 is plain wood, then a stone base, stone, stone with metal bands,
## and at level 5 metal with gold trim and a glowing element orb. Vivid colours (not run through soft()).
const TOWER_PLAN := [
	{"base": "wood", "shaft": "wood", "deck": "wood", "bands": false, "gold": false},
	{"base": "stone", "shaft": "wood", "deck": "wood", "bands": false, "gold": false},
	{"base": "stone", "shaft": "stone", "deck": "stone", "bands": false, "gold": false},
	{"base": "metal", "shaft": "stone", "deck": "metal", "bands": true, "gold": false},
	{"base": "metal", "shaft": "metal", "deck": "gold", "bands": false, "gold": true},
]
const TOWER_COLORS := {
	"wood": Color("8f4a1c"), "stone": Color("7d8fb8"), "metal": Color("3f7be0"), "gold": Color("ffb800"),
	"wood_dark": Color("55290c"), "stone_dark": Color("4d5d86"), "metal_dark": Color("23488f"),
}


static func vivid(c: Color, glow := 0.0, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func _tower_mat(kind: String, dark := false) -> StandardMaterial3D:
	match kind:
		"wood": return vivid(TOWER_COLORS.wood_dark if dark else TOWER_COLORS.wood, 0.0, 0.85)
		"stone": return vivid(TOWER_COLORS.stone_dark if dark else TOWER_COLORS.stone, 0.0, 0.9)
		"metal": return vivid(TOWER_COLORS.metal_dark if dark else TOWER_COLORS.metal, 0.0, 0.35, 0.3)
		_: return vivid(TOWER_COLORS.gold, 0.25, 0.3, 0.4)


## Builds the round tower under a weapon and returns the height of its deck.
static func _tower_body(root: Node3D, level: int, col: Color) -> float:
	var plan: Dictionary = TOWER_PLAN[clampi(level, 1, 5) - 1]
	add(root, cyl(0.5, 0.56, 0.3, 24), _tower_mat(plan.base), Vector3(0, 0.15, 0))
	add(root, cyl(0.38, 0.44, 0.95, 24), _tower_mat(plan.shaft), Vector3(0, 0.775, 0))
	# planks or brick courses read as thin dark rings
	var ring_mat := _tower_mat(plan.shaft, true)
	for y in [0.55, 0.85, 1.15]:
		add(root, torus(0.38, 0.41), ring_mat, Vector3(0, y, 0))
	if plan.bands:
		for y in [0.5, 1.1]:
			add(root, torus(0.4, 0.48), _tower_mat("metal"), Vector3(0, y, 0))
	var deck_y := 1.32
	# medieval details on the front (-Z): an arched door and, on stone towers, an arrow slit
	if level >= 2:
		add(root, box(Vector3(0.2, 0.3, 0.08), 0.2), vivid(Color("3a2008"), 0.0, 0.9), Vector3(0, 0.45, -0.49))
		add(root, cyl(0.1, 0.1, 0.08, 10), vivid(Color("3a2008"), 0.0, 0.9), Vector3(0, 0.6, -0.49), Vector3(90, 0, 0))
	if level >= 3:
		add(root, box(Vector3(0.05, 0.22, 0.06), 0.1), vivid(Color("10141c")), Vector3(0, 0.98, -0.4))
		add(root, box(Vector3(0.14, 0.04, 0.06), 0.1), vivid(Color("10141c")), Vector3(0, 1.0, -0.4))
		# a timber gallery under the battlements
		add(root, cyl(0.6, 0.5, 0.16, 24), vivid(Color("55290c"), 0.0, 0.9), Vector3(0, deck_y - 0.12, 0))
	if level >= 4:
		add(root, cyl(0.02, 0.02, 0.3, 6), vivid(Color("3a2008")), Vector3(0.43, 0.75, 0))
		var torch := add(root, sphere(0.07), vivid(Color("ff8a1a"), 2.0, 0.3), Vector3(0.43, 0.93, 0))
		var tl := OmniLight3D.new()
		tl.light_color = Color("ff8a2a")
		tl.omni_range = 2.2
		tl.light_energy = 1.0
		tl.position = Vector3(0.43, 1.0, 0)
		root.add_child(tl)
		flicker(tl, 0.6, 1.4)
		loop_prop(torch, "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.25, 0.2)
	# a banner in the element's colour on a pole at the back
	add(root, cyl(0.015, 0.015, 0.85, 6), vivid(Color("3a2008")), Vector3(-0.36, deck_y + 0.5, 0.36))
	var flag := add(root, box(Vector3(0.3, 0.2, 0.015), 0.05), vivid(col, 0.2, 0.7), Vector3(-0.2, deck_y + 0.78, 0.36))
	loop_prop(flag, "rotation_degrees:y", -14.0, 14.0, 1.1)
	add(root, cyl(0.5, 0.46, 0.18, 24), _tower_mat(plan.deck), Vector3(0, deck_y, 0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var m := add(root, box(Vector3(0.16, 0.2, 0.12)), _tower_mat(plan.deck), Vector3(cos(a) * 0.46, deck_y + 0.17, sin(a) * 0.46))
		m.rotation.y = -a + PI / 2.0
	if plan.gold:
		add(root, torus(0.48, 0.54), _tower_mat("gold"), Vector3(0, deck_y + 0.09, 0))
		add(root, torus(0.5, 0.58), _tower_mat("gold"), Vector3(0, 0.3, 0))
		add(root, sphere(0.13), vivid(col, 1.6, 0.2), Vector3(0, 0.85, 0.39))
	return deck_y + 0.09


## A weapon standing on its pad: a round medieval tower whose materials follow the pad level, with a siege weapon on top
## (fire: catapult, water: bombard, shock: ballista, air: great bow). It faces -Z. The root carries metadata used by
## WeaponFx: "kind", the moving parts ("arm", "barrel", "string", "bolt", "limbs") and "muzzle" (where shots leave).
const NEW_TOWERS := ["w_torch", "w_frost", "w_tesla", "w_fan"]


static func cone_up(r: float, h: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 10
	return m


static func weapon(element: String, level := 1, tier := 1, id := "") -> Node3D:
	var root := Node3D.new()
	var col: Color = ELEMENT_COLORS[element]
	root.add_child(shadow(0.9, 0.7))
	var top: Node3D = Ancient.tower_body(root, element, level, tier)
	var wood := vivid(Color("7c8496"), 0.0, 0.55)
	var wood_dark := vivid(Color("525a6a"), 0.0, 0.65)
	var iron := vivid(Color("2c3039"), 0.0, 0.5, 0.3)
	var brass := vivid(col.lightened(0.1), 0.7, 0.35, 0.2)
	match id if NEW_TOWERS.has(id) else element:
		"w_torch":  # a fire pit: an oil drum with flames licking out and a gas nozzle
			root.set_meta("kind", "brazier")
			add(top, cyl(0.3, 0.26, 0.5, 14), iron, Vector3(0, 0.25, 0))
			for y in [0.1, 0.4]:
				add(top, torus(0.27, 0.32), vivid(Color("5a2a18"), 0.0, 0.7), Vector3(0, y, 0), Vector3(90, 0, 0))
			var fl := add(top, cone_up(0.22, 0.55), vivid(Color("ff6a12"), 2.2, 0.4), Vector3(0, 0.75, 0))
			add(top, cone_up(0.12, 0.4), vivid(Color("ffd23f"), 2.6, 0.4), Vector3(0, 0.7, 0))
			loop_prop(fl, "scale", Vector3(0.9, 0.85, 0.9), Vector3(1.1, 1.2, 1.1), 0.35)
			add(top, cyl(0.05, 0.05, 0.55, 8), brass, Vector3(0.0, 0.5, -0.34), Vector3(80, 0, 0))
			var mz := Node3D.new()
			mz.position = Vector3(0, 0.6, -0.6)
			top.add_child(mz)
			root.set_meta("muzzle", mz)
		"w_frost":  # a frost pump: an ice-blue tank with a hand pump and a nozzle
			root.set_meta("kind", "pump")
			add(top, cyl(0.28, 0.28, 0.6, 16), vivid(Color("7fd8ff"), 0.5, 0.3), Vector3(0, 0.34, 0.08))
			add(top, sphere(0.28), vivid(Color("bdeaff"), 0.6, 0.25), Vector3(0, 0.64, 0.08))
			add(top, torus(0.27, 0.32), iron, Vector3(0, 0.3, 0.08), Vector3(90, 0, 0))
			var handle := add(top, box(Vector3(0.5, 0.05, 0.05), 0.2), iron, Vector3(0, 0.98, 0.08))
			add(top, cyl(0.03, 0.03, 0.3, 6), iron, Vector3(0, 0.88, 0.08))
			loop_prop(handle, "position:y", 0.94, 1.02, 0.6)
			add(top, cyl(0.06, 0.06, 0.55, 8), brass, Vector3(0, 0.4, -0.38), Vector3(90, 0, 0))
			var mz := Node3D.new()
			mz.position = Vector3(0, 0.4, -0.7)
			top.add_child(mz)
			root.set_meta("muzzle", mz)
		"w_tesla":  # a tesla coil: stacked copper rings under a glowing ball
			root.set_meta("kind", "coil")
			add(top, cyl(0.12, 0.2, 0.2, 12), iron, Vector3(0, 0.1, 0))
			for i in 6:
				add(top, torus(0.1 + 0.015 * i, 0.15 + 0.015 * i), brass, Vector3(0, 0.3 + i * 0.1, 0), Vector3(90, 0, 0))
			add(top, cyl(0.08, 0.08, 0.7, 8), vivid(Color("3a3a42"), 0.0, 0.5), Vector3(0, 0.5, 0))
			var orb := add(top, sphere(0.2), vivid(Color("ffe94a"), 2.4, 0.2), Vector3(0, 1.15, 0))
			loop_prop(orb, "scale", Vector3.ONE * 0.9, Vector3.ONE * 1.12, 0.3)
			var mz := Node3D.new()
			mz.position = Vector3(0, 1.15, -0.1)
			top.add_child(mz)
			root.set_meta("muzzle", mz)
		"w_fan":  # a fan cannon: a ducted fan on a short barrel
			root.set_meta("kind", "fan")
			add(top, box(Vector3(0.16, 0.35, 0.16), 0.2), wood_dark, Vector3(0, 0.18, 0.05))
			var duct := Node3D.new()
			duct.position = Vector3(0, 0.55, 0.0)
			duct.rotation_degrees.x = 10.0
			top.add_child(duct)
			add(duct, cyl(0.34, 0.34, 0.5, 20), iron, Vector3(0, 0, 0), Vector3(90, 0, 0))
			add(duct, torus(0.3, 0.38), brass, Vector3(0, 0, -0.26), Vector3(90, 0, 0))
			var blades := Node3D.new()
			duct.add_child(blades)
			blades.position = Vector3(0, 0, -0.1)
			for i in 4:
				add(blades, box(Vector3(0.6, 0.12, 0.02), 0.1), vivid(col.lightened(0.2), 0.8, 0.4), Vector3(0, 0, 0), Vector3(0, 0, i * 45))
			loop_prop(blades, "rotation_degrees:z", 0.0, 360.0, 0.5)
			var mz := Node3D.new()
			mz.position = Vector3(0, 0, -0.5)
			duct.add_child(mz)
			root.set_meta("muzzle", mz)
		"fire":  # a catapult: the arm swings the loaded bucket up and over
			root.set_meta("kind", "catapult")
			for sx in [-1, 1]:
				add(top, box(Vector3(0.1, 0.1, 0.95), 0.2), wood_dark, Vector3(sx * 0.3, 0.14, 0))
				for sz in [-0.3, 0.3]:
					add(top, cyl(0.13, 0.13, 0.07, 12), wood, Vector3(sx * 0.37, 0.13, sz), Vector3(0, 0, 90))
				add(top, box(Vector3(0.08, 0.55, 0.08), 0.2), wood, Vector3(sx * 0.3, 0.45, 0.05))
			add(top, box(Vector3(0.7, 0.07, 0.07), 0.2), wood_dark, Vector3(0, 0.34, 0.05))
			add(top, cyl(0.045, 0.045, 0.7, 8), iron, Vector3(0, 0.66, 0.05), Vector3(0, 0, 90))
			var arm := Node3D.new()
			arm.position = Vector3(0, 0.66, 0.05)
			arm.rotation_degrees.x = 50.0
			top.add_child(arm)
			add(arm, box(Vector3(0.09, 0.09, 1.1), 0.2), wood, Vector3(0, 0, 0.1))
			var bucket := add(arm, cyl(0.17, 0.11, 0.12, 12), wood_dark, Vector3(0, 0.0, 0.66))
			add(arm, torus(0.14, 0.2), iron, Vector3(0, 0.05, 0.66))
			var ammo := add(arm, sphere(0.12), vivid(Color("ff5a12"), 1.6, 0.4), Vector3(0, 0.1, 0.66))
			add(arm, box(Vector3(0.2, 0.2, 0.2), 0.2), vivid(Color("3a3a42"), 0.0, 0.5), Vector3(0, 0, -0.42))
			root.set_meta("arm", arm)
			root.set_meta("ammo", ammo)
			var mz := Node3D.new()
			mz.position = Vector3(0, 0.9, -0.45)
			top.add_child(mz)
			root.set_meta("muzzle", mz)
		"water":  # a bronze bombard on a wooden carriage
			root.set_meta("kind", "bombard")
			add(top, box(Vector3(0.6, 0.12, 0.95), 0.2), wood_dark, Vector3(0, 0.16, 0))
			for sx in [-1, 1]:
				for sz in [-0.28, 0.28]:
					add(top, cyl(0.16, 0.16, 0.08, 14), wood, Vector3(sx * 0.35, 0.16, sz), Vector3(0, 0, 90))
					add(top, cyl(0.04, 0.04, 0.1, 6), brass, Vector3(sx * 0.35, 0.16, sz), Vector3(0, 0, 90))
			var barrel := Node3D.new()
			barrel.position = Vector3(0, 0.42, 0.05)
			barrel.rotation_degrees.x = 28.0
			top.add_child(barrel)
			add(barrel, cyl(0.17, 0.22, 0.95, 18), brass, Vector3(0, 0, 0), Vector3(90, 0, 0))
			for z in [-0.32, 0.0, 0.3]:
				add(barrel, torus(0.2, 0.25), iron, Vector3(0, 0, z), Vector3(90, 0, 0))
			add(barrel, cyl(0.19, 0.19, 0.06, 18), iron, Vector3(0, 0, -0.5), Vector3(90, 0, 0))
			add(barrel, cyl(0.1, 0.1, 0.02, 14), vivid(Color("0a0a0e")), Vector3(0, 0, -0.52), Vector3(90, 0, 0))
			add(barrel, sphere(0.07), vivid(Color("ffb830"), 2.0, 0.3), Vector3(0, 0.22, 0.22))
			root.set_meta("barrel", barrel)
			var mz := Node3D.new()
			mz.position = Vector3(0, 0.0, -0.58)
			barrel.add_child(mz)
			root.set_meta("muzzle", mz)
		"shock":  # a ballista: a giant crossbow with a drawn string and a loaded bolt
			root.set_meta("kind", "ballista")
			add(top, box(Vector3(0.16, 0.3, 0.16), 0.2), wood_dark, Vector3(0, 0.15, 0.05))
			var stock := Node3D.new()
			stock.position = Vector3(0, 0.4, 0)
			stock.rotation_degrees.x = 8.0
			top.add_child(stock)
			add(stock, box(Vector3(0.14, 0.12, 1.2), 0.2), wood, Vector3(0, 0, 0.05))
			add(stock, box(Vector3(0.06, 0.04, 1.1), 0.1), iron, Vector3(0, 0.08, 0.05))
			var limbs := Node3D.new()
			limbs.position = Vector3(0, 0.02, -0.5)
			stock.add_child(limbs)
			for sx in [-1, 1]:
				var arm := add(limbs, box(Vector3(0.62, 0.07, 0.08), 0.2), wood, Vector3(sx * 0.3, 0, 0.0), Vector3(0, sx * 14, 0))
				add(limbs, sphere(0.05), brass, Vector3(sx * 0.6, 0, 0.1))
			var string := add(stock, box(Vector3(1.2, 0.015, 0.015), 0.1), vivid(Color("efe4c4")), Vector3(0, 0.02, -0.38))
			var bolt := Node3D.new()
			bolt.position = Vector3(0, 0.13, 0.0)
			stock.add_child(bolt)
			add(bolt, cyl(0.02, 0.02, 0.95, 6), wood, Vector3(0, 0, -0.1), Vector3(90, 0, 0))
			add(bolt, cyl(0.0, 0.05, 0.16, 6), vivid(Color("dfe8f5"), 0.0, 0.3, 0.5), Vector3(0, 0, -0.62), Vector3(-90, 0, 0))
			var tip := add(bolt, sphere(0.04), vivid(Color("ffd23f"), 2.0), Vector3(0, 0, -0.68))
			root.set_meta("limbs", limbs)
			root.set_meta("string", string)
			root.set_meta("bolt", bolt)
			root.set_meta("stock", stock)
			var mz := Node3D.new()
			mz.position = Vector3(0, 0.1, -0.7)
			stock.add_child(mz)
			root.set_meta("muzzle", mz)
		_:  # air: the dhanush, a great bow on a carved post
			Ancient.dhanush(root, top, col)
	if level >= 5:
		var halo := add(top, sphere(0.62), vivid(col.lightened(0.3), 1.0, 1.0), Vector3(0, 0.6, 0))
		(halo.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(halo.material_override as StandardMaterial3D).albedo_color.a = 0.14
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# ------------------------------------------------------------------ scroll pickup

## A gig ticket floating over a dark pad with a lime rim: a lime slab with ticket notches, a tear line and white stripes.
static func scroll() -> Node3D:
	var root := Node3D.new()
	var glow := add(root, cyl(0.64, 0.64, 0.03, 28), mat(Color("1d1f26"), 0.2, 0.5), Vector3(0, 0.06, 0))
	add(root, torus(0.58, 0.68), mat(Color("b6ff2e"), 1.4, 0.4), Vector3(0, 0.08, 0))
	loop_prop(glow, "scale", Vector3.ONE * 0.92, Vector3.ONE * 1.04, 0.8)
	root.add_child(shadow(0.5, 0.6, 0.1))
	var body := Node3D.new()
	body.position = Vector3(0, 0.45, 0)
	root.add_child(body)
	var tilt := Node3D.new()
	tilt.rotation_degrees = Vector3(-50, 0, -8)
	body.add_child(tilt)
	var ink := mat(Color("0e0e12"), 0.0, 0.6)
	add(tilt, box(Vector3(0.96, 0.58, 0.07), 0.1, 0.03), ink, Vector3(0, 0, 0))
	add(tilt, box(Vector3(0.88, 0.5, 0.08), 0.1, 0.03), mat(Color("b6ff2e"), 0.5, 0.45), Vector3(0, 0, 0))
	for sx in [-1.0, 1.0]:
		add(tilt, cyl(0.07, 0.07, 0.1, 12), ink, Vector3(0.44 * sx, 0, 0), Vector3(90, 0, 0))
	for i in 5:
		add(tilt, box(Vector3(0.025, 0.05, 0.09), 0.1, 0.01), ink, Vector3(0.22, -0.2 + i * 0.1, 0))
	add(tilt, box(Vector3(0.36, 0.07, 0.09), 0.2, 0.02), mat(Color("fff6dc")), Vector3(-0.14, 0.1, 0))
	add(tilt, box(Vector3(0.26, 0.07, 0.09), 0.2, 0.02), mat(Color("fff6dc")), Vector3(-0.19, -0.04, 0))
	add(tilt, box(Vector3(0.14, 0.14, 0.09), 0.2, 0.02), mat(Color("ffd400")), Vector3(-0.26, -0.18, 0))
	loop_prop(body, "position:y", 0.4, 0.65, 0.9)
	loop_prop(body, "rotation_degrees:y", -10.0, 10.0, 1.3)
	return root


## A tower card lying on a tile: the same blue pad and gold rim as the scroll, with a floating card in the tower's element colour.
static func tower_card(element: String) -> Node3D:
	var root := Node3D.new()
	var col: Color = ELEMENT_COLORS[element]
	var glow := add(root, cyl(0.64, 0.64, 0.03, 28), mat(Color("1d1f26"), 0.2, 0.5), Vector3(0, 0.06, 0))
	add(root, torus(0.58, 0.68), mat(Color("19e3ff"), 1.4, 0.4), Vector3(0, 0.08, 0))
	loop_prop(glow, "scale", Vector3.ONE * 0.92, Vector3.ONE * 1.04, 0.8)
	root.add_child(shadow(0.5, 0.6, 0.1))
	var body := Node3D.new()
	body.position = Vector3(0, 0.55, 0)
	body.rotation_degrees = Vector3(0, 0, 0)
	root.add_child(body)
	add(body, box(Vector3(0.62, 0.86, 0.06)), mat(Color("0e0e12")), Vector3(0, 0, 0))
	add(body, box(Vector3(0.5, 0.74, 0.07)), mat(col.darkened(0.15), 0.3, 0.5), Vector3(0, 0, 0))
	add(body, cyl(0.15, 0.15, 0.09, 16), mat(Color("fff6dc")), Vector3(0, 0.08, 0), Vector3(90, 0, 0))
	add(body, box(Vector3(0.34, 0.08, 0.09)), mat(Color("fff6dc")), Vector3(0, -0.26, 0))
	loop_prop(body, "position:y", 0.5, 0.78, 0.9)
	spin(body, 3.2, Vector3.UP)
	return root


# ------------------------------------------------------------------ the die

const PIPS := {
	1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [1, -1], [-1, 1], [1, 1]],
	5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
	6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]],
}


## Face 1 is up (+Y), 6 down, 2 front (+Z), 5 back, 3 right (+X), 4 left.
static func die() -> Node3D:
	var root := Node3D.new()
	var s := 0.9
	var body := add(root, box(Vector3(s, s, s), 0.5, 0.2), mat(Color("14151a"), 0.0, 0.35))
	body.name = "cube"
	# gold accents: a gold ring around every pip
	var gold := mat(Color("ff2d95"), 1.0, 0.3)
	var faces := {
		1: [Vector3.UP, Vector3.RIGHT, Vector3.BACK], 6: [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		2: [Vector3.BACK, Vector3.RIGHT, Vector3.UP], 5: [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
		3: [Vector3.RIGHT, Vector3.BACK, Vector3.UP], 4: [Vector3.LEFT, Vector3.BACK, Vector3.UP],
	}
	var pip_mat := mat(Color("fff6e0"), 0.1, 0.4)
	for value in faces:
		var n: Vector3 = faces[value][0]
		var u: Vector3 = faces[value][1]
		var v: Vector3 = faces[value][2]
		for p in PIPS[value]:
			var ring := add(root, sphere(0.115), gold, n * (s / 2.0) + u * (p[0] * 0.22) + v * (p[1] * 0.22))
			ring.scale = Vector3.ONE - Vector3(abs(n.x), abs(n.y), abs(n.z)) * 0.88
			var pip := add(root, sphere(0.085), pip_mat, n * (s / 2.0) + u * (p[0] * 0.22) + v * (p[1] * 0.22))
			pip.scale = Vector3.ONE - Vector3(abs(n.x), abs(n.y), abs(n.z)) * 0.7
	return root


## The rotation that shows `value` on top.
static func die_rotation(value: int) -> Vector3:
	match value:
		1: return Vector3.ZERO
		6: return Vector3(180, 0, 0)
		2: return Vector3(-90, 0, 0)
		5: return Vector3(90, 0, 0)
		3: return Vector3(0, 0, 90)
		_: return Vector3(0, 0, -90)


# ------------------------------------------------------------------ scenery

static func tree(size := 1.0) -> Node3D:
	var root := Node3D.new()
	add(root, cyl(0.12, 0.18, 0.7, 8), mat(Color("7a4a24")), Vector3(0, 0.35, 0))
	add(root, sphere(0.7), mat(Color("2f8a52")), Vector3(0, 1.2, 0))
	add(root, sphere(0.5), mat(Color("45a566")), Vector3(0.3, 1.65, 0.1))
	add(root, sphere(0.42), mat(Color("267a48")), Vector3(-0.3, 1.5, -0.2))
	root.scale = Vector3.ONE * size
	return root


static func pillar(height := 1.8) -> Node3D:
	var root := Node3D.new()
	# wooden posts: a dark brown plinth and cap around a lighter grained trunk
	var dark := mat(Color("6b4426"), 0.0, 0.7)
	var trunk := tex_mat("wood", Vector2(1.0, maxf(1.0, height)), Color("c79a6a"))
	add(root, box(Vector3(0.9, 0.25, 0.9)), dark, Vector3(0, 0.12, 0))
	add(root, cyl(0.3, 0.34, height, 12), trunk, Vector3(0, 0.25 + height / 2.0, 0))
	add(root, box(Vector3(0.8, 0.2, 0.8)), dark, Vector3(0, 0.35 + height, 0))
	return root


# ------------------------------------------------------------------ 3D icons (rendered into the UI)

## Small chunky models for the HUD icons. Each fits roughly inside a 1.4 unit cube around the origin.
static func icon_model(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"coin":
			var stack := Node3D.new()
			stack.rotation_degrees = Vector3(62, 0, 0)
			for i in 3:
				var c := coin(0.5)
				c.position = Vector3(0.0, i * 0.11 - 0.1, 0.0)
				stack.add_child(c)
			root.add_child(stack)
		"scroll":
			var tilt := Node3D.new()
			tilt.rotation_degrees = Vector3(18, 0, 14)
			root.add_child(tilt)
			add(tilt, cyl(0.3, 0.3, 1.1, 20), mat(Color("f6e4b4"), 0.0, 0.6), Vector3.ZERO, Vector3(0, 0, 90))
			for sx in [-0.58, 0.58]:
				add(tilt, cyl(0.37, 0.37, 0.16, 20), mat(Color("b4742c"), 0.0, 0.5), Vector3(sx, 0, 0), Vector3(0, 0, 90))
				add(tilt, cyl(0.17, 0.17, 0.22, 12), mat(Color("e0a23a"), 0.1, 0.4), Vector3(sx * 1.2, 0, 0), Vector3(0, 0, 90))
			add(tilt, cyl(0.32, 0.32, 0.14, 20), mat(Color("c23b2e"), 0.0, 0.5), Vector3.ZERO, Vector3(0, 0, 90))
		"dust":
			var g := Node3D.new()
			g.rotation_degrees = Vector3(12, 25, 8)
			root.add_child(g)
			var gem := mat(Color("b46cff"), 0.5, 0.2)
			add(g, cyl(0.0, 0.5, 0.55, 6), gem, Vector3(0, 0.27, 0))
			add(g, cyl(0.5, 0.0, 0.55, 6), mat(Color("8a3fe0"), 0.4, 0.2), Vector3(0, -0.27, 0))
			add(root, sphere(0.07), mat(Color("ffffff"), 1.0), Vector3(0.55, 0.5, 0.2))
			add(root, sphere(0.05), mat(Color("ffffff"), 1.0), Vector3(-0.55, 0.15, 0.3))
		"hero":
			var h := Node3D.new()
			root.add_child(h)
			var steel := mat(Color("a9b4c8"), 0.0, 0.3)
			var dome := add(h, sphere(0.55), steel, Vector3(0, 0.05, 0))
			dome.scale = Vector3(1.0, 0.95, 1.0)
			add(h, torus(0.5, 0.64), mat(Color("e0a23a"), 0.0, 0.35), Vector3(0, -0.2, 0))
			add(h, box(Vector3(0.7, 0.14, 0.3)), mat(Color("2a2f3c"), 0.0, 0.6), Vector3(0, -0.02, 0.45))
			add(h, box(Vector3(0.1, 0.1, 0.34)), mat(Color("2a2f3c"), 0.0, 0.6), Vector3(0, -0.2, 0.48))
			var crest := add(h, box(Vector3(0.1, 0.36, 0.8)), mat(Color("d03a30"), 0.0, 0.5), Vector3(0, 0.55, 0))
			crest.rotation_degrees.x = -8
		"map":
			var m := Node3D.new()
			m.rotation_degrees = Vector3(58, 0, 0)
			root.add_child(m)
			var paper := mat(Color("f0d9a0"), 0.0, 0.8)
			var paper2 := mat(Color("e0c27c"), 0.0, 0.8)
			for i in 3:
				var panel := add(m, box(Vector3(0.46, 0.05, 1.0)), paper if i != 1 else paper2, Vector3((i - 1) * 0.43, 0.02 if i == 1 else 0.0, 0))
				panel.rotation_degrees.y = 0
				panel.rotation_degrees.z = (6 if i != 1 else -6)
			var red := mat(Color("d03a30"), 0.2, 0.5)
			add(m, box(Vector3(0.4, 0.04, 0.09)), red, Vector3(0.28, 0.08, 0.18), Vector3(0, 40, 0))
			add(m, box(Vector3(0.4, 0.04, 0.09)), red, Vector3(0.28, 0.08, 0.18), Vector3(0, -40, 0))
			add(m, box(Vector3(0.05, 0.03, 0.7)), mat(Color("4a9a64"), 0.0, 0.6), Vector3(-0.3, 0.07, -0.05))
		"shop":
			var sk := Node3D.new()
			sk.rotation_degrees = Vector3(10, 0, 0)
			root.add_child(sk)
			var bag := add(sk, sphere(0.55), mat(Color("b8803c"), 0.0, 0.8), Vector3(0, -0.1, 0))
			bag.scale = Vector3(1.0, 0.9, 1.0)
			add(sk, cyl(0.22, 0.3, 0.3, 14), mat(Color("b8803c"), 0.0, 0.8), Vector3(0, 0.42, 0))
			add(sk, torus(0.2, 0.3), mat(Color("c23b2e"), 0.0, 0.5), Vector3(0, 0.34, 0))
			add(sk, cyl(0.34, 0.2, 0.2, 14), mat(Color("c9954a"), 0.0, 0.8), Vector3(0, 0.62, 0))
			var cn := coin(0.26)
			cn.position = Vector3(0, -0.1, 0.52)
			cn.rotation_degrees = Vector3(90, 0, 0)
			sk.add_child(cn)
		"dice":
			var d := die()
			d.scale = Vector3.ONE * 1.25
			d.rotation_degrees = Vector3(24, 32, 0)
			root.add_child(d)
		"board":
			var b := Node3D.new()
			b.rotation_degrees = Vector3(16, 40, 0)
			root.add_child(b)
			add(b, box(Vector3(1.1, 0.3, 1.1)), mat(Color("8a6a4a"), 0.0, 0.8), Vector3(0, -0.2, 0))
			add(b, box(Vector3(1.1, 0.14, 1.1)), mat(Color("4aa868"), 0.0, 0.8), Vector3(0, 0.02, 0))
			var t := tree(0.5)
			t.position = Vector3(0.0, 0.08, 0.0)
			b.add_child(t)
	return root


# ------------------------------------------------------------------ thrown objects

## Thrown objects glow less than towers do: they are small and would burn out to white.
static func pv(c: Color, glow := 0.0, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	return vivid(c, glow * 0.45, rough, metal)


const PROJECTILES := ["molotov", "gascan", "tyre", "rocket", "dumpster", "bucket", "drum", "record", "plane", "boulder", "stones", "meteor", "fireball", "bomb", "water_balloon", "barrel", "ice_chunk", "cannonball",
	"spear", "javelin", "arrow", "blade", "hammer", "flask", "bolt", "thunderbolt", "axe", "windlance"]


static func _flame_tail(root: Node3D, col: Color, length := 0.9, width := 0.3) -> void:
	# cones pointing backwards (+Z is "behind" the flight direction -Z)
	for i in 3:
		var c := add(root, cyl(0.0, width * (1.0 - i * 0.22), length * (1.0 - i * 0.25), 8), pv(col.lightened(i * 0.18), 1.6, 0.4),
			Vector3(0, 0, length * 0.5 * (1.0 - i * 0.1) + 0.1), Vector3(90, 0, 0))
		c.rotation_degrees.z = i * 40


## A thrown object, built from simple shapes. It faces -Z (its flight direction) and is about 0.6 to 1.2 units long.
static func projectile(kind: String) -> Node3D:
	var r := Node3D.new()
	var rock := pv(Color("8a7a66"), 0.0, 0.95)
	var rock_dark := pv(Color("5e5042"), 0.0, 0.95)
	var metal := pv(Color("9fb4d0"), 0.0, 0.3, 0.4)
	var wood := pv(Color("8f4a1c"), 0.0, 0.85)
	match kind:
		"molotov":  # a green bottle with a burning rag
			add(r, cyl(0.17, 0.2, 0.5, 12), pv(Color("2f9b4a"), 0.3, 0.2), Vector3.ZERO)
			add(r, cyl(0.07, 0.15, 0.2, 10), pv(Color("2f9b4a"), 0.3, 0.2), Vector3(0, 0.34, 0))
			add(r, cyl(0.075, 0.075, 0.06, 10), pv(Color("e9e4d2")), Vector3(0, 0.46, 0))
			add(r, cyl(0.17, 0.17, 0.2, 12), pv(Color("ff5418"), 1.0, 0.3), Vector3(0, -0.12, 0))
			add(r, sphere(0.13), pv(Color("ffd04a"), 2.6, 0.3), Vector3(0, 0.58, 0))
			add(r, sphere(0.09), pv(Color("ff5a12"), 2.0, 0.3), Vector3(0.04, 0.72, 0))
		"gascan":  # a red jerry can
			add(r, box(Vector3(0.5, 0.58, 0.28), 0.2), pv(Color("c8321e"), 0.0, 0.45), Vector3.ZERO)
			add(r, cyl(0.06, 0.07, 0.2, 8), pv(Color("ffd400"), 0.0, 0.4), Vector3(0.14, 0.38, 0), Vector3(0, 0, -25))
			add(r, box(Vector3(0.3, 0.06, 0.1), 0.3), pv(Color("0e0e12")), Vector3(-0.05, 0.31, 0))
			add(r, box(Vector3(0.42, 0.07, 0.29), 0.1), pv(Color("ffd400"), 0.4), Vector3(0, -0.05, 0))
		"tyre":  # a burning tyre
			add(r, torus(0.16, 0.38), pv(Color("1a1a1f"), 0.0, 0.8), Vector3.ZERO, Vector3(0, 0, 90))
			add(r, cyl(0.14, 0.14, 0.1, 10), pv(Color("8a8f9c"), 0.0, 0.3, 0.5), Vector3.ZERO, Vector3(0, 0, 90))
			_flame_tail(r, Color("ff5a12"), 0.9, 0.3)
		"rocket":  # a firework rocket
			add(r, cyl(0.07, 0.07, 0.7, 8), pv(Color("f2f0e6"), 0.0, 0.5), Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.07, 0.2, 8), pv(Color("ff2d95"), 0.8, 0.4), Vector3(0, 0, -0.45), Vector3(-90, 0, 0))
			for a in [0, 90, 180, 270]:
				add(r, box(Vector3(0.02, 0.16, 0.16), 0.05), pv(Color("ff2d95"), 0.5), Vector3(0, 0, 0.3), Vector3(0, 0, a))
			add(r, cyl(0.025, 0.025, 0.5, 6), wood, Vector3(0, 0.05, 0.8), Vector3(90, 0, 0))
			_flame_tail(r, Color("ffb300"), 0.7, 0.16)
		"dumpster":  # a burning dumpster
			add(r, box(Vector3(1.0, 0.62, 0.66), 0.12), pv(Color("2f7a4a"), 0.0, 0.6), Vector3.ZERO)
			add(r, box(Vector3(1.04, 0.08, 0.7), 0.1), pv(Color("1f5632"), 0.0, 0.6), Vector3(0, 0.36, 0))
			add(r, box(Vector3(0.7, 0.05, 0.02), 0.1), pv(Color("f2f0e6")), Vector3(0, 0.05, -0.34))
			add(r, torus(0.04, 0.09), pv(Color("0e0e12")), Vector3(-0.4, -0.38, 0.2), Vector3(0, 90, 0))
			add(r, torus(0.04, 0.09), pv(Color("0e0e12")), Vector3(0.4, -0.38, 0.2), Vector3(0, 90, 0))
			_flame_tail(r, Color("ff5a12"), 1.4, 0.55)
		"bucket":  # a bucket of water
			add(r, cyl(0.3, 0.22, 0.42, 14), pv(Color("8a8f9c"), 0.0, 0.35, 0.5), Vector3.ZERO)
			add(r, cyl(0.27, 0.27, 0.03, 14), pv(Color("2a8cff"), 0.8, 0.15), Vector3(0, 0.2, 0))
			add(r, torus(0.3, 0.33), pv(Color("0e0e12")), Vector3(0, 0.22, 0), Vector3(0, 0, 0)).scale = Vector3(1, 0.4, 1)
			for p in [Vector3(0.32, 0.12, 0.1), Vector3(0.38, -0.02, 0.2)]:
				add(r, sphere(0.07), pv(Color("5ab0ff"), 0.8), p)
		"drum":  # a blue plastic drum
			add(r, cyl(0.3, 0.3, 0.72, 14), pv(Color("1f5fc8"), 0.2, 0.4), Vector3.ZERO, Vector3(90, 0, 0))
			for z in [-0.2, 0.2]:
				add(r, torus(0.29, 0.33), pv(Color("f2f0e6"), 0.0, 0.5), Vector3(0, 0, z), Vector3(90, 0, 0))
			add(r, cyl(0.1, 0.1, 0.05, 8), pv(Color("0e0e12")), Vector3(0, 0.3, 0.1))
			for p in [Vector3(0.1, 0.0, 0.5), Vector3(-0.1, -0.1, 0.7)]:
				add(r, sphere(0.08), pv(Color("5ab0ff"), 0.8), p)
		"record":  # a flying vinyl record
			add(r, cyl(0.42, 0.42, 0.035, 20), pv(Color("14151a"), 0.0, 0.3, 0.2), Vector3.ZERO)
			for rr in [0.18, 0.26, 0.34]:
				add(r, torus(rr - 0.005, rr + 0.005), pv(Color("3a3d47"), 0.0, 0.4), Vector3(0, 0.02, 0))
			add(r, cyl(0.12, 0.12, 0.045, 14), pv(Color("22dccd"), 1.0, 0.3), Vector3.ZERO)
		"plane":  # a paper dart
			for sx in [-1.0, 1.0]:
				add(r, box(Vector3(0.34, 0.025, 0.8), 0.1), pv(Color("f2f0e6"), 0.2, 0.5), Vector3(sx * 0.16, 0.0, 0.0), Vector3(0, sx * 12, sx * -18))
			add(r, box(Vector3(0.03, 0.14, 0.7), 0.1), pv(Color("22dccd"), 0.8, 0.4), Vector3(0, -0.07, 0.0))
		"boulder":
			var b := add(r, sphere(0.5), rock, Vector3.ZERO)
			b.scale = Vector3(1.0, 0.86, 0.94)
			for p in [Vector3(0.38, 0.22, 0.2), Vector3(-0.3, 0.3, -0.25), Vector3(0.1, -0.35, 0.35), Vector3(-0.38, -0.12, 0.2), Vector3(0.2, 0.4, -0.3)]:
				add(r, sphere(0.2), rock_dark if p.y < 0 else rock, p)
			add(r, box(Vector3(0.3, 0.05, 0.05)), pv(Color("3d3328")), Vector3(0.1, 0.2, 0.46), Vector3(0, 0, 30))
		"stones":
			for p in [Vector3(-0.38, 0.0, 0.0), Vector3(0.1, 0.12, -0.2), Vector3(0.4, -0.05, 0.15), Vector3(-0.05, -0.12, 0.3)]:
				var s := add(r, sphere(0.22), rock if p.x > 0 else rock_dark, p)
				s.scale = Vector3(1.0, 0.8, 0.9)
		"meteor":
			var m := add(r, sphere(0.5), pv(Color("3a2c28"), 0.0, 0.95), Vector3.ZERO)
			m.scale = Vector3(1.0, 0.9, 1.0)
			for p in [Vector3(0.3, 0.3, -0.25), Vector3(-0.3, 0.1, -0.3), Vector3(0.05, -0.35, -0.3), Vector3(0.38, -0.1, -0.2)]:
				add(r, box(Vector3(0.28, 0.06, 0.06)), pv(Color("ff6a1a"), 2.2, 0.3), p, Vector3(randf() * 90, randf() * 90, 20))
			_flame_tail(r, Color("ff5a12"), 1.4, 0.55)
		"fireball":
			add(r, sphere(0.36), pv(Color("ff5a12"), 1.8, 0.4), Vector3.ZERO)
			add(r, sphere(0.22), pv(Color("ffd04a"), 2.4, 0.3), Vector3(0, 0, -0.05))
			_flame_tail(r, Color("ff6a1a"), 1.0, 0.34)
		"bomb":
			add(r, sphere(0.38), pv(Color("26262e"), 0.0, 0.35, 0.3), Vector3.ZERO)
			add(r, cyl(0.1, 0.12, 0.14, 10), pv(Color("26262e"), 0.0, 0.5), Vector3(0, 0.38, 0))
			add(r, cyl(0.02, 0.02, 0.25, 6), pv(Color("d9b36a")), Vector3(0.05, 0.55, 0), Vector3(0, 0, -25))
			add(r, sphere(0.09), pv(Color("ffc83a"), 3.0, 0.3), Vector3(0.16, 0.69, 0))
			add(r, torus(0.3, 0.4), pv(Color("ff4a12"), 1.0), Vector3(0, 0, 0), Vector3(90, 0, 0)).scale = Vector3(1, 1, 0.3)
		"water_balloon":
			var w := add(r, sphere(0.4), pv(Color("2a8cff"), 0.5, 0.15), Vector3.ZERO)
			w.scale = Vector3(1.0, 1.1, 1.0)
			add(r, sphere(0.14), pv(Color("bfe3ff"), 0.6, 0.1), Vector3(-0.14, 0.2, -0.22))
			add(r, cyl(0.05, 0.1, 0.14, 8), pv(Color("1a60c8")), Vector3(0, 0.46, 0))
			add(r, torus(0.04, 0.1), pv(Color("1a60c8")), Vector3(0, 0.55, 0))
			for p in [Vector3(0.5, 0.1, 0.3), Vector3(0.55, -0.15, 0.55), Vector3(0.4, 0.3, 0.7)]:
				add(r, sphere(0.07), pv(Color("5ab0ff"), 0.8), p)
		"barrel":
			add(r, cyl(0.3, 0.3, 0.7, 14), wood, Vector3.ZERO, Vector3(90, 0, 0))
			for z in [-0.24, 0.0, 0.24]:
				add(r, torus(0.29, 0.34), pv(Color("4f86d4"), 0.0, 0.35, 0.3), Vector3(0, 0, z), Vector3(90, 0, 0))
			add(r, cyl(0.28, 0.28, 0.04, 14), pv(Color("2a8cff"), 1.0, 0.2), Vector3(0, 0, -0.36), Vector3(90, 0, 0))
			for p in [Vector3(0.1, 0.0, 0.5), Vector3(-0.1, -0.1, 0.7)]:
				add(r, sphere(0.08), pv(Color("5ab0ff"), 0.8), p)
		"ice_chunk":
			for d in [[Vector3(0, 0, 0), Vector3(0, 0, 25), 0.5], [Vector3(0.2, 0.15, 0.1), Vector3(20, 40, -20), 0.34], [Vector3(-0.22, -0.1, -0.1), Vector3(-30, 10, 50), 0.3]]:
				var s: float = d[2]
				add(r, cyl(0.0, s * 0.45, s * 1.9, 6), pv(Color("7fd8ff"), 0.6, 0.15, 0.1), d[0], d[1])
				add(r, cyl(s * 0.45, 0.0, s * 0.9, 6), pv(Color("d8f6ff"), 0.4, 0.15, 0.1), d[0] + Vector3(0, -s * 0.5, 0), d[1])
		"cannonball":
			add(r, sphere(0.34), pv(Color("2b3138"), 0.0, 0.3, 0.5), Vector3.ZERO)
			add(r, sphere(0.1), pv(Color("8aa0b8"), 0.0, 0.3, 0.5), Vector3(-0.12, 0.14, -0.26))
			for i in 3:
				add(r, torus(0.4 + i * 0.1, 0.45 + i * 0.1), pv(Color("2a8cff"), 1.2, 0.2), Vector3(0, 0, 0.1 + i * 0.22), Vector3(90, 0, 0))
		"spear":
			add(r, cyl(0.04, 0.04, 1.5, 8), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.11, 0.38, 8), pv(Color("ffd23f"), 1.4, 0.25), Vector3(0, 0, -0.9), Vector3(-90, 0, 0))
			for z in [-0.55, -0.4]:
				add(r, torus(0.06, 0.11), pv(Color("ffb800"), 1.2), Vector3(0, 0, z), Vector3(90, 0, 0))
			add(r, box(Vector3(0.2, 0.01, 0.2)), pv(Color("ffe27a"), 1.2), Vector3(0, 0.02, 0.7))
		"javelin":
			add(r, cyl(0.03, 0.03, 1.7, 8), metal, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.09, 0.45, 6), pv(Color("ffe27a"), 2.2, 0.2), Vector3(0, 0, -1.0), Vector3(-90, 0, 0))
			for i in 4:
				add(r, box(Vector3(0.22, 0.02, 0.02)), pv(Color("ffd23f"), 2.0), Vector3(0, 0, -0.5 + i * 0.28), Vector3(0, 40 * i, 0))
		"arrow":
			add(r, cyl(0.025, 0.025, 1.2, 6), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.07, 0.22, 6), metal, Vector3(0, 0, -0.7), Vector3(-90, 0, 0))
			for a in [0, 90, 180, 270]:
				var f := add(r, box(Vector3(0.14, 0.01, 0.3)), pv(Color("12c4bb"), 0.5, 0.6), Vector3(0, 0, 0.5), Vector3(0, 0, a))
				f.position += Vector3(0, 0, 0)
			add(r, torus(0.14, 0.18), pv(Color("8ff5ee"), 1.0), Vector3(0, 0, 0.9), Vector3(90, 0, 0))
		"blade":
			for s in [-1, 1]:
				add(r, box(Vector3(0.62, 0.05, 0.16)), pv(Color("14c4bb"), 0.8, 0.25, 0.3), Vector3(s * 0.26, 0, 0.12), Vector3(0, s * -32, 0))
			add(r, sphere(0.1), pv(Color("8ff5ee"), 1.6), Vector3.ZERO)
			add(r, torus(0.5, 0.56), pv(Color("8ff5ee"), 1.0, 0.5), Vector3(0, 0, 0.05), Vector3(0, 0, 0)).scale = Vector3(1, 0.2, 1)
		"flask":
			add(r, sphere(0.3), pv(Color("2a8cff"), 0.5, 0.12), Vector3(0, -0.05, 0)).scale = Vector3(1, 1.05, 1)
			add(r, sphere(0.1), pv(Color("bfe3ff"), 0.6, 0.1), Vector3(-0.1, 0.05, -0.2))
			add(r, cyl(0.06, 0.09, 0.2, 8), wood, Vector3(0, 0.3, 0))
			add(r, cyl(0.08, 0.08, 0.06, 8), pv(Color("d9c79a")), Vector3(0, 0.42, 0))
		"bolt":
			add(r, cyl(0.03, 0.03, 1.3, 6), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.08, 0.26, 6), metal, Vector3(0, 0, -0.78), Vector3(-90, 0, 0))
			for a in [0, 180]:
				add(r, box(Vector3(0.18, 0.01, 0.26), 0.1), pv(Color("efe4c4")), Vector3(0, 0, 0.55), Vector3(0, 0, a))
		"thunderbolt":
			add(r, cyl(0.06, 0.06, 1.9, 6), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.16, 0.5, 6), pv(Color("ffe27a"), 2.2, 0.2), Vector3(0, 0, -1.2), Vector3(-90, 0, 0))
			for i in 4:
				add(r, torus(0.12 + i * 0.01, 0.18 + i * 0.01), pv(Color("ffd23f"), 1.8), Vector3(0, 0, -0.4 + i * 0.3), Vector3(90, 0, 0))
			for a in [0, 90, 180, 270]:
				add(r, box(Vector3(0.24, 0.015, 0.34), 0.1), pv(Color("fff0a0"), 1.0), Vector3(0, 0, 0.85), Vector3(0, 0, a))
		"axe":
			add(r, cyl(0.04, 0.04, 0.9, 6), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, box(Vector3(0.05, 0.5, 0.34), 0.2), pv(Color("c8d4e6"), 0.0, 0.25, 0.5), Vector3(0, 0, -0.38))
			add(r, torus(0.22, 0.26), pv(Color("8ff5ee"), 1.2), Vector3(0, 0, -0.38), Vector3(0, 90, 0))
		"windlance":
			add(r, cyl(0.05, 0.05, 1.8, 6), wood, Vector3.ZERO, Vector3(90, 0, 0))
			add(r, cyl(0.0, 0.14, 0.4, 6), metal, Vector3(0, 0, -1.05), Vector3(-90, 0, 0))
			for i in 4:
				add(r, torus(0.22 + i * 0.07, 0.27 + i * 0.07), pv(Color("8ff5ee"), 1.2), Vector3(0, 0, -0.3 + i * 0.35), Vector3(90, 0, 0))
		"hammer":
			add(r, cyl(0.045, 0.045, 1.0, 8), wood, Vector3(0, 0, 0.1), Vector3(90, 0, 0))
			add(r, box(Vector3(0.55, 0.36, 0.36)), pv(Color("7a8aa0"), 0.0, 0.3, 0.5), Vector3(0, 0, -0.45))
			for s in [-1, 1]:
				add(r, box(Vector3(0.06, 0.4, 0.4)), pv(Color("ffb800"), 1.6, 0.3), Vector3(s * 0.3, 0, -0.45))
			add(r, torus(0.1, 0.16), pv(Color("ffe27a"), 1.6), Vector3(0, 0, -0.45), Vector3(0, 90, 0))
	return r


# ------------------------------------------------------------------ mystery chests and the rewards inside

const CHESTS := {
	"wood": {"body": Color("23252c"), "band": Color("a6abb8"), "trim": Color("ff2d95"), "glow": Color("ff2d95")},
	"rare": {"body": Color("23252c"), "band": Color("a6abb8"), "trim": Color("19e3ff"), "glow": Color("19e3ff")},
	"gold": {"body": Color("23252c"), "band": Color("c9ccd4"), "trim": Color("ffd400"), "glow": Color("ffd400")},
}


## A mystery road case on a tile: a black flight case with steel corners and latches, a neon strip and a "?" sticker.
## Metadata: "lid" (pivot at the back edge, rotate X to open), "inner" (the glow inside).
static func chest(kind: String) -> Node3D:
	var c: Dictionary = CHESTS[kind]
	var r := Node3D.new()
	r.add_child(shadow(0.8, 0.7))
	r.scale = Vector3.ONE * 1.45
	var body := vivid(c.body, 0.0, 0.7, 0.1)
	var steel := vivid(c.band, 0.0, 0.35, 0.5)
	var neon := vivid(c.trim, 1.6, 0.3)
	var ink := vivid(Color("0e0e12"), 0.0, 0.6)
	add(r, box(Vector3(0.95, 0.4, 0.66), 0.2, 0.05), body, Vector3(0, 0.2, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add(r, box(Vector3(0.12, 0.44, 0.12), 0.3, 0.03), steel, Vector3(sx * 0.46, 0.21, sz * 0.3))
	add(r, box(Vector3(0.9, 0.04, 0.03), 0.4, 0.01), neon, Vector3(0, 0.07, -0.335))
	var inner := add(r, box(Vector3(0.82, 0.03, 0.54), 0.1), vivid(c.glow, 2.2, 0.3), Vector3(0, 0.4, 0))
	inner.visible = false
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.4, 0.33)
	r.add_child(lid)
	add(lid, box(Vector3(0.95, 0.2, 0.66), 0.2, 0.05), body, Vector3(0, 0.1, -0.33))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add(lid, box(Vector3(0.12, 0.22, 0.12), 0.3, 0.03), steel, Vector3(sx * 0.46, 0.11, -0.33 + sz * 0.3))
	add(lid, box(Vector3(0.9, 0.035, 0.03), 0.4, 0.01), neon, Vector3(0, 0.03, -0.665))
	for x in [-0.25, 0.25]:
		add(lid, box(Vector3(0.1, 0.1, 0.05), 0.3, 0.02), steel, Vector3(x, 0.0, -0.69))
	# the "?" sticker on the front of the lid
	add(lid, box(Vector3(0.34, 0.2, 0.025), 0.2, 0.02), ink, Vector3(0, 0.12, -0.675))
	var q := Label3D.new()
	q.text = "?"
	q.font_size = 96
	q.pixel_size = 0.0035
	q.outline_size = 0
	q.modulate = c.trim
	q.shaded = false
	q.double_sided = false
	q.position = Vector3(0, 0.12, -0.692)
	q.rotation_degrees = Vector3(0, 180, 0)
	lid.add_child(q)
	r.set_meta("lid", lid)
	r.set_meta("inner", inner)
	return r


## The things a chest can hold, as little 3D objects about 0.4 across. They bob and spin when shown.
static func reward(kind: String) -> Node3D:
	var r := Node3D.new()
	var gold := vivid(Color("ffc21a"), 0.5, 0.25, 0.6)
	match kind:
		"coins":
			# a fan of guitar picks
			for i in 5:
				var pk := Node3D.new()
				pk.position = Vector3((i - 2) * 0.1, 0.18 + i * 0.012, 0.0)
				pk.rotation_degrees = Vector3(80, (i - 2) * 14.0, 0)
				r.add_child(pk)
				add(pk, cyl(0.2, 0.2, 0.03, 3), vivid(Color("0e0e12"), 0.0, 0.7), Vector3(0, 0, 0), Vector3(0, 60, 0))
				add(pk, cyl(0.17, 0.17, 0.05, 3), vivid(Color("ffd400"), 0.6, 0.35), Vector3(0, 0.01, 0), Vector3(0, 60, 0))
		"ticket":
			add(r, box(Vector3(0.5, 0.32, 0.04), 0.1, 0.02), vivid(Color("0e0e12"), 0.0, 0.6), Vector3(0, 0.22, 0))
			add(r, box(Vector3(0.45, 0.27, 0.05), 0.1, 0.02), vivid(Color("b6ff2e"), 0.7, 0.4), Vector3(0, 0.22, 0))
			add(r, box(Vector3(0.2, 0.04, 0.06), 0.2, 0.01), vivid(Color("fff6dc"), 0.2, 0.5), Vector3(-0.07, 0.27, 0))
			add(r, box(Vector3(0.14, 0.04, 0.06), 0.2, 0.01), vivid(Color("fff6dc"), 0.2, 0.5), Vector3(-0.1, 0.19, 0))
		"energy":
			var b := vivid(Color("ffe03a"), 1.6, 0.3)
			add(r, box(Vector3(0.12, 0.3, 0.08), 0.2), b, Vector3(0.05, 0.22, 0), Vector3(0, 0, 18))
			add(r, box(Vector3(0.12, 0.3, 0.08), 0.2), b, Vector3(-0.05, 0.02, 0), Vector3(0, 0, 18))
			add(r, box(Vector3(0.26, 0.09, 0.08), 0.2), b, Vector3(0.0, 0.14, 0))
			add(r, torus(0.27, 0.31), vivid(Color("5ac8ff"), 1.2), Vector3(0, 0.14, 0), Vector3(90, 0, 0))
		"shield":
			add(r, cyl(0.24, 0.24, 0.06, 20), vivid(Color("2f7bff"), 0.2, 0.35, 0.3), Vector3(0, 0.15, 0), Vector3(90, 0, 0))
			add(r, torus(0.22, 0.27), gold, Vector3(0, 0.15, 0), Vector3(0, 0, 0))
			add(r, sphere(0.07), gold, Vector3(0, 0.15, -0.04))
			add(r, box(Vector3(0.06, 0.34, 0.02), 0.2), gold, Vector3(0, 0.15, -0.034))
		"card":
			add(r, box(Vector3(0.34, 0.46, 0.02), 0.1), vivid(Color("0e0e12"), 0.0, 0.6), Vector3(0, 0.22, 0))
			add(r, box(Vector3(0.29, 0.41, 0.025), 0.1), vivid(Color("7a3ae0"), 0.3, 0.4), Vector3(0, 0.22, -0.003))
			add(r, sphere(0.07), vivid(Color("ff9ae8"), 1.6, 0.2), Vector3(0, 0.25, -0.02))
			add(r, box(Vector3(0.2, 0.05, 0.02), 0.2), vivid(Color("d9b8ff"), 0.6), Vector3(0, 0.1, -0.02))
		"fire":
			r.add_child(projectile("fireball"))
			r.get_child(0).position = Vector3(0, 0.22, 0)
			r.get_child(0).rotation_degrees.y = 90.0
		"gem":
			var g := vivid(Color("ff4ad8"), 1.6, 0.15, 0.2)
			add(r, cyl(0.0, 0.2, 0.26, 6), g, Vector3(0, 0.32, 0))
			add(r, cyl(0.2, 0.0, 0.26, 6), g, Vector3(0, 0.06, 0))
			add(r, torus(0.22, 0.25), gold, Vector3(0, 0.19, 0))
	return r


## The corner tiles of the three mini games, all dressed alike: a light frame, four studs, a paint splat, something
## standing on it that says which game it is, and a name plate along the front edge. Built to sit on a tile of `size`.
static func corner_tile(kind: String, size: float) -> Node3D:
	var spec := {"boost": [Color("ffd400"), Color("ffd400"), "PICK 1"], "crate": [Color("ff9a3c"), Color("e3a862"), "CRATE"],
		"gift": [Color("ff2e93"), Color("ff9acb"), "GIFT"]}
	var s: Array = spec[kind]
	var ink := vivid(Color("0e0e12"), 0.0, 0.6)
	var r := Node3D.new()
	# the frame and the studs
	var half := size * 0.5 - 0.17
	var frame := vivid(Color("9a78f0"), 0.0, 0.6)
	for sx in [-1, 1]:
		add(r, box(Vector3(0.05, 0.03, half * 2.0), 0.3, 0.01), frame, Vector3(sx * half, 0.02, 0))
		add(r, box(Vector3(half * 2.0, 0.03, 0.05), 0.3, 0.01), frame, Vector3(0, 0.02, sx * half))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add(r, cyl(0.06, 0.06, 0.06, 10), vivid(Color("f3ecd2"), 0.0, 0.5), Vector3(sx * (size * 0.5 - 0.1), 0.03, sz * (size * 0.5 - 0.1)))
	# the paint splat under the prop
	var splat := vivid(s[0], 0.3, 0.5)
	var k := 0
	for b in [[0.0, 0.0, 0.36], [0.2, 0.1, 0.2], [-0.22, 0.12, 0.19], [0.06, -0.24, 0.19], [-0.1, -0.1, 0.24]]:
		add(r, cyl(b[2], b[2], 0.02, 18), splat, Vector3(b[0], 0.012 + 0.002 * k, b[1]))
		k += 1
	# what stands on it
	var prop := Node3D.new()
	prop.position = Vector3(-0.1, 0.03, -0.1)
	prop.scale = Vector3.ONE * 1.2
	r.add_child(prop)
	match kind:
		"crate":
			_prop_crate(prop)
		"gift":
			_prop_gift(prop)
		_:
			_prop_tickets(prop)
	loop_prop(prop, "position:y", 0.03, 0.1, 1.1)
	# the name plate lies along the front-right edge, reading the same way as the other flat labels
	var px := size * 0.5 - 0.22
	add(r, box(Vector3(0.36, 0.035, 1.15), 0.3, 0.01), ink, Vector3(px, 0.04, 0))
	add(r, box(Vector3(0.29, 0.045, 1.07), 0.3, 0.01), vivid(s[1], 0.0, 0.5), Vector3(px, 0.045, 0))
	var l := Label3D.new()
	l.text = s[2]
	l.font_size = 40 if s[2].length() <= 5 else 31
	l.pixel_size = 0.01
	l.modulate = Color("0e0e12")
	l.outline_size = 0
	l.rotation_degrees = Vector3(-90, 90, 0)
	l.position = Vector3(px, 0.075, 0)
	r.add_child(l)
	return r


static func _prop_crate(p: Node3D) -> void:
	var wood := vivid(Color("c98a4b"), 0.0, 0.7)
	var light := vivid(Color("e3a862"), 0.0, 0.7)
	var dark := vivid(Color("7a4a1c"), 0.0, 0.7)
	var ink := vivid(Color("0e0e12"), 0.0, 0.6)
	add(p, box(Vector3(0.66, 0.5, 0.66), 0.2, 0.05), wood, Vector3(0, 0.25, 0))
	add(p, box(Vector3(0.72, 0.09, 0.72), 0.2, 0.04), light, Vector3(0, 0.52, 0))
	# planks on the two sides the camera sees, and iron corners
	for f in [0.17, 0.34]:
		add(p, box(Vector3(0.675, 0.025, 0.675), 0.2, 0.01), dark, Vector3(0, f, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add(p, box(Vector3(0.09, 0.54, 0.09), 0.3, 0.02), ink, Vector3(sx * 0.31, 0.26, sz * 0.31))
	for deg in [0, 90]:
		var q := Label3D.new()
		q.text = "?"
		q.font_size = 110
		q.pixel_size = 0.0045
		q.modulate = Color("fff6dc")
		q.outline_size = 14
		q.outline_modulate = Color("0e0e12")
		q.shaded = false
		q.double_sided = false
		q.rotation_degrees = Vector3(0, deg, 0)
		q.position = Vector3(0.34, 0.27, 0) if deg == 90 else Vector3(0, 0.27, 0.34)
		p.add_child(q)


static func _prop_gift(p: Node3D) -> void:
	var wood := vivid(Color("c98a4b"), 0.0, 0.7)
	var light := vivid(Color("e3a862"), 0.0, 0.7)
	var pink := vivid(Color("ff2e93"), 0.25, 0.5)
	var cream := vivid(Color("fff1c9"), 0.0, 0.6)
	add(p, box(Vector3(0.6, 0.36, 0.6), 0.2, 0.05), wood, Vector3(0, 0.18, 0))
	add(p, box(Vector3(0.68, 0.13, 0.68), 0.2, 0.04), light, Vector3(0, 0.42, 0))
	# the ribbon crosses the lid and drops down both faces
	add(p, box(Vector3(0.14, 0.15, 0.71), 0.2, 0.02), pink, Vector3(0, 0.425, 0))
	add(p, box(Vector3(0.71, 0.15, 0.14), 0.2, 0.02), pink, Vector3(0, 0.425, 0))
	add(p, box(Vector3(0.625, 0.36, 0.13), 0.2, 0.02), pink, Vector3(0, 0.18, 0))
	add(p, box(Vector3(0.13, 0.36, 0.625), 0.2, 0.02), pink, Vector3(0, 0.18, 0))
	# the bow
	for sx in [-1, 1]:
		var loop := add(p, sphere(0.15), pink, Vector3(sx * 0.15, 0.6, 0), Vector3(0, 0, sx * 28))
		loop.scale = Vector3(1.0, 0.65, 0.55)
	add(p, sphere(0.085), pink, Vector3(0, 0.56, 0))


static func _prop_tickets(p: Node3D) -> void:
	var cream := vivid(Color("f3ecd2"), 0.0, 0.7)
	var ink := vivid(Color("0e0e12"), 0.0, 0.6)
	var face := Node3D.new()
	face.rotation_degrees = Vector3(0, 45, 0)   # square to the camera
	face.scale = Vector3.ONE * 1.3
	p.add_child(face)
	# three cards, face down, fanned out: a "?" on each
	for t in [[-0.3, 20.0, Color("19d3c5"), 0.0], [0.3, -20.0, Color("ff2e93"), 0.0], [0.0, 0.0, Color("ffd400"), 0.05]]:
		var card := Node3D.new()
		card.position = Vector3(t[0], 0.0, t[3])
		card.rotation_degrees = Vector3(0, 0, t[1])
		face.add_child(card)
		add(card, box(Vector3(0.4, 0.56, 0.05), 0.2, 0.02), ink, Vector3(0, 0.3, -0.012))
		add(card, box(Vector3(0.36, 0.52, 0.05), 0.2, 0.02), cream, Vector3(0, 0.3, 0))
		add(card, box(Vector3(0.27, 0.42, 0.06), 0.2, 0.02), vivid(t[2], 0.15, 0.5), Vector3(0, 0.3, 0.004))
		var q := Label3D.new()
		q.text = "?"
		q.font_size = 100
		q.pixel_size = 0.0042
		q.modulate = Color("0e0e12")
		q.outline_size = 0
		q.shaded = false
		q.double_sided = false
		q.position = Vector3(0, 0.3, 0.036)
		card.add_child(q)
