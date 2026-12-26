class_name HazardFx
extends RefCounted
## What happens to the hero when they land on a hazard splat. No blast: the paint does something to the hero.
##   damage  -> bucket drop   (a paint bucket dumps over the hero)
##   scorch  -> paint creeps up (orange paint climbs the body with smoke, then dries off)
##   freeze  -> slip and fall (icy paint, the hero skids and flops, then gets up)
##   weaken  -> tape + badge  (caution tape on the tile, a big purple badge over the head)
##   rust/poison cleanse -> tape + badge in green
## Everything is sized to read on a phone: whole-body colour, a tile-wide cue and an oversized badge.

const HERO_H := 2.3

var m: Node3D
var vfx: Vfx
static var _shader: Shader
static var _tape_tex: ImageTexture
static var _badges := {}


func _init(main: Node3D, v: Vfx) -> void:
	m = main
	vfx = v


func _spd() -> float:
	return float(m.anim_speed)


func _wait(seconds: float) -> void:
	await m.get_tree().create_timer(seconds / _spd()).timeout


func play(kind: String, element: String, tile: int, col: Color, tier: int) -> void:
	match kind:
		"damage":
			await _bucket(tile, vfx.paint_of(element), tier)
		"scorch":
			await _creep(tile)
		"freeze":
			await _slip(tile)
		"weaken":
			await _badge(tile, Models.WEAKEN_COLOR.lightened(0.1), "weak")
		_:
			await _badge(tile, Color("7dff9a"), "clean")


# ------------------------------------------------------------------ paint coverage on the hero

static func _cover_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
render_mode unshaded;
uniform vec4 paint : source_color = vec4(1.0, 0.33, 0.1, 1.0);
uniform float base_y = 0.0;
uniform float height = 2.3;
uniform float fill = 0.0;
uniform bool from_top = false;
varying float wy;
void vertex() { wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	float wave = sin(wy * 16.0 + TIME * 9.0) * 0.035;
	float d;
	if (from_top) { d = wy - (base_y + height - fill * height + wave); }
	else { d = (base_y + fill * height + wave) - wy; }
	if (d < 0.0) { discard; }
	ALBEDO = d < 0.06 ? vec3(0.055, 0.055, 0.07) : paint.rgb;
}
"""
	return _shader


func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and n.mesh != null and not (n.mesh is PlaneMesh):
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)


## Cover the hero's whole model with a paint layer whose level you can animate through "fill" (0..1).
func _cover(col: Color, from_top := false) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = _cover_shader()
	mat.set_shader_parameter("paint", col)
	mat.set_shader_parameter("base_y", m.hero.position.y)
	mat.set_shader_parameter("height", HERO_H)
	mat.set_shader_parameter("fill", 0.0)
	mat.set_shader_parameter("from_top", from_top)
	var list: Array = []
	_meshes(m.hero, list)
	for mi in list:
		mi.material_overlay = mat
	return {"mat": mat, "meshes": list}


func _uncover(c: Dictionary) -> void:
	for mi in c.meshes:
		if is_instance_valid(mi):
			mi.material_overlay = null


func _fill_tween(c: Dictionary, to: float, seconds: float) -> Tween:
	var tw := m.create_tween()
	tw.tween_property(c.mat, "shader_parameter/fill", to, seconds / _spd())
	return tw


func _fill(c: Dictionary, to: float, seconds: float) -> void:
	await _fill_tween(c, to, seconds).finished


func _stain(tile: int, col: Color, r: float, style := "auto") -> void:
	vfx.splat(m.tile_pos(tile), col, r, 2.8, style)


# ------------------------------------------------------------------ damage: bucket drop

func _bucket(tile: int, col: Color, tier: int) -> void:
	var hp: Vector3 = m.hero.position
	var cov := _cover(col, true)
	var pivot := Node3D.new()
	pivot.position = hp + Vector3(0, 6.0, 0)
	m.add_child(pivot)
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.4
	cm.height = 0.8
	cm.radial_segments = 12
	body.mesh = cm
	body.material_override = vfx.paint_mat(Color("8a8f9c"))
	pivot.add_child(body)
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.54
	rm.bottom_radius = 0.54
	rm.height = 0.14
	rm.radial_segments = 12
	rim.mesh = rm
	rim.material_override = vfx.paint_mat(col)
	rim.position = Vector3(0, 0.38, 0)
	pivot.add_child(rim)
	pivot.scale = Vector3.ONE * 1.5
	# the drop
	var tw := m.create_tween()
	tw.tween_property(pivot, "position:y", hp.y + HERO_H + 0.25, 0.26 / _spd()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	vfx.camera_shake(m.cam, 0.25 + 0.1 * tier, 0.3)
	vfx.dust(hp + Vector3(0, 0.2, 0), 0.7, Color("c9c7bb"), 4)
	var sq := m.create_tween()
	sq.tween_property(m.hero, "scale", Vector3(1.12, 0.86, 1.12), 0.08 / _spd())
	sq.tween_property(m.hero, "scale", Vector3.ONE, 0.18 / _spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# it tips and pours
	var tip := m.create_tween()
	tip.tween_property(pivot, "rotation:z", 1.0, 0.2 / _spd())
	await tip.finished
	var stream := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.16
	sm.bottom_radius = 0.16
	sm.height = HERO_H
	stream.mesh = sm
	stream.material_override = vfx.paint_mat(col)
	stream.position = hp + Vector3(0.45, HERO_H * 0.5 + 0.1, 0)
	m.add_child(stream)
	vfx.paint_burst(hp + Vector3(0, 1.4, 0), col, 1.5, 100.0, true)
	await _fill(cov, 1.0, 0.4)
	stream.queue_free()
	# the bucket bounces off and rolls away
	var fly := m.create_tween().set_parallel(true)
	fly.tween_property(pivot, "position", hp + Vector3(2.2, 0.35, 0.6), 0.5 / _spd()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fly.tween_property(pivot, "rotation:z", 7.0, 0.5 / _spd())
	fly.chain().tween_interval(0.25 / _spd())
	fly.chain().tween_callback(pivot.queue_free)
	_stain(tile, col, 1.0, "puddle")
	await _wait(0.2)
	# the paint runs off, bottom to top uncovering
	cov.mat.set_shader_parameter("from_top", false)
	for i in 3:
		vfx.paint_burst(hp + Vector3(randf_range(-0.2, 0.2), 0.6 + i * 0.4, 0), col, 0.5, 120.0, false)
	await _fill(cov, 0.0, 0.55)
	_uncover(cov)


# ------------------------------------------------------------------ scorch: paint creeps up

func _creep(tile: int) -> void:
	var col := Color("ff5418")
	var hp: Vector3 = m.hero.position
	var cov := _cover(col, false)
	_stain(tile, Color("2a1a12"), 0.95)
	await _fill(cov, 1.0, 0.5)
	vfx.flash(hp + Vector3(0, 1.0, 0), Color("ff9d3a"), 2.0, 0.3)
	for i in 3:
		vfx.dust(hp + Vector3(0, 1.4 + i * 0.4, 0), 0.5, Color("555050"), 3)
		vfx.paint_burst(hp + Vector3(randf_range(-0.3, 0.3), 1.0 + i * 0.35, 0), col, 0.5, 100.0, false)
		await _wait(0.12)
	await _wait(0.15)
	await _fill(cov, 0.0, 0.6)
	_uncover(cov)


# ------------------------------------------------------------------ freeze: slip and fall

func _slip(tile: int) -> void:
	var ice := Color("9fdcff")
	var hero: Node3D = m.hero
	var hp: Vector3 = hero.position
	var ry := hero.rotation.y
	var fwd := Vector3(sin(ry), 0, cos(ry))
	var cov := _cover(ice, false)
	_stain(tile, ice, 1.0, "puddle")
	_fill_tween(cov, 0.55, 0.3)
	await _wait(0.2)
	# feet fly out: tip onto the back and skid along the tile
	var tw := m.create_tween().set_parallel(true)
	tw.tween_property(hero, "rotation:x", -PI * 0.5, 0.28 / _spd()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(hero, "position", hp - fwd * 0.6 + Vector3(0, 0.25, 0), 0.28 / _spd())
	await tw.finished
	vfx.camera_shake(m.cam, 0.2, 0.25)
	vfx.dust(hero.position + Vector3(0, 0.2, 0), 0.9, Color("c9c7bb"), 5)
	vfx.paint_burst(hero.position + Vector3(0, 0.3, 0), ice, 1.2, 100.0, true)
	var sk := m.create_tween()
	sk.tween_property(hero, "position", hp - fwd * 1.1 + Vector3(0, 0.2, 0), 0.4 / _spd()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# stars circle the head
	var stars: Array = []
	for i in 3:
		var s := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.22
		s.mesh = bm
		s.material_override = vfx.paint_mat(Color("ffd400"))
		m.add_child(s)
		stars.append(s)
	var center := hp - fwd * 1.9 + Vector3(0, 0.7, 0)
	var orbit := m.create_tween()
	orbit.tween_method(func(a: float):
		for i in stars.size():
			if is_instance_valid(stars[i]):
				var ang := a + i * TAU / 3.0
				stars[i].position = center + Vector3(cos(ang) * 0.6, sin(a * 2.0 + i) * 0.1, sin(ang) * 0.6)
				stars[i].rotation = Vector3(a, a * 1.3, 0),
		0.0, TAU * 1.2, 0.7 / _spd())
	await _wait(0.75)
	for s in stars:
		s.queue_free()
	# up again
	var up := m.create_tween().set_parallel(true)
	up.tween_property(hero, "rotation:x", 0.0, 0.3 / _spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.tween_property(hero, "position", hp, 0.3 / _spd())
	await up.finished
	hero.rotation.x = 0.0
	hero.position = hp
	await _fill(cov, 0.0, 0.4)
	_uncover(cov)


# ------------------------------------------------------------------ weaken / cleanse: tape + badge

static func _tape_texture() -> ImageTexture:
	if _tape_tex == null:
		var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 64:
				var band := int(floor(float(x + y) / 8.0)) % 2 == 0
				var col := Color("ffd400") if band else Color("0e0e12")
				if y < 2 or y > 13:
					col = Color("0e0e12")
				img.set_pixel(x, y, col)
		_tape_tex = ImageTexture.create_from_image(img)
	return _tape_tex


static func _badge_texture(col: Color, glyph: String) -> ImageTexture:
	var key := col.to_html(false) + glyph
	if _badges.has(key):
		return _badges[key]
	const N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var c := Vector2(N / 2.0, N / 2.0)
	var poly: PackedVector2Array
	var bar := Rect2()
	var bar2 := Rect2()
	if glyph == "weak":  # a down arrow
		poly = PackedVector2Array([Vector2(36, 62), Vector2(92, 62), Vector2(64, 98)])
		bar = Rect2(54, 28, 20, 36)
	else:  # a plus
		bar = Rect2(52, 28, 24, 72)
		bar2 = Rect2(28, 52, 72, 24)
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var out := Color(0, 0, 0, 0)
			if d < 62.0:
				out = Color("0e0e12")
			if d < 52.0:
				out = col
				var inside: bool = bar.has_point(p) or (bar2.size.x > 0.0 and bar2.has_point(p)) or (poly.size() > 0 and Geometry2D.is_point_in_polygon(p, poly))
				if inside:
					out = Color.WHITE
			img.set_pixel(x, y, out)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_badges[key] = t
	return t


func _badge(tile: int, col: Color, glyph: String) -> void:
	var hero: Node3D = m.hero
	var hp: Vector3 = hero.position
	var tp: Vector3 = m.tile_pos(tile)
	var cov := _cover(col, false)
	cov.mat.set_shader_parameter("fill", 1.0)
	# caution tape slaps across the tile
	var tapes: Array = []
	for sgn in [-1.0, 1.0]:
		var t := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.5, 0.05, 0.42)
		t.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _tape_texture()
		mat.uv1_scale = Vector3(6, 1, 1)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		t.material_override = mat
		t.position = Vector3(tp.x, 0.16, tp.z)
		t.rotation.y = sgn * PI * 0.25
		t.scale = Vector3(0.05, 1, 1)
		m.add_child(t)
		tapes.append(t)
		var grow := m.create_tween()
		grow.tween_property(t, "scale", Vector3.ONE, 0.18 / _spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	vfx.splat(tp, col, 0.9, 2.4)
	# the big badge pops over the head
	var badge := Sprite3D.new()
	badge.texture = _badge_texture(col, glyph)
	badge.pixel_size = 1.5 / 128.0
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.shaded = false
	badge.position = hp + Vector3(0, HERO_H + 1.0, 0)
	badge.scale = Vector3.ONE * 2.2
	m.add_child(badge)
	var pop := m.create_tween()
	pop.tween_property(badge, "scale", Vector3.ONE, 0.25 / _spd()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	vfx.flash(hp + Vector3(0, 1.0, 0), col, 2.5, 0.35)
	# hero colour drains away as the badge hangs
	var drain := _fill_tween(cov, 0.0, 0.7)
	if glyph == "weak":
		for i in 3:
			vfx.paint_burst(hp + Vector3(0, 0.4 + i * 0.5, 0), col, 0.5, 30.0, false)
	await drain.finished
	_uncover(cov)
	await _wait(0.3)
	var out := m.create_tween().set_parallel(true)
	out.tween_property(badge, "position:y", badge.position.y + 0.7, 0.35 / _spd())
	out.tween_property(badge, "modulate:a", 0.0, 0.35 / _spd())
	for t in tapes:
		out.tween_property(t, "scale", Vector3(1, 1, 0.01), 0.35 / _spd())
	out.chain().tween_callback(func():
		badge.queue_free()
		for t in tapes:
			t.queue_free())
