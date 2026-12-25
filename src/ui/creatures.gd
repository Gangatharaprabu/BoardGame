class_name Creatures
extends RefCounted
## Characters, demons, minions and bosses in an ancient Indian style (Indus Valley and early Vedic, about 3000 BCE):
## terracotta, ochre and indigo, bead necklaces, gold ear-rings, horned crowns, bull and pipal-leaf motifs,
## clay pots and bronze shields. Folk-tale monsters (rakshasa, makara, naga, vetala, yaksha) only, no gods.
## Each build returns {"node": Node3D, "body": MeshInstance3D}. Ground level is y = 0.

const KINDS := ["hero", "rakshasa_water", "rakshasa_fire", "rakshasa_storm",
	"swarmer", "biter", "blocker", "bomber", "healer", "shielder", "flyer",
	"ice_titan", "sand_wurm", "wind_wraith", "iron_colossus"]

const TERRACOTTA := Color("c2622d")
const OCHRE := Color("e0a23a")
const INDIGO := Color("2d3b86")
const BONE := Color("f3e7c9")
const COPPER := Color("b8642c")
const GOLD := Color("f0b830")
const KOHL := Color("1b1020")


static func build(kind: String) -> Dictionary:
	var root := Node3D.new()
	var rig := Node3D.new()
	root.add_child(rig)
	var body: MeshInstance3D
	var shadow_r := 0.6
	match kind:
		"hero": body = _hero(rig); shadow_r = 0.45
		"rakshasa_water": body = _rakshasa(rig, "water"); shadow_r = 1.05
		"rakshasa_fire": body = _rakshasa(rig, "fire"); shadow_r = 1.05
		"rakshasa_storm": body = _rakshasa(rig, "shock"); shadow_r = 1.05
		"swarmer": body = _swarmer(rig); shadow_r = 0.45
		"biter": body = _biter(rig); shadow_r = 0.75
		"blocker": body = _blocker(rig); shadow_r = 0.75
		"bomber": body = _bomber(rig); shadow_r = 0.6
		"healer": body = _healer(rig); shadow_r = 0.6
		"shielder": body = _shielder(rig); shadow_r = 0.65
		"flyer": body = _flyer(rig); shadow_r = 0.5
		"ice_titan": body = _ice_titan(rig); shadow_r = 1.4
		"sand_wurm": body = _sand_naga(rig); shadow_r = 1.4
		"wind_wraith": body = _vetala(rig); shadow_r = 1.0
		"iron_colossus": body = _lohasura(rig); shadow_r = 1.5
	root.add_child(Models.shadow(shadow_r, 0.3))
	return {"node": root, "body": body}


# ---------------------------------------------------------------- shared pieces

static func _m(c: Color, glow := 0.0, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	return Models.vivid(c, glow, rough, metal)


## Kohl-rimmed eyes: white almond, dark pupil, and a dark liner above.
static func _eyes(rig: Node3D, y: float, z: float, spread := 0.17, size := 0.1, col := Color("fff8e8")) -> void:
	for s in [-1.0, 1.0]:
		var eye := Models.add(rig, Models.sphere(size), Models.unshaded(col), Vector3(spread * s, y, z))
		eye.scale = Vector3(1.25, 0.85, 0.6)
		Models.add(rig, Models.sphere(size * 0.45), Models.unshaded(KOHL), Vector3(spread * s, y, z + size * 0.5))
		Models.add(rig, Models.box(Vector3(size * 2.8, size * 0.35, size * 0.5), 0.3), Models.mat(KOHL), Vector3(spread * s, y + size * 0.85, z - size * 0.1), Vector3(0, 0, -12 * s))


static func _brows(rig: Node3D, y: float, z: float, spread := 0.17, w := 0.22) -> void:
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(w, 0.06, 0.06), 0.2), Models.mat(KOHL), Vector3(spread * s, y, z), Vector3(0, 0, 28 * s))


## A string of round beads hanging across the chest.
static func _beads(rig: Node3D, y: float, rx: float, rz: float, col: Color, n := 14, size := 0.04, drop := 0.1) -> void:
	for i in n:
		var t := float(i) / float(n - 1)
		var x := (t - 0.5) * 2.0 * rx
		var sag := sin(t * PI) * drop
		Models.add(rig, Models.sphere(size), _m(col, 0.1, 0.4), Vector3(x, y - sag, rz * cos((t - 0.5) * PI * 0.9)))


static func _kundalas(rig: Node3D, y: float, x: float, r := 0.06) -> void:
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.torus(r * 0.6, r), _m(GOLD, 0.3, 0.3, 0.6), Vector3(x * s, y, 0.0), Vector3(0, 90, 0))
		Models.add(rig, Models.sphere(r * 0.45), _m(GOLD, 0.3, 0.3, 0.6), Vector3(x * s, y - r * 1.4, 0.0))


## Horns curving up and out, like the horned figure on the Indus seals.
static func _horns(rig: Node3D, y: float, x: float, size := 1.0, col := Color("f3e7c9")) -> void:
	for s in [-1.0, 1.0]:
		var base := Node3D.new()
		base.position = Vector3(x * s, y, 0.0)
		rig.add_child(base)
		Models.add(base, Models.cyl(0.07 * size, 0.13 * size, 0.38 * size, 10), _m(col, 0.0, 0.5), Vector3(0.12 * s * size, 0.12 * size, 0), Vector3(0, 0, -62 * s))
		Models.add(base, Models.cyl(0.0, 0.07 * size, 0.42 * size, 10), _m(col, 0.0, 0.5), Vector3(0.38 * s * size, 0.4 * size, 0), Vector3(0, 0, -20 * s))


static func _tusks(rig: Node3D, y: float, z: float, spread := 0.16, size := 1.0) -> void:
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.0, 0.07 * size, 0.32 * size, 8), _m(BONE, 0.0, 0.3), Vector3(spread * s, y + 0.13 * size, z), Vector3(-8, 0, 6 * s))


static func _moustache(rig: Node3D, y: float, z: float, w := 0.3, col := KOHL) -> void:
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(w, 0.07, 0.07), 0.4), Models.mat(col), Vector3(w * 0.5 * s, y, z), Vector3(0, 0, -18 * s))
		Models.add(rig, Models.sphere(0.06), Models.mat(col), Vector3(w * 0.98 * s, y + 0.08, z))


static func _tilak(rig: Node3D, y: float, z: float, r := 0.04, col := Color("d6282e")) -> void:
	Models.add(rig, Models.sphere(r), Models.unshaded(col), Vector3(0, y, z))


# ---------------------------------------------------------------- the hero

## A young warrior: bare chest with bead strings, copper armlets, white dhoti, a top-knot and an indigo shawl.
static func _hero(rig: Node3D) -> MeshInstance3D:
	var skin := _m(Color("c98655"), 0.0, 0.7)
	var dhoti := _m(BONE, 0.0, 0.8)
	var indigo := _m(INDIGO, 0.0, 0.8)
	var wood := _m(Color("7a4a24"), 0.0, 0.8)
	var hair := _m(Color("1f1410"), 0.0, 0.7)
	for x in [-0.12, 0.12]:
		Models.add(rig, Models.cyl(0.07, 0.08, 0.5), skin, Vector3(x, 0.3, 0))
		Models.add(rig, Models.box(Vector3(0.15, 0.05, 0.25)), wood, Vector3(x, 0.04, 0.03))
		Models.add(rig, Models.torus(0.07, 0.09), _m(COPPER, 0.0, 0.4, 0.6), Vector3(x, 0.14, 0))
	# dhoti with a knotted sash
	Models.add(rig, Models.cyl(0.2, 0.34, 0.46, 16), dhoti, Vector3(0, 0.66, 0))
	Models.add(rig, Models.cyl(0.235, 0.235, 0.09, 16), _m(Color("c2622d")), Vector3(0, 0.88, 0))
	Models.add(rig, Models.sphere(0.07), _m(Color("c2622d")), Vector3(0.0, 0.84, 0.23))
	var torso := Models.add(rig, Models.sphere(0.22), skin, Vector3(0, 1.05, 0))
	torso.scale = Vector3(1.0, 1.15, 0.8)
	_beads(rig, 1.2, 0.17, 0.19, Color("d6282e"), 11, 0.03, 0.1)
	_beads(rig, 1.14, 0.2, 0.2, Color("f3e7c9"), 13, 0.03, 0.14)
	_beads(rig, 1.08, 0.22, 0.2, GOLD, 15, 0.028, 0.18)
	# shawl over one shoulder, hangs behind: named "cape" so the existing sway animation still works
	var cape := Models.add(rig, Models.box(Vector3(0.5, 0.75, 0.04)), indigo, Vector3(0, 0.98, -0.25), Vector3(8, 0, 0))
	cape.name = "cape"
	Models.add(rig, Models.box(Vector3(0.14, 0.5, 0.3)), indigo, Vector3(-0.22, 1.2, 0.0), Vector3(0, 0, 18))
	Models.add(rig, Models.cyl(0.055, 0.055, 0.42), skin, Vector3(-0.28, 1.0, 0), Vector3(0, 0, 14))
	Models.add(rig, Models.cyl(0.055, 0.055, 0.42), skin, Vector3(0.28, 1.0, 0.05), Vector3(0, 0, -14))
	for x in [-0.33, 0.33]:
		Models.add(rig, Models.cyl(0.075, 0.075, 0.07), _m(COPPER, 0.1, 0.35, 0.6), Vector3(x, 1.12, 0))
		Models.add(rig, Models.torus(0.05, 0.075), _m(Color("f3e7c9")), Vector3(x * 1.12, 0.84, 0.04), Vector3(0, 0, 14 * -sign(x)))
	var head := Models.add(rig, Models.sphere(0.23), skin, Vector3(0, 1.45, 0))
	var hairc := Models.add(rig, Models.sphere(0.25), hair, Vector3(0, 1.52, -0.03))
	hairc.scale = Vector3(1.0, 0.8, 1.0)
	Models.add(rig, Models.sphere(0.12), hair, Vector3(0, 1.74, -0.04))
	Models.add(rig, Models.torus(0.07, 0.1), _m(Color("d6282e")), Vector3(0, 1.66, -0.04), Vector3(90, 0, 0))
	Models.add(rig, Models.cyl(0.245, 0.245, 0.05, 16), _m(GOLD, 0.2, 0.3, 0.6), Vector3(0, 1.52, 0))
	for x in [-0.085, 0.085]:
		Models.add(rig, Models.sphere(0.035), Models.mat(KOHL), Vector3(x, 1.45, 0.2))
		Models.add(rig, Models.box(Vector3(0.09, 0.015, 0.03), 0.3), Models.mat(KOHL), Vector3(x, 1.495, 0.205))
	_tilak(rig, 1.55, 0.225, 0.028)
	_kundalas(rig, 1.42, 0.225, 0.045)
	# a leaf-bladed spear with a red tassel
	var spear := Node3D.new()
	spear.position = Vector3(0.38, 0.9, 0.08)
	spear.rotation_degrees = Vector3(0, 0, -6)
	rig.add_child(spear)
	Models.add(spear, Models.cyl(0.03, 0.03, 1.9, 8), wood, Vector3(0, 0.25, 0))
	var blade := Models.add(spear, Models.sphere(0.11), _m(COPPER, 0.2, 0.3, 0.6), Vector3(0, 1.38, 0))
	blade.scale = Vector3(0.7, 2.0, 0.4)
	Models.add(spear, Models.cyl(0.0, 0.09, 0.2, 8), _m(Color("d6282e")), Vector3(0, 1.12, 0), Vector3(180, 0, 0))
	Models.loop_prop(rig, "position:y", 0.0, 0.07, 0.6)
	Models.loop_prop(cape, "rotation_degrees:x", 6.0, 16.0, 0.9)
	rig.scale = Vector3.ONE * 0.95
	return head


# ---------------------------------------------------------------- rakshasa demons (the three Meadow bosses)

static func _rakshasa(rig: Node3D, element: String) -> MeshInstance3D:
	var col: Color = Models.ELEMENT_COLORS[element]
	var skin := _m(col.darkened(0.3), 0.15, 0.55)
	var light := _m(col.lightened(0.35), 0.2, 0.5)
	var body := Models.add(rig, Models.sphere(0.95), skin, Vector3(0, 1.0, 0))
	body.scale = Vector3(1.05, 1.0, 0.95)
	# bull-like horns with a fan crest between them, as on the horned seal figure
	_horns(rig, 1.85, 0.5, 1.35, BONE)
	Models.add(rig, Models.cyl(0.0, 0.3, 0.7, 4), _m(GOLD, 0.3, 0.3, 0.6), Vector3(0, 2.2, 0.0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.0, 0.16, 0.5, 4), _m(GOLD, 0.3, 0.3, 0.6), Vector3(0.28 * s, 2.1, 0.0), Vector3(0, 0, -30 * s))
	_eyes(rig, 1.2, 0.8, 0.34, 0.15)
	_brows(rig, 1.48, 0.86, 0.34, 0.34)
	_tusks(rig, 0.62, 0.84, 0.3, 1.7)
	Models.add(rig, Models.box(Vector3(0.7, 0.14, 0.1), 0.3), Models.mat(Color("2a0f1f")), Vector3(0, 0.78, 0.88))
	_moustache(rig, 0.93, 0.9, 0.42)
	_tilak(rig, 1.55, 0.78, 0.07, Color("ffd23f"))
	_kundalas(rig, 1.0, 0.98, 0.14)
	_beads(rig, 0.45, 0.6, 0.7, GOLD, 15, 0.075, 0.2)
	_beads(rig, 0.35, 0.7, 0.75, BONE, 17, 0.06, 0.26)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.14, 0.2, 0.6, 10), skin, Vector3(0.98 * s, 0.85, 0.1), Vector3(0, 0, 55 * s))
		Models.add(rig, Models.torus(0.15, 0.22), _m(COPPER, 0.1, 0.35, 0.6), Vector3(0.78 * s, 1.05, 0.1), Vector3(0, 0, 55 * s))
	if element == "fire":
		for i in 5:
			Models.add(rig, Models.cyl(0.0, 0.2, 0.7 - abs(i - 2) * 0.12, 6), Models.mat(Color("ffb347"), 1.3), Vector3((i - 2) * 0.22, 2.55 - abs(i - 2) * 0.05, -0.25))
	elif element == "shock":
		var ring := Models.add(rig, Models.torus(1.3, 1.4), Models.mat(col, 1.6), Vector3(0, 1.1, 0), Vector3(70, 0, 0))
		Models.spin(ring, 3.0, Vector3(0, 0, 1))
	else:
		Models.add(rig, Models.torus(0.95, 1.05), _m(col.lightened(0.5), 0.5), Vector3(0, 0.12, 0), Vector3(90, 0, 0))
		for i in 3:
			Models.add(rig, Models.torus(0.12 + i * 0.1, 0.16 + i * 0.1), _m(Color("e8fbff"), 0.4), Vector3(0, 0.55, 0.9), Vector3(0, 0, 0))
	Models.loop_prop(rig, "position:y", 0.0, 0.18, 1.1)
	Models.loop_prop(rig, "scale", Vector3.ONE, Vector3(1.04, 0.96, 1.04), 0.8)
	return body


# ---------------------------------------------------------------- minions

## Rakshasa imp: a small terracotta imp with a top-knot, big ears and tiny tusks.
static func _swarmer(rig: Node3D) -> MeshInstance3D:
	var c := _m(Color("a8421f"), 0.1, 0.6)
	var body := Models.add(rig, Models.sphere(0.36), c, Vector3(0, 0.4, 0))
	body.scale = Vector3(1.0, 0.95, 0.95)
	for s in [-1.0, 1.0]:
		var ear := Models.add(rig, Models.sphere(0.13), c, Vector3(0.38 * s, 0.55, 0.0))
		ear.scale = Vector3(0.4, 1.3, 0.9)
		Models.add(rig, Models.cyl(0.05, 0.06, 0.2, 8), c, Vector3(0.14 * s, 0.1, 0.0))
		Models.add(rig, Models.cyl(0.04, 0.06, 0.26, 8), c, Vector3(0.38 * s, 0.32, 0.08), Vector3(0, 0, 50 * s))
	Models.add(rig, Models.sphere(0.12), Models.mat(KOHL), Vector3(0, 0.82, -0.04))
	Models.add(rig, Models.torus(0.07, 0.1), _m(Color("d6282e")), Vector3(0, 0.74, -0.04), Vector3(90, 0, 0))
	_eyes(rig, 0.47, 0.3, 0.13, 0.085)
	_brows(rig, 0.6, 0.31, 0.13, 0.16)
	_tusks(rig, 0.3, 0.33, 0.1, 0.7)
	_beads(rig, 0.28, 0.2, 0.28, GOLD, 9, 0.025, 0.06)
	Models.add(rig, Models.cyl(0.3, 0.34, 0.12, 12), _m(BONE), Vector3(0, 0.2, 0.0))
	Models.loop_prop(rig, "position:y", 0.0, 0.1, 0.5)
	return body


## Makara: a crocodile with a curled snout and a fish tail. Bites one tower until it breaks.
static func _biter(rig: Node3D) -> MeshInstance3D:
	var skin := _m(Color("3f8a5a"), 0.05, 0.5)
	var belly := _m(Color("d8c58a"), 0.0, 0.7)
	var dark := _m(Color("1f4a34"), 0.0, 0.5)
	var body := Models.add(rig, Models.sphere(0.5), skin, Vector3(0, 0.4, -0.1))
	body.scale = Vector3(1.0, 0.7, 1.4)
	for i in 5:
		Models.add(rig, Models.cyl(0.0, 0.07, 0.14, 6), dark, Vector3(0, 0.72 - abs(i - 2) * 0.03, -0.45 + i * 0.22))
	# upper and lower jaw, open, with teeth
	Models.add(rig, Models.box(Vector3(0.42, 0.14, 0.7), 0.4), skin, Vector3(0, 0.56, 0.78), Vector3(8, 0, 0))
	Models.add(rig, Models.box(Vector3(0.38, 0.1, 0.62), 0.4), belly, Vector3(0, 0.22, 0.74), Vector3(-10, 0, 0))
	for s in [-1.0, 1.0]:
		for i in 4:
			Models.add(rig, Models.cyl(0.0, 0.035, 0.14, 6), Models.mat(BONE), Vector3(0.17 * s, 0.46, 0.58 + i * 0.16), Vector3(180, 0, 0))
			Models.add(rig, Models.cyl(0.0, 0.035, 0.12, 6), Models.mat(BONE), Vector3(0.15 * s, 0.32, 0.56 + i * 0.15))
		Models.add(rig, Models.cyl(0.07, 0.09, 0.3, 8), skin, Vector3(0.5 * s, 0.15, 0.3), Vector3(0, 0, 70 * s))
		Models.add(rig, Models.cyl(0.07, 0.09, 0.3, 8), skin, Vector3(0.5 * s, 0.15, -0.5), Vector3(0, 0, 70 * s))
	# curled trunk-like tip on the snout
	Models.add(rig, Models.torus(0.09, 0.16), skin, Vector3(0, 0.66, 1.18), Vector3(0, 90, 0))
	_eyes(rig, 0.72, 0.42, 0.22, 0.08, Color("ffe08a"))
	# fish tail curling up behind
	Models.add(rig, Models.cyl(0.18, 0.05, 0.9, 8), skin, Vector3(0, 0.45, -1.0), Vector3(-70, 0, 0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.0, 0.14, 0.5, 4), _m(Color("e0a23a"), 0.2), Vector3(0.14 * s, 0.95, -1.4), Vector3(-30, 0, 30 * s))
	Models.loop_prop(rig, "rotation:z", -0.03, 0.03, 0.25)
	return body


## Yaksha guardian: a brick-and-stone watchman with a carved bull seal on its chest. Blocks a tile.
static func _blocker(rig: Node3D) -> MeshInstance3D:
	var brick := _m(Color("b8613a"), 0.0, 0.9)
	var stone := _m(Color("8a7d6e"), 0.0, 0.9)
	var body := Models.add(rig, Models.box(Vector3(0.95, 0.85, 0.75), 0.2), brick, Vector3(0, 0.62, 0))
	for r in 3:
		Models.add(rig, Models.box(Vector3(0.97, 0.025, 0.77), 0.2), Models.mat(Color("6a3a22")), Vector3(0, 0.3 + r * 0.25, 0))
	Models.add(rig, Models.box(Vector3(0.62, 0.45, 0.55), 0.2), stone, Vector3(0, 1.2, 0.02))
	var seal := Models.add(rig, Models.box(Vector3(0.4, 0.32, 0.05), 0.2), _m(Color("f0d8a0")), Vector3(0, 0.7, 0.39))
	# a small bull with one horn carved on the seal
	Models.add(rig, Models.box(Vector3(0.2, 0.1, 0.03), 0.3), Models.mat(Color("5a3418")), Vector3(0, 0.68, 0.42))
	Models.add(rig, Models.box(Vector3(0.07, 0.12, 0.03), 0.3), Models.mat(Color("5a3418")), Vector3(0.1, 0.74, 0.42))
	Models.add(rig, Models.cyl(0.0, 0.015, 0.1, 6), Models.mat(Color("5a3418")), Vector3(0.12, 0.84, 0.42), Vector3(0, 0, -15))
	Models.add(rig, Models.cyl(0.04, 0.04, 0.5, 8), _m(Color("e0a23a"), 0.0, 0.4, 0.4), Vector3(0, 1.58, 0), Vector3(0, 0, 0))
	Models.add(rig, Models.box(Vector3(0.52, 0.1, 0.5), 0.3), _m(Color("e0a23a"), 0.1, 0.4, 0.4), Vector3(0, 1.5, 0))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(0.34, 0.85, 0.34), 0.2), stone, Vector3(0.68 * s, 0.7, 0.1))
		Models.add(rig, Models.box(Vector3(0.42, 0.34, 0.42), 0.2), brick, Vector3(0.68 * s, 0.2, 0.1))
		Models.add(rig, Models.box(Vector3(0.3, 0.3, 0.3), 0.2), stone, Vector3(0.28 * s, 0.15, 0.1))
		Models.add(rig, Models.sphere(0.07), Models.unshaded(Color("ffb02a")), Vector3(0.14 * s, 1.24, 0.3))
		Models.add(rig, Models.torus(0.1, 0.16), _m(GOLD, 0.3, 0.3, 0.6), Vector3(0.34 * s, 1.1, 0.0), Vector3(0, 90, 0))
	Models.add(rig, Models.box(Vector3(0.28, 0.06, 0.05), 0.2), Models.unshaded(Color("ffb02a")), Vector3(0, 1.12, 0.3))
	return body


## Clay-pot bomb: a painted terracotta pot with a cloth wick and a kohl-eyed face. Explodes after two rolls.
static func _bomber(rig: Node3D) -> MeshInstance3D:
	var clay := _m(Color("b8552a"), 0.05, 0.8)
	var body := Models.add(rig, Models.sphere(0.5), clay, Vector3(0, 0.52, 0))
	body.scale = Vector3(1.0, 0.95, 1.0)
	Models.add(rig, Models.cyl(0.24, 0.3, 0.2, 14), clay, Vector3(0, 0.98, 0))
	Models.add(rig, Models.torus(0.22, 0.32), _m(Color("9a4220"), 0.0, 0.8), Vector3(0, 1.1, 0))
	# painted bands, black and cream, like Indus pottery
	Models.add(rig, Models.torus(0.46, 0.5), Models.mat(KOHL), Vector3(0, 0.78, 0), Vector3(0, 0, 0))
	Models.add(rig, Models.torus(0.5, 0.53), Models.mat(BONE), Vector3(0, 0.3, 0), Vector3(0, 0, 0))
	for i in 9:
		var a := i * TAU / 9.0
		Models.add(rig, Models.sphere(0.04), Models.mat(BONE), Vector3(cos(a) * 0.42, 0.86, sin(a) * 0.42))
	Models.add(rig, Models.cyl(0.025, 0.025, 0.32, 6), Models.mat(Color("e8d8a8")), Vector3(0.04, 1.3, 0), Vector3(0, 0, -16))
	var spark := Models.add(rig, Models.sphere(0.09), Models.unshaded(Color("ffd23f")), Vector3(0.1, 1.48, 0))
	Models.loop_prop(spark, "scale", Vector3.ONE * 0.6, Vector3.ONE * 1.5, 0.18)
	_eyes(rig, 0.58, 0.43, 0.19, 0.1, Color("fff4d8"))
	_brows(rig, 0.76, 0.46, 0.19, 0.24)
	Models.add(rig, Models.box(Vector3(0.28, 0.07, 0.05), 0.2), Models.unshaded(Color("d6282e")), Vector3(0, 0.38, 0.49))
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.07, 0.09, 0.18, 8), clay, Vector3(0.22 * s, 0.1, 0.1))
	Models.loop_prop(rig, "scale", Vector3.ONE, Vector3(1.08, 0.94, 1.08), 0.28)
	return body


## Lotus healer: a small green sprite sitting in an open lotus. Restores the boss's life every roll.
static func _healer(rig: Node3D) -> MeshInstance3D:
	var petal := _m(Color("f08ab0"), 0.15, 0.5)
	var petal2 := _m(Color("ffc8dc"), 0.15, 0.5)
	for ring in 2:
		var n := 8
		for i in n:
			var a := i * TAU / n + ring * TAU / (n * 2.0)
			var r := 0.3 + ring * 0.12
			var p := Models.add(rig, Models.cyl(0.0, 0.13 - ring * 0.02, 0.62 - ring * 0.1, 6), petal if ring == 0 else petal2, Vector3(cos(a) * r, 0.42 - ring * 0.05, sin(a) * r), Vector3(sin(a) * -38, 0, cos(a) * 38))
			p.scale = Vector3(1.0, 1.0, 0.45)
	var body := Models.add(rig, Models.sphere(0.3), _m(Color("6fb86a"), 0.1, 0.5), Vector3(0, 0.62, 0))
	body.scale = Vector3(1.0, 1.05, 0.95)
	_eyes(rig, 0.66, 0.24, 0.1, 0.065, Color("ffffff"))
	_tilak(rig, 0.8, 0.27, 0.025, Color("d6282e"))
	Models.add(rig, Models.sphere(0.1), Models.mat(KOHL), Vector3(0, 0.95, -0.03))
	Models.add(rig, Models.cyl(0.0, 0.2, 0.2, 10), _m(GOLD, 0.6, 0.3), Vector3(0, 0.38, 0), Vector3(180, 0, 0))
	for i in 3:
		var leaf := Models.add(rig, Models.sphere(0.09), Models.unshaded(Color("7dff9a")), Vector3(0.55 * cos(i * 2.1), 1.3 + 0.1 * i, 0.55 * sin(i * 2.1)))
		leaf.scale = Vector3(1.6, 0.5, 0.9)
		Models.loop_prop(leaf, "position:y", 1.2 + 0.1 * i, 1.5 + 0.1 * i, 0.7 + 0.2 * i)
	var plus := Node3D.new()
	plus.position = Vector3(0, 1.75, 0)
	rig.add_child(plus)
	var g := Models.unshaded(Color("5cff8a"))
	Models.add(plus, Models.box(Vector3(0.14, 0.42, 0.1), 0.3), g)
	Models.add(plus, Models.box(Vector3(0.42, 0.14, 0.1), 0.3), g)
	Models.loop_prop(plus, "position:y", 1.7, 1.9, 0.6)
	Models.spin(plus, 4.0)
	return body


## Asura soldier with a round bronze shield (concentric circles and a pipal leaf). While it lives, the boss takes no damage.
static func _shielder(rig: Node3D) -> MeshInstance3D:
	var c := _m(INDIGO.lightened(0.15), 0.05, 0.55)
	var body := Models.add(rig, Models.sphere(0.45), c, Vector3(0, 0.5, -0.05))
	body.scale = Vector3(1.0, 1.05, 0.95)
	_eyes(rig, 0.72, 0.35, 0.14, 0.08)
	_brows(rig, 0.84, 0.37, 0.14, 0.18)
	# conical bronze helmet with a plume
	Models.add(rig, Models.cyl(0.0, 0.3, 0.34, 14), _m(COPPER, 0.2, 0.3, 0.6), Vector3(0, 1.02, -0.02))
	Models.add(rig, Models.cyl(0.0, 0.05, 0.22, 6), _m(Color("d6282e")), Vector3(0, 1.3, -0.02))
	_tusks(rig, 0.55, 0.4, 0.1, 0.6)
	_beads(rig, 0.28, 0.25, 0.3, GOLD, 9, 0.03, 0.07)
	var shield := Node3D.new()
	shield.position = Vector3(0, 0.38, 0.55)
	rig.add_child(shield)
	Models.add(shield, Models.cyl(0.4, 0.4, 0.1, 24), _m(COPPER, 0.15, 0.3, 0.7), Vector3.ZERO, Vector3(90, 0, 0))
	for r in [0.33, 0.24, 0.15]:
		Models.add(shield, Models.torus(r, r + 0.03), _m(GOLD if r != 0.24 else Color("2d3b86"), 0.3, 0.3, 0.5), Vector3(0, 0, 0.055), Vector3(90, 0, 0))
	var leaf := Models.add(shield, Models.sphere(0.07), _m(Color("2c8f5a")), Vector3(0, 0, 0.08))
	leaf.scale = Vector3(0.8, 1.5, 0.3)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.cyl(0.06, 0.08, 0.22, 8), c, Vector3(0.2 * s, 0.1, 0.0))
	Models.loop_prop(shield, "rotation:y", -0.12, 0.12, 0.9)
	return body


## Shyena: the Vedic hawk. Hovers out of reach; only anti-air towers hit it.
static func _flyer(rig: Node3D) -> MeshInstance3D:
	var c := _m(Color("a8682a"), 0.05, 0.6)
	var dark := _m(Color("3a2210"), 0.0, 0.6)
	var cream := _m(Color("f0d8a0"), 0.0, 0.7)
	var hover := Node3D.new()
	hover.position = Vector3(0, 1.1, 0)
	rig.add_child(hover)
	var body := Models.add(hover, Models.sphere(0.36), c, Vector3.ZERO)
	body.scale = Vector3(0.9, 0.9, 1.35)
	Models.add(hover, Models.sphere(0.24), cream, Vector3(0, 0.0, 0.2)).scale = Vector3(0.9, 0.8, 1.0)
	Models.add(hover, Models.sphere(0.2), c, Vector3(0, 0.26, 0.45))
	# hooked beak
	Models.add(hover, Models.cyl(0.0, 0.1, 0.3, 8), _m(GOLD, 0.2, 0.4), Vector3(0, 0.22, 0.7), Vector3(-90, 0, 0))
	Models.add(hover, Models.cyl(0.0, 0.05, 0.12, 8), _m(GOLD, 0.2, 0.4), Vector3(0, 0.12, 0.8), Vector3(-160, 0, 0))
	_eyes(hover, 0.34, 0.58, 0.12, 0.07, Color("ffe08a"))
	_brows(hover, 0.43, 0.6, 0.12, 0.14)
	for i in 4:
		Models.add(hover, Models.box(Vector3(0.1, 0.03, 0.5), 0.3), dark if i % 2 == 0 else c, Vector3((i - 1.5) * 0.1, -0.02, -0.75), Vector3(0, (i - 1.5) * 8, 0))
	Models.add(hover, Models.torus(0.12, 0.17), _m(GOLD, 0.2, 0.3, 0.6), Vector3(0, 0.05, 0.1), Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(0.2 * s, 0.15, 0.0)
		hover.add_child(wing)
		for i in 5:
			Models.add(wing, Models.box(Vector3(0.62 - i * 0.04, 0.04, 0.14), 0.4), c if i % 2 == 0 else dark, Vector3((0.34 + i * 0.12) * s, 0.0, -0.22 + i * 0.1), Vector3(0, -12 * s, 0))
		Models.loop_prop(wing, "rotation:z", 0.1 * s, 0.7 * s, 0.12)
	Models.loop_prop(hover, "position:y", 1.0, 1.25, 0.7)
	return body


# ---------------------------------------------------------------- bosses

## Frostpeak: Hima Rakshasa, a snow demon in a white fur mantle. Three floating mandala discs are its armour plates.
static func _ice_titan(rig: Node3D) -> MeshInstance3D:
	var ice := _m(Color("8fd0f0"), 0.2, 0.3, 0.1)
	var deep := _m(Color("3f84c8"), 0.1, 0.4)
	var white := _m(Color("f2f8ff"), 0.0, 0.9)
	var body := Models.add(rig, Models.box(Vector3(1.5, 1.5, 1.1), 0.4), ice, Vector3(0, 1.25, 0))
	Models.add(rig, Models.box(Vector3(1.1, 0.9, 0.9), 0.3), deep, Vector3(0, 0.45, 0))
	# fur mantle round the shoulders
	for i in 9:
		var a := -PI * 0.5 + i * PI / 8.0
		Models.add(rig, Models.sphere(0.34), white, Vector3(sin(a) * 1.0, 1.95 + cos(a) * 0.05, cos(a) * 0.35)).scale = Vector3(1.0, 0.8, 1.0)
	var head := Models.add(rig, Models.sphere(0.58), ice.duplicate(), Vector3(0, 2.4, 0.05))
	_horns(rig, 2.6, 0.42, 1.2, white.albedo_color)
	_eyes(rig, 2.45, 0.5, 0.24, 0.11, Color("ffffff"))
	_brows(rig, 2.7, 0.55, 0.24, 0.26)
	_tusks(rig, 2.05, 0.5, 0.2, 1.3)
	_moustache(rig, 2.22, 0.56, 0.3, Color("dff0ff"))
	_tilak(rig, 2.65, 0.55, 0.06, Color("66c8ff"))
	_kundalas(rig, 2.3, 0.6, 0.11)
	_beads(rig, 1.75, 0.55, 0.62, Color("dff0ff"), 13, 0.07, 0.2)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.box(Vector3(0.55, 1.2, 0.55), 0.3), deep, Vector3(1.05 * s, 1.0, 0.1))
		Models.add(rig, Models.box(Vector3(0.72, 0.6, 0.72), 0.3), ice, Vector3(1.1 * s, 0.35, 0.1))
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
		Models.add(holder, Models.cyl(0.6, 0.6, 0.12, 20), _m(Color("cfd9e8"), 0.0, 0.3, 0.6), Vector3.ZERO, Vector3(0, 0, 90))
		Models.add(holder, Models.cyl(0.42, 0.42, 0.14, 20), _m(cols[i], 0.9, 0.3), Vector3.ZERO, Vector3(0, 0, 90))
		for r in [0.5, 0.3]:
			Models.add(holder, Models.torus(r, r + 0.04), _m(GOLD, 0.4, 0.3, 0.6), Vector3(0.09, 0, 0), Vector3(0, 0, 90))
		Models.add(holder, Models.sphere(0.1), _m(GOLD, 0.5, 0.3, 0.6), Vector3(0.1, 0, 0))
	Models.spin(orbit, 14.0)
	return head


## Sunscorch: the Sand Naga, a giant cobra rising out of the dune, hood spread with a sun-disc mark.
static func _sand_naga(rig: Node3D) -> MeshInstance3D:
	var skin := _m(Color("c8862a"), 0.05, 0.6)
	var band := _m(Color("7a3a14"), 0.0, 0.6)
	var belly := _m(Color("f0d890"), 0.0, 0.7)
	var sand := _m(Color("e8c880"), 0.0, 0.95)
	Models.add(rig, Models.cyl(1.0, 1.9, 0.5, 20), sand, Vector3(0, 0.2, 0))
	var body: MeshInstance3D
	for i in 7:
		var t := i / 6.0
		var r := 0.62 - t * 0.12
		var seg := Models.add(rig, Models.sphere(r), skin if i % 2 == 0 else band, Vector3(0, 0.6 + t * 2.0, -0.35 * sin(t * PI)))
		seg.scale = Vector3(1.0, 0.8, 1.0)
		if i == 0:
			body = seg
	Models.add(rig, Models.box(Vector3(0.5, 2.0, 0.08), 0.5), belly, Vector3(0, 1.6, 0.46), Vector3(8, 0, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 2.95, 0.15)
	rig.add_child(head)
	# spread hood, tilted forward, with two sun-disc marks
	var hood := Models.add(head, Models.sphere(1.05), skin, Vector3(0, 0.1, -0.2))
	hood.scale = Vector3(1.0, 1.0, 0.28)
	Models.add(head, Models.torus(0.96, 1.05), band, Vector3(0, 0.1, -0.1), Vector3(90, 0, 0)).scale = Vector3(1.0, 1.0, 0.3)
	for s in [-1.0, 1.0]:
		Models.add(head, Models.cyl(0.24, 0.24, 0.04, 20), _m(Color("f6e6b0"), 0.3), Vector3(0.38 * s, 0.3, 0.0), Vector3(90, 0, 0))
		Models.add(head, Models.cyl(0.12, 0.12, 0.05, 20), Models.mat(KOHL), Vector3(0.38 * s, 0.3, 0.015), Vector3(90, 0, 0))
	Models.add(head, Models.sphere(0.42), skin, Vector3(0, -0.15, 0.3)).scale = Vector3(1.0, 0.8, 1.15)
	Models.add(head, Models.box(Vector3(0.5, 0.08, 0.4), 0.4), Models.mat(Color("3a0a0a")), Vector3(0, -0.34, 0.5))
	for s in [-1.0, 1.0]:
		Models.add(head, Models.cyl(0.0, 0.06, 0.34, 6), Models.mat(BONE), Vector3(0.14 * s, -0.46, 0.55), Vector3(180, 0, 0))
		Models.add(head, Models.sphere(0.1), Models.unshaded(Color("ffe03a")), Vector3(0.22 * s, -0.05, 0.62))
		Models.add(head, Models.sphere(0.045), Models.unshaded(KOHL), Vector3(0.22 * s, -0.05, 0.7))
	Models.add(head, Models.box(Vector3(0.05, 0.03, 0.3), 0.3), Models.unshaded(Color("d6282e")), Vector3(0, -0.4, 0.8))
	_tilak(head, 0.12, 0.62, 0.05, Color("ffd23f"))
	Models.loop_prop(head, "rotation:x", -0.2, 0.08, 1.1)
	return body


## Whispering Woods: the Vetala, a folk-tale spirit that floats cross-legged in the air, with a flame in one hand.
static func _vetala(rig: Node3D) -> MeshInstance3D:
	var skin := _m(Color("5aa89a"), 0.2, 0.5)
	var ash := _m(Color("d6fff4"), 0.3, 0.5)
	var cloth := _m(Color("e07a2a"), 0.1, 0.7)
	var hair := _m(Color("1a2a2a"), 0.0, 0.8)
	var f := Node3D.new()
	f.position = Vector3(0, 2.2, 0)
	rig.add_child(f)
	# cross-legged seat
	var body := Models.add(f, Models.sphere(0.55), skin, Vector3(0, 0.15, 0))
	body.scale = Vector3(1.0, 0.85, 0.9)
	Models.add(f, Models.cyl(0.55, 0.75, 0.45, 16), cloth, Vector3(0, -0.2, 0))
	for s in [-1.0, 1.0]:
		var leg := Models.add(f, Models.sphere(0.24), skin, Vector3(0.55 * s, -0.4, 0.25))
		leg.scale = Vector3(1.6, 0.6, 1.0)
	var chest := Models.add(f, Models.sphere(0.46), skin, Vector3(0, 0.75, 0))
	chest.scale = Vector3(1.0, 1.1, 0.8)
	# ash stripes on the chest
	for i in 3:
		Models.add(f, Models.box(Vector3(0.5, 0.04, 0.04), 0.3), ash, Vector3(0, 0.62 + i * 0.1, 0.36))
	_beads(f, 1.0, 0.32, 0.38, Color("ff9a2a"), 15, 0.07, 0.25)
	_beads(f, 0.9, 0.38, 0.42, BONE, 15, 0.055, 0.3)
	var head := Models.add(f, Models.sphere(0.4), skin, Vector3(0, 1.38, 0))
	# matted hair swirling up like wind
	for i in 7:
		var a := i * TAU / 7.0
		Models.add(f, Models.cyl(0.04, 0.12, 0.7, 6), hair, Vector3(cos(a) * 0.3, 1.85, sin(a) * 0.3), Vector3(sin(a) * 28, 0, -cos(a) * 28))
	Models.add(f, Models.sphere(0.25), hair, Vector3(0, 1.95, 0))
	_eyes(f, 1.42, 0.34, 0.15, 0.085, Color("d6fff4"))
	_brows(f, 1.56, 0.36, 0.15, 0.18)
	_tilak(f, 1.62, 0.37, 0.045, Color("ff9a2a"))
	_kundalas(f, 1.3, 0.4, 0.1)
	Models.add(f, Models.torus(0.4, 0.46), _m(Color("ff9a2a"), 0.4, 0.5), Vector3(0, 1.1, 0), Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		Models.add(f, Models.cyl(0.1, 0.14, 0.8, 8), skin, Vector3(0.65 * s, 0.6, 0.15), Vector3(0, 0, -40 * s))
		Models.add(f, Models.torus(0.12, 0.18), _m(COPPER, 0.1, 0.4, 0.6), Vector3(0.82 * s, 0.35, 0.2), Vector3(0, 0, -40 * s))
	# a little flame hovering over the right palm
	var flame := Models.add(f, Models.cyl(0.0, 0.16, 0.42, 8), Models.unshaded(Color("ffb347")), Vector3(-1.0, 0.7, 0.3))
	Models.loop_prop(flame, "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.25, 0.2)
	var ring := Models.add(f, Models.torus(1.5, 1.65), _m(Color("9ff4e6"), 1.0, 0.3), Vector3(0, 0.3, 0), Vector3(78, 0, 0))
	Models.spin(ring, 3.0, Vector3(0, 0, 1))
	var ring2 := Models.add(f, Models.torus(1.1, 1.2), _m(Color("d6fff4"), 1.0, 0.3), Vector3(0, -0.5, 0), Vector3(78, 0, 0))
	Models.spin(ring2, 4.5, Vector3(0, 0, -1))
	Models.loop_prop(f, "position:y", 2.0, 2.35, 1.3)
	return head


## Iron Peaks: Lohasura, a bronze giant with a horned crown, big ear-rings and a mace. Changes phase and enrages.
static func _lohasura(rig: Node3D) -> MeshInstance3D:
	var bronze := _m(Color("b8742e"), 0.1, 0.35, 0.6)
	var dark := _m(Color("5a3a20"), 0.0, 0.5, 0.4)
	var gold := _m(GOLD, 0.3, 0.3, 0.7)
	var body := Models.add(rig, Models.sphere(1.0), bronze, Vector3(0, 1.5, 0))
	body.scale = Vector3(1.15, 1.0, 0.9)
	Models.add(rig, Models.cyl(0.85, 1.0, 0.7, 20), dark, Vector3(0, 0.55, 0))
	Models.add(rig, Models.torus(0.9, 1.0), gold, Vector3(0, 0.95, 0), Vector3(0, 0, 0))
	Models.add(rig, Models.box(Vector3(0.35, 0.35, 0.1), 0.3), gold, Vector3(0, 0.95, 0.95))
	var core := Models.add(rig, Models.sphere(0.28), _m(Color("ff9a1a"), 2.4, 0.2), Vector3(0, 1.55, 0.78))
	Models.loop_prop(core, "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.2, 0.5)
	Models.add(rig, Models.torus(0.3, 0.42), gold, Vector3(0, 1.55, 0.76), Vector3(90, 0, 0))
	_beads(rig, 1.95, 0.75, 0.8, GOLD, 17, 0.09, 0.3)
	_beads(rig, 1.8, 0.85, 0.85, Color("d6282e"), 19, 0.07, 0.36)
	var head := Models.add(rig, Models.sphere(0.62), bronze, Vector3(0, 2.75, 0.05))
	Models.add(rig, Models.cyl(0.55, 0.62, 0.35, 14), gold, Vector3(0, 3.18, 0.0))
	_horns(rig, 3.25, 0.5, 1.5, BONE)
	Models.add(rig, Models.cyl(0.0, 0.3, 0.6, 4), gold, Vector3(0, 3.7, 0.0))
	_eyes(rig, 2.82, 0.52, 0.26, 0.12, Color("fff4d0"))
	_brows(rig, 3.03, 0.58, 0.26, 0.3)
	_tusks(rig, 2.38, 0.52, 0.22, 1.4)
	_moustache(rig, 2.58, 0.6, 0.36)
	_tilak(rig, 3.0, 0.6, 0.07, Color("d6282e"))
	_kundalas(rig, 2.65, 0.66, 0.2)
	for s in [-1.0, 1.0]:
		Models.add(rig, Models.sphere(0.5), bronze, Vector3(1.35 * s, 2.15, 0.0))
		for k in 3:
			Models.add(rig, Models.cyl(0.0, 0.1, 0.3, 6), gold, Vector3(1.35 * s + (k - 1) * 0.2 * s, 2.65, 0.0))
		Models.add(rig, Models.cyl(0.26, 0.3, 1.3, 10), dark, Vector3(1.55 * s, 1.3, 0.1), Vector3(0, 0, 8 * s))
		Models.add(rig, Models.torus(0.27, 0.38), gold, Vector3(1.55 * s, 1.1, 0.1), Vector3(0, 0, 8 * s))
		Models.add(rig, Models.box(Vector3(0.5, 0.6, 0.5), 0.3), bronze, Vector3(0.55 * s, 0.1, 0.0))
	# the mace (gada) in his right hand
	var mace := Node3D.new()
	mace.position = Vector3(1.75, 0.9, 0.35)
	rig.add_child(mace)
	Models.add(mace, Models.cyl(0.08, 0.08, 1.6, 8), dark, Vector3(0, 0.6, 0))
	Models.add(mace, Models.sphere(0.4), bronze, Vector3(0, 1.55, 0))
	for i in 6:
		var a := i * TAU / 6.0
		Models.add(mace, Models.cyl(0.0, 0.07, 0.22, 6), gold, Vector3(cos(a) * 0.4, 1.55, sin(a) * 0.4), Vector3(sin(a) * 90, 0, -cos(a) * 90))
	return head
