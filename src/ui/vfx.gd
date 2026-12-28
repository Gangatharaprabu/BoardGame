class_name Vfx
extends RefCounted
## Placeholder visual effects built from particles, rings, beams and lights.
## Everything is made in code so it needs no art files. `host` is the scene node that
## owns the effects; it must have an `anim_speed` variable (tests set it high to skip waiting).
## Particles are CPUParticles3D so they behave the same on web, phone and desktop.

const COLORS := {
	"water": Color("1c63e6"), "air": Color("12b3ab"),
	"shock": Color("ffb300"), "fire": Color("f03e08"),
	"ice": Color("2fa8ee"), "plasma": Color("cf1aae"), "steam": Color("a9c9ee"),
}

var host: Node3D
## When true, effects use normal (not additive) blending so dark colours stay dark and show up on bright tiles.
var dark := false


func _init(h: Node3D) -> void:
	host = h
	for st in ["splatter", "puddle"]:
		for v in 2:
			_splat_texture(st, v)


func spd() -> float:
	return float(host.anim_speed)


func color_of(element: String) -> Color:
	return COLORS.get(element, Color.WHITE)


# ------------------------------------------------------------------ materials

func glow(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if dark else BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	return m


func _free_later(node: Node, seconds: float) -> void:
	if not host.is_inside_tree():
		return
	host.get_tree().create_timer(seconds / spd() + 0.05).timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free())


func _fade_ramp(color: Color) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color.r, color.g, color.b, 1.0), Color(color.r, color.g, color.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	return g


# ------------------------------------------------------------------ particles

func particles(color: Color, amount: int, life: float, size: float, one_shot: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	p.mesh = mesh
	p.material_override = glow(color)
	p.amount = amount
	p.lifetime = life / spd() if one_shot else life
	p.one_shot = one_shot
	p.explosiveness = 1.0 if one_shot else 0.0
	p.color_ramp = _fade_ramp(color)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	return p


## A soft puff of dust or smoke: grey-brown clouds that billow outward, rise a little and fade.
## `loop` makes a steady wisp instead (smoke from a damaged tower).
func dust(pos: Vector3, size := 1.0, color := Color("cdbd9a"), count := 8, loop := false, throws_junk := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.8 * size
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = Models.soft_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_receive_shadows = true
	p.material_override = m
	p.amount = count
	p.lifetime = (1.6 if loop else 0.95) / (1.0 if loop else spd())
	p.one_shot = not loop
	p.explosiveness = 0.0 if loop else 0.85
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color.r, color.g, color.b, 0.0), Color(color.r, color.g, color.b, 0.7), Color(color.r, color.g, color.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	p.color_ramp = g
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.7))
	p.scale_amount_curve = c
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * size
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 0.5 * size
	p.initial_velocity_max = 1.5 * size
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.2
	p.damping_max = 2.0
	p.position = pos
	host.add_child(p)
	p.emitting = true
	if not loop:
		_free_later(p, p.lifetime * spd() + 0.2)
		if size >= 1.4 and throws_junk:  # a big slam throws junk
			junk(Vector3(pos.x, 0.2, pos.z), clampi(int(size * 2.0), 3, 7), 0.55 * minf(size, 2.2))
	return p



# ------------------------------------------------------------------ paint toolkit
## The look of every attack: flat, black-outlined blobs of paint that stretch along their speed, land as
## flat stains on the tile, plus chunky junk (cans, crates, paper) that tumbles with them.

const PAINT := {
	"fire": Color("ff5418"), "water": Color("2a8cff"), "shock": Color("ffd400"), "air": Color("22dccd"),
	"ice": Color("6fd0ff"), "plasma": Color("ff2d95"), "steam": Color("cfe3f5"),
}
const JUNK_COLORS := [Color("c9ccd4"), Color("e9e4d2"), Color("2c2f36"), Color("ff2d95"), Color("19e3ff"), Color("ffd400")]
const MAX_STAINS := 70
const STAIN_SCALE := 1.4  # floor splashes are drawn a bit bigger than the radius asked for

var _paint_mats := {}
var _splat_tex_map := {}
var _stains := 0
## 1.25 while a tower attack is playing (its splashes on the ground are 25% bigger); 1.0 otherwise
var stain_mult := 1.0


func paint_of(element: String) -> Color:
	return PAINT.get(element, color_of(element))


func _later(seconds: float, f: Callable) -> void:
	if host.is_inside_tree():
		host.get_tree().create_timer(seconds / spd()).timeout.connect(f)


## A flat colour with a black outline pass behind it (meshes should have radius 0.5 so the outline scales with them).
func paint_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _paint_mats.has(key):
		return _paint_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = Color("0e0e12")
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = 0.09
	m.next_pass = o
	_paint_mats[key] = m
	return m


func _blob_mesh(stretch: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = stretch
	s.radial_segments = 10
	s.rings = 6
	return s


static var _drop: ArrayMesh


## A teardrop lying along Y: a round head at +Y (radius 0.5) and a pointed tail trailing toward -Y.
func drop_mesh() -> ArrayMesh:
	if _drop != null:
		return _drop
	var prof: Array = []
	for i in range(0, 8):  # the head, from the top to just past the equator
		var a := deg_to_rad(i * 15.0)
		prof.append(Vector2(0.5 * sin(a), 0.15 + 0.5 * cos(a)))
	prof.append(Vector2(0.34, -0.2))
	prof.append(Vector2(0.2, -0.55))
	prof.append(Vector2(0.09, -0.92))
	prof.append(Vector2(0.0, -1.3))
	const SEG := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in prof.size() - 1:
		for j in SEG:
			var a0 := TAU * float(j) / SEG
			var a1 := TAU * float(j + 1) / SEG
			var p00 := Vector3(prof[i].x * cos(a0), prof[i].y, prof[i].x * sin(a0))
			var p01 := Vector3(prof[i].x * cos(a1), prof[i].y, prof[i].x * sin(a1))
			var p10 := Vector3(prof[i + 1].x * cos(a0), prof[i + 1].y, prof[i + 1].x * sin(a0))
			var p11 := Vector3(prof[i + 1].x * cos(a1), prof[i + 1].y, prof[i + 1].x * sin(a1))
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p01)
			st.add_vertex(p01)
			st.add_vertex(p10)
			st.add_vertex(p11)
	st.generate_normals()
	_drop = st.commit()
	return _drop


func paint_particles(color: Color, amount: int, life: float, size: float, stretch: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = drop_mesh()
	p.material_override = paint_mat(color)
	p.amount = amount
	p.lifetime = life / spd()
	p.one_shot = true
	p.explosiveness = 1.0
	p.particle_flag_align_y = true
	p.scale_amount_min = size * 1.4
	p.scale_amount_max = size * 2.6
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(0.75, 1.0))
	c.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = c
	return p


## Procedural splat images, white fill with a thin black edge, tinted by the material colour.
##   "splatter": a solid centre, tapering streaks and droplets that shrink with distance
##   "puddle":   a smooth wavy pool with a darker inner rim and a few tiny droplets
func _splat_texture(style: String, variant: int) -> Texture2D:
	var key := "%s%d" % [style, variant]
	if _splat_tex_map.has(key):
		return _splat_tex_map[key]
	const N := 128
	const EDGE := 0.016
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + variant * 313 + (17 if style == "puddle" else 0)
	var ph := rng.randf() * TAU
	var spikes: Array = []
	var sats: Array = []
	if style == "puddle":
		for i in 7:
			var a := rng.randf() * TAU
			sats.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.33, 0.45), rng.randf_range(0.008, 0.028)])
	else:
		for i in 11:
			var a := float(i) / 11.0 * TAU + rng.randf() * 0.35
			var length := rng.randf_range(0.05, 0.17) * (1.3 if i % 3 == 0 else 1.0)
			var r0 := 0.12
			var dir := Vector2(cos(a), sin(a))
			spikes.append([dir, r0, length, rng.randf_range(0.016, 0.03), dir * (r0 + length)])
			if rng.randf() < 0.8:
				sats.append([dir * (r0 + length + rng.randf_range(0.03, 0.07)), rng.randf_range(0.008, 0.016)])
		for i in 34:
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.27, 0.47)
			sats.append([Vector2(cos(a), sin(a)) * d, maxf(0.004, 0.02 * (1.0 - d / 0.5)) + rng.randf() * 0.004])
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var ink := Color("0e0e12")
	for y in N:
		for x in N:
			var p := Vector2((float(x) + 0.5) / N - 0.5, (float(y) + 0.5) / N - 0.5)
			var ang := atan2(p.y, p.x)
			var d := 1e9
			if style == "puddle":
				var r := 0.3 * (0.82 + 0.1 * sin(3.0 * ang + ph) + 0.07 * sin(5.0 * ang + 2.0) + 0.04 * sin(9.0 * ang))
				d = p.length() - r
			else:
				var r := 0.15 * (1.0 + 0.16 * sin(3.0 * ang + ph) + 0.1 * sin(7.0 * ang + 1.0) + 0.06 * sin(11.0 * ang))
				d = p.length() - r
				for sp in spikes:
					var dir: Vector2 = sp[0]
					var u := p.dot(dir)
					var ds := 1e9
					if u > sp[1] - 0.03 and u <= sp[1] + sp[2]:
						var t := clampf((u - sp[1]) / sp[2], 0.0, 1.0)
						ds = absf(p.cross(dir)) - sp[3] * (1.0 - 0.93 * t)
					elif u > sp[1] + sp[2]:
						ds = p.distance_to(sp[4]) - 0.01
					d = minf(d, ds)
			for sa in sats:
				d = minf(d, p.distance_to(sa[0]) - sa[1])
			var col := Color(0, 0, 0, 0)
			if d < 0.0:
				col = Color.WHITE
				if style == "puddle" and d < -0.03 and d > -0.05:
					col = Color(0.72, 0.72, 0.72, 1.0)
			elif d < EDGE:
				col = ink
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_splat_tex_map[key] = ImageTexture.create_from_image(img)
	return _splat_tex_map[key]


## A flat stain on the tile that pops in, stays a moment, dries a little darker, then fades.
## style: "auto" (puddle for water, splatter otherwise), "splatter" or "puddle".
func splat(pos: Vector3, color: Color, radius: float, seconds := 2.2, style := "auto") -> void:
	if _stains >= MAX_STAINS or not host.is_inside_tree():
		return
	_stains += 1
	if style == "auto":
		style = "puddle" if color.is_equal_approx(PAINT.water) else "splatter"
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _splat_texture(style, randi() % 2)
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 6
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(pos.x, 0.135 + randf() * 0.004, pos.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3.ONE * 0.1
	host.add_child(m)
	var shine: MeshInstance3D = null
	var shine_mat: StandardMaterial3D = null
	if style == "puddle":  # a wet highlight that fades as it dries
		shine = MeshInstance3D.new()
		var sq := PlaneMesh.new()
		sq.size = Vector2.ONE * 0.2
		shine.mesh = sq
		shine_mat = StandardMaterial3D.new()
		shine_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine_mat.albedo_texture = Models.soft_tex()
		shine_mat.albedo_color = Color(1, 1, 1, 0.55)
		shine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shine_mat.render_priority = 7
		shine.material_override = shine_mat
		shine.position = Vector3(-0.1, 0.003, -0.1)
		shine.scale = Vector3(1.0, 1.0, 0.45)
		shine.rotation.y = 0.6
		shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(shine)
	var tw := host.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * radius * 2.0 * STAIN_SCALE * stain_mult, 0.14 / spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if seconds >= 100.0:
		# a held stain stays until release_held_stains(), so the finale's paint is still on the board under the win popup
		m.add_to_group("held_stain")
		return
	tw.tween_interval(seconds * 0.55 / spd())
	tw.tween_property(mat, "albedo_color", color.darkened(0.22), seconds * 0.4 / spd())
	if shine_mat != null:
		tw.parallel().tween_property(shine_mat, "albedo_color:a", 0.0, seconds * 0.4 / spd())
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5 / spd())
	tw.tween_callback(func():
		_stains -= 1
		m.queue_free())


## Fades out every stain made with a very long lifetime (the finale's paint).
func release_held_stains(seconds := 0.6) -> void:
	if not host.is_inside_tree():
		return
	for m in host.get_tree().get_nodes_in_group("held_stain"):
		m.remove_from_group("held_stain")
		_stains = maxi(0, _stains - 1)
		var mat := (m as MeshInstance3D).material_override as StandardMaterial3D
		var tw := host.create_tween()
		if mat != null:
			tw.tween_property(mat, "albedo_color:a", 0.0, seconds)
		tw.tween_callback(m.queue_free)


## Paint flung out of a spot: stretched outlined blobs, then stains where it comes down.
func paint_burst(pos: Vector3, color: Color, scale := 1.0, spread := 62.0, stains := true) -> void:
	var n := clampi(int(14.0 * scale), 6, 28)
	# a few big drops and lots of tiny ones: real paint is never one size
	for group in 2:
		var big := group == 0
		var p := paint_particles(color, maxi(3, int(n * (0.45 if big else 1.0))), 0.8, 0.15 * clampf(scale, 0.7, 1.8), true)
		p.scale_amount_min = 0.14 * clampf(scale, 0.7, 1.8) * (1.5 if big else 0.4)
		p.scale_amount_max = 0.14 * clampf(scale, 0.7, 1.8) * (3.0 if big else 1.1)
		p.direction = Vector3.UP
		p.spread = spread
		p.initial_velocity_min = (2.5 if big else 3.5) * scale
		p.initial_velocity_max = (5.0 if big else 7.5) * scale
		p.gravity = Vector3(0, -14.0, 0)
		p.position = pos
		host.add_child(p)
		p.emitting = true
		_free_later(p, p.lifetime * spd() + 0.2)
	if stains:
		var k := clampi(int(2.0 + scale * 1.5), 2, 5)
		for i in k:
			var a := randf() * TAU
			var d := randf_range(0.2, 0.8) * (0.5 + scale * 0.5)
			var at := Vector3(pos.x + cos(a) * d, 0.0, pos.z + sin(a) * d)
			var r := randf_range(0.28, 0.5) * clampf(scale, 0.7, 1.8) * (1.4 if i == 0 else 1.0)
			_later(0.12 + randf() * 0.22, func(): splat(at, color, r))


## Chunky junk that tumbles out of a spot: cans, crates and scraps in the street colours.
func junk(pos: Vector3, count := 5, scale := 1.0, colors: Array = JUNK_COLORS) -> void:
	if not host.is_inside_tree():
		return
	for i in count:
		var m := MeshInstance3D.new()
		var round_one := i % 3 == 0
		if round_one:
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 8
			m.mesh = c
		else:
			m.mesh = Models.box(Vector3.ONE, 0.25)
		m.material_override = paint_mat(colors[i % colors.size()])
		var sz := randf_range(0.16, 0.28) * scale
		m.scale = Vector3(sz, sz * (1.3 if round_one else 0.8), sz)
		m.position = pos
		host.add_child(m)
		var a := randf() * TAU
		var v := Vector3(cos(a), 0, sin(a)) * randf_range(1.2, 3.2) * scale
		var up := randf_range(4.0, 7.0) * scale
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var dur := 0.95
		var tw := host.create_tween()
		tw.tween_method(func(t: float):
			if not is_instance_valid(m):
				return
			var s := t * dur
			m.position = Vector3(pos.x + v.x * s, maxf(0.12, pos.y + up * s - 5.5 * s * s), pos.z + v.z * s)
			m.rotation = spin * s, 0.0, 1.0, dur / spd())
		tw.tween_interval(0.25 / spd())
		tw.tween_property(m, "scale", Vector3.ZERO, 0.25 / spd())
		tw.tween_callback(m.queue_free)


## A one-off burst of sparks. The look depends on the element.
func burst(pos: Vector3, element: String, scale := 1.0) -> void:
	var c := paint_of(element)
	match element:
		"fire":  # orange paint, a scorch stain and embers that rise
			paint_burst(pos, c, scale)
			splat(Vector3(pos.x, 0, pos.z), Color("2a1a12"), 0.55 * clampf(scale, 0.7, 1.6), 2.6)
			var e := particles(Color("ffd24a"), int(10 * scale), 0.9, 0.05 * scale, true)
			e.direction = Vector3.UP
			e.spread = 45.0
			e.initial_velocity_min = 1.5 * scale
			e.initial_velocity_max = 3.5 * scale
			e.gravity = Vector3(0, 1.5, 0)
			e.position = pos
			host.add_child(e)
			e.emitting = true
			_free_later(e, e.lifetime * spd() + 0.2)
		"water":  # a paint balloon bursting: droplets and a puddle
			paint_burst(pos, c, scale * 1.1, 75.0)
		"shock":  # yellow spatter and cans jumping off the ground
			paint_burst(pos, c, scale * 1.15, 100.0)
			if scale >= 1.0:
				junk(Vector3(pos.x, 0.2, pos.z), clampi(int(2.0 * scale), 2, 6), 0.7 * clampf(scale, 0.8, 1.5))
		_:  # air: teal streaks, grey dust and scraps blown away
			paint_burst(pos, c, scale * 1.1, 90.0)
			dust(Vector3(pos.x, 0.2, pos.z), 0.6 * scale, Color("c9c7bb"), 4)
			if scale >= 1.2:
				junk(Vector3(pos.x, 0.2, pos.z), 3, 0.7)


## A soft, always-on effect that sits on a hazard tile.
## `tint` (alpha > 0) overrides the element colour; `lift` raises the emitter so it sits above a splat on the tile.
func ambient(element: String, tint := Color(0, 0, 0, 0), lift := 0.0) -> CPUParticles3D:
	var c := tint if tint.a > 0.0 else color_of(element)
	var was := dark
	dark = tint.a > 0.0
	var p := particles(c.lightened(0.35) if dark else c, 18 if dark else 10, 1.1, 0.11 if dark else 0.07, false)
	dark = was
	p.position = Vector3(0, lift, 0)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	match element:
		"fire":
			p.gravity = Vector3(0, 1.2, 0)
		"water":
			p.gravity = Vector3(0, 0.3, 0)
		"shock":
			p.lifetime = 0.5
			p.spread = 90.0
			p.initial_velocity_max = 2.5
			p.gravity = Vector3.ZERO
		_:
			p.gravity = Vector3(0, 0.6, 0)
			p.spread = 70.0
	p.emitting = true
	return p


# ------------------------------------------------------------------ shapes

func ring(pos: Vector3, color: Color, radius: float, seconds: float, thick := 0.12) -> void:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.0 - thick
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 6
	m.mesh = t
	var mat := glow(color, 0.9)
	m.material_override = mat
	m.position = pos
	m.scale = Vector3.ONE * 0.1
	host.add_child(m)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * radius, seconds / spd()).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, seconds / spd())
	tw.chain().tween_callback(m.queue_free)


func beam(pos: Vector3, color: Color, height: float, seconds: float) -> void:
	# a fountain of paint shooting up out of the spot, with a splat under it
	var k := clampf(height * 0.38, 0.8, 2.2)
	var p := paint_particles(color, clampi(int(8.0 * k), 8, 20), 0.9, 0.11 * k, true)
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 4.0 + height * 1.2
	p.initial_velocity_max = 6.0 + height * 1.6
	p.gravity = Vector3(0, -13.0, 0)
	p.position = Vector3(pos.x, 0.2, pos.z)
	host.add_child(p)
	p.emitting = true
	_free_later(p, p.lifetime * spd() + 0.2)
	splat(Vector3(pos.x, 0, pos.z), color, 0.5 * k, 2.4)


func flash(pos: Vector3, color: Color, energy := 4.0, seconds := 0.35) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 5.0
	l.position = pos
	host.add_child(l)
	var tw := host.create_tween()
	tw.tween_property(l, "light_energy", 0.0, seconds / spd())
	tw.tween_callback(l.queue_free)


## The board speaks in pictures: only numbers float up (damage, gold, XP), never words.
static var words := false


func float_text(pos: Vector3, text: String, color: Color, size := 56) -> void:
	if not words:
		var rx := RegEx.new()
		rx.compile("[A-Za-z]{2,}")
		if rx.search(text) != null:
			return
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 14
	l.modulate = color
	l.position = pos
	host.add_child(l)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y + 1.6, 0.9 / spd()).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5 / spd()).set_delay(0.5 / spd())
	tw.chain().tween_callback(l.queue_free)


## ---------------------------------------------------------------- calm effects (no blasts)

const CONFETTI_COLORS := [Color("ff2d95"), Color("19e3ff"), Color("ffd400"), Color("b6ff2e"), Color("fff6dc")]
static var _star_tex: ImageTexture


func star_texture() -> ImageTexture:
	if _star_tex == null:
		var n := 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := absf((x + 0.5) / n * 2.0 - 1.0)
				var v := absf((y + 0.5) / n * 2.0 - 1.0)
				var d := sqrt(u) + sqrt(v)  # an astroid: a four-point star
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 6.0, 0.0, 1.0)))
		_star_tex = ImageTexture.create_from_image(img)
	return _star_tex


## Small four-point sparkles that pop outward, twinkle and fade.
func sparkles(pos: Vector3, color: Color, count := 8, radius := 1.0, size := 0.32) -> void:
	if not host.is_inside_tree():
		return
	for i in count:
		var sp := Sprite3D.new()
		sp.texture = star_texture()
		sp.pixel_size = size / 32.0
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.no_depth_test = true
		sp.modulate = color
		sp.position = pos
		sp.scale = Vector3.ONE * 0.1
		host.add_child(sp)
		var a := randf() * TAU
		var to := pos + Vector3(cos(a) * radius * randf_range(0.5, 1.0), randf_range(0.2, 1.0) * radius, sin(a) * radius * randf_range(0.5, 1.0))
		var life := randf_range(0.5, 0.85) / spd()
		var tw := host.create_tween().set_parallel(true)
		tw.tween_property(sp, "position", to, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(sp, "scale", Vector3.ONE * randf_range(0.8, 1.4), life * 0.35).set_trans(Tween.TRANS_BACK)
		tw.tween_property(sp, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)
		tw.chain().tween_callback(sp.queue_free)


## Paper strips thrown up that tumble down.
func confetti(pos: Vector3, count := 24, scale := 1.0) -> void:
	if not host.is_inside_tree():
		return
	for i in count:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 0.03, 0.1) * scale
		m.mesh = bm
		m.material_override = Models.unshaded(CONFETTI_COLORS[i % CONFETTI_COLORS.size()])
		m.position = pos
		host.add_child(m)
		var a := randf() * TAU
		var v := Vector3(cos(a), 0, sin(a)) * randf_range(0.6, 2.6) * scale
		var up := randf_range(4.0, 7.0) * scale
		var spin := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		var dur := 1.15
		var tw := host.create_tween()
		tw.tween_method(func(t: float):
			if not is_instance_valid(m):
				return
			var q := t * dur
			m.position = Vector3(pos.x + v.x * q, maxf(0.12, pos.y + up * q - 6.0 * q * q), pos.z + v.z * q)
			m.rotation = spin * q, 0.0, 1.0, dur / spd())
		tw.tween_property(m, "scale", Vector3.ZERO, 0.2 / spd())
		tw.tween_callback(m.queue_free)


## Soft mist that drifts up with a few "+" signs: healing.
func heal_mist(pos: Vector3, color := Color("b6ff2e")) -> void:
	dust(pos + Vector3(0, 0.2, 0), 1.3, color, 10)
	for i in 4:
		var l := Label3D.new()
		l.text = "+"
		l.font_size = 120
		l.pixel_size = 0.008
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_size = 26
		l.outline_modulate = Color("0e0e12")
		l.modulate = color
		l.position = pos + Vector3(randf_range(-0.7, 0.7), randf_range(0.0, 0.5), randf_range(-0.3, 0.3))
		l.modulate.a = 0.0
		host.add_child(l)
		var tw := host.create_tween().set_parallel(true)
		var d := 0.12 * i / spd()
		tw.tween_property(l, "modulate:a", 1.0, 0.15 / spd()).set_delay(d)
		tw.tween_property(l, "position:y", l.position.y + 1.6, 1.0 / spd()).set_delay(d).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 0.0, 0.4 / spd()).set_delay(d + 0.6 / spd())
		tw.chain().tween_callback(l.queue_free)


## Cracks racing out of a point on the floor, then rubble: a stomp or a falling boulder.
func cracks(pos: Vector3, radius := 1.6, count := 7) -> void:
	if not host.is_inside_tree():
		return
	for i in count:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 0.02, 0.08)
		m.mesh = bm
		m.material_override = Models.unshaded(Color("0e0e12"))
		m.position = Vector3(pos.x, 0.14, pos.z)
		var a := float(i) / count * TAU + randf_range(-0.2, 0.2)
		m.rotation.y = -a
		var len := radius * randf_range(0.7, 1.2)
		m.scale = Vector3(0.05, 1.0, randf_range(0.8, 1.4))
		host.add_child(m)
		var tw := host.create_tween()
		tw.tween_method(func(k: float):
			if is_instance_valid(m):
				m.scale.x = k
				m.position = Vector3(pos.x + cos(a) * k * 0.5, 0.14, pos.z + sin(a) * k * 0.5), 0.05, len, 0.18 / spd()).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.1 / spd())
		tw.tween_property(m, "scale:z", 0.0, 0.4 / spd())
		tw.tween_callback(m.queue_free)
	dust(pos + Vector3(0, 0.2, 0), radius * 0.9, Color("b9a78a"), 10)
	junk(pos + Vector3(0, 0.2, 0), 6, 0.8, [Color("6b7280"), Color("555b68"), Color("e9e4d2")])


## A little equaliser flicking on above a speaker.
func eq_bars(pos: Vector3, color: Color, seconds := 0.6) -> void:
	if not host.is_inside_tree():
		return
	for i in 5:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 1.0, 0.14)
		m.mesh = bm
		m.material_override = paint_mat(color)
		m.position = pos + Vector3((i - 2) * 0.24, 0, 0)
		m.scale = Vector3(1, 0.05, 1)
		host.add_child(m)
		var tw := host.create_tween()
		for k in 4:
			tw.tween_property(m, "scale:y", randf_range(0.3, 1.0), seconds / 5.0 / spd())
		tw.tween_property(m, "scale:y", 0.02, seconds / 5.0 / spd())
		tw.tween_callback(m.queue_free)


## Three quick thumps, like a speaker.
func thump(node: Node3D, factor := 1.12) -> void:
	if node == null or not is_instance_valid(node):
		return
	var base := node.scale
	var tw := host.create_tween()
	for i in 3:
		tw.tween_property(node, "scale", base * factor, 0.04 / spd())
		tw.tween_property(node, "scale", base, 0.06 / spd())


## A fresh coat of paint sweeping up a tower, with a few drips: built, upgraded or repaired.
func paint_up(pos: Vector3, color: Color, height := 1.8, radius := 0.75) -> void:
	if not host.is_inside_tree():
		return
	var m := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.5
	cy.bottom_radius = 0.5
	cy.height = 0.5
	cy.radial_segments = 16
	m.mesh = cy
	m.material_override = paint_mat(color)
	m.scale = Vector3(radius * 2.0, 0.35, radius * 2.0)
	m.position = pos
	host.add_child(m)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(m, "position:y", pos.y + height, 0.5 / spd()).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(m, "scale", Vector3(radius * 1.2, 0.1, radius * 1.2), 0.5 / spd()).set_delay(0.15 / spd())
	tw.chain().tween_callback(m.queue_free)
	for i in 4:
		var d := MeshInstance3D.new()
		d.mesh = drop_mesh()
		d.material_override = paint_mat(color)
		d.rotation_degrees = Vector3(180, 0, 0)  # head down, tail up
		d.scale = Vector3.ONE * 0.2
		var a := float(i) / 4.0 * TAU
		var x := pos.x + cos(a) * radius * 0.9
		var z := pos.z + sin(a) * radius * 0.9
		d.position = Vector3(x, pos.y + height * 0.7, z)
		d.visible = false
		host.add_child(d)
		var dt := host.create_tween()
		dt.tween_interval((0.35 + 0.08 * i) / spd())
		dt.tween_callback(func(): d.visible = true)
		dt.tween_property(d, "position:y", pos.y + 0.2, 0.45 / spd()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dt.tween_property(d, "scale", Vector3.ZERO, 0.15 / spd())
		dt.tween_callback(d.queue_free)


## The body of a creature in its own local space (meshes only, shadows ignored): where paint can stick.
func _body_box(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := node.global_transform.affine_inverse()
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh is PlaneMesh or not mi.visible:
			continue
		var bb: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		if first:
			box = bb
			first = false
		else:
			box = box.merge(bb)
	if first:
		box = AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 2.0, 1.0))
	return box


## Paint splats stick to a creature's front and then run down its body in long drips: the splat thins as the paint
## flows out of it, the drip lengthens, and finally the trail drains away from the top.
func body_splats(node: Node3D, color: Color, count := 3, scale := 1.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	var body := _body_box(node)
	var top := body.position.y + body.size.y
	var front := body.position.z + body.size.z + 0.04
	for i in count:
		var holder := Node3D.new()
		var px := body.position.x + body.size.x * randf_range(0.2, 0.8)
		var py := body.position.y + body.size.y * randf_range(0.62, 0.92)
		holder.position = Vector3(px, py, front)
		node.add_child(holder)
		var r := clampf(body.size.x * 0.2, 0.22, 0.5) * scale * randf_range(0.85, 1.15)
		var drop := clampf(py - body.position.y - 0.05, 0.4, 1.8)  # how far it can run
		var blobs := Node3D.new()
		holder.add_child(blobs)
		var parts := [[Vector3.ZERO, 1.0]]
		for k in 4:
			var ang := float(k) / 4.0 * TAU + randf() * 0.6
			parts.append([Vector3(cos(ang), sin(ang) * 0.8, 0.0) * r * 1.15, randf_range(0.28, 0.45)])
		for pt in parts:
			var blob := MeshInstance3D.new()
			blob.mesh = _blob_mesh(1.0)
			blob.material_override = paint_mat(color)
			var br: float = r * float(pt[1])
			blob.scale = Vector3(br * 2.0, br * 1.8, br * 0.7)
			blob.position = pt[0]
			blobs.add_child(blob)
		# the running paint: a trail (a column whose ends we move) and a bead at its tip
		var trail := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 1.0
		cm.radial_segments = 8
		trail.mesh = cm
		trail.material_override = paint_mat(color)
		holder.add_child(trail)
		var bead := MeshInstance3D.new()
		bead.mesh = _blob_mesh(1.0)
		bead.material_override = paint_mat(color)
		holder.add_child(bead)
		var w := r * 0.36
		var run := drop * randf_range(0.7, 1.0)
		var dx := randf_range(-0.25, 0.25) * r
		var set_run := func(head: float, tail: float, thick: float):
			# head and tail are depths below the splat (0 = at the splat)
			var len := maxf(0.001, head - tail)
			trail.scale = Vector3(w * thick, len, w * thick * 0.8)
			trail.position = Vector3(dx, -r * 0.3 - tail - len * 0.5, 0.03)
			bead.scale = Vector3(w * 1.9 * thick, w * 2.3 * thick, w * 1.6 * thick)
			bead.position = Vector3(dx, -r * 0.3 - head, 0.03)
			bead.visible = thick > 0.05
			trail.visible = thick > 0.05
		set_run.call(0.0, 0.0, 0.0)
		holder.scale = Vector3.ZERO
		var tw := host.create_tween()
		tw.tween_interval(0.08 * i / spd())
		tw.tween_property(holder, "scale", Vector3.ONE, 0.12 / spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# 1) the paint runs down; the splat thins as it empties
		tw.tween_method(func(k: float):
			if not is_instance_valid(blobs):
				return
			set_run.call(run * k, 0.0, 1.0)
			blobs.scale = Vector3.ONE * lerpf(1.0, 0.62, k), 0.0, 1.0, 1.5 / spd()).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(0.35 / spd())
		# 2) the trail drains: its top end slides down to the bead while it thins, and the bead sinks away
		tw.tween_method(func(k: float):
			if not is_instance_valid(blobs):
				return
			set_run.call(run + 0.12 * k, run * k, lerpf(1.0, 0.1, k))
			blobs.scale = Vector3.ONE * lerpf(0.62, 0.0, k), 0.0, 1.0, 1.0 / spd()).set_ease(Tween.EASE_IN)
		tw.tween_callback(holder.queue_free)


## Flat beige flecks of dust-paint that pop out of a spot, fly a little way, and shrink to nothing. Used under running minions.
func flecks(pos: Vector3, count := 7) -> void:
	if not host.is_inside_tree() or spd() > 8.0:
		return
	var cols := [Color("d8cba8"), Color("c2b48e"), Color("efe6cc")]
	for i in count:
		var m := MeshInstance3D.new()
		m.mesh = Models.sphere(1.0)
		m.material_override = Models.mat(cols[i % 3], 0.0, 0.9)
		var r := randf_range(0.16, 0.34)
		m.scale = Vector3.ONE * 0.01
		m.position = pos
		host.add_child(m)
		var a := randf() * TAU
		var to := pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 1.0) + Vector3(0, randf_range(0.0, 0.3), 0)
		var life := randf_range(0.7, 1.0) / spd()
		var tw := host.create_tween()
		tw.tween_method(func(k: float):
			if is_instance_valid(m):
				m.position = pos.lerp(to, 1.0 - (1.0 - k) * (1.0 - k)) + Vector3(0, sin(k * PI) * 0.18, 0)
				m.scale = Vector3(1, 0.6, 1) * r * (k / 0.25 if k < 0.25 else 1.0 - (k - 0.25) / 0.75), 0.0, 1.0, life)
		tw.tween_callback(m.queue_free)


func pulse(node: Node3D, factor := 1.3, seconds := 0.25) -> void:
	var tw := host.create_tween()
	tw.tween_property(node, "scale", Vector3.ONE * factor, seconds * 0.4 / spd()).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector3.ONE, seconds * 0.6 / spd()).set_ease(Tween.EASE_IN_OUT)


## Make a mesh's emissive material flare and settle. Used for "I just got hit".
func hit_flash(mesh: MeshInstance3D, strength := 4.0) -> void:
	if mesh == null:
		return
	if mesh.has_meta("flash_all"):
		# a sculpted character: flash every part, not just the main one
		for part in mesh.get_meta("flash_all"):
			_flash_one(part as MeshInstance3D, strength)
		return
	_flash_one(mesh, strength)


func _flash_one(mesh: MeshInstance3D, strength: float) -> void:
	var m := mesh.material_override as StandardMaterial3D
	if m == null:
		return
	m.emission_enabled = true
	var base := m.emission_energy_multiplier
	m.emission_energy_multiplier = strength
	var tw := host.create_tween()
	tw.tween_property(m, "emission_energy_multiplier", base, 0.4 / spd())


func camera_shake(cam: Camera3D, strength := 0.25, seconds := 0.3) -> void:
	var tw := host.create_tween()
	var steps := 6
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		tw.tween_property(cam, "h_offset", randf_range(-1.0, 1.0) * strength * k, seconds / steps / spd())
		tw.parallel().tween_property(cam, "v_offset", randf_range(-1.0, 1.0) * strength * k, seconds / steps / spd())
	tw.tween_property(cam, "h_offset", 0.0, 0.03 / spd())
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.03 / spd())


# ------------------------------------------------------------------ projectiles

## Fire a glowing ball on an arc with a particle trail. Calls `done` when it lands.
## Returns immediately so several can fly at once.
func launch(from: Vector3, to: Vector3, element: String, size: float, seconds: float, arc: float, done: Callable, tint := Color(0, 0, 0, 0)) -> void:
	var c := tint if tint.a > 0.0 else paint_of(element)
	var root := Node3D.new()
	root.position = from
	host.add_child(root)
	var blob := MeshInstance3D.new()
	blob.mesh = drop_mesh()
	blob.material_override = paint_mat(c)
	blob.rotation_degrees = Vector3(-90, 0, 0)  # head forward, tail trailing behind
	blob.scale = Vector3.ONE * size * 2.0
	blob.position = Vector3(0, 0, size * 0.5)
	root.add_child(blob)
	# drips shaken off along the way
	var trail := paint_particles(c, 16, 0.55, size * 0.7, false)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.local_coords = false
	trail.direction = Vector3.DOWN
	trail.spread = 90.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.9
	trail.gravity = Vector3(0, -7.0, 0)
	trail.emitting = true
	root.add_child(trail)

	var last := {"p": from}
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(root):
			return
		var np := from.lerp(to, t) + Vector3(0, sin(PI * t) * arc, 0)
		var d: Vector3 = np - last.p
		if d.length() > 0.0005:
			root.position = np
			var up := Vector3.UP if absf(d.normalized().y) < 0.97 else Vector3.RIGHT
			root.look_at(np + d, up)
		last.p = np,
		0.0, 1.0, seconds / spd()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(root):
			blob.visible = false
			trail.emitting = false
		_free_later(root, 0.6)
		done.call())

