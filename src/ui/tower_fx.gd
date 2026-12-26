class_name TowerFx
extends RefCounted
## How a tower's attack travels and lands, chosen by the tower's pad level (1 to 5) so every upgrade looks different,
## and by the pair of elements for combo (double) attacks. Which look each level uses is data (data/vfx.json): a list
## of "specs", each a `kind` plus a few numbers. This file holds the kinds, built from primitives like the rest of the effects.
##
## deliver(spec, from, targets, el, el2, done)   plays one spec and calls `done` once everything has landed

const GROUND := 0.12
const KINDS := ["throw", "volley", "orb", "boomerang", "corkscrew", "bounce", "ground_run", "disc", "orbit_launch", "wave", "drop", "rain",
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
		"throw": _throw(s, from, to, el, done)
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


# ------------------------------------------------------------------ thrown objects (real 3D models)

## How each object flies and what it does when it lands. h = arc height, secs = flight time, spin = tumble speed
## (rad/s, 0 = points along its path), trail = particle trail, imp = impact effect.
const OBJ := {
	"fireball": {"h": 1.2, "secs": 0.6, "spin": 0.0, "trail": "fire", "imp": "burn", "size": 1.0},
	"bomb": {"h": 2.8, "secs": 0.9, "spin": 7.0, "trail": "fuse", "imp": "explode", "size": 1.0},
	"meteor": {"h": 3.4, "secs": 1.0, "spin": 3.0, "trail": "fire_big", "imp": "meteor", "size": 1.3},
	"flask": {"h": 2.0, "secs": 0.7, "spin": 6.0, "trail": "drops", "imp": "flask", "size": 1.0},
	"barrel": {"h": 2.8, "secs": 0.9, "spin": 5.0, "trail": "drops", "imp": "barrel", "size": 1.0},
	"cannonball": {"h": 0.7, "secs": 0.5, "spin": 0.0, "trail": "drops", "imp": "cannon", "size": 1.0},
	"bolt": {"h": 0.3, "secs": 0.38, "spin": 0.0, "trail": "none", "imp": "stick", "size": 1.0},
	"javelin": {"h": 0.5, "secs": 0.45, "spin": 0.0, "trail": "spark", "imp": "stick_spark", "size": 1.0},
	"thunderbolt": {"h": 0.4, "secs": 0.5, "spin": 0.0, "trail": "spark_big", "imp": "thunder", "size": 1.2},
	"arrow": {"h": 1.0, "secs": 0.48, "spin": 0.0, "trail": "wind", "imp": "stick_wind", "size": 1.0},
	"axe": {"h": 1.5, "secs": 0.65, "spin": 11.0, "trail": "wind", "imp": "chop", "size": 1.1},
	"windlance": {"h": 0.6, "secs": 0.55, "spin": 0.0, "trail": "wind_big", "imp": "gale", "size": 1.2},
	"molotov": {"h": 2.4, "secs": 0.8, "spin": 6.0, "trail": "fire", "imp": "burn", "size": 1.0},
	"gascan": {"h": 2.6, "secs": 0.85, "spin": 5.0, "trail": "fuse", "imp": "explode", "size": 1.0},
	"tyre": {"h": 0.5, "secs": 0.75, "spin": 9.0, "trail": "fire", "imp": "burn", "size": 1.2},
	"rocket": {"h": 1.4, "secs": 0.6, "spin": 0.0, "trail": "fire", "imp": "burn", "size": 1.0},
	"dumpster": {"h": 3.4, "secs": 1.0, "spin": 2.0, "trail": "fire_big", "imp": "meteor", "size": 1.4},
	"water_balloon": {"h": 2.2, "secs": 0.75, "spin": 3.0, "trail": "drops", "imp": "flask", "size": 1.0},
	"bucket": {"h": 2.4, "secs": 0.8, "spin": 6.0, "trail": "drops", "imp": "flask", "size": 1.0},
	"drum": {"h": 2.8, "secs": 0.9, "spin": 5.0, "trail": "drops", "imp": "barrel", "size": 1.0},
	"record": {"h": 1.4, "secs": 0.6, "spin": 11.0, "trail": "wind", "imp": "chop", "size": 1.1},
	"plane": {"h": 1.0, "secs": 0.5, "spin": 0.0, "trail": "wind", "imp": "stick_wind", "size": 1.0},
	"boulder": {"h": 3.0, "secs": 0.95, "spin": 3.0, "trail": "dust", "imp": "rock", "size": 1.2},
	"stones": {"h": 2.4, "secs": 0.8, "spin": 5.0, "trail": "dust", "imp": "rock_small", "size": 0.8},
}


## Impact effects stay tight around the enemy: rings and bursts are drawn smaller than the raw numbers say.
const TIGHT := 0.6


func _ring(pos: Vector3, color: Color, radius: float, seconds: float, thick := 0.12) -> void:
	vfx.ring(pos, color, radius * TIGHT, seconds, thick)


func _flash(pos: Vector3, color: Color, energy: float, seconds: float) -> void:
	vfx.flash(pos, color, energy * 0.3, seconds)


func _burst(pos: Vector3, element: String, scale := 1.0) -> void:
	vfx.burst(pos, element, scale * 0.7)


func _cam() -> Camera3D:
	return host.get("cam") as Camera3D


func _shake(strength: float, secs := 0.3) -> void:
	var c := _cam()
	if c != null:
		vfx.camera_shake(c, strength, secs)


## Dark, ordinary-blended particles (smoke and dust), which stay visible against the bright board.
func _smoke_particles(color: Color, amount: int, life: float, size: float, one_shot: bool) -> CPUParticles3D:
	var was := vfx.dark
	vfx.dark = true
	var p := vfx.particles(color, amount, life, size, one_shot)
	vfx.dark = was
	return p


## A little ballistic piece (plank, shard, rock) that flies, bounces once on the ground and shrinks away.
func _pieces(at: Vector3, n: int, mat: Material, size: float, speed: float, up := 1.0, life := 1.2, flat := false) -> void:
	for i in n:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		var k := size * randf_range(0.6, 1.4)
		b.size = Vector3(k, k * (0.3 if flat else randf_range(0.5, 1.1)), k * randf_range(0.5, 1.5))
		m.mesh = b
		m.material_override = mat
		m.position = at
		host.add_child(m)
		var a := randf() * TAU
		var v := Vector3(cos(a), 0, sin(a)) * speed * 0.5 * randf_range(0.4, 1.0) + Vector3(0, speed * 0.6 * up * randf_range(0.6, 1.2), 0)
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var floor_y := GROUND + k * 0.3
		var tw := host.create_tween()
		tw.tween_method(func(t: float):
			if not is_instance_valid(m):
				return
			var p := at + v * t + Vector3(0, -4.9 * 1.6 * t * t, 0)
			if p.y < floor_y:
				p.y = floor_y
				spin *= 0.9
			m.position = p
			m.rotation += spin * 0.016
			var fade := clampf((life - t) / (life * 0.3), 0.0, 1.0)
			m.scale = Vector3.ONE * fade, 0.0, life, life / spd())
		tw.tween_callback(m.queue_free)


func _scorch(pos: Vector3, radius: float, color := Color(0.05, 0.03, 0.02), secs := 3.0) -> void:
	var m := MeshInstance3D.new()
	var d := CylinderMesh.new()
	d.top_radius = radius
	d.bottom_radius = radius
	d.height = 0.01
	d.radial_segments = 16
	m.mesh = d
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	m.material_override = mat
	m.position = Vector3(pos.x, GROUND + 0.02, pos.z)
	host.add_child(m)
	var tw := host.create_tween()
	tw.tween_interval(secs * 0.4 / spd())
	tw.tween_property(mat, "albedo_color:a", 0.0, secs * 0.6 / spd())
	tw.tween_callback(m.queue_free)


## A glowing sphere that swells and fades: the fireball at the heart of an explosion.
func _fireball_blast(pos: Vector3, radius: float, color: Color, secs := 0.4) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 14
	sm.rings = 7
	m.mesh = sm
	var mat := vfx.glow(color, 0.55)
	m.material_override = mat
	m.position = pos
	m.scale = Vector3.ONE * 0.2
	host.add_child(m)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * radius * 1.4, secs * 0.6 / spd()).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, secs / spd()).set_delay(secs * 0.2 / spd())
	tw.chain().tween_callback(m.queue_free)


## A column of dark smoke rising from the impact.
func _plume(pos: Vector3, amount: int, size: float, color := Color(0.18, 0.16, 0.16)) -> void:
	var p := _smoke_particles(color, amount, 1.6, size, true)
	p.position = pos
	p.direction = Vector3.UP
	p.spread = 16.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.7
	p.emitting = true
	host.add_child(p)
	vfx._free_later(p, 2.4)


func _droplets(pos: Vector3, amount: int, speed: float, color := Color("5aa8ff")) -> void:
	var p := vfx.particles(color.lightened(0.2), amount, 0.9, 0.07, true)
	p.position = pos
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed * 0.6
	p.gravity = Vector3(0, -9.0, 0)
	p.emitting = true
	host.add_child(p)
	vfx._free_later(p, 1.6)


## The trail a flying object leaves behind. Returns nothing: the emitters are children of the object.
func _attach_trail(node: Node3D, kind: String, el: String) -> void:
	var emitters: Array = []
	match kind:
		"fire", "fire_big":
			var big := kind == "fire_big"
			var f := vfx.particles(Color("ff6a1a"), 46 if big else 30, 0.5, 0.2 if big else 0.14, false)
			f.initial_velocity_max = 0.6
			emitters.append(f)
			var core := vfx.particles(Color("ffd04a"), 20, 0.3, 0.11, false)
			emitters.append(core)
			var sm := _smoke_particles(Color(0.2, 0.18, 0.18), 18, 0.9, 0.2 if big else 0.14, false)
			emitters.append(sm)
		"fuse":
			var f := vfx.particles(Color("ffc83a"), 24, 0.35, 0.06, false)
			f.position = Vector3(0.1, 0.5, 0)
			emitters.append(f)
			emitters.append(_smoke_particles(Color(0.3, 0.3, 0.3), 12, 0.7, 0.1, false))
		"drops":
			var d := vfx.particles(Color("7cc0ff"), 30, 0.55, 0.06, false)
			d.gravity = Vector3(0, -6.0, 0)
			emitters.append(d)
		"spark", "spark_big":
			var big := kind == "spark_big"
			emitters.append(vfx.particles(Color("ffe27a"), 40 if big else 22, 0.3, 0.05, false))
			if big:
				emitters.append(vfx.particles(Color("ffb300"), 20, 0.4, 0.14, false))
		"wind", "wind_big":
			var big := kind == "wind_big"
			var w := vfx.particles(Color("a8fff6"), 36 if big else 20, 0.4, 0.07, false)
			w.initial_velocity_max = 0.2
			emitters.append(w)
			if big:
				emitters.append(vfx.particles(Color("7ff0e8"), 14, 0.6, 0.2, false))
		"dust":
			emitters.append(_smoke_particles(Color(0.6, 0.55, 0.45), 16, 0.8, 0.12, false))
	for e in emitters:
		var p := e as CPUParticles3D
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 0.05
		if p.initial_velocity_max < 0.1:
			p.initial_velocity_max = 0.4
		p.emitting = true
		node.add_child(p)


func _throw(s: Dictionary, from: Vector3, to: Vector3, el: String, done: Callable) -> void:
	var obj: String = s.get("obj", "fireball")
	var d: Dictionary = OBJ.get(obj, OBJ.fireball)
	var n := int(s.get("n", 1))
	var finish := _group(n, done)
	var side := _side(from, to)
	var scl := float(d.size) * float(s.get("scale", 1.0)) * 1.3
	for i in n:
		var spread := 0.0 if n == 1 else (float(i) - (n - 1) * 0.5)
		var aim := to + side * spread * 0.32 + Vector3(0, spread * 0.05, 0)
		var start := from + side * spread * 0.12
		_later(0.09 * i, func(): _fly(obj, d, start, aim, scl, el, finish))


func _fly(obj: String, d: Dictionary, a: Vector3, b: Vector3, scl: float, el: String, landed: Callable) -> void:
	var node: Node3D = Models.projectile(obj)
	node.scale = Vector3.ONE * scl
	node.position = a
	host.add_child(node)
	_attach_trail(node, d.trail, el)
	var secs := float(d.secs) * 1.45
	var h := float(d.h)
	var spin := float(d.spin)
	var tilt := randf_range(-1.0, 1.0)
	var tw := host.create_tween()
	var last := {"p": a}
	tw.tween_method(func(t: float):
		if not is_instance_valid(node):
			return
		var p := a.lerp(b, t) + Vector3(0, sin(PI * t) * h, 0)
		var dir: Vector3 = p - (last.p as Vector3)
		last.p = p
		node.position = p
		if spin > 0.0:
			node.rotation.x += spin * 0.016
			node.rotation.z += spin * 0.007 * tilt
		elif dir.length() > 0.0005:
			node.look_at(p + dir.normalized(), Vector3.UP), 0.0, 1.0, secs / spd())
	tw.tween_callback(func():
		_impact(obj, d.imp, node, b, el)
		landed.call())


# ------------------------------------------------------------------ what happens where it lands

func _impact(obj: String, imp: String, node: Node3D, at: Vector3, el: String) -> void:
	var ground := _ground(at)
	match imp:
		"burn":
			_retire(node)
			_fireball_blast(at, 1.6, Color("ff7a1a"), 0.35)
			_burst(at, "fire", 2.4)
			_flash(at, Color("ff8a2a"), 6.0, 0.35)
			_ring(ground, Color("ff8a2a"), 2.2, 0.4, 0.16)
			_plume(at, 10, 0.3)
			_scorch(at, 0.7)
			_shake(0.12, 0.2)
		"explode":
			_retire(node)
			_fireball_blast(at, 2.6, Color("ff7a1a"), 0.5)
			_burst(at, "fire", 3.6)
			_flash(at, Color("ffc060"), 7.0, 0.4)
			for i in 3:
				_later(0.06 * i, func(): _ring(ground, Color("ff8a2a").lightened(0.15 * i), 2.6 + i * 1.1, 0.5, 0.2))
			_pieces(at, 10, Models.vivid(Color("2a2d33"), 0.0, 0.5, 0.4), 0.16, 5.0, 1.2, 1.0)
			_pieces(at, 6, Models.vivid(Color("ff6a1a"), 1.5), 0.1, 4.0, 1.0, 0.7)
			_plume(at, 34, 0.42)
			_scorch(at, 1.2)
			_shake(0.3, 0.4)
		"meteor":
			_retire(node)
			_fireball_blast(at, 3.6, Color("ff6a1a"), 0.65)
			_burst(at, "fire", 5.0)
			_flash(at, Color("ffd080"), 9.0, 0.5)
			for i in 4:
				_later(0.07 * i, func(): _ring(ground, Color("ff8a2a").lightened(0.1 * i), 3.2 + i * 1.3, 0.6, 0.24))
			_pieces(at, 14, Models.vivid(Color("4a3c34"), 0.0, 0.95), 0.2, 6.5, 1.4, 1.2)
			_pieces(at, 10, Models.vivid(Color("ff6a1a"), 1.8), 0.12, 5.5, 1.2, 0.8)
			_plume(at, 50, 0.55)
			_scorch(at, 1.8)
			_shake(0.45, 0.55)
		"flask":
			_retire(node)
			_droplets(at, 80, 5.0)
			_pieces(at, 8, Models.vivid(Color("bfe3ff"), 0.5, 0.1), 0.07, 4.0, 1.2, 0.9)
			_ring(ground, Color("5aa8ff"), 2.0, 0.45, 0.14)
			_burst(at, "water", 2.2)
			_flash(at, Color("7cc0ff"), 3.0, 0.25)
			_shake(0.1, 0.2)
		"barrel":
			_retire(node)
			_droplets(at, 120, 6.5)
			var wood := Models.vivid(Color("8f4a1c"), 0.0, 0.85)
			_pieces(at, 9, wood, 0.22, 5.0, 1.1, 1.3, true)
			_pieces(at, 3, Models.vivid(Color("4f86d4"), 0.0, 0.35, 0.3), 0.14, 4.0, 1.0, 1.0, true)
			for i in 3:
				_later(0.08 * i, func(): _ring(ground, Color("5aa8ff").lightened(0.12 * i), 2.4 + i * 1.2, 0.5, 0.2))
			_burst(at, "water", 3.0)
			_flash(at, Color("7cc0ff"), 5.0, 0.3)
			_shake(0.25, 0.3)
		"cannon":
			_retire(node)
			_droplets(at, 110, 7.5)
			for i in 4:
				_later(0.06 * i, func(): _ring(ground, Color("5aa8ff").lightened(0.1 * i), 2.6 + i * 1.3, 0.55, 0.22))
			_burst(at, "water", 3.4)
			_flash(at, Color("9ad0ff"), 7.0, 0.35)
			_pieces(at, 5, Models.vivid(Color("2b3138"), 0.0, 0.4, 0.5), 0.1, 4.5, 1.0, 0.9)
			_shake(0.3, 0.35)
		"stick", "stick_spark", "stick_wind", "chop":
			# the shaft stays in the target for a moment, then fades
			if imp == "stick_spark":
				_burst(at, "shock", 1.8)
				_flash(at, Color("ffd23f"), 5.0, 0.25)
				for i in 3:
					var end := at + Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 0.8), randf_range(-1.0, 1.0))
					_later(0.05 * i, func(): wfx.bolt(at, end, Color("ffd23f"), 0.08, 0.2, 0.3, 5))
			elif imp == "stick_wind" or imp == "chop":
				_burst(at, "air", 1.6)
				_ring(ground, Color("8ff5ee"), 1.8, 0.4, 0.12)
				_pieces(at, 6, Models.vivid(Color("14c4bb"), 0.5), 0.07, 3.5, 1.0, 0.8, true)
			else:
				_burst(at, "shock", 1.0)
				_pieces(at, 4, Models.vivid(Color("9fb4d0"), 0.0, 0.3, 0.4), 0.06, 3.0, 1.0, 0.7)
			_flash(at, Color("fff0c0"), 2.5, 0.2)
			_shake(0.1 if imp != "chop" else 0.16, 0.18)
			if imp == "chop":
				_retire(node)
			else:
				var tw := host.create_tween()
				tw.tween_interval(0.7 / spd())
				tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.25 / spd())
				tw.tween_callback(node.queue_free)
		"thunder":
			_retire(node)
			var top := at + Vector3(0.3, 9.0, 0.2)
			for i in 3:
				_later(0.06 * i, func(): wfx.bolt(top, at, Color("fff0a0"), 0.3, 0.3, 0.6, 9))
			_flash(at, Color("fff0a0"), 8.0, 0.4)
			_fireball_blast(at, 2.4, Color("ffd23f"), 0.4)
			_burst(at, "shock", 4.0)
			for i in 4:
				var end := at + Vector3(randf_range(-2.2, 2.2), randf_range(-0.3, 1.0), randf_range(-2.2, 2.2))
				_later(0.05 * i, func(): wfx.bolt(at, end, Color("ffd23f"), 0.12, 0.25, 0.4, 6))
			for i in 3:
				_later(0.07 * i, func(): _ring(ground, Color("ffd23f").lightened(0.15 * i), 3.0 + i * 1.3, 0.5, 0.22))
			_scorch(at, 1.1)
			_shake(0.4, 0.45)
		"gale":
			_retire(node)
			_burst(at, "air", 4.0)
			_flash(at, Color("a8fff6"), 6.0, 0.35)
			for i in 4:
				_later(0.06 * i, func(): _ring(ground, Color("8ff5ee"), 2.8 + i * 1.3, 0.55, 0.2))
			_pieces(at, 14, Models.vivid(Color("2fa89c"), 0.4), 0.09, 6.0, 1.2, 1.1, true)
			var dust := _smoke_particles(Color(0.75, 0.72, 0.62), 24, 1.0, 0.3, true)
			dust.position = ground
			dust.direction = Vector3.UP
			dust.spread = 80.0
			dust.initial_velocity_min = 0.8
			dust.initial_velocity_max = 2.2
			dust.gravity = Vector3.ZERO
			dust.emitting = true
			host.add_child(dust)
			vfx._free_later(dust, 1.6)
			_shake(0.3, 0.35)
		"rock", "rock_small":
			var small := imp == "rock_small"
			_retire(node)
			var rock := Models.vivid(Color("8a7a66"), 0.0, 0.95)
			_pieces(at, 5 if small else 12, rock, 0.12 if small else 0.22, 4.0 if small else 6.0, 1.2, 1.2)
			_plume(ground, 8 if small else 20, 0.3 if small else 0.5, Color(0.55, 0.48, 0.38))
			_ring(ground, Color("d9c08a"), 1.6 if small else 3.2, 0.45, 0.2)
			_shake(0.1 if small else 0.4, 0.2 if small else 0.45)
		_:
			_retire(node)
			_burst(at, el, 2.0)
