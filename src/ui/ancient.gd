class_name Ancient
extends RefCounted
## Detailed ancient Indian look (about 3000 BCE). Smooth lathe shapes, painted and relief-mapped textures,
## outlines and rim light. Each build returns {"node": Node3D, "body": MeshInstance3D} (towers return a Node3D).
## Ground level is y = 0 and everything faces +Z (towers face -Z like the old ones).

const OL := 0.012          # outline width for characters
const GOLD := Color("f0b830")
const BONE := Color("f3e7c9")
const KOHL := Color("1b1020")
const INDIGO := Color("2d3b86")
const RED := Color("c4301e")


# ---------------------------------------------------------------- small helpers

static func _skin(tone: Color, scale := 1.5) -> StandardMaterial3D:
	return Paint.mat("skin", tone, scale, false, 0.65, 0.0, 0.0, 0.7, OL)


static func _cloth(tone: Color, scale := 3.0) -> StandardMaterial3D:
	return Paint.mat("weave", tone, scale, false, 0.9, 0.0, 0.0, 1.0, OL)


static func _metal(tone: Color, rough := 0.35, glow := 0.0) -> StandardMaterial3D:
	return Paint.mat("bronze", tone, 1.2, false, rough, 0.7, glow, 0.8, OL)


static func _plain(c: Color, rough := 0.6, glow := 0.0) -> StandardMaterial3D:
	var m := Models.vivid(c, glow, rough)
	m.rim_enabled = true
	m.rim = 0.3
	m.next_pass = Paint._outline(OL)
	return m


## An eye: white, coloured iris, pupil, a bright highlight and a heavy upper lid.
static func _eye(parent: Node3D, pos: Vector3, size: float, iris := Color("5a3418"), lid: Material = null, tilt := 0.0) -> void:
	var e := Node3D.new()
	e.position = pos
	e.rotation_degrees.z = tilt
	parent.add_child(e)
	var white := Paint.part(e, Lathe.ball(size, 16, 10), Models.unshaded(Color("fff8ea")), Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.85, 0.55))
	Paint.part(e, Lathe.ball(size * 0.62, 14, 8), Models.unshaded(iris), Vector3(0, 0, size * 0.28), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
	Paint.part(e, Lathe.ball(size * 0.32, 12, 8), Models.unshaded(KOHL), Vector3(0, 0, size * 0.42), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
	Paint.part(e, Lathe.ball(size * 0.14, 8, 6), Models.unshaded(Color.WHITE), Vector3(size * 0.2, size * 0.2, size * 0.52), Vector3.ZERO, Vector3(1.0, 1.0, 0.4))
	# kohl liner and lid
	Paint.part(e, Lathe.ball(size, 16, 10), lid if lid != null else Models.mat(KOHL), Vector3(0, size * 0.22, size * 0.04), Vector3.ZERO, Vector3(1.3, 0.5, 0.6))
	Paint.part(e, Lathe.limb(size * 0.1, size * 0.1, size * 2.9, 6), Models.mat(KOHL), Vector3(-size * 1.45, -size * 0.35, 0.0), Vector3(0, 0, -90 + 12))


static func _brow(parent: Node3D, pos: Vector3, w: float, thick: float, tilt: float, mat: Material) -> void:
	Paint.part(parent, Lathe.limb(thick, thick * 0.7, w, 8), mat, pos, Vector3(0, 0, 90 + tilt))


## A bead string hanging across the chest in an arc.
static func _beads(parent: Node3D, y: float, rx: float, rz: float, mat: Material, n := 16, size := 0.03, drop := 0.1, pendant: Material = null) -> void:
	for i in n:
		var t := float(i) / float(n - 1)
		var x := (t - 0.5) * 2.0 * rx
		var sag := sin(t * PI) * drop
		var z := rz * cos((t - 0.5) * PI * 0.92)
		Paint.part(parent, Lathe.ball(size, 10, 6), mat, Vector3(x, y - sag, z))
	if pendant != null:
		Paint.part(parent, Lathe.ball(size * 2.0, 12, 8), pendant, Vector3(0, y - drop - size, rz), Vector3.ZERO, Vector3(0.9, 1.3, 0.6))


static func _ring_band(parent: Node3D, mat: Material, r: float, thick: float, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return Paint.part(parent, TorusMesh.new() if false else _torus(r, thick), mat, pos, rot)


static func _torus(r: float, thick: float) -> ArrayMesh:
	var key := "tor%s_%s" % [r, thick]
	if not Lathe._cache.has(key):
		var p: Array = []
		for i in 11:
			var a := TAU * float(i) / 10.0 - PI * 0.5
			p.append(Vector2(r + cos(a) * thick, sin(a) * thick))
		# a ring is a closed loop in the profile; revolve it as an open strip, which the inside closes
		Lathe._cache[key] = Lathe.mesh(p, 28)
	return Lathe._cache[key]


# ---------------------------------------------------------------- the hero

static func hero() -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var skin := _skin(Color("d08c5a"))
	var linen := _cloth(Color("f4ead2"))
	var sash := _cloth(Color("c4301e"))
	var indigo := _cloth(INDIGO.lightened(0.05))
	var gold := _metal(Color("ffd070"), 0.3)
	var copper := _metal(Color("e0905a"), 0.35)
	var bead_red := _plain(RED, 0.4)
	var bead_white := _plain(Color("f6efe0"), 0.4)
	var bead_gold := _metal(Color("ffd070"), 0.3)
	var hair_m := Paint.mat("fur", Color("2a1a12"), 2.0, false, 0.5, 0.0, 0.0, 0.5, OL)
	var wood := Paint.mat("wood", Color("a8703a"), 2.0, false, 0.8, 0.0, 0.0, 0.8, OL)
	var leather := Paint.mat("leather", Color("8a5a30"), 2.0, false, 0.8, 0.0, 0.0, 0.8, OL)
	# legs, feet and sandals
	for s in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.115 * s, 0.0, 0.0)
		rig.add_child(leg)
		Paint.part(leg, Lathe.limb(0.058, 0.082, 0.42), skin, Vector3(0, 0.1, 0))
		Paint.part(leg, Lathe.ball(0.085, 14, 10), skin, Vector3(0, 0.5, 0))
		Paint.part(leg, Lathe.ball(0.07, 12, 8), skin, Vector3(0, 0.12, 0.02), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
		Paint.part(leg, Lathe.ball(0.08, 12, 8), skin, Vector3(0, 0.05, 0.07), Vector3.ZERO, Vector3(1.0, 0.55, 1.7))
		Paint.part(leg, Lathe.ball(0.09, 12, 8), leather, Vector3(0, 0.02, 0.06), Vector3.ZERO, Vector3(1.0, 0.25, 1.9))
		_ring_band(leg, copper, 0.064, 0.016, Vector3(0, 0.2, 0))
		_ring_band(leg, copper, 0.062, 0.012, Vector3(0, 0.23, 0))
	# dhoti: pleated skirt, a front drape, a knotted sash
	var skirt := Lathe.mesh(Lathe.smooth([Vector2(0.0, 0.9), Vector2(0.2, 0.9), Vector2(0.235, 0.78), Vector2(0.29, 0.55), Vector2(0.33, 0.3), Vector2(0.335, 0.27), Vector2(0.0, 0.27)], 4), 40, 0.1, 9, Vector2(1.0, 0.8))
	Paint.part(rig, skirt, linen, Vector3.ZERO)
	Paint.part(rig, Lathe.limb(0.06, 0.1, 0.55, 12), linen, Vector3(0.0, 0.3, 0.2), Vector3(-8, 0, 0), Vector3(1.0, 1.0, 0.3))
	# border stripe on the hem
	Paint.part(rig, _torus(0.33, 0.012), sash, Vector3(0, 0.32, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	Paint.part(rig, _torus(0.325, 0.012), _plain(INDIGO), Vector3(0, 0.36, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	Paint.part(rig, _torus(0.215, 0.04), sash, Vector3(0, 0.92, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	Paint.part(rig, Lathe.ball(0.07, 12, 8), sash, Vector3(0.0, 0.88, 0.2), Vector3.ZERO, Vector3(1.1, 1.0, 0.8))
	for s in [-1.0, 1.0]:
		Paint.part(rig, Lathe.limb(0.03, 0.02, 0.3, 8), sash, Vector3(0.05 * s, 0.6, 0.22), Vector3(-6, 0, 12 * s), Vector3(1.0, 1.0, 0.5))
	# torso: hips, waist, chest, shoulders, neck in one smooth profile
	var torso := Lathe.mesh(Lathe.smooth([Vector2(0.0, 0.88), Vector2(0.2, 0.9), Vector2(0.185, 1.02), Vector2(0.225, 1.2), Vector2(0.235, 1.3), Vector2(0.17, 1.38), Vector2(0.075, 1.45), Vector2(0.07, 1.52), Vector2(0.0, 1.53)], 4), 30, 0.0, 0, Vector2(1.0, 0.72))
	var tmi := Paint.part(rig, torso, skin, Vector3.ZERO)
	for s in [-1.0, 1.0]:
		Paint.part(rig, Lathe.ball(0.105, 14, 10), skin, Vector3(0.1 * s, 1.22, 0.1), Vector3.ZERO, Vector3(1.0, 0.8, 0.6))
		Paint.part(rig, Lathe.ball(0.016, 8, 6), _plain(Color("8a4a30")), Vector3(0.1 * s, 1.2, 0.152))
	Paint.part(rig, Lathe.ball(0.015, 8, 6), _plain(Color("8a4a30")), Vector3(0, 1.0, 0.145))
	# arms: shoulder ball, upper arm, elbow, forearm, hand with fingers
	for s in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.27 * s, 1.31, 0.0)
		rig.add_child(arm)
		Paint.part(arm, Lathe.ball(0.075, 14, 10), skin)
		var up := Node3D.new()
		up.rotation_degrees = Vector3(0, 0, 12 * s)
		arm.add_child(up)
		Paint.part(up, Lathe.limb(0.052, 0.07, 0.3), skin, Vector3(0, -0.3, 0))
		Paint.part(up, Lathe.ball(0.06, 12, 8), skin, Vector3(0, -0.3, 0))
		_ring_band(up, gold, 0.066, 0.02, Vector3(0, -0.12, 0))
		_ring_band(up, copper, 0.066, 0.01, Vector3(0, -0.08, 0))
		var low := Node3D.new()
		low.position = Vector3(0, -0.3, 0)
		low.rotation_degrees = Vector3(-18 if s > 0 else -4, 0, -4 * s)
		up.add_child(low)
		Paint.part(low, Lathe.limb(0.04, 0.055, 0.27), skin, Vector3(0, -0.27, 0))
		_ring_band(low, copper, 0.042, 0.012, Vector3(0, -0.22, 0))
		_ring_band(low, copper, 0.04, 0.012, Vector3(0, -0.25, 0))
		_ring_band(low, gold, 0.04, 0.01, Vector3(0, -0.19, 0))
		var hand := Node3D.new()
		hand.position = Vector3(0, -0.29, 0)
		low.add_child(hand)
		Paint.part(hand, Lathe.ball(0.048, 12, 8), skin, Vector3(0, -0.03, 0), Vector3.ZERO, Vector3(1.0, 1.1, 0.75))
		for f in 4:
			Paint.part(hand, Lathe.limb(0.012, 0.01, 0.06, 6), skin, Vector3((f - 1.5) * 0.02, -0.1, 0.012), Vector3(-25, 0, 0))
		Paint.part(hand, Lathe.limb(0.013, 0.01, 0.05, 6), skin, Vector3(0.04 * s, -0.04, 0.02), Vector3(0, 0, 40 * s))
	# bead necklaces and a gold chain with a pendant
	_beads(rig, 1.35, 0.15, 0.13, bead_red, 15, 0.024, 0.07)
	_beads(rig, 1.3, 0.18, 0.14, bead_white, 17, 0.026, 0.12)
	_beads(rig, 1.23, 0.2, 0.15, bead_gold, 19, 0.022, 0.17, _plain(Color("2c8f8f"), 0.3, 0.2))
	# shawl over the left shoulder, a stripe across the chest, and a long tail at the back (named cape for the sway)
	var shawl := Paint.part(rig, Lathe.limb(0.085, 0.07, 0.62, 12), indigo, Vector3(-0.06, 0.78, 0.15), Vector3(0, 0, 28), Vector3(1.0, 1.0, 0.4))
	Paint.part(rig, _torus(0.08, 0.01), gold, Vector3(-0.12, 0.9, 0.17), Vector3(0, 0, 28), Vector3(1.0, 1.0, 0.4))
	var cape := Paint.part(rig, Lathe.limb(0.2, 0.17, 0.75, 14), indigo, Vector3(0, 0.62, -0.22), Vector3(8, 0, 0), Vector3(1.0, 1.0, 0.12))
	cape.name = "cape"
	Paint.part(cape, Lathe.limb(0.205, 0.205, 0.03, 14), sash, Vector3(0, 0.02, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.4))
	Paint.part(cape, Lathe.limb(0.175, 0.175, 0.03, 14), sash, Vector3(0, 0.7, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.4))
	# head
	var head := Node3D.new()
	head.position = Vector3(0, 1.62, 0.0)
	rig.add_child(head)
	var skull := Paint.part(head, Lathe.ball(0.2, 24, 16), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1.08, 1.0))
	Paint.part(head, Lathe.ball(0.12, 14, 10), skin, Vector3(0, -0.12, 0.08), Vector3.ZERO, Vector3(1.1, 0.8, 0.9))
	Paint.part(head, Lathe.cone(0.032, 0.07, 10), skin, Vector3(0, -0.03, 0.2), Vector3(90, 0, 0))
	Paint.part(head, Lathe.ball(0.034, 10, 8), skin, Vector3(0, -0.04, 0.245), Vector3.ZERO, Vector3(1.4, 0.9, 0.9))
	Paint.part(head, Lathe.ball(0.045, 12, 8), _plain(Color("b8504a"), 0.5), Vector3(0, -0.105, 0.185), Vector3.ZERO, Vector3(1.5, 0.45, 0.7))
	for s in [-1.0, 1.0]:
		_eye(head, Vector3(0.075 * s, 0.025, 0.178), 0.036, Color("4a2c18"), skin, -10 * s)
		_brow(head, Vector3(0.075 * s, 0.075, 0.185), 0.075, 0.011, 14 * s, _plain(KOHL))
		Paint.part(head, Lathe.ball(0.045, 12, 8), skin, Vector3(0.196 * s, 0.0, 0.0), Vector3.ZERO, Vector3(0.4, 1.2, 0.8))
		# large gold ear ring
		_ring_band(head, gold, 0.034, 0.007, Vector3(0.205 * s, -0.07, 0.0), Vector3(0, 90, 0))
		Paint.part(head, Lathe.ball(0.016, 8, 6), _plain(Color("c4301e"), 0.3, 0.3), Vector3(0.205 * s, -0.105, 0.0))
	Paint.part(head, Lathe.ball(0.016, 8, 6), _plain(RED, 0.3, 0.4), Vector3(0, 0.092, 0.196))
	# hair: a close cap, a tied top-knot with a cord and a gold band
	Paint.part(head, Lathe.ball(0.215, 24, 16), hair_m, Vector3(0, 0.045, -0.02), Vector3.ZERO, Vector3(0.98, 0.95, 1.0))
	Paint.part(head, Lathe.ball(0.105, 16, 10), hair_m, Vector3(0, 0.27, -0.04), Vector3.ZERO, Vector3(1.0, 1.15, 1.0))
	Paint.part(head, _torus(0.07, 0.012), bead_red, Vector3(0, 0.215, -0.04), Vector3(-8, 0, 0))
	Paint.part(head, _torus(0.205, 0.016), gold, Vector3(0, 0.1, 0.0), Vector3(-8, 0, 0))
	Paint.part(head, Lathe.ball(0.025, 10, 6), _plain(Color("2c8f8f"), 0.3, 0.3), Vector3(0, 0.11, 0.2))
	# spear: wooden shaft with bindings, a leaf-shaped copper blade and a red tassel
	var spear := Node3D.new()
	spear.position = Vector3(0.36, 0.92, 0.1)
	spear.rotation_degrees = Vector3(0, 0, -6)
	rig.add_child(spear)
	Paint.part(spear, Lathe.limb(0.026, 0.02, 1.95, 10), wood, Vector3(0, -0.7, 0))
	var blade := Paint.part(spear, Lathe.ball(0.075, 14, 10), copper, Vector3(0, 1.4, 0), Vector3.ZERO, Vector3(0.75, 2.6, 0.22))
	Paint.part(spear, Lathe.limb(0.012, 0.01, 0.34, 6), _plain(Color("a8582a"), 0.4), Vector3(0, 1.28, 0))
	for y in [1.2, 1.16, 1.12]:
		_ring_band(spear, bead_red if y != 1.16 else gold, 0.026, 0.009, Vector3(0, y, 0))
	Paint.part(spear, Lathe.cone(0.06, 0.2, 10), sash, Vector3(0, 1.1, 0), Vector3(180, 0, 0))
	for i in 5:
		var a := i * TAU / 5.0
		Paint.part(spear, Lathe.limb(0.01, 0.006, 0.18, 6), sash, Vector3(cos(a) * 0.035, 1.0, sin(a) * 0.035), Vector3(0, 0, 0))
	Models.loop_prop(rig, "position:y", 0.0, 0.07, 0.6)
	Models.loop_prop(cape, "rotation_degrees:x", 6.0, 16.0, 0.9)
	root.add_child(Models.shadow(0.45))
	root.scale = Vector3.ONE * 0.95
	return {"node": root, "body": tmi}


# ---------------------------------------------------------------- rakshasa (the demons)

static func rakshasa(element: String) -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var col: Color = Models.ELEMENT_COLORS[element]
	var skin := Paint.mat("leather", col.lightened(0.15), 1.4, false, 0.55, 0.0, 0.12, 1.0, 0.018)
	var skin_dark := Paint.mat("leather", col.darkened(0.25), 1.4, false, 0.6, 0.0, 0.0, 1.0, 0.018)
	var ivory := Paint.mat("stone", BONE, 2.0, false, 0.4, 0.0, 0.0, 0.5, 0.012)
	var horn_m := Paint.mat("stone", Color("e8dcc0"), 2.0, false, 0.45, 0.0, 0.0, 0.8, 0.014)
	var gold := _metal(Color("ffd070"), 0.28)
	var bronze := _metal(Color("d0905a"), 0.4)
	var seed := Paint.mat("wood", Color("6a3a1a"), 3.0, false, 0.7, 0.0, 0.0, 0.8, 0.01)
	var hair := Paint.mat("fur", Color("1b1020"), 3.0, false, 0.6, 0.0, 0.0, 0.8, 0.01)
	var cloth := _cloth(col.darkened(0.5).lerp(Color("5a1a14"), 0.6), 3.0)
	# big belly and chest: one lathe, paunchy
	var torso := Lathe.mesh(Lathe.smooth([Vector2(0.0, 0.15), Vector2(0.75, 0.22), Vector2(1.05, 0.7), Vector2(1.0, 1.15), Vector2(0.9, 1.55), Vector2(0.55, 1.85), Vector2(0.0, 1.95)], 5), 36, 0.0, 0, Vector2(1.0, 0.85))
	var body := Paint.part(rig, torso, skin)
	for s in [-1.0, 1.0]:
		# bulging shoulder with a bronze spiked guard
		Paint.part(rig, Lathe.ball(0.42, 16, 12), skin, Vector3(1.05 * s, 1.45, 0.0))
		Paint.part(rig, Lathe.ball(0.46, 16, 10), bronze, Vector3(1.08 * s, 1.62, 0.0), Vector3.ZERO, Vector3(1.0, 0.45, 1.0))
		for k in 4:
			Paint.part(rig, Lathe.cone(0.06, 0.2, 8), gold, Vector3(1.08 * s + (k - 1.5) * 0.18 * s, 1.82, 0.0))
		# arm: upper, elbow, forearm with a studded bracer, clenched fist
		Paint.part(rig, Lathe.limb(0.2, 0.3, 0.7), skin, Vector3(1.12 * s, 0.72, 0.1), Vector3(0, 0, 10 * s))
		Paint.part(rig, Lathe.ball(0.27, 14, 10), skin, Vector3(1.18 * s, 0.7, 0.12))
		Paint.part(rig, Lathe.limb(0.22, 0.17, 0.4), bronze, Vector3(1.22 * s, 0.18, 0.15), Vector3(0, 0, 6 * s))
		Paint.part(rig, Lathe.ball(0.27, 14, 10), skin, Vector3(1.25 * s, 0.12, 0.17), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
		for k in 4:
			Paint.part(rig, Lathe.limb(0.07, 0.065, 0.14, 8), skin_dark, Vector3(1.25 * s + (k - 1.5) * 0.12, 0.0, 0.34))
		_ring_band(rig, gold, 0.3, 0.03, Vector3(1.2 * s, 0.78, 0.1), Vector3(0, 0, 10 * s))
	# loincloth with a gold belt and a bull-head clasp
	Paint.part(rig, Lathe.mesh(Lathe.smooth([Vector2(0.0, 0.7), Vector2(0.95, 0.7), Vector2(1.05, 0.3), Vector2(0.0, 0.3)], 3), 36, 0.06, 11, Vector2(1.0, 0.85)), cloth)
	Paint.part(rig, _torus(0.98, 0.07), gold, Vector3(0, 0.7, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.85))
	Paint.part(rig, Lathe.ball(0.14, 12, 8), gold, Vector3(0, 0.7, 0.85), Vector3.ZERO, Vector3(1.2, 1.2, 0.5))
	# prayer-bead strings (big seed beads) and a gold chain with a gem
	_beads(rig, 1.75, 0.55, 0.62, seed, 17, 0.07, 0.26)
	_beads(rig, 1.55, 0.7, 0.8, gold, 19, 0.06, 0.38, _plain(col.lightened(0.3), 0.3, 1.0))
	# head
	var head := Node3D.new()
	head.position = Vector3(0, 2.55, 0.12)
	rig.add_child(head)
	Paint.part(head, Lathe.ball(0.72, 28, 18), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.92, 0.95))
	Paint.part(head, Lathe.ball(0.45, 16, 10), skin, Vector3(0, -0.3, 0.38), Vector3.ZERO, Vector3(1.4, 0.7, 0.8))
	# broad nose with flared nostrils
	Paint.part(head, Lathe.ball(0.2, 14, 10), skin_dark, Vector3(0, -0.05, 0.7), Vector3.ZERO, Vector3(1.0, 0.8, 0.9))
	for s in [-1.0, 1.0]:
		Paint.part(head, Lathe.ball(0.09, 10, 8), skin_dark, Vector3(0.14 * s, -0.12, 0.66))
		Paint.part(head, Lathe.ball(0.04, 8, 6), Models.mat(KOHL), Vector3(0.1 * s, -0.17, 0.78), Vector3.ZERO, Vector3(1.0, 1.0, 0.6))
	# mouth: dark gape, a row of teeth, two curved tusks
	Paint.part(head, Lathe.ball(0.34, 16, 10), Models.mat(Color("3a0a14")), Vector3(0, -0.34, 0.5), Vector3.ZERO, Vector3(1.2, 0.34, 0.5))
	for k in 8:
		Paint.part(head, Lathe.cone(0.03, 0.09, 6), ivory, Vector3((k - 3.5) * 0.085, -0.28, 0.63), Vector3(180, 0, 0))
	Paint.part(head, Lathe.ball(0.1, 10, 6), _plain(Color("d85a6a"), 0.4), Vector3(0, -0.4, 0.55), Vector3.ZERO, Vector3(1.4, 0.4, 0.8))
	for s in [-1.0, 1.0]:
		Lathe.horn(head, horn_m, 0.46, 0.075, -40.0 * s, Vector3(0.24 * s, -0.4, 0.58), Vector3(-10, 0, 0))
		_eye(head, Vector3(0.3 * s, 0.14, 0.58), 0.1, Color("c4301e"), skin_dark, -12 * s)
		_brow(head, Vector3(0.3 * s, 0.34, 0.62), 0.3, 0.05, 26 * s, hair)
		Paint.part(head, Lathe.ball(0.12, 12, 8), skin_dark, Vector3(0.3 * s, 0.26, 0.62), Vector3.ZERO, Vector3(1.6, 0.7, 0.8))
		# big ear with a heavy gold ring and drop
		Paint.part(head, Lathe.ball(0.17, 12, 8), skin, Vector3(0.76 * s, -0.02, -0.02), Vector3.ZERO, Vector3(0.35, 1.3, 0.8))
		_ring_band(head, gold, 0.12, 0.025, Vector3(0.78 * s, -0.3, 0.0), Vector3(0, 90, 0))
		Paint.part(head, Lathe.ball(0.07, 10, 8), _plain(col.lightened(0.3), 0.3, 1.0), Vector3(0.78 * s, -0.46, 0.0))
		# curled moustache
		var m := Node3D.new()
		m.position = Vector3(0.0, -0.17, 0.73)
		head.add_child(m)
		for k in 5:
			Paint.part(m, Lathe.limb(0.055 - k * 0.005, 0.05 - k * 0.005, 0.12, 8), hair, Vector3((0.06 + k * 0.1) * s, 0.0 + (k * 0.01 if k < 3 else (k - 2) * 0.05), -k * 0.01), Vector3(0, 0, -90 * s + (-k * 12 if k < 3 else (k - 2) * 28) * s))
	# third mark on the forehead and gem
	Paint.part(head, Lathe.ball(0.07, 10, 8), _plain(Color("ffd23f"), 0.3, 1.2), Vector3(0, 0.38, 0.68), Vector3.ZERO, Vector3(1.0, 1.3, 0.5))
	# hair swept up with a gold crown
	Paint.part(head, Lathe.ball(0.7, 24, 14), hair, Vector3(0, 0.3, -0.34), Vector3.ZERO, Vector3(1.0, 0.75, 0.85))
	# a gold crown band round the brow with tines and gems
	Paint.part(head, Lathe.mesh([Vector2(0.62, 0.36), Vector2(0.67, 0.4), Vector2(0.68, 0.52), Vector2(0.64, 0.58)], 30, 0.0, 0, Vector2(1.0, 0.95)), gold, Vector3(0, 0.0, -0.02))
	for k in 7:
		var a := -PI * 0.42 + k * PI * 0.84 / 6.0
		Paint.part(head, Lathe.cone(0.07, 0.3 - absf(k - 3.0) * 0.03, 8), gold, Vector3(sin(a) * 0.66, 0.58, cos(a) * 0.62 * 0.95), Vector3(0, 0, 0))
		Paint.part(head, Lathe.ball(0.045, 8, 6), _plain([Color("d6282e"), Color("2c8f8f")][k % 2], 0.3, 0.8), Vector3(sin(a) * 0.69, 0.46, cos(a) * 0.65 * 0.95))
	for s in [-1.0, 1.0]:
		Lathe.horn(head, horn_m, 1.2, 0.14, 70.0 * s, Vector3(0.5 * s, 0.45, -0.1), Vector3(0, 0, -50 * s), 9)
	# element flourish
	if element == "fire":
		for i in 7:
			var h: float = 0.9 - abs(i - 3) * 0.13
			Paint.part(head, Lathe.cone(0.14, h, 8), Models.mat(Color("ffb347"), 1.6), Vector3((i - 3) * 0.17, 0.85, -0.3 - abs(i - 3) * 0.04))
	elif element == "shock":
		var ring := Paint.part(rig, _torus(1.5, 0.035), Models.mat(col, 2.0), Vector3(0, 1.4, 0), Vector3(70, 0, 0))
		Models.spin(ring, 3.0, Vector3(0, 0, 1))
	else:
		Paint.part(rig, _torus(1.1, 0.05), _plain(col.lightened(0.5), 0.2, 0.6), Vector3(0, 0.1, 0), Vector3.ZERO)
	root.add_child(Models.shadow(1.15, 0.3))
	Models.loop_prop(rig, "position:y", 0.0, 0.16, 1.1)
	Models.loop_prop(rig, "scale", Vector3.ONE, Vector3(1.03, 0.97, 1.03), 0.8)
	return {"node": root, "body": body}


# ---------------------------------------------------------------- clay-pot bomber

static func pot_bomber() -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var pot_m := Paint.mat("pot", Color.WHITE, 1.0, true, 0.75, 0.0, 0.0, 0.8, 0.014)
	var clay := Paint.mat("clay", Color("b8552a"), 1.5, false, 0.8, 0.0, 0.0, 1.0, 0.014)
	var body := Paint.part(rig, Lathe.pot(40), pot_m, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(0.55, 0.85, 0.55))
	# ear lugs
	for s in [-1.0, 1.0]:
		Paint.part(rig, _torus(0.1, 0.03), clay, Vector3(0.55 * s, 0.78, 0.0), Vector3(0, 90, 0), Vector3(1.0, 1.4, 1.0))
	# a face painted on the front of the belly: kohl eyes, brows, a jagged grin
	for s in [-1.0, 1.0]:
		_eye(rig, Vector3(0.18 * s, 0.62, 0.5), 0.09, Color("c4301e"), Models.mat(KOHL), 10 * s)
		_brow(rig, Vector3(0.18 * s, 0.77, 0.49), 0.22, 0.025, 28 * s, _plain(KOHL))
	for k in 6:
		Paint.part(rig, Lathe.cone(0.032, 0.07, 6), _plain(Color("f6efe0")), Vector3((k - 2.5) * 0.06, 0.38 + (0.03 if k % 2 == 0 else 0.0), 0.5), Vector3(180 if k % 2 == 0 else 0, 0, 0))
	Paint.part(rig, Lathe.ball(0.2, 14, 8), Models.mat(Color("3a0a0a")), Vector3(0, 0.4, 0.5), Vector3.ZERO, Vector3(0.9, 0.3, 0.3))
	# glowing cracks
	for c in [[Vector3(0.38, 0.36, 0.42), 30.0], [Vector3(-0.42, 0.62, 0.36), -20.0], [Vector3(0.1, 0.17, 0.52), 80.0]]:
		Paint.part(rig, Lathe.limb(0.012, 0.01, 0.2, 5), Models.mat(Color("ff7a1a"), 2.2), c[0], Vector3(0, 0, c[1]))
	# a twisted cloth wick burning
	for k in 5:
		Paint.part(rig, Lathe.ball(0.03, 8, 6), _plain(Color("e8d8a8") if k % 2 == 0 else Color("c8b080"), 0.8), Vector3(0.015 * k, 0.77 + k * 0.05, 0.0))
	var spark := Paint.part(rig, Lathe.ball(0.08, 10, 8), Models.unshaded(Color("ffd23f")), Vector3(0.07, 1.04, 0.0))
	var flame := Paint.part(rig, Lathe.cone(0.07, 0.22, 8), Models.unshaded(Color("ff8a2a")), Vector3(0.07, 1.02, 0.0))
	Models.loop_prop(spark, "scale", Vector3.ONE * 0.6, Vector3.ONE * 1.5, 0.16)
	Models.loop_prop(flame, "scale", Vector3(0.8, 0.8, 0.8), Vector3(1.2, 1.4, 1.2), 0.2)
	# little stumpy feet
	for s in [-1.0, 1.0]:
		Paint.part(rig, Lathe.ball(0.09, 10, 8), clay, Vector3(0.18 * s, 0.03, 0.12), Vector3.ZERO, Vector3(1.0, 0.7, 1.3))
	root.add_child(Models.shadow(0.55, 0.3))
	Models.loop_prop(rig, "scale", Vector3.ONE, Vector3(1.05, 0.96, 1.05), 0.26)
	return {"node": root, "body": body}


# ---------------------------------------------------------------- sand naga (boss)

static func sand_naga() -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var scale_a := Paint.mat("scales", Color("d49a3a"), 0.6, false, 0.45, 0.1, 0.0, 1.0, 0.02)
	var scale_b := Paint.mat("scales", Color("8a4a1a"), 0.6, false, 0.45, 0.1, 0.0, 1.0, 0.02)
	var belly := Paint.mat("scales", Color("f4dca0"), 1.6, false, 0.6, 0.0, 0.0, 0.8, 0.02)
	var sand := Paint.mat("sandstone", Color("f0d490"), 1.0, false, 0.95, 0.0, 0.0, 1.0)
	var gold := _metal(Color("ffd070"), 0.3)
	# dune with ripples and rocks
	Paint.part(rig, Lathe.mesh(Lathe.smooth([Vector2(0, 0.55), Vector2(0.9, 0.5), Vector2(1.6, 0.3), Vector2(2.1, 0.12), Vector2(2.3, 0.0)], 4), 40, 0.04, 14), sand)
	for k in 5:
		var a := k * 1.3
		Paint.part(rig, Lathe.ball(0.18, 10, 8), Paint.mat("stone", Color("a8957a"), 1.5, false, 0.9), Vector3(cos(a) * 1.7, 0.1, sin(a) * 1.5), Vector3.ZERO, Vector3(1.0, 0.6, 0.9))
	# the body: a thick curve of tapering rings, belly plates on the front
	var body: MeshInstance3D
	var n := 9
	for i in n:
		var t := float(i) / float(n - 1)
		var r := 0.7 - t * 0.2
		var y := 0.5 + t * 2.3
		var z := -0.55 * sin(t * PI) + (0.0 if t < 0.85 else (t - 0.85) * 2.0)
		var seg := Paint.part(rig, Lathe.ball(r, 20, 12), scale_a if i % 2 == 0 else scale_b, Vector3(0, y, z), Vector3.ZERO, Vector3(1.0, 0.72, 1.0))
		if i == 0:
			body = seg
		Paint.part(rig, Lathe.ball(r * 0.78, 16, 10), belly, Vector3(0, y, z + r * 0.28), Vector3.ZERO, Vector3(0.7, 0.62, 0.7))
	# the head and the spread hood
	var head := Node3D.new()
	head.position = Vector3(0, 3.1, 0.35)
	rig.add_child(head)
	var hood := Paint.part(head, Lathe.ball(1.2, 26, 16), scale_a, Vector3(0, 0.18, -0.35), Vector3.ZERO, Vector3(1.0, 1.05, 0.2))
	Paint.part(head, _torus(1.12, 0.07), scale_b, Vector3(0, 0.18, -0.2), Vector3(90, 0, 0), Vector3(1.0, 0.3, 1.05))
	# spectacle mark: two sun discs joined by a bridge
	for s in [-1.0, 1.0]:
		Paint.part(head, Lathe.limb(0.24, 0.24, 0.05, 20), _plain(Color("f6e6b0"), 0.4, 0.3), Vector3(0.36 * s, 0.4, -0.08), Vector3(90, 0, 0))
		Paint.part(head, Lathe.limb(0.15, 0.15, 0.06, 20), _plain(KOHL, 0.4), Vector3(0.36 * s, 0.4, -0.06), Vector3(90, 0, 0))
		Paint.part(head, Lathe.limb(0.07, 0.07, 0.07, 14), gold, Vector3(0.36 * s, 0.4, -0.04), Vector3(90, 0, 0))
	Paint.part(head, Lathe.limb(0.05, 0.05, 0.5, 8), _plain(KOHL, 0.4), Vector3(0.0, 0.4, -0.07), Vector3(0, 0, 90))
	# snout, jaws, fangs, eyes, forked tongue
	Paint.part(head, Lathe.ball(0.46, 22, 14), scale_a, Vector3(0, -0.2, 0.35), Vector3.ZERO, Vector3(1.0, 0.75, 1.25))
	Paint.part(head, Lathe.ball(0.4, 18, 10), belly, Vector3(0, -0.46, 0.4), Vector3.ZERO, Vector3(0.9, 0.35, 1.2))
	Paint.part(head, Lathe.ball(0.3, 14, 8), Models.mat(Color("5a0a14")), Vector3(0, -0.4, 0.55), Vector3.ZERO, Vector3(1.1, 0.3, 1.0))
	for s in [-1.0, 1.0]:
		Paint.part(head, Lathe.cone(0.045, 0.3, 8), _plain(BONE, 0.3), Vector3(0.13 * s, -0.4, 0.72), Vector3(180, 0, 0))
		Paint.part(head, Lathe.ball(0.12, 12, 8), Models.unshaded(Color("ffe03a")), Vector3(0.28 * s, -0.04, 0.58), Vector3.ZERO, Vector3(1.0, 1.1, 0.6))
		Paint.part(head, Lathe.ball(0.045, 10, 6), Models.unshaded(KOHL), Vector3(0.28 * s, -0.04, 0.66), Vector3.ZERO, Vector3(0.5, 1.8, 0.4))
		Paint.part(head, Lathe.ball(0.12, 10, 8), scale_b, Vector3(0.28 * s, 0.07, 0.56), Vector3.ZERO, Vector3(1.3, 0.5, 0.8))
		Paint.part(head, Lathe.limb(0.012, 0.008, 0.28, 5), Models.unshaded(RED), Vector3(0.04 * s, -0.5, 0.95), Vector3(80, 0, 25 * s))
	Paint.part(head, Lathe.limb(0.014, 0.012, 0.35, 5), Models.unshaded(RED), Vector3(0, -0.5, 0.85), Vector3(80, 0, 0))
	Paint.part(head, Lathe.ball(0.05, 8, 6), _plain(Color("ffd23f"), 0.3, 1.2), Vector3(0, 0.1, 0.66), Vector3.ZERO, Vector3(1.0, 1.4, 0.5))
	# crest of small spikes down the hood edge
	for k in 7:
		var a := PI * 0.1 + k * PI * 0.8 / 6.0
		Paint.part(head, Lathe.cone(0.07, 0.24, 6), gold, Vector3(cos(a) * 1.15, 0.18 + sin(a) * 1.15 * 1.05, -0.3), Vector3(0, 0, rad_to_deg(a) - 90))
	Models.loop_prop(head, "rotation:x", -0.18, 0.08, 1.1)
	root.add_child(Models.shadow(1.5, 0.3))
	return {"node": root, "body": body}


# ---------------------------------------------------------------- towers and weapons

## An Indus-style fortified tower. Level 1 is a mud-brick and timber watch-post, 2 fired brick, 3 painted brick,
## 4 sandstone with a colonnade and bronze, 5 white stone with a gold dome. Faces -Z.
## Only the air tower (a great bow, dhanush) has its new weapon so far.
static func tower(element: String, level := 3, tier := 1) -> Node3D:
	var root := Node3D.new()
	var top := tower_body(root, element, level, tier)
	if element == "air":
		dhanush(root, top, Models.ELEMENT_COLORS[element])
	return root


## Builds the tower into `root` and returns the Node3D the siege weapon sits on (already scaled for the tier).
static func tower_body(root: Node3D, element: String, level := 3, tier := 1) -> Node3D:
	var col: Color = Models.ELEMENT_COLORS[element]
	level = clampi(level, 1, 5)
	root.add_child(Models.shadow(0.85, 0.3))
	var mud := Paint.mat("clay", Color("b89060"), 1.2, false, 0.95, 0.0, 0.0, 1.0, 0.01)
	var brick := Paint.mat("brick", Color.WHITE, 1.3, false, 0.85, 0.0, 0.0, 1.0, 0.01)
	var sand := Paint.mat("sandstone", Color("f0d8a8") if level < 5 else Color("f8f4ea"), 1.2, false, 0.8, 0.0, 0.0, 1.0, 0.01)
	var wood := Paint.mat("wood", Color("a8703a"), 1.6, false, 0.8, 0.0, 0.0, 0.8, 0.01)
	var gold := _metal(Color("ffd070"), 0.3)
	var bronze := _metal(Color("d0905a"), 0.4)
	var thatch := Paint.mat("fur", Color("c8a050"), 2.0, false, 0.95, 0.0, 0.0, 0.6, 0.01)
	var wall: StandardMaterial3D = mud if level == 1 else (brick if level <= 3 else sand)
	# stepped plinth
	Paint.part(root, Lathe.limb(0.62, 0.6, 0.14), wall, Vector3(0, 0.0, 0))
	Paint.part(root, Lathe.limb(0.56, 0.54, 0.12), wall, Vector3(0, 0.12, 0))
	# tapering shaft; fluted on the stone towers
	var flutes := 10 if level >= 4 else 0
	var shaft := Lathe.mesh(Lathe.smooth([Vector2(0.0, 0.2), Vector2(0.5, 0.2), Vector2(0.46, 0.6), Vector2(0.42, 1.0), Vector2(0.43, 1.2), Vector2(0.0, 1.2)], 4), 36, 0.03, flutes)
	Paint.part(root, shaft, wall, Vector3.ZERO)
	var deck_y := 1.22
	# painted bands: red and cream stripes round the shaft (level 3 and up), bronze rings on level 4+
	if level >= 3:
		Paint.part(root, _torus(0.46, 0.022), _plain(Color("c4301e")), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1, 1, 1))
		Paint.part(root, _torus(0.452, 0.012), _plain(Color("f0e4c0")), Vector3(0, 0.5, 0))
		Paint.part(root, _torus(0.43, 0.022), _plain(Color("c4301e")), Vector3(0, 0.95, 0))
		Paint.part(root, _torus(0.432, 0.012), _plain(Color("f0e4c0")), Vector3(0, 0.9, 0))
	if level >= 4:
		Paint.part(root, _torus(0.47, 0.03), bronze, Vector3(0, 0.3, 0))
		Paint.part(root, _torus(0.44, 0.03), bronze, Vector3(0, 1.08, 0))
	# arched doorway on the front (-Z) with a plank door, and narrow windows
	var door := Node3D.new()
	door.position = Vector3(0, 0.3, -0.45)
	root.add_child(door)
	Paint.part(door, Lathe.limb(0.12, 0.12, 0.05, 14), Models.mat(Color("1a0e08")), Vector3(0, 0.18, 0), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.0))
	Paint.part(door, Lathe.limb(0.12, 0.12, 0.2, 6), Models.mat(Color("1a0e08")), Vector3(0, 0.0, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.3))
	Paint.part(door, Lathe.limb(0.1, 0.1, 0.22, 6), wood, Vector3(0, 0.0, -0.01), Vector3.ZERO, Vector3(1.0, 1.0, 0.2))
	Paint.part(door, Lathe.ball(0.012, 6, 4), gold, Vector3(0.05, 0.1, -0.03))
	for s in [-1.0, 1.0]:
		var wn := Paint.part(root, Lathe.limb(0.025, 0.025, 0.2, 6), Models.mat(Color("120a08")), Vector3(0.23 * s, 0.75, -0.4), Vector3(8, 0, 0), Vector3(1.0, 1.0, 0.5))
	# gem medallion in the element colour above the door
	Paint.part(root, Lathe.limb(0.09, 0.09, 0.03, 16), gold, Vector3(0, 0.72, -0.435), Vector3(-90, 0, 0))
	Paint.part(root, Lathe.ball(0.065, 12, 8), _plain(col, 0.2, 1.4), Vector3(0, 0.72, -0.455), Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
	# deck: a slab with a parapet. Levels 1-2 have timber posts with a rope rail, 3+ have lotus-capital columns.
	Paint.part(root, Lathe.limb(0.55, 0.5, 0.12), wall, Vector3(0, deck_y - 0.02, 0))
	Paint.part(root, Lathe.limb(0.5, 0.5, 0.04), wood, Vector3(0, deck_y + 0.1, 0))
	var posts := 8
	for i in posts:
		var a := TAU * float(i) / float(posts)
		var pos := Vector3(cos(a) * 0.45, deck_y + 0.1, sin(a) * 0.45)
		if level >= 3:
			Paint.part(root, Lathe.column(0.035, 0.42, 14), sand if level >= 4 else wall, pos)
		else:
			Paint.part(root, Lathe.limb(0.03, 0.028, 0.34, 8), wood, pos)
	if level >= 3:
		Paint.part(root, _torus(0.45, 0.03), sand if level >= 4 else wall, Vector3(0, deck_y + 0.46, 0))
	else:
		Paint.part(root, _torus(0.45, 0.01), _plain(Color("d8c088"), 0.9), Vector3(0, deck_y + 0.36, 0))
		Paint.part(root, _torus(0.45, 0.01), _plain(Color("d8c088"), 0.9), Vector3(0, deck_y + 0.26, 0))
	if level >= 5:
		Paint.part(root, _torus(0.5, 0.025), gold, Vector3(0, deck_y + 0.12, 0))
		Paint.part(root, _torus(0.52, 0.03), gold, Vector3(0, 0.2, 0))
		for i in posts:
			var a2 := TAU * float(i) / float(posts)
			Paint.part(root, Lathe.cone(0.03, 0.08, 6), gold, Vector3(cos(a2) * 0.45, deck_y + 0.5, sin(a2) * 0.45))
	# banner on a tall pole at the back: a pennant in the element colour with a gold border
	Paint.part(root, Lathe.limb(0.014, 0.01, 1.0, 6), wood, Vector3(-0.38, deck_y + 0.1, 0.38))
	Paint.part(root, Lathe.cone(0.03, 0.07, 6), gold, Vector3(-0.38, deck_y + 1.08, 0.38))
	var flag := Paint.part(root, Lathe.limb(0.1, 0.0, 0.34, 4), _cloth(col, 4.0), Vector3(-0.38, deck_y + 0.95, 0.38), Vector3(0, 0, -90), Vector3(1.0, 1.0, 0.15))
	Models.loop_prop(flag, "rotation_degrees:y", -14.0, 14.0, 1.1)
	if level >= 4:
		var tl := OmniLight3D.new()
		tl.light_color = Color("ff8a2a")
		tl.omni_range = 2.0
		tl.light_energy = 0.8
		tl.position = Vector3(0.42, 0.9, -0.3)
		root.add_child(tl)
		Models.flicker(tl, 0.5, 1.2)
		Paint.part(root, Lathe.limb(0.015, 0.015, 0.2, 6), wood, Vector3(0.43, 0.7, -0.28))
		Paint.part(root, Lathe.cone(0.05, 0.12, 8), Models.unshaded(Color("ff9a2a")), Vector3(0.43, 0.9, -0.28))
	# the weapon
	var top := Node3D.new()
	top.position = Vector3(0, deck_y + 0.12, 0)
	top.scale = Vector3.ONE * (1.0 if tier == 1 else 1.2)
	root.add_child(top)
	root.set_meta("element", element)
	return top


## The great bow with its own materials.
static func dhanush(root: Node3D, top: Node3D, col: Color) -> void:
	var wood := Paint.mat("wood", Color("a8703a"), 1.6, false, 0.8, 0.0, 0.0, 0.8, 0.01)
	_dhanush(root, top, wood, _metal(Color("d0905a"), 0.4), _metal(Color("ffd070"), 0.3), col)


## The great bow (dhanush) on a carved swivel post: recurved limbs, a bronze grip, a twisted string and a fletched arrow.
static func _dhanush(root: Node3D, top: Node3D, wood: Material, bronze: Material, gold: Material, col: Color) -> void:
	root.set_meta("kind", "bow")
	Paint.part(top, Lathe.column(0.07, 0.55, 14), wood, Vector3(0, 0, 0))
	Paint.part(top, Lathe.limb(0.2, 0.18, 0.05, 20), bronze, Vector3(0, 0.55, 0))
	for k in 6:
		var a := k * TAU / 6.0
		Paint.part(top, Lathe.cone(0.025, 0.07, 6), gold, Vector3(cos(a) * 0.19, 0.58, sin(a) * 0.19))
	var bow := Node3D.new()
	bow.position = Vector3(0, 0.98, -0.05)
	top.add_child(bow)
	var limbs := Node3D.new()
	bow.add_child(limbs)
	for sy in [-1.0, 1.0]:
		# each limb is a chain of tapering rings curving away from the archer, ending in a bronze nock
		Lathe.horn(limbs, wood, 0.62, 0.05, 80.0, Vector3(0, 0.04 * sy, 0.0), Vector3(0 if sy > 0 else 180, 90, 0), 8)
		Paint.part(limbs, Lathe.ball(0.034, 10, 8), bronze, Vector3(0, 0.47 * sy, -0.37))
	Paint.part(bow, Lathe.limb(0.055, 0.055, 0.22, 14), bronze, Vector3(0, -0.11, 0.0))
	Paint.part(bow, Lathe.limb(0.04, 0.04, 0.12, 12), _plain(Color("c4301e")), Vector3(0, -0.06, 0.0))
	Paint.part(bow, _torus(0.05, 0.014), gold, Vector3(0, 0.12, 0.0), Vector3(90, 0, 0))
	var string := Paint.part(bow, Lathe.limb(0.008, 0.008, 0.94, 5), _plain(Color("efe4c4"), 0.8), Vector3(0, -0.47, -0.37))
	var bolt := Node3D.new()
	bow.add_child(bolt)
	Paint.part(bolt, Lathe.limb(0.016, 0.014, 1.0, 8), wood, Vector3(0, 0, -0.37), Vector3(-90, 0, 0))
	Paint.part(bolt, Lathe.cone(0.04, 0.16, 8), bronze, Vector3(0, 0, -1.33), Vector3(-90, 0, 0))
	for a in [0, 120, 240]:
		Paint.part(bolt, Lathe.limb(0.012, 0.002, 0.26, 4), _plain(col, 0.5, 0.3), Vector3(0, 0, -0.42), Vector3(-90, 0, a), Vector3(1.0, 1.0, 0.2))
	root.set_meta("limbs", limbs)
	root.set_meta("string", string)
	root.set_meta("bolt", bolt)
	root.set_meta("stock", bow)
	var mz := Node3D.new()
	mz.position = Vector3(0, 0.0, -1.3)
	bow.add_child(mz)
	root.set_meta("muzzle", mz)
