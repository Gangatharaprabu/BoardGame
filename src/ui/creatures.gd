class_name Creatures
extends RefCounted
## Minions and region bosses, built from simple shapes like the existing demons.
## Each build returns {"node": Node3D, "body": MeshInstance3D}. Ground level is y = 0.

const KINDS := ["swarmer", "biter", "blocker", "bomber", "healer", "shielder", "flyer",
	"ice_titan", "sand_wurm", "wind_wraith", "iron_colossus"]


static func build(kind: String) -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var body: MeshInstance3D
	var shadow_r := 0.6
	match kind:
		"swarmer": body = _swarmer(rig); shadow_r = 0.42
		"biter": body = _biter(rig); shadow_r = 0.7
		"blocker": body = _blocker(rig); shadow_r = 0.75
		"bomber": body = _bomber(rig); shadow_r = 0.6
		"healer": body = _healer(rig); shadow_r = 0.6
		"shielder": body = _shielder(rig); shadow_r = 0.65
		"flyer": body = _flyer(rig); shadow_r = 0.5
		"ice_titan": body = _ice_titan(rig); shadow_r = 1.3
		"sand_wurm": body = _sand_wurm(rig); shadow_r = 1.4
		"wind_wraith": body = _wind_wraith(rig); shadow_r = 1.0
		"iron_colossus": body = _iron_colossus(rig); shadow_r = 1.4
	root.add_child(Models.shadow(shadow_r, 0.3))
	return {"node": root, "body": body}


static func _eyes(rig: Node3D, y: float, z: float, spread := 0.17, size := 0.1, col := Color("ffffff")) -> void:
	for s in [-1.0, 1.0]:
		var eye := Models.add(rig, Models.sphere(size), Models.unshaded(col), Vector3(spread * s, y, z))
		eye.scale = Vector3(1.0, 1.3, 0.6)
		Models.add(rig, Models.sphere(size * 0.45), Models.unshaded(Color("20103a")), Vector3(spread * s, y, z + size * 0.55))


static func _angry_brows(rig: Node3D, y: float, z: float, spread := 0.17, w := 0.2) -> void:
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(w, 0.05, 0.05), 0.2), Models.mat(Color("1b0f2e")), Vector3(spread * s, y, z), Vector3(0, 0, 25 * s))


# ---------------------------------------------------------------- minions

## Swarmer: a small purple imp. They come in groups and chip at towers.
static func _swarmer(rig: Node3D) -> MeshInstance3D:
	var c := Models.vivid(Color("8a3fd0"), 0.1, 0.55)
	var body := Models.add(rig, Models.sphere(0.36), c, Vector3(0, 0.4, 0))
	body.scale = Vector3(1.0, 0.95, 0.95)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.0, 0.08, 0.3, 8), Models.vivid(Color("f3d9ff")), Vector3(0.2 * s, 0.75, 0.0), Vector3(0, 0, -20 * s))
		Models.add(rig, Models.cyl(0.05, 0.06, 0.2, 8), c, Vector3(0.14 * s, 0.1, 0.0))
		Models.add(rig, Models.cyl(0.04, 0.06, 0.24, 8), c, Vector3(0.36 * s, 0.38, 0.05), Vector3(0, 0, 60 * s))
	_eyes(rig, 0.47, 0.3, 0.13, 0.085)
	_angry_brows(rig, 0.6, 0.31, 0.13, 0.16)
	Models.add(rig, Models.box(Vector3(0.2, 0.05, 0.05), 0.2), Models.mat(Color("1b0f2e")), Vector3(0, 0.3, 0.34))
	Models.loop_prop(rig, "position:y", 0.0, 0.1, 0.5)
	return body


## Tower biter: a beetle with huge jaws, goes for one tower and chews it.
static func _biter(rig: Node3D) -> MeshInstance3D:
	var shell := Models.vivid(Color("2c8f5a"), 0.05, 0.4, 0.15)
	var dark := Models.vivid(Color("1b4a30"), 0.0, 0.5)
	var body := Models.add(rig, Models.sphere(0.55), shell, Vector3(0, 0.45, -0.1))
	body.scale = Vector3(1.0, 0.72, 1.3)
	Models.add(rig, Models.box(Vector3(0.04, 0.02, 0.9), 0.3), dark, Vector3(0, 0.82, -0.1))
	var head := Models.add(rig, Models.sphere(0.34), dark, Vector3(0, 0.42, 0.62))
	head.scale = Vector3(1.0, 0.85, 0.9)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.0, 0.1, 0.55, 8), Models.vivid(Color("f6efd2"), 0.0, 0.3), Vector3(0.2 * s, 0.38, 0.98), Vector3(-90, 0, 25 * s))
		Models.add(rig, Models.cyl(0.0, 0.07, 0.3, 8), Models.vivid(Color("f6efd2")), Vector3(0.14 * s, 0.36, 1.12), Vector3(-90, 0, -30 * s))
		for i in 3:
			Models.add(rig, Models.cyl(0.04, 0.05, 0.36, 6), dark, Vector3(0.52 * s, 0.16, -0.35 + i * 0.35), Vector3(0, 0, 55 * s))
	_eyes(rig, 0.55, 0.88, 0.17, 0.08, Color("fff4a0"))
	Models.loop_prop(rig, "rotation:z", -0.03, 0.03, 0.25)
	return body


## Blocker: a rock golem that stands on a step tile and hurts the hero passing through.
static func _blocker(rig: Node3D) -> MeshInstance3D:
	var rock := Models.vivid(Color("8a7d6e"), 0.0, 0.9)
	var dark := Models.vivid(Color("5c5348"), 0.0, 0.9)
	var body := Models.add(rig, Models.box(Vector3(0.95, 0.85, 0.75), 0.25), rock, Vector3(0, 0.62, 0))
	Models.add(rig, Models.box(Vector3(0.6, 0.45, 0.55), 0.25), dark, Vector3(0, 1.2, 0.02))
	Models.add(rig, Models.box(Vector3(0.45, 0.22, 0.3), 0.3), rock, Vector3(0.0, 1.46, -0.02))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(0.34, 0.85, 0.34), 0.25), dark, Vector3(0.68 * s, 0.7, 0.1))
		Models.add(rig, Models.box(Vector3(0.42, 0.34, 0.42), 0.25), rock, Vector3(0.68 * s, 0.2, 0.1))
		Models.add(rig, Models.box(Vector3(0.3, 0.3, 0.3), 0.25), dark, Vector3(0.28 * s, 0.15, 0.1))
		Models.add(rig, Models.sphere(0.07), Models.unshaded(Color("ffb02a")), Vector3(0.14 * s, 1.24, 0.3))
	Models.add(rig, Models.box(Vector3(0.28, 0.06, 0.05), 0.2), Models.unshaded(Color("ffb02a")), Vector3(0, 1.12, 0.3))
	# moss tufts
	Models.add(rig, Models.sphere(0.16), Models.vivid(Color("5aa84a")), Vector3(-0.25, 1.05, -0.05))
	return body


## Bomber: a round black bomb with a lit fuse. Explodes after two rolls unless killed.
static func _bomber(rig: Node3D) -> MeshInstance3D:
	var iron := Models.vivid(Color("2a2f3a"), 0.0, 0.35, 0.4)
	var body := Models.add(rig, Models.sphere(0.5), iron, Vector3(0, 0.55, 0))
	Models.add(rig, Models.cyl(0.14, 0.16, 0.14, 12), Models.vivid(Color("6a6f7a"), 0.0, 0.4, 0.5), Vector3(0, 1.04, 0))
	Models.add(rig, Models.cyl(0.02, 0.02, 0.3, 6), Models.mat(Color("c8a46a")), Vector3(0.04, 1.2, 0), Vector3(0, 0, -18))
	var spark := Models.add(rig, Models.sphere(0.09), Models.unshaded(Color("ffd23f")), Vector3(0.1, 1.36, 0))
	Models.loop_prop(spark, "scale", Vector3.ONE * 0.6, Vector3.ONE * 1.5, 0.18)
	_eyes(rig, 0.62, 0.43, 0.2, 0.1, Color("ffe08a"))
	_angry_brows(rig, 0.78, 0.45, 0.2, 0.24)
	Models.add(rig, Models.box(Vector3(0.3, 0.06, 0.05), 0.2), Models.unshaded(Color("ff5a2a")), Vector3(0, 0.4, 0.49))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.07, 0.09, 0.18, 8), iron, Vector3(0.22 * s, 0.1, 0.1))
	Models.loop_prop(rig, "scale", Vector3.ONE, Vector3(1.08, 0.94, 1.08), 0.28)
	return body


## Healer: a spore mushroom that restores the boss's life every roll.
static func _healer(rig: Node3D) -> MeshInstance3D:
	var cap := Models.vivid(Color("e0508a"), 0.1, 0.5)
	var stem := Models.vivid(Color("f3e6c8"), 0.0, 0.7)
	Models.add(rig, Models.cyl(0.2, 0.28, 0.55, 12), stem, Vector3(0, 0.3, 0))
	var body := Models.add(rig, Models.sphere(0.6), cap, Vector3(0, 0.82, 0))
	body.scale = Vector3(1.0, 0.6, 1.0)
	for p in [Vector3(0.28, 1.05, 0.1), Vector3(-0.3, 1.0, 0.0), Vector3(0.05, 1.12, -0.28), Vector3(-0.1, 1.08, 0.3)]:
		Models.add(rig, Models.sphere(0.09), Models.vivid(Color("fff2f8")), p)
	_eyes(rig, 0.45, 0.2, 0.1, 0.07, Color("ffffff"))
	var plus := Node3D.new()
	plus.position = Vector3(0, 1.75, 0)
	rig.add_child(plus)
	var g := Models.unshaded(Color("5cff8a"))
	Models.add(plus, Models.box(Vector3(0.14, 0.42, 0.1), 0.3), g)
	Models.add(plus, Models.box(Vector3(0.42, 0.14, 0.1), 0.3), g)
	Models.loop_prop(plus, "position:y", 1.7, 1.9, 0.6)
	Models.spin(plus, 4.0)
	for i in 3:
		var orb := Models.add(rig, Models.sphere(0.06), Models.unshaded(Color("9dffbc")), Vector3(0.5 * cos(i * 2.1), 1.3 + 0.1 * i, 0.5 * sin(i * 2.1)))
		Models.loop_prop(orb, "position:y", 1.2 + 0.1 * i, 1.5 + 0.1 * i, 0.7 + 0.2 * i)
	return body


## Shield bearer: while it lives, the boss takes no damage.
static func _shielder(rig: Node3D) -> MeshInstance3D:
	var c := Models.vivid(Color("3a6fd8"), 0.05, 0.5)
	var body := Models.add(rig, Models.sphere(0.45), c, Vector3(0, 0.5, -0.05))
	body.scale = Vector3(1.0, 1.05, 0.95)
	_eyes(rig, 0.72, 0.35, 0.14, 0.08)
	Models.add(rig, Models.box(Vector3(0.22, 0.05, 0.05), 0.2), Models.mat(Color("1b0f2e")), Vector3(0, 0.6, 0.42))
	var steel := Models.vivid(Color("c9d3e6"), 0.0, 0.3, 0.6)
	var shield := Node3D.new()
	shield.position = Vector3(0, 0.38, 0.55)
	rig.add_child(shield)
	Models.add(shield, Models.cyl(0.4, 0.4, 0.1, 24), steel, Vector3.ZERO, Vector3(90, 0, 0))
	Models.add(shield, Models.cyl(0.31, 0.31, 0.12, 24), Models.vivid(Color("3a6fd8"), 0.4, 0.4), Vector3.ZERO, Vector3(90, 0, 0))
	Models.add(shield, Models.sphere(0.09), steel, Vector3(0, 0, 0.06))
	Models.add(shield, Models.torus(0.38, 0.44), Models.vivid(Color("7fd0ff"), 1.4, 0.3), Vector3.ZERO, Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.06, 0.08, 0.22, 8), c, Vector3(0.2 * s, 0.1, 0.0))
	Models.loop_prop(shield, "rotation:y", -0.12, 0.12, 0.9)
	return body


## Flyer: a bat-wasp that hovers out of reach of ground towers; only anti-air towers hit it.
static func _flyer(rig: Node3D) -> MeshInstance3D:
	var c := Models.vivid(Color("d8a020"), 0.1, 0.5)
	var dark := Models.vivid(Color("3a2a10"), 0.0, 0.6)
	var hover := Node3D.new()
	hover.position = Vector3(0, 1.1, 0)
	rig.add_child(hover)
	var body := Models.add(hover, Models.sphere(0.38), c, Vector3.ZERO)
	body.scale = Vector3(1.0, 0.85, 1.25)
	for i in 3:
		Models.add(hover, Models.box(Vector3(0.62, 0.07, 0.1), 0.3), dark, Vector3(0, 0.05, -0.12 + i * 0.12), Vector3(0, 0, 0))
	Models.add(hover, Models.cyl(0.0, 0.07, 0.4, 8), dark, Vector3(0, -0.05, -0.62), Vector3(-90, 0, 0))
	_eyes(hover, 0.08, 0.4, 0.14, 0.09, Color("ff5a2a"))
	for s in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(0.18 * s, 0.25, 0.0)
		hover.add_child(wing)
		var w := Models.add(wing, Models.box(Vector3(1.1, 0.05, 0.7), 0.5), Models.vivid(Color("f6e6b0"), 0.3, 0.3), Vector3(0.55 * s, 0.0, 0.0))
		w.get_active_material(0).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		w.get_active_material(0).albedo_color.a = 0.8
		Models.loop_prop(wing, "rotation:z", 0.1 * s, 0.7 * s, 0.12)
	Models.loop_prop(hover, "position:y", 1.0, 1.25, 0.7)
	# the shadow stays on the ground, small, so the height reads
	return body


# ---------------------------------------------------------------- bosses

## Frostpeak boss: Ice Titan. Three armour plates float round it; each makes it immune to one element until broken.
static func _ice_titan(rig: Node3D) -> MeshInstance3D:
	var ice := Models.vivid(Color("7fc8f0"), 0.2, 0.25, 0.1)
	var deep := Models.vivid(Color("3f84c8"), 0.1, 0.4)
	var white := Models.vivid(Color("eaf6ff"), 0.0, 0.5)
	var body := Models.add(rig, Models.box(Vector3(1.6, 1.5, 1.2), 0.3), ice, Vector3(0, 1.3, 0))
	Models.add(rig, Models.box(Vector3(1.15, 0.9, 0.95), 0.3), deep, Vector3(0, 0.45, 0))
	Models.add(rig, Models.box(Vector3(1.0, 0.8, 0.9), 0.35), white, Vector3(0, 2.3, 0))
	for i in 5:
		var a := -0.8 + i * 0.4
		Models.add(rig, Models.cyl(0.0, 0.13, 0.65 - abs(a) * 0.3, 6), white, Vector3(a, 2.95, 0.0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(0.6, 1.3, 0.6), 0.3), deep, Vector3(1.15 * s, 1.0, 0.1))
		Models.add(rig, Models.box(Vector3(0.78, 0.7, 0.78), 0.3), ice, Vector3(1.2 * s, 0.35, 0.1))
		Models.add(rig, Models.cyl(0.0, 0.16, 0.6, 6), white, Vector3(1.15 * s, 1.85, 0.1))
		Models.add(rig, Models.sphere(0.12), Models.unshaded(Color("ffffff")), Vector3(0.28 * s, 2.35, 0.47))
		Models.add(rig, Models.sphere(0.055), Models.unshaded(Color("1a3a8a")), Vector3(0.28 * s, 2.35, 0.55))
	Models.add(rig, Models.box(Vector3(0.45, 0.1, 0.06), 0.2), Models.mat(Color("1a2a4a")), Vector3(0, 2.0, 0.46))
	Models.add(rig, Models.sphere(0.2), Models.vivid(Color("bff4ff"), 1.6, 0.2), Vector3(0, 1.5, 0.62))
	# three armour plates, each in an element colour
	var cols := [Color("ff4a12"), Color("14c4bb"), Color("ffb800")]
	var orbit := Node3D.new()
	orbit.position = Vector3(0, 1.5, 0)
	rig.add_child(orbit)
	for i in 3:
		var ang := i * TAU / 3.0 + 0.5
		var holder := Node3D.new()
		holder.position = Vector3(cos(ang) * 2.0, sin(i * 2.0) * 0.2, sin(ang) * 2.0)
		holder.rotation.y = -ang
		orbit.add_child(holder)
		Models.add(holder, Models.cyl(0.62, 0.62, 0.14, 6), Models.vivid(Color("cfd9e8"), 0.0, 0.3, 0.6), Vector3.ZERO, Vector3(0, 0, 90))
		Models.add(holder, Models.cyl(0.44, 0.44, 0.16, 6), Models.vivid(cols[i], 0.9, 0.3), Vector3.ZERO, Vector3(0, 0, 90))
	Models.spin(orbit, 14.0)
	return body


## Sunscorch boss: Sand Wurm. Burrows between attacks; towers cannot hit it while it is under the sand.
static func _sand_wurm(rig: Node3D) -> MeshInstance3D:
	var skin := Models.vivid(Color("c8782a"), 0.05, 0.6)
	var belly := Models.vivid(Color("f0c070"), 0.0, 0.7)
	var sand := Models.vivid(Color("e8c880"), 0.0, 0.95)
	var mound := Models.add(rig, Models.cyl(1.0, 1.9, 0.5, 20), sand, Vector3(0, 0.2, 0))
	mound.scale = Vector3(1.0, 1.0, 1.0)
	var body: MeshInstance3D
	# a rearing, curved body made from stacked segments
	for i in 7:
		var t := i / 6.0
		var r := 0.82 - t * 0.2
		var seg := Models.add(rig, Models.sphere(r), skin if i % 2 == 0 else Models.vivid(Color("a85e1c"), 0.0, 0.6), Vector3(0, 0.6 + t * 2.3, -0.5 * sin(t * PI) + 0.0))
		seg.scale = Vector3(1.0, 0.75, 1.0)
		if i == 0:
			body = seg
	var head := Node3D.new()
	head.position = Vector3(0, 3.0, 0.45)
	head.rotation_degrees = Vector3(-30, 0, 0)
	rig.add_child(head)
	Models.add(head, Models.sphere(0.85), skin, Vector3.ZERO)
	Models.add(head, Models.torus(0.45, 0.78), Models.vivid(Color("7a1a1a"), 0.3, 0.5), Vector3(0, 0, 0.55), Vector3(90, 0, 0))
	Models.add(head, Models.cyl(0.4, 0.4, 0.15, 16), Models.vivid(Color("3a0a0a")), Vector3(0, 0, 0.62), Vector3(90, 0, 0))
	for i in 10:
		var a := i * TAU / 10.0
		Models.add(head, Models.cyl(0.0, 0.075, 0.34, 6), Models.vivid(Color("f6efd2")), Vector3(cos(a) * 0.58, sin(a) * 0.58, 0.72), Vector3(90 + 0, 0, 0))
	for s in [-1.0, 1.0]:
		Models.add(head, Models.sphere(0.14), Models.unshaded(Color("ffe03a")), Vector3(0.48 * s, 0.5, 0.3))
		Models.add(head, Models.sphere(0.06), Models.unshaded(Color("20103a")), Vector3(0.48 * s, 0.5, 0.42))
	for i in 5:
		Models.add(rig, Models.cyl(0.0, 0.14, 0.4, 6), belly, Vector3(0, 0.8 + i * 0.5, -0.8 - 0.1 * i), Vector3(-20, 0, 0))
	Models.loop_prop(head, "rotation:x", -0.7, -0.45, 1.1)
	return body


## Whispering Woods boss: Wind Wraith. Floats high; only anti-air towers can hit it until its altitude bar breaks.
static func _wind_wraith(rig: Node3D) -> MeshInstance3D:
	var cloak := Models.vivid(Color("5cc8b0"), 0.2, 0.5)
	var deep := Models.vivid(Color("1f7a78"), 0.1, 0.6)
	var float_root := Node3D.new()
	float_root.position = Vector3(0, 2.2, 0)
	rig.add_child(float_root)
	var body := Models.add(float_root, Models.cyl(0.25, 0.9, 1.5, 16), cloak, Vector3(0, 0.1, 0))
	Models.add(float_root, Models.cyl(0.0, 0.7, 1.0, 12), deep, Vector3(0, -0.9, 0))
	for i in 5:
		var a := i * TAU / 5.0
		Models.add(float_root, Models.cyl(0.0, 0.14, 0.7, 6), deep, Vector3(cos(a) * 0.5, -1.45, sin(a) * 0.5), Vector3(sin(a) * 12, 0, cos(a) * 12))
	var head := Models.add(float_root, Models.sphere(0.6), Models.vivid(Color("d6fff4"), 0.3, 0.4), Vector3(0, 1.05, 0))
	head.scale = Vector3(1.0, 1.05, 0.95)
	Models.add(float_root, Models.cyl(0.55, 0.7, 0.5, 12), deep, Vector3(0, 1.45, -0.05))
	for s in [-1.0, 1.0]:
		Models.add(float_root, Models.sphere(0.12), Models.unshaded(Color("ffffff")), Vector3(0.22 * s, 1.1, 0.5))
		Models.add(float_root, Models.sphere(0.06), Models.unshaded(Color("0a5a58")), Vector3(0.22 * s, 1.1, 0.58))
		var arm := Models.add(float_root, Models.cyl(0.1, 0.16, 1.0, 8), cloak, Vector3(0.8 * s, 0.3, 0.15), Vector3(0, 0, 40 * s))
		Models.add(float_root, Models.sphere(0.2), Models.vivid(Color("d6fff4"), 0.6), Vector3(1.2 * s, -0.1, 0.2))
	var ring := Models.add(float_root, Models.torus(1.45, 1.6), Models.vivid(Color("9ff4e6"), 1.0, 0.3), Vector3(0, 0.2, 0), Vector3(78, 0, 0))
	Models.spin(ring, 3.0, Vector3(0, 0, 1))
	var ring2 := Models.add(float_root, Models.torus(1.05, 1.15), Models.vivid(Color("d6fff4"), 1.0, 0.3), Vector3(0, -0.5, 0), Vector3(78, 0, 0))
	Models.spin(ring2, 4.5, Vector3(0, 0, -1))
	Models.loop_prop(float_root, "position:y", 2.0, 2.35, 1.3)
	return body


## Iron Peaks boss: Iron Colossus. Changes phase at set health marks and enrages at half life.
static func _iron_colossus(rig: Node3D) -> MeshInstance3D:
	var steel := Models.vivid(Color("8d99ae"), 0.0, 0.35, 0.6)
	var dark := Models.vivid(Color("4a5568"), 0.0, 0.45, 0.5)
	var rust := Models.vivid(Color("b0643a"), 0.0, 0.6, 0.3)
	var body := Models.add(rig, Models.box(Vector3(1.7, 1.5, 1.2), 0.3), steel, Vector3(0, 1.55, 0))
	Models.add(rig, Models.box(Vector3(1.15, 0.7, 0.95), 0.3), dark, Vector3(0, 0.55, 0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(0.7, 0.7, 0.7), 0.3), dark, Vector3(0.62 * s, 0.35, 0.0))
		Models.add(rig, Models.sphere(0.55), steel, Vector3(1.15 * s, 2.15, 0.0))
		for k in 3:
			Models.add(rig, Models.cyl(0.0, 0.1, 0.35, 6), steel, Vector3(1.15 * s + (k - 1) * 0.2 * s, 2.7, 0.0))
		Models.add(rig, Models.box(Vector3(0.55, 1.5, 0.55), 0.3), dark, Vector3(1.3 * s, 1.2, 0.1))
		Models.add(rig, Models.box(Vector3(0.85, 0.85, 0.85), 0.3), rust, Vector3(1.38 * s, 0.35, 0.1))
	Models.add(rig, Models.box(Vector3(0.9, 0.75, 0.8), 0.35), steel, Vector3(0, 2.65, 0.02))
	Models.add(rig, Models.box(Vector3(0.7, 0.14, 0.1), 0.2), Models.unshaded(Color("ffb02a")), Vector3(0, 2.7, 0.42))
	Models.add(rig, Models.cyl(0.0, 0.12, 0.5, 6), rust, Vector3(0, 3.2, 0.0))
	var core := Models.add(rig, Models.sphere(0.32), Models.vivid(Color("ffb800"), 2.2, 0.2), Vector3(0, 1.6, 0.62))
	Models.loop_prop(core, "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.2, 0.5)
	Models.add(rig, Models.torus(0.34, 0.48), dark, Vector3(0, 1.6, 0.6), Vector3(90, 0, 0))
	for p in [Vector3(-0.6, 2.0, 0.62), Vector3(0.6, 2.0, 0.62), Vector3(-0.6, 1.1, 0.62), Vector3(0.6, 1.1, 0.62)]:
		Models.add(rig, Models.sphere(0.07), Models.vivid(Color("d8dde8"), 0.0, 0.3, 0.8), p)
	return body
