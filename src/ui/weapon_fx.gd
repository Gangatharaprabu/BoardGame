class_name WeaponFx
extends RefCounted
## One distinct attack effect per weapon, plus the matching impact on the enemy, a recoil animation
## on the weapon itself, and element hits on the hero. Everything is built from primitives in code.
##
## shoot(weapon_id, from, to, done)  flies the projectile and calls `done` once when it lands
## impact(weapon_id, pos, big)       what happens on the enemy when it lands
## weapon_anim(node, weapon_id)      the weapon's own kick, spin or flare as it fires
## hero_hurt(hero, element)          the hero's reaction to landing on a hazard

var host: Node3D
var vfx: Vfx

# the plain (tier 1) weapon of each element, used for the second shot of a double activation
const DEFAULT_WEAPON := {"water": "w_water", "shock": "w_shock", "air": "w_air", "fire": "w_fire"}


func _init(h: Node3D, v: Vfx) -> void:
	host = h
	vfx = v


func spd() -> float:
	return float(host.anim_speed)


func _later(seconds: float, f: Callable) -> void:
	if not host.is_inside_tree():
		return
	host.get_tree().create_timer(seconds / spd()).timeout.connect(f)


func _col(element: String) -> Color:
	return vfx.color_of(element)


func _element_of(weapon: String) -> String:
	for e in DEFAULT_WEAPON:
		if weapon.begins_with(DEFAULT_WEAPON[e]):
			return e
	return "fire"


func _tier2(weapon: String) -> bool:
	return weapon.ends_with("2")


# ------------------------------------------------------------------ building blocks

## A jagged glowing line from a to b that flickers and fades.
func bolt(a: Vector3, b: Vector3, color: Color, width := 0.14, seconds := 0.3, jag := 0.4, segs := 7) -> void:
	var pts: Array = [a]
	for i in range(1, segs):
		var t := float(i) / segs
		pts.append(a.lerp(b, t) + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)) * jag)
	pts.append(b)
	var root := Node3D.new()
	host.add_child(root)
	var mat := vfx.glow(color.lightened(0.45), 1.0)
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var len := p0.distance_to(p1)
		if len < 0.001:
			continue
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, width, len)
		seg.mesh = bm
		seg.material_override = mat
		root.add_child(seg)
		var up := Vector3.RIGHT if absf((p1 - p0).normalized().y) > 0.95 else Vector3.UP
		seg.look_at_from_position((p0 + p1) / 2.0, p1, up)
	var tw := host.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.35, seconds * 0.25 / spd())
	tw.tween_property(mat, "albedo_color:a", 1.0, seconds * 0.15 / spd())
	tw.tween_property(mat, "albedo_color:a", 0.0, seconds * 0.6 / spd())
	tw.tween_callback(root.queue_free)


## Short bolts leaving a point in every direction.
func star(pos: Vector3, color: Color, count: int, length: float, width := 0.1) -> void:
	for i in count:
		var ang := TAU * float(i) / count + randf() * 0.5
		var dir := Vector3(cos(ang), randf_range(0.1, 0.9), sin(ang)).normalized()
		bolt(pos, pos + dir * length, color, width, 0.28, length * 0.18, 4)


## A stick-like projectile (arrow, spear): shaft plus a pointed tip, flying along its path.
func _spear(from: Vector3, to: Vector3, color: Color, length: float, radius: float, seconds: float, arc: float, done: Callable) -> void:
	var root := Node3D.new()
	host.add_child(root)
	root.position = from
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	shaft.mesh = cm
	shaft.rotation_degrees.x = 90.0  # lay it along -Z, the way look_at points
	shaft.material_override = vfx.glow(color.lightened(0.3), 1.0)
	root.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = radius * 2.6
	tm.height = length * 0.3
	tip.mesh = tm
	tip.rotation_degrees.x = -90.0
	tip.position = Vector3(0, 0, -length * 0.62)
	tip.material_override = vfx.glow(Color.WHITE, 1.0)
	root.add_child(tip)
	var trail := vfx.particles(color, 18, 0.3, radius * 2.0, false)
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.direction = Vector3.UP
	trail.spread = 180.0
	trail.initial_velocity_min = 0.1
	trail.initial_velocity_max = 0.5
	trail.emitting = true
	root.add_child(trail)
	var prev := from
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(root):
			return
		var p := from.lerp(to, t) + Vector3(0, sin(PI * t) * arc, 0)
		var d := p - prev
		if d.length() > 0.001:
			root.position = p
			root.look_at(p + d, Vector3.RIGHT if absf(d.normalized().y) > 0.95 else Vector3.UP)
		prev = p,
		0.0, 1.0, seconds / spd())
	tw.tween_callback(func():
		trail.emitting = false
		shaft.visible = false
		tip.visible = false
		vfx._free_later(root, 0.5)
		done.call())


# ------------------------------------------------------------------ one shot per weapon

func shoot(weapon: String, from: Vector3, to: Vector3, done: Callable) -> void:
	# a puff of paint and dust at the muzzle
	vfx.paint_burst(from, vfx.paint_of(_element_of(weapon)), 0.45, 40.0, false)
	vfx.dust(from, 0.35, Color("c9c7bb"), 3)
	match weapon:
		"w_water": _water(from, to, false, done)
		"w_water2": _water(from, to, true, done)
		"w_shock": _spear(from, to, _col("shock"), 1.5, 0.07, 0.3, 0.5, done)
		"w_shock2": _thunder(from, to, done)
		"w_air": _arrows(from, to, done)
		"w_air2": _tornado(from, to, done)
		"w_fire": _fireball(from, to, done)
		"w_fire2": _meteor(from, to, done)
		_: vfx.launch(from, to, _element_of(weapon), 0.3, 0.4, 2.0, done)


func _water(from: Vector3, to: Vector3, big: bool, done: Callable) -> void:
	# Water Cannon: a quick volley of droplets. Tidal Cannon: one heavy wave ball chased by spray.
	var n := 6 if big else 5
	var pending := {"n": n + (1 if big else 0)}
	var finish := func():
		pending.n -= 1
		if pending.n == 0:
			done.call()
	if big:
		vfx.launch(from, to, "water", 0.55, 0.6, 2.8, finish)
	for i in n:
		var off := Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		_later(0.05 * i + (0.06 if big else 0.0), func(): vfx.launch(from, to + off, "water", 0.13 if not big else 0.18, 0.42, 1.5 + randf(), finish))


func _arrows(from: Vector3, to: Vector3, done: Callable) -> void:
	# Gale Bow: three light arrows in a fan.
	var pending := {"n": 3}
	var finish := func():
		pending.n -= 1
		if pending.n == 0:
			done.call()
	var side := (to - from).cross(Vector3.UP).normalized()
	for i in 3:
		var off := side * (float(i) - 1.0) * 0.45
		_later(0.09 * i, func(): _spear(from + off * 0.3, to + off, _col("air"), 0.95, 0.045, 0.3, 0.7, finish))


func _tornado(from: Vector3, to: Vector3, done: Callable, el := "air") -> void:
	# Cyclone Bow: a spinning funnel that rolls across the board to the enemy.
	var root := Node3D.new()
	host.add_child(root)
	var low := Vector3(0, 0.1, 0)
	root.position = from.lerp(to, 0.0) + low
	var rings: Array = []
	for i in 6:
		var m := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.12 + i * 0.09
		tm.outer_radius = 0.2 + i * 0.13
		m.mesh = tm
		m.material_override = vfx.glow(_col(el), 0.75)
		m.position = Vector3(0, 0.2 + i * 0.3, 0)
		root.add_child(m)
		rings.append(m)
	var dust := vfx.particles(_col(el), 26, 0.6, 0.12, false)
	dust.local_coords = false
	dust.direction = Vector3.UP
	dust.spread = 40.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 2.0
	dust.gravity = Vector3.ZERO
	dust.emitting = true
	root.add_child(dust)
	root.scale = Vector3.ONE * 0.2
	var grow := host.create_tween()
	grow.tween_property(root, "scale", Vector3.ONE * 1.1, 0.25 / spd())
	var spin := host.create_tween().set_loops()
	spin.tween_method(func(a: float):
		for i in rings.size():
			if is_instance_valid(rings[i]):
				rings[i].rotation.y = a * (1.0 + i * 0.25), 0.0, TAU, 0.45 / spd())
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(root):
			root.position = from.lerp(to, t) + low + Vector3(sin(t * 14.0) * 0.25, 0, cos(t * 14.0) * 0.25), 0.0, 1.0, 0.75 / spd())
	tw.tween_callback(func():
		spin.kill()
		dust.emitting = false
		var fade := host.create_tween()
		fade.tween_property(root, "scale", Vector3(2.0, 0.2, 2.0), 0.25 / spd())
		fade.tween_callback(root.queue_free)
		done.call())


func _fireball(from: Vector3, to: Vector3, done: Callable) -> void:
	# Flame Brazier: a big fireball in a high arc with a bright core and a few trailing embers.
	vfx.launch(from, to, "fire", 0.42, 0.55, 2.4, done)
	vfx.launch(from, to, "shock", 0.2, 0.55, 2.4, func(): pass)  # the hot yellow core
	for i in 3:
		_later(0.08 * (i + 1), func(): vfx.launch(from, to + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), "fire", 0.14, 0.5, 2.0, func(): pass))


func _meteor(from: Vector3, to: Vector3, done: Callable) -> void:
	# Inferno Brazier: a warning ring on the ground, then a meteor falls from the sky onto the enemy.
	var ground := Vector3(to.x, 0.12, to.z)
	vfx.ring(ground, Color("ff3a1a"), 2.4, 0.5, 0.2)
	vfx.burst(from, "fire", 0.9)
	_later(0.3, func():
		vfx.launch(to + Vector3(3.0, 11.0, 3.0), to, "fire", 0.75, 0.38, 0.0, done))


func _thunder(from: Vector3, to: Vector3, done: Callable) -> void:
	# Thunder Spear: the weapon crackles, then lightning drops from the sky onto the enemy.
	var c := _col("shock")
	vfx.burst(from, "shock", 1.0)
	vfx.flash(from, c, 4.0, 0.3)
	bolt(from, from + Vector3(0, 2.5, 0), c, 0.09, 0.25, 0.2, 4)
	_later(0.25, func():
		var top := to + Vector3(0.4, 9.0, 0.4)
		bolt(top, to, c, 0.26, 0.4, 0.55, 9)
		bolt(top + Vector3(0.3, 0, 0), to + Vector3(0.2, 0, 0.1), c, 0.12, 0.35, 0.7, 9)
		vfx.flash(to, c, 7.0, 0.3)
		done.call())


# ------------------------------------------------------------------ impact on the enemy

func impact(weapon: String, pos: Vector3, big := false) -> void:
	var k := 1.5 if big else 1.0
	var element := _element_of(weapon)
	var c := _col(element)
	var ground := Vector3(pos.x, 0.15, pos.z)
	match weapon:
		"w_water":
			vfx.burst(pos, "water", 1.3 * k)
			vfx.splat(ground, vfx.paint_of("water"), 0.95 * k, 2.6)
		"w_water2":  # a crashing wave: two spreading rings and a tall splash
			vfx.burst(pos, "water", 2.4 * k)
			vfx.beam(Vector3(pos.x, 0.0, pos.z), c, 3.0, 0.5)
			vfx.splat(ground, vfx.paint_of("water"), 1.5 * k, 3.0)
		"w_shock":
			vfx.burst(pos, "shock", 1.2 * k)
			star(pos, c, 5, 1.1 * k)
		"w_shock2":
			vfx.burst(pos, "shock", 2.2 * k)
			star(pos, c, 8, 1.9 * k, 0.14)
		"w_air":  # three crossing wind slashes
			vfx.burst(pos, "air", 1.2 * k)
			for i in 3:
				var a := -0.9 + i * 0.9
				var d := Vector3(cos(a), 0.9, sin(a)).normalized() * 0.9 * k
				bolt(pos - d, pos + d, c, 0.07, 0.3, 0.0, 1)
		"w_air2":  # a whirl of rings that lifts away
			vfx.burst(pos, "air", 2.2 * k)
			vfx.dust(ground + Vector3(0, 0.3, 0), 1.6 * k, Color("cfe8ee"), 8)
		"w_fire":
			vfx.burst(pos, "fire", 1.5 * k)
			vfx.beam(Vector3(pos.x, 0.0, pos.z), c, 2.4, 0.5)
		"w_fire2":  # an explosion with a fire ring
			vfx.burst(pos, "fire", 3.2 * k)
			vfx.ring(ground, c, 3.6 * k, 0.6, 0.22)
			_later(0.1, func(): vfx.ring(ground, Color("ffc23a"), 2.2 * k, 0.5, 0.18))
			vfx.beam(Vector3(pos.x, 0.0, pos.z), c, 5.0, 0.7)
		_:
			vfx.burst(pos, element, 1.2 * k)
	if weapon == "w_fire2":
		vfx.flash(pos, c, 1.4 * k, 0.25)


# ------------------------------------------------------------------ the weapon's own animation

func weapon_anim(node: Node3D, weapon: String) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta("kind"):
		_windup(node)
		return
	var k := 1.5 if _tier2(weapon) else 1.0
	var s := spd()
	var tw := host.create_tween()
	match _element_of(weapon):
		"water":  # recoil: squash down, rebound tall
			tw.tween_property(node, "scale", Vector3(1.2, 0.7, 1.2), 0.07 / s)
			tw.tween_property(node, "scale", Vector3(0.9, 1.25 * k, 0.9), 0.1 / s)
			tw.tween_property(node, "scale", Vector3.ONE, 0.2 / s).set_trans(Tween.TRANS_ELASTIC)
		"shock":  # a violent shudder
			for i in 6:
				tw.tween_property(node, "rotation_degrees:y", (12.0 * k) * (1 if i % 2 == 0 else -1), 0.04 / s)
			tw.tween_property(node, "rotation_degrees:y", 0.0, 0.05 / s)
		"air":  # a full spin
			tw.tween_property(node, "rotation_degrees:y", 360.0 * k, 0.5 / s).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): node.rotation_degrees.y = 0.0)
		_:  # fire: swells and flares up
			tw.tween_property(node, "scale", Vector3.ONE * 1.3 * k, 0.12 / s).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(node, "position:y", node.position.y + 0.25 * k, 0.12 / s)
			tw.tween_property(node, "scale", Vector3.ONE, 0.3 / s)
			tw.parallel().tween_property(node, "position:y", node.position.y, 0.3 / s)


# ------------------------------------------------------------------ the hero lands on a hazard

func hero_hurt(hero: Node3D, element: String, tint := Color(0, 0, 0, 0)) -> void:
	var c := tint if tint.a > 0.0 else _col(element)
	var chest := hero.position + Vector3(0, 0.9, 0)
	var home_y := hero.position.y
	var home_rot := hero.rotation.y
	var s := spd()
	var tw := host.create_tween()
	match element:
		"fire":  # catches alight: hop, then burns for a moment
			var flame := vfx.particles(c, 30, 0.7, 0.14, false)
			flame.direction = Vector3.UP
			flame.spread = 30.0
			flame.initial_velocity_min = 1.5
			flame.initial_velocity_max = 2.8
			flame.gravity = Vector3(0, 1.8, 0)
			flame.position = Vector3(0, 0.4, 0)
			hero.add_child(flame)
			flame.emitting = true
			vfx._free_later(flame, 1.3)
			vfx.beam(hero.position, c, 2.4, 0.6)
			tw.tween_property(hero, "position:y", home_y + 0.8, 0.14 / s).set_ease(Tween.EASE_OUT)
			tw.tween_property(hero, "position:y", home_y, 0.14 / s).set_ease(Tween.EASE_IN)
			tw.tween_property(hero, "position:y", home_y + 0.4, 0.1 / s)
			tw.tween_property(hero, "position:y", home_y, 0.1 / s)
		"water":  # drenched: squashed flat by the splash
			vfx.burst(chest + Vector3(0, 0.6, 0), "water", 2.0)
			vfx.ring(hero.position + Vector3(0, 0.1, 0), c, 2.2, 0.5, 0.16)
			vfx.beam(hero.position, c, 2.0, 0.5)
			tw.tween_property(hero, "scale", Vector3(1.35, 0.6, 1.35), 0.1 / s)
			tw.tween_property(hero, "scale", Vector3(0.9, 1.15, 0.9), 0.12 / s)
			tw.tween_property(hero, "scale", Vector3.ONE, 0.2 / s).set_trans(Tween.TRANS_ELASTIC)
		"shock":  # zapped: lightning crawls over the hero and they judder
			star(chest, c, 7, 1.3, 0.09)
			bolt(chest + Vector3(0.3, 4.0, 0.2), chest, c, 0.2, 0.35, 0.4, 7)
			for i in 8:
				tw.tween_property(hero, "rotation:y", home_rot + (0.35 if i % 2 == 0 else -0.35), 0.04 / s)
			tw.tween_property(hero, "rotation:y", home_rot, 0.04 / s)
		_:  # air: blown into a spin
			for i in 3:
				vfx.ring(hero.position + Vector3(0, 0.3 + 0.5 * i, 0), c, 1.4 + 0.3 * i, 0.5, 0.08)
			tw.tween_property(hero, "position:y", home_y + 0.9, 0.2 / s).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(hero, "rotation:y", home_rot + TAU * 1.5, 0.45 / s)
			tw.tween_property(hero, "position:y", home_y, 0.2 / s).set_ease(Tween.EASE_IN)
			tw.tween_callback(func(): hero.rotation.y = home_rot)


# ------------------------------------------------------------------ siege weapons: windup and release

## Where a weapon's shots leave it (world position).
func muzzle_of(node: Node3D) -> Vector3:
	if node != null and is_instance_valid(node) and node.has_meta("muzzle"):
		var m: Node3D = node.get_meta("muzzle")
		if m.is_inside_tree():
			return m.global_position
	return node.global_position + Vector3(0, 1.8, 0) if node != null else Vector3.ZERO


func _part(node: Node3D, name: String) -> Node3D:
	return node.get_meta(name) if node.has_meta(name) else null


func _windup(node: Node3D) -> void:
	var s := spd()
	var tw := host.create_tween()
	match str(node.get_meta("kind")):
		"catapult":
			var arm := _part(node, "arm")
			tw.tween_property(arm, "rotation_degrees:x", 62.0, 0.3 / s).set_ease(Tween.EASE_OUT)
		"bombard":
			var barrel := _part(node, "barrel")
			for i in 4:
				tw.tween_property(barrel, "position:x", 0.015 * (1 if i % 2 == 0 else -1), 0.04 / s)
			tw.tween_property(barrel, "position:x", 0.0, 0.04 / s)
		"ballista", "bow":
			var string := _part(node, "string")
			var bolt := _part(node, "bolt")
			var pull := 0.3 if str(node.get_meta("kind")) == "ballista" else 0.32
			tw.tween_property(string, "position:z", string.position.z + pull, 0.3 / s).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(bolt, "position:z", bolt.position.z + pull, 0.3 / s).set_ease(Tween.EASE_OUT)


## The moment the shot leaves: the arm swings, the cannon recoils, the string snaps.
func weapon_release(node: Node3D) -> void:
	if node == null or not is_instance_valid(node) or not node.has_meta("kind"):
		return
	var s := spd()
	var at := muzzle_of(node)
	match str(node.get_meta("kind")):
		"catapult":
			var arm := _part(node, "arm")
			var ammo := _part(node, "ammo")
			var tw := host.create_tween()
			tw.tween_property(arm, "rotation_degrees:x", -125.0, 0.26 / s).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				if ammo != null:
					ammo.visible = false
				_dust_puff(node.global_position + Vector3(0, 1.3, 0), 6))
			tw.tween_property(arm, "rotation_degrees:x", -95.0, 0.08 / s)
			tw.tween_property(arm, "rotation_degrees:x", 50.0, 0.9 / s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_callback(func():
				if ammo != null:
					ammo.visible = true)
		"bombard":
			var barrel := _part(node, "barrel")
			vfx.flash(at, Color("ffc060"), 3.0, 0.2)
			var was := vfx.dark
			vfx.dark = true  # smoke is drawn with ordinary blending so it stays grey, not a glow
			var smoke := vfx.particles(Color(0.62, 0.62, 0.64), 26, 1.4, 0.34, true)
			vfx.dark = was
			smoke.position = at
			smoke.direction = (at - node.global_position).normalized()
			smoke.spread = 38.0
			smoke.initial_velocity_min = 0.6
			smoke.initial_velocity_max = 1.6
			smoke.gravity = Vector3(0, 0.5, 0)
			smoke.emitting = true
			host.add_child(smoke)
			vfx._free_later(smoke, 2.0)
			var tw := host.create_tween()
			tw.tween_property(barrel, "position:z", barrel.position.z + 0.28, 0.05 / s)
			tw.tween_property(barrel, "position:z", barrel.position.z, 0.5 / s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if host.get("cam") != null:
				vfx.camera_shake(host.cam, 0.2, 0.25)
		"striker", "sweeper", "sniper":
			# the barrels kick back along their own axis and settle again, with a flash and a puff at the muzzle
			var col: Color = node.get_meta("element_col", Color("ffd23f"))
			vfx.flash(at, col.lightened(0.3), 2.2, 0.18)
			_dust_puff(at, 3)
			var kick := 0.32 if str(node.get_meta("kind")) == "striker" else (0.16 if str(node.get_meta("kind")) == "sweeper" else 0.4)
			for pv in node.get_meta("recoil", []):
				var piv: Node3D = pv
				var home := piv.position
				var back := home + piv.basis.z * kick
				var tw := host.create_tween()
				tw.tween_property(piv, "position", back, 0.05 / s)
				tw.tween_property(piv, "position", home, 0.45 / s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if host.get("cam") != null:
				vfx.camera_shake(host.cam, 0.12, 0.2)
		"breaker":
			var ram := _part(node, "ram")
			vfx.flash(at, Color("ffe08a"), 2.5, 0.2)
			_dust_puff(node.global_position + Vector3(0, 0.6, 0), 5)
			if ram != null:
				var tw := host.create_tween()
				tw.tween_property(ram, "scale", Vector3(1.25, 0.6, 1.25), 0.07 / s)
				tw.tween_property(ram, "scale", Vector3.ONE, 0.3 / s).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			if host.get("cam") != null:
				vfx.camera_shake(host.cam, 0.2, 0.25)
		"burner", "controller", "stunner", "pusher":
			var col2: Color = node.get_meta("element_col", Color("ffd23f"))
			vfx.flash(at, col2.lightened(0.3), 2.0, 0.2)
			var tw4 := host.create_tween()
			tw4.tween_property(node, "scale", Vector3(1.1, 0.9, 1.1), 0.06 / s)
			tw4.tween_property(node, "scale", Vector3.ONE, 0.25 / s).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"ballista", "bow":
			var string := _part(node, "string")
			var bolt := _part(node, "bolt")
			var limbs := _part(node, "limbs")
			var z0: float = string.position.z
			var back := 0.3 if str(node.get_meta("kind")) == "ballista" else 0.32
			pass
			bolt.visible = false
			var tw := host.create_tween()
			tw.tween_property(string, "position:z", z0 - back, 0.04 / s)
			tw.tween_property(string, "position:z", z0, 0.3 / s).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			var tw2 := host.create_tween()
			tw2.tween_property(limbs, "scale", Vector3(1.0, 1.0, 0.9), 0.04 / s)
			tw2.tween_property(limbs, "scale", Vector3.ONE, 0.3 / s).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			var tw3 := host.create_tween()
			tw3.tween_interval(0.9 / s)
			tw3.tween_callback(func():
				bolt.position.z -= back
				bolt.visible = true)


func _dust_puff(at: Vector3, n: int) -> void:
	var was := vfx.dark
	vfx.dark = true
	var p := vfx.particles(Color(0.7, 0.64, 0.52), n * 3, 0.7, 0.2, true)
	vfx.dark = was
	p.position = at
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -1.0, 0)
	p.emitting = true
	host.add_child(p)
	vfx._free_later(p, 1.2)
