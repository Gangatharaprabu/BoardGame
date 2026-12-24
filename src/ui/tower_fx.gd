class_name TowerFx
extends RefCounted
## How a tower's attack travels and lands, chosen by the tower's pad level (1 to 5) so every upgrade looks different,
## and by the pair of elements for combo (double) attacks. Which look each level uses is data (data/vfx.json): a list
## of "specs", each a `kind` plus a few numbers. This file holds the kinds, built from primitives like the rest of the effects.
##
## deliver(spec, from, targets, el, el2, done)   plays one spec and calls `done` once everything has landed

const GROUND := 0.12
const KINDS := ["volley", "orb", "boomerang", "corkscrew", "bounce", "ground_run", "disc", "orbit_launch", "wave", "drop", "rain",
	"erupt", "bolt", "ground_bolt", "beam_sweep", "beam", "tornado", "collide", "swell", "chain", "web"]

var host: Node3D
var vfx: Vfx
var wfx: WeaponFx
var specs: Dictionary


func _init(h: Node3D, v: Vfx, w: WeaponFx, vfx_data: Dictionary) -> void:
	host = h
	vfx = v
	wfx = w
	specs = vfx_data


func spd() -> float:
	return float(host.anim_speed)


func _later(seconds: float, f: Callable) -> void:
	if host.is_inside_tree():
		host.get_tree().create_timer(seconds / spd()).timeout.connect(f)


func _col(el: String) -> Color:
	return vfx.color_of(el)


## The spec a weapon uses at a pad level (1 to 5).
func weapon_spec(weapon: String, level: int) -> Dictionary:
	var list: Array = specs.weapons.get(weapon, [])
	if list.is_empty():
		return {}
	return list[clampi(level, 1, list.size()) - 1]


## The spec a combo uses; stronger pads unlock the bigger variants.
func combo_spec(a: String, b: String, level: int) -> Dictionary:
	var key := "%s+%s" % ([a, b] if a < b else [b, a])
	var list: Array = specs.combos.get(key, [])
	if list.is_empty():
		return {}
	var thresholds: Array = specs.comboLevels
	var idx := 0
	for i in thresholds.size():
		if level >= int(thresholds[i]):
			idx = i
	return list[mini(idx, list.size() - 1)]


## A counter that calls `done` after `n` calls of the returned callable.
func _group(n: int, done: Callable) -> Callable:
	var left := {"n": maxi(1, n)}
	return func():
		left.n -= 1
		if left.n == 0:
			done.call()


# ------------------------------------------------------------------ entry point

## Plays `spec`. `targets` are world positions (chest height). Single-target kinds run once per target.
func deliver(spec: Dictionary, from: Vector3, targets: Array, element: String, element2: String, done: Callable) -> void:
	var el := element
	var el2 := element2
	if spec.has("els"):
		el = spec.els[0]
		el2 = spec.els[1]
	var kind: String = spec.get("kind", "orb")
	var finish := _group(1 if spec.get("area", false) else targets.size(), done)
	if spec.get("area", false):
		_run(kind, spec, from, targets[0] as Vector3, targets, el, el2, finish)
	else:
		for t in targets:
			_run(kind, spec, from, t as Vector3, targets, el, el2, finish)


func _run(kind: String, s: Dictionary, from: Vector3, to: Vector3, all: Array, el: String, el2: String, done: Callable) -> void:
	match kind:
		"volley": _volley(s, from, to, el, done)
		"orb": _orb(s, from, to, el, done)
		"boomerang": _boomerang(s, from, to, el, done)
		"corkscrew": _corkscrew(s, from, to, el, el2, done)
		"bounce": _bounce(s, from, to, el, done)
		"ground_run": _ground_run(s, from, to, el, done)
		"disc": _disc(s, from, to, el, done)
		"orbit_launch": _orbit_launch(s, from, to, el, el2, done)
		"wave": _wave(s, from, all, el, el2, done)
		"drop": _drop(s, to, el, el2, done)
		"rain": _rain(s, all, el, el2, done)
		"erupt": _erupt(s, from, all, el, done)
		"bolt": _bolt(s, from, to, el, done)
		"ground_bolt": _ground_bolt(s, from, to, el, done)
		"beam_sweep": _beam_sweep(s, to, el, done)
		"beam": _beam(s, from, to, el, el2, done)
		"tornado": wfx._tornado(from, _far(from, all), done, el)
		"collide": _collide(s, from, all, el, el2, done)
		"swell": _swell(s, from, all, el, el2, done)
		"chain": _chain(s, from, all, el, el2, done)
		"web": _web(s, all, el, el2, done)
		_: vfx.launch(from, to, el, 0.3, 0.4, 2.0, done)


func _far(from: Vector3, all: Array) -> Vector3:
	var best: Vector3 = all[0]
	for t in all:
		if from.distance_to(t) > from.distance_to(best):
			best = t
	return best


func _centre(all: Array) -> Vector3:
	var c := Vector3.ZERO
	for t in all:
		c += t as Vector3
	return c / float(all.size())


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, GROUND, p.z)


# ------------------------------------------------------------------ building blocks

## A glowing ball with a particle trail, ready to be moved. `lift` is how much brighter its core is.
func _ball(color: Color, size: float, trail := true, attach := true) -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 10
	m.rings = 5
	ball.mesh = m
	ball.material_override = vfx.glow(color.lightened(0.25), 1.0)
	if attach:
		host.add_child(ball)
	if trail:
		var p := vfx.particles(color, 26, 0.4, size * 0.55, false)
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.5
		p.gravity = Vector3.ZERO
		p.emitting = true
		ball.add_child(p)
	return ball


func _retire(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	node.visible = false
	vfx._free_later(node, 0.6)


## Moves `node` from a to b over `secs`; `offset(t)` adds a path wobble. Calls `done` on arrival.
func _move(node: Node3D, a: Vector3, b: Vector3, secs: float, offset: Callable, done: Callable) -> void:
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(node):
			node.position = a.lerp(b, t) + (offset.call(t) as Vector3), 0.0, 1.0, secs / spd())
	tw.tween_callback(func():
		_retire(node)
		done.call())


func _side(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	d.y = 0.0
	if d.length() < 0.01:
		return Vector3.RIGHT
	return d.cross(Vector3.UP).normalized()


# ------------------------------------------------------------------ projectiles

## Several balls or spears one after another: a droplet volley, a jet (many tiny ones), bubbles, embers, arrows.
func _volley(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var n := int(s.get("n", 5))
	var gap := float(s.get("gap", 0.06))
	var size := float(s.get("size", 0.14))
	var secs := float(s.get("secs", 0.42))
	var arc := float(s.get("arc", 1.5))
	var jit := float(s.get("jit", 0.35))
	var fan := float(s.get("fan", 0.0))
	var spear := float(s.get("spear", 0.0))
	var finish := _group(n, done)
	var side := _side(from, to)
	var c := _col(s.get("el", el))
	for i in n:
		var off := Vector3(randf_range(-jit, jit), 0, randf_range(-jit, jit))
		if fan > 0.0:
			off = side * (float(i) - (n - 1) * 0.5) * fan
		var a := randf_range(0.8, 1.2) * arc
		_later(gap * i, func():
			if spear > 0.0:
				wfx._spear(from + off * 0.3, to + off, c, spear, 0.05, secs, a, finish)
			else:
				vfx.launch(from, to + off, s.get("el", el), size, secs, a, finish))


## One heavy ball (wave ball, fireball); `swirl` adds whirlpool rings where it lands.
func _orb(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var e: String = s.get("el", el)
	var size := float(s.get("size", 0.45))
	vfx.ring(from, _col(e), 1.2, 0.35)
	var swirl := bool(s.get("swirl", false))
	vfx.launch(from, to, e, size, float(s.get("secs", 0.55)), float(s.get("arc", 2.4)), func():
		if swirl:
			for i in 4:
				_later(0.1 * i, func(): vfx.ring(_ground(to) , _col(e).lightened(0.2 * i), 1.0 + 0.7 * i, 0.5, 0.09))
		done.call())
	if bool(s.get("core", false)):
		vfx.launch(from, to, "shock", size * 0.45, float(s.get("secs", 0.55)), float(s.get("arc", 2.4)), func(): pass)


## Out to the enemy and back again: the hit counts when it arrives.
func _boomerang(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var ball := _ball(c, float(s.get("size", 0.4)))
	var side := _side(from, to)
	var bend := float(s.get("bend", 2.2))
	var secs := float(s.get("secs", 0.5))
	ball.position = from
	_move(ball, from, to, secs, func(t: float): return side * sin(t * PI) * bend + Vector3(0, sin(t * PI) * 0.8, 0), func():
		done.call())
	# the way back, after a moment, so the hit lands first
	_later(secs + 0.1, func():
		var back := _ball(c, float(s.get("size", 0.4)) * 0.8)
		back.position = to
		_move(back, to, from, secs, func(t: float): return -side * sin(t * PI) * bend + Vector3(0, sin(t * PI) * 0.6, 0), func(): pass))


## A ball that corkscrews (or snakes) along its path. `dual` sends two, in the two element colours, round each other.
func _corkscrew(s: Dictionary, from: Vector3, to: Vector3, el: String, el2: String, done: Callable) -> void:
	var secs := float(s.get("secs", 0.6))
	var amp := float(s.get("amp", 0.6))
	var turns := float(s.get("turns", 2.5))
	var snake := bool(s.get("snake", false))
	var dual := bool(s.get("dual", false))
	var side := _side(from, to)
	var n := 2 if dual else 1
	var finish := _group(n + (1 if s.has("core") else 0), done)
	for i in n:
		var col := _col(el if i == 0 else el2) if dual else _col(s.get("el", el))
		var ball := _ball(col, float(s.get("size", 0.18)))
		ball.position = from
		var ph := PI * i
		var path := func(t: float) -> Vector3:
			var a := t * turns * TAU + ph
			var w := sin(t * PI) * amp
			if snake:
				return side * sin(a) * w + Vector3(0, absf(sin(t * PI)) * 0.4, 0)
			return side * cos(a) * w + Vector3(0, sin(a) * w + sin(t * PI) * 0.6, 0)
		_move(ball, from, to, secs, path, finish)
	if s.has("core"):
		var core := _ball(_col(s.core), float(s.get("core_size", 0.3)))
		core.position = from
		_move(core, from, to, secs, func(t: float): return Vector3(0, sin(t * PI) * 0.6, 0), finish)


## Bounces along the ground before it hits.
func _bounce(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var ball := _ball(c, float(s.get("size", 0.24)))
	var hops := float(s.get("hops", 3))
	var a := Vector3(from.x, 0.4, from.z)
	var b := Vector3(to.x, 0.5, to.z)
	ball.position = a
	var path := func(t: float) -> Vector3:
		return Vector3(0, absf(sin(t * PI * hops)) * (1.5 - t) * 0.8, 0)
	_move(ball, a, b, float(s.get("secs", 0.7)), path, func():
		vfx.ring(_ground(to), c, 1.1, 0.3)
		done.call())


## Rolls along the ground, leaving flames or sparks.
func _ground_run(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var a := Vector3(from.x, 0.35, from.z)
	var b := Vector3(to.x, 0.35, to.z)
	var ball := _ball(c, float(s.get("size", 0.38)))
	ball.position = a
	var trail := vfx.particles(c, 30, 0.6, 0.18, false)
	trail.local_coords = false
	trail.direction = Vector3.UP
	trail.spread = 30.0
	trail.initial_velocity_min = 0.5
	trail.initial_velocity_max = 1.4
	trail.gravity = Vector3(0, 1.0, 0)
	trail.emitting = true
	ball.add_child(trail)
	var hops := float(s.get("hops", 5))
	_move(ball, a, b, float(s.get("secs", 0.8)), func(t: float): return Vector3(0, abs(sin(t * PI * hops)) * 0.3, 0), done)


## A flat spinning disc of wind (or anything else) flying in.
func _disc(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var node := _disc_node(_col(s.get("el", el)), float(s.get("size", 0.7)))
	node.position = from
	var spin := host.create_tween().set_loops()
	spin.tween_method(func(a: float):
		if is_instance_valid(node):
			node.rotation.y = a, 0.0, TAU, 0.2 / spd())
	_move(node, from, to, float(s.get("secs", 0.55)), func(t: float): return Vector3(0, sin(t * PI) * 0.5, 0), func():
		spin.kill()
		vfx.ring(_ground(to), _col(s.get("el", el)), 2.2, 0.4)
		_later(0.08, func(): vfx.ring(_ground(to) + Vector3(0, 0.3, 0), _col(s.get("el", el)), 3.2, 0.5, 0.08))
		done.call())


func _disc_node(c: Color, size: float) -> Node3D:
	var root := Node3D.new()
	host.add_child(root)
	for i in 3:
		var m := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = size * (0.45 + i * 0.18)
		t.outer_radius = size * (0.55 + i * 0.22)
		m.mesh = t
		m.material_override = vfx.glow(c, 0.85)
		root.add_child(m)
	var trail := vfx.particles(c, 20, 0.4, 0.1, false)
	trail.local_coords = false
	trail.direction = Vector3.UP
	trail.spread = 180.0
	trail.initial_velocity_min = 0.1
	trail.initial_velocity_max = 0.5
	trail.gravity = Vector3.ZERO
	trail.emitting = true
	root.add_child(trail)
	return root


## Several discs or balls circle the tower, then leave one by one.
func _orbit_launch(s: Dictionary, from: Vector3, to: Vector3, el: String, el2: String, done: Callable) -> void:
	var n := int(s.get("n", 4))
	var finish := _group(n, done)
	var orbit_secs := float(s.get("orbit", 0.45))
	var gap := float(s.get("gap", 0.12))
	var as_disc := bool(s.get("disc", true))
	for i in n:
		var col := _col(el2 if (i % 2 == 1 and el2 != "") else el)
		var node: Node3D = _disc_node(col, 0.32) if as_disc else _ball(col, 0.22)
		var phase := TAU * float(i) / n
		node.position = from
		var tw := host.create_tween()
		tw.tween_method(func(t: float):
			if is_instance_valid(node):
				var a := phase + t * TAU * 1.5
				node.position = from + Vector3(cos(a) * 0.9, 0.2 + sin(t * PI) * 0.4, sin(a) * 0.9), 0.0, 1.0, orbit_secs / spd())
		tw.tween_interval(gap * i / spd())
		tw.tween_callback(func():
			if not is_instance_valid(node):
				finish.call()
				return
			var start := node.position
			_move(node, start, to + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), 0.35, func(t: float): return Vector3(0, sin(t * PI) * 0.4, 0), finish))


# ------------------------------------------------------------------ walls, drops and eruptions

## A wall of water, fire or wind that races along the ground. `zap` crackles it with the second element.
func _wave(s: Dictionary, from: Vector3, all: Array, el: String, el2: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var to := _far(from, all)
	var a := _ground(from)
	var b := _ground(to)
	var h := float(s.get("h", 0.9))
	var w := float(s.get("w", 1.6))
	var node := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.5)
	node.mesh = bm
	node.material_override = vfx.glow(c, float(s.get("alpha", 0.7)))
	host.add_child(node)
	var foam := vfx.particles(c.lightened(0.3), 34, 0.45, 0.1, false)
	foam.local_coords = false
	foam.direction = Vector3.UP
	foam.spread = 50.0
	foam.initial_velocity_min = 1.0
	foam.initial_velocity_max = 2.4
	foam.gravity = Vector3(0, -3.0, 0)
	foam.position = Vector3(0, h * 0.5, 0)
	foam.emitting = true
	node.add_child(foam)
	var zap := bool(s.get("zap", false))
	var c2 := _col(el2) if el2 != "" else c
	node.position = a
	node.look_at_from_position(a, b, Vector3.UP)
	var secs := float(s.get("secs", 0.7))
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(node):
			return
		node.position = a.lerp(b, t) + Vector3(0, h * 0.5 * (0.7 + 0.3 * sin(t * 24.0)), 0)
		node.scale = Vector3(1, 0.7 + 0.5 * sin(t * PI), 1)
		if zap and randf() < 0.35:
			var p := node.position + Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.6), randf_range(-0.3, 0.3))
			wfx.bolt(p, p + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 0.7), randf_range(-0.3, 0.3)), c2, 0.06, 0.15, 0.1, 3), 0.0, 1.0, secs / spd())
	tw.tween_callback(func():
		vfx.burst(b + Vector3(0, 0.5, 0), s.get("el", el), 1.8)
		vfx.ring(b, c, 2.6, 0.5, 0.2)
		_retire(node)
		done.call())


## Something falls from the sky onto the target: a column of water, a meteor, a bolt, a ball that is then struck.
func _drop(s: Dictionary, to: Vector3, el: String, el2: String, done: Callable) -> void:
	var e: String = s.get("el", el)
	var c := _col(e)
	if bool(s.get("warn", true)):
		vfx.ring(_ground(to), c, 1.6, 0.45, 0.14)
	var shape: String = s.get("shape", "ball")
	_later(float(s.get("delay", 0.3)), func(): _drop_now(shape, s, to, e, el2, done))


func _drop_now(shape: String, s: Dictionary, to: Vector3, e: String, el2: String, done: Callable) -> void:
	var c := _col(e)
	var height := float(s.get("height", 9.0))
	var ground := _ground(to)
	if shape == "column":
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.7
		cm.bottom_radius = 0.7
		cm.height = height
		col.mesh = cm
		col.material_override = vfx.glow(c, 0.7)
		col.position = ground + Vector3(0, height + 1.0, 0)
		host.add_child(col)
		var tw := host.create_tween()
		tw.tween_property(col, "position:y", height * 0.5, 0.25 / spd()).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			vfx.burst(to, e, 2.4)
			vfx.ring(ground, c, 3.0, 0.5, 0.2)
			done.call())
		tw.tween_property(col, "scale", Vector3(2.2, 0.1, 2.2), 0.3 / spd())
		tw.tween_callback(col.queue_free)
	elif shape == "bolt":
		var top := to + Vector3(0.4, height, 0.3)
		wfx.bolt(top, to, c, float(s.get("width", 0.24)), 0.4, 0.5, 9)
		vfx.flash(to, c, 6.0, 0.3)
		vfx.ring(ground, c, 2.4, 0.4, 0.16)
		done.call()
	else:
		var start := to + Vector3(float(s.get("dx", 2.0)), height, float(s.get("dz", 2.0)))
		var then_bolt := bool(s.get("then_bolt", false))
		vfx.launch(start, to, e, float(s.get("size", 0.6)), float(s.get("secs", 0.4)), 0.0, func():
			if then_bolt:
				wfx.bolt(to + Vector3(0.3, height, 0.2), to, _col(el2), 0.26, 0.4, 0.5, 9)
				vfx.flash(to, _col(el2), 7.0, 0.3)
			done.call())


## Many drops (or bolts) fall in a spread around the targets. `cloud` puts a dark cloud overhead first.
func _rain(s: Dictionary, all: Array, el: String, el2: String, done: Callable) -> void:
	var centre := _centre(all)
	var spread := float(s.get("spread", 0.9))
	for t in all:
		spread = maxf(spread, centre.distance_to(t as Vector3) + 0.6)
	var n := int(s.get("n", 8))
	var gap := float(s.get("gap", 0.08))
	var shape: String = s.get("shape", "ball")
	var e: String = s.get("el", el)
	var c := _col(e)
	var delay := 0.0
	if bool(s.get("cloud", false)):
		_cloud(centre + Vector3(0, 6.0, 0), spread, float(n) * gap + 0.9)
		delay = 0.45
	var finish := _group(n, done)
	for i in n:
		var p := centre + Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))
		if i == n - 1 and all.size() == 1:
			p = centre
		if shape == "bolt" and (i == n - 1 or bool(s.get("aim", false))):
			p = all[i % all.size()]
		_later(delay + gap * i, func():
			if shape == "bolt":
				var g := Vector3(p.x, 1.0, p.z)
				wfx.bolt(g + Vector3(0.3, 8.0, 0.2), g, c, 0.2 if i == n - 1 else 0.12, 0.35, 0.5, 8)
				vfx.flash(g, c, 4.0, 0.25)
				vfx.ring(_ground(g), c, 1.6, 0.35, 0.14)
				finish.call()
			else:
				vfx.launch(p + Vector3(randf_range(-0.8, 0.8), 8.0, randf_range(-0.8, 0.8)), Vector3(p.x, 0.9, p.z), e, float(s.get("size", 0.16)), 0.3, 0.0, func():
					vfx.burst(Vector3(p.x, 0.6, p.z), e, 0.7)
					vfx.ring(_ground(p), c, 1.0, 0.3, 0.12)
					finish.call()))


func _cloud(pos: Vector3, radius: float, secs: float) -> void:
	var root := Node3D.new()
	root.position = pos
	host.add_child(root)
	for i in 5:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.9
		sm.height = 1.5
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("2b3a66")
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mat
		m.position = Vector3((float(i) - 2.0) * radius * 0.45, randf_range(-0.2, 0.3), randf_range(-0.4, 0.4))
		root.add_child(m)
	root.scale = Vector3.ONE * 0.1
	var tw := host.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.3 / spd())
	tw.tween_interval(secs / spd())
	tw.tween_property(root, "scale", Vector3.ONE * 0.05, 0.3 / spd())
	tw.tween_callback(root.queue_free)


## Rises out of the ground: geysers, fire pillars, ice spikes, an updraft. `line` runs them from the tower to the target.
func _erupt(s: Dictionary, from: Vector3, all: Array, el: String, done: Callable) -> void:
	var e: String = s.get("el", el)
	var c := _col(e)
	var n := int(s.get("n", 3))
	var gap := float(s.get("gap", 0.15))
	var shape: String = s.get("shape", "jet")
	var targets: Array = all if bool(s.get("at_each", false)) else [_far(from, all)]
	var spots: Array = []
	for t in targets:
		var to: Vector3 = t
		for i in n:
			if bool(s.get("line", false)):
				spots.append(_ground(from.lerp(to, 0.3 + 0.7 * float(i) / maxf(1.0, n - 1.0))))
			else:
				spots.append(_ground(to + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))) if n > 1 else _ground(to))
	var finish := _group(spots.size(), done)
	for i in spots.size():
		var p: Vector3 = spots[i]
		_later(gap * (i % maxi(1, n)) + (float(i / maxi(1, n)) * 0.2), func():
			vfx.ring(p, c, 1.2, 0.35, 0.14)
			match shape:
				"spike":
					var m := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.0
					cm.bottom_radius = 0.35
					cm.height = 1.8
					cm.radial_segments = 5
					m.mesh = cm
					m.material_override = vfx.glow(c.lightened(0.2), 0.9)
					m.position = p + Vector3(0, 0.0, 0)
					m.scale = Vector3(1, 0.05, 1)
					host.add_child(m)
					var tw := host.create_tween()
					tw.tween_property(m, "scale", Vector3(1, 1, 1), 0.12 / spd())
					tw.parallel().tween_property(m, "position:y", 0.9, 0.12 / spd())
					tw.tween_interval(0.35 / spd())
					tw.tween_property(m, "scale", Vector3(0.1, 0.1, 0.1), 0.2 / spd())
					tw.tween_callback(m.queue_free)
					vfx.burst(p + Vector3(0, 0.4, 0), "air", 0.8)
				"updraft":
					for k in 3:
						_later(0.08 * k, func(): vfx.ring(p + Vector3(0, 0.5 * k, 0), c, 1.4 + 0.4 * k, 0.5, 0.08))
					vfx.burst(p + Vector3(0, 0.3, 0), e, 1.6)
					vfx.beam(p, c, 3.0, 0.6)
				_:
					vfx.beam(p, c, float(s.get("height", 3.6)), 0.55)
					vfx.burst(p + Vector3(0, 0.4, 0), e, float(s.get("burst", 1.6)))
			vfx.flash(p + Vector3(0, 0.8, 0), c, 2.5, 0.25)
			if i == spots.size() - 1:
				_later(0.15, func(): finish.call())
			else:
				finish.call())


## An instant bolt from the tower with forks leaping out of the impact.
func _bolt(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var flickers := int(s.get("flickers", 3))
	for i in flickers:
		_later(0.07 * i, func(): wfx.bolt(from, to, c, float(s.get("width", 0.16)), 0.25, 0.5, 9))
	var forks := int(s.get("forks", 0))
	_later(0.1, func():
		vfx.flash(to, c, 5.0, 0.3)
		for i in forks:
			var a := TAU * float(i) / forks + 0.4
			var end := to + Vector3(cos(a) * 1.6, randf_range(-0.4, 0.6), sin(a) * 1.6)
			_later(0.06 * i, func(): wfx.bolt(to, end, c, 0.1, 0.25, 0.3, 5))
		done.call())


## A crackling line along the ground that pops under the target.
func _ground_bolt(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var a := Vector3(from.x, 0.25, from.z)
	var b := Vector3(to.x, 0.25, to.z)
	for i in 4:
		_later(0.07 * i, func(): wfx.bolt(a, b, c, 0.1, 0.2, 0.28, 10))
	_later(0.3, func():
		vfx.flash(b, c, 5.0, 0.3)
		wfx.star(to, c, 6, 1.4)
		vfx.ring(_ground(to), c, 2.6, 0.45, 0.16)
		done.call())


## A beam from the sky that sweeps across the ground and over the target.
func _beam_sweep(s: Dictionary, to: Vector3, el: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var top := to + Vector3(-5.0, 11.0, -5.0)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.28, 1.0)
	m.mesh = bm
	m.material_override = vfx.glow(c.lightened(0.2), 0.95)
	host.add_child(m)
	var sweep_from := to + Vector3(-2.2, 0.1, 1.8)
	var sweep_to := to + Vector3(2.0, 0.1, -1.6)
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(m):
			return
		var end := sweep_from.lerp(sweep_to, t)
		var len := top.distance_to(end)
		bm.size = Vector3(0.28, 0.28, len)
		m.look_at_from_position(top.lerp(end, 0.5), end, Vector3.UP)
		vfx.burst(end + Vector3(0, 0.2, 0), s.get("el", el), 0.3), 0.0, 1.0, float(s.get("secs", 0.6)) / spd())
	tw.tween_callback(func():
		m.queue_free()
		vfx.ring(_ground(to), c, 2.4, 0.4, 0.16)
		done.call())
	vfx.flash(to, c, 4.0, 0.5)


## A thick beam, for combos. The core is the second element's colour.
func _beam(s: Dictionary, from: Vector3, to: Vector3, el: String, el2: String, done: Callable) -> void:
	var c := _col(s.get("el", el))
	var c2 := _col(el2) if el2 != "" else c
	var len := from.distance_to(to)
	for k in 2:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34 if k == 0 else 0.15
		cm.bottom_radius = cm.top_radius
		cm.height = len
		m.mesh = cm
		var mat := vfx.glow(c if k == 0 else c2.lightened(0.5), 0.5 if k == 0 else 0.95)
		m.material_override = mat
		host.add_child(m)
		m.look_at_from_position(from.lerp(to, 0.5), to, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		var tw := host.create_tween()
		tw.tween_interval(0.45 / spd())
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.25 / spd())
		tw.tween_callback(m.queue_free)
	vfx.flash(to, c, 6.0, 0.4)
	vfx.burst(to, s.get("el", el), 2.0)
	done.call()


# ------------------------------------------------------------------ combos over several targets

## Two balls fly at each other over the field and burst into a cloud that covers every target.
func _collide(s: Dictionary, from: Vector3, all: Array, el: String, el2: String, done: Callable) -> void:
	var centre := _centre(all)
	var mid := from.lerp(centre, 0.55) + Vector3(0, 1.6, 0)
	var side := _side(from, centre)
	var finish := _group(2, func():
		var cloud := _col("steam")
		vfx.flash(mid, Color.WHITE, 6.0, 0.4)
		vfx.ring(mid, cloud, 3.0, 0.5, 0.2)
		for t in all:
			_later(0.12, func():
				vfx.burst((t as Vector3) + Vector3(0, 0.4, 0), "air", 2.2)
				vfx.ring(_ground(t), cloud, 2.4, 0.5, 0.2))
		vfx.burst(mid, "air", 3.5)
		_later(0.4, done))
	for i in 2:
		var ball := _ball(_col(el if i == 0 else el2), 0.36)
		var off := side * (1.0 if i == 0 else -1.0)
		ball.position = from + off * 0.5
		_move(ball, from + off * 0.5, mid, 0.4, func(t: float): return off * (1.0 - t) * 0.8, finish)


## A ball swells and shakes above the field and bursts over everything.
func _swell(s: Dictionary, from: Vector3, all: Array, el: String, el2: String, done: Callable) -> void:
	var centre := _centre(all)
	var hover := centre + Vector3(0, 2.4, 0)
	var ball := _ball(_col(el), 0.3)
	var inner := _ball(_col(el2), 0.2, false, false)
	ball.add_child(inner)
	ball.position = from
	_move(ball, from, hover, 0.45, func(t: float): return Vector3(0, sin(t * PI) * 1.6, 0), func():
		var c := _col("steam")
		ball.visible = true
		var tw := host.create_tween()
		var b2 := _ball(_col(el), 0.3, false)
		b2.position = hover
		tw.tween_method(func(t: float):
			if is_instance_valid(b2):
				b2.scale = Vector3.ONE * (1.0 + t * 1.6) * (1.0 + sin(t * 40.0) * 0.08), 0.0, 1.0, 0.6 / spd())
		tw.tween_callback(func():
			b2.queue_free()
			vfx.flash(hover, Color.WHITE, 6.0, 0.4)
			vfx.burst(hover, "air", 3.5)
			vfx.ring(_ground(centre), c, 5.0, 0.6, 0.25)
			for t in all:
				vfx.burst((t as Vector3) + Vector3(0, 0.4, 0), "air", 2.0)
			done.call()))


## A bolt (or a ball) that jumps from target to target.
func _chain(s: Dictionary, from: Vector3, all: Array, el: String, el2: String, done: Callable) -> void:
	var c := _col(el)
	var c2 := _col(el2) if el2 != "" else c
	var as_ball := bool(s.get("ball", false))
	var order: Array = all.duplicate()
	if as_ball and order.size() > 1:
		order.append(order[0])
	var prev := from
	var delay := 0.0
	for i in order.size():
		var t: Vector3 = order[i]
		var a := prev
		var col := c if i == 0 else c2
		var last := i == order.size() - 1
		_later(delay, func():
			if as_ball:
				var ball := _ball(col, 0.3)
				ball.position = a
				_move(ball, a, t, 0.28, func(u: float): return Vector3(0, sin(u * PI) * 0.9, 0), func():
					vfx.flash(t, col, 4.0, 0.25)
					vfx.burst(t, el, 1.0)
					if last:
						done.call())
			else:
				wfx.bolt(a, t, col, 0.18, 0.35, 0.5, 8)
				vfx.flash(t, col, 4.0, 0.3)
				wfx.star(t, col, 4, 1.0)
				if last:
					_later(0.2, done))
		delay += 0.3 if as_ball else 0.2
		prev = t


## A bolt drops on every target, then arcs link them to each other.
func _web(s: Dictionary, all: Array, el: String, el2: String, done: Callable) -> void:
	var c := _col(el)
	var c2 := _col(el2) if el2 != "" else c
	for i in all.size():
		var t: Vector3 = all[i]
		_later(0.1 * i, func():
			wfx.bolt(t + Vector3(0.3, 8.0, 0.2), t, c, 0.18, 0.35, 0.5, 8)
			vfx.flash(t, c, 4.0, 0.25)
			vfx.ring(_ground(t), c, 1.8, 0.4, 0.14))
	_later(0.1 * all.size() + 0.25, func():
		for i in all.size():
			var a: Vector3 = all[i]
			var b: Vector3 = all[(i + 1) % all.size()]
			if all.size() > 1:
				wfx.bolt(a, b, c2, 0.1, 0.35, 0.4, 6)
		done.call())
