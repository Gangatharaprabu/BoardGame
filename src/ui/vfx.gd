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
func dust(pos: Vector3, size := 1.0, color := Color("cdbd9a"), count := 8, loop := false) -> CPUParticles3D:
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
	return p


## A one-off burst of sparks. The look depends on the element.
func burst(pos: Vector3, element: String, scale := 1.0) -> void:
	var c := color_of(element)
	var p: CPUParticles3D
	match element:
		"fire":  # embers that rise
			p = particles(c, int(26 * scale), 0.9, 0.11 * scale, true)
			p.direction = Vector3.UP
			p.spread = 55.0
			p.initial_velocity_min = 2.0 * scale
			p.initial_velocity_max = 4.5 * scale
			p.gravity = Vector3(0, 1.5, 0)
		"water":  # droplets that fall back
			p = particles(c, int(30 * scale), 0.8, 0.09 * scale, true)
			p.direction = Vector3.UP
			p.spread = 70.0
			p.initial_velocity_min = 3.0 * scale
			p.initial_velocity_max = 5.5 * scale
			p.gravity = Vector3(0, -9.0, 0)
		"shock":  # fast, short, crackly
			p = particles(c, int(24 * scale), 0.35, 0.07 * scale, true)
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 5.0 * scale
			p.initial_velocity_max = 9.0 * scale
			p.gravity = Vector3.ZERO
		_:  # air: soft outward puffs
			p = particles(c, int(22 * scale), 0.8, 0.14 * scale, true)
			p.direction = Vector3.UP
			p.spread = 90.0
			p.initial_velocity_min = 1.5 * scale
			p.initial_velocity_max = 3.5 * scale
			p.gravity = Vector3(0, 0.3, 0)
	p.position = pos
	host.add_child(p)
	p.emitting = true
	_free_later(p, p.lifetime * spd() + 0.2)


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
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.12
	c.bottom_radius = 0.35
	c.height = height
	c.radial_segments = 10
	m.mesh = c
	var mat := glow(color, 0.75)
	m.material_override = mat
	m.position = pos + Vector3(0, height / 2.0, 0)
	m.scale = Vector3(0.3, 1.0, 0.3)
	host.add_child(m)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3(1.0, 1.0, 1.0), seconds * 0.3 / spd())
	tw.tween_property(mat, "albedo_color:a", 0.0, seconds / spd()).set_delay(seconds * 0.2 / spd())
	tw.chain().tween_callback(m.queue_free)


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
	var c := tint if tint.a > 0.0 else color_of(element)
	var was := dark
	dark = tint.a > 0.0
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	s.radial_segments = 10
	s.rings = 5
	ball.mesh = s
	ball.material_override = glow(c if dark else c.lightened(0.35), 1.0)
	ball.position = from
	host.add_child(ball)

	var trail := particles(c, 28, 0.45, size * 0.55, false)
	trail.local_coords = false
	trail.direction = Vector3.UP
	trail.spread = 180.0
	trail.initial_velocity_min = 0.1
	trail.initial_velocity_max = 0.6
	trail.gravity = Vector3.ZERO
	trail.emitting = true
	ball.add_child(trail)
	dark = was

	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(ball):
			ball.position = from.lerp(to, t) + Vector3(0, sin(PI * t) * arc, 0),
		0.0, 1.0, seconds / spd()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(ball):
			ball.mesh = null  # hide the ball, let the trail finish fading
			trail.emitting = false
		_free_later(ball, 0.6)
		done.call())
