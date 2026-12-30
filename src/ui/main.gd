extends Node3D
## The playable board: an isometric 3D island with procedural 3D objects and a sandstone UI.
## All rules live in GameEngine; this file only draws state and plays back its events.

const TILE := 1.7
## The scene is dark greyish green: the board is the same hue, one shade lighter than the background.
const BG_COLOR := Color("2e3331")
const BOARD_COLOR := Color("454e49")
const ELEMENT_COLORS := {
	"water": Color("1f6bff"), "air": Color("14c4bb"),
	"shock": Color("ffb800"), "fire": Color("ff4a12"),
}
const SLOT_NAMES := {"helmet": "Headgear", "armor": "Jacket", "bracelet": "Gloves", "anklet": "Shoes"}
const DICE_REST := Vector3(0.9, 0.45, 2.6)
const CAM_DIR := Vector3(1, 1.15, 1)  # the camera sits up and to the front-right: classic isometric
const BOARD_LIFT := 1.0               # world units the board is nudged up the screen
const VIEW_WIDTH := 12.0              # world units visible across the screen
const ENEMY_LEASH := 3.0              # how far the camera focus may drift from the enemies

var anim_speed := 1.0  # tests set this high to skip waiting

var engine: GameEngine
var data: Dictionary
var engine_multiplier_tiles: Array = []
var carry := {}
var level_carry := {}
var last_carry := {}
var cleared := {}
var level_index := 0   # node number inside its region, 0 to 3
var level_id := "level_01"
var busy := false
var panel := "board"

var pads := {}          # tile -> {area, base, price, lock, weapon, badge, badge_text}
var hazard_nodes := {}  # tile -> Node3D
var x2_tiles := {}  # 2X tile -> {"block", "top", "label", "cross", "col_block", "col_top", "off"}
var enemy_nodes := []   # [{"node": Node3D, "mesh": MeshInstance3D}]
var minion_nodes := {}  # uid -> {node, mesh, kind, tag, tile, pad}
var _summoned := false  # the demon already did its summoning pose this roll
var _callouts := {}     # minion kinds already announced during this roll
var hero_fire: CPUParticles3D
var hero_ice: Node3D
var twox_glow: Node3D
var twox_chip: Control
var boost_strip: HFlowContainer  # the boosts that are on, as small chips under the status pills
var gift_icon: GiftIcon  # the gift button under the hero portrait, with a red count
var auto_boost := false  # tests and diagnostics: take the first card without showing the popup
var charge_marks := {}  # tile -> Node3D, the warning ring of a boss's charged strike
var scroll_node: Node3D
const CHEST_DIM := preload("res://src/ui/chest_dim.tres")
var chests := {}        # tile -> chest node, beside the path like the tower pads
var card_node: Node3D
var card_node_tower := ""
var hero: Node3D
var hero_body: MeshInstance3D
var dice: Node3D
var rig: Node3D
var cam: Camera3D
var vfx: Vfx
var wfx: WeaponFx
var hazard_fx: HazardFx
var tfx: TowerFx
var hero_ghost: ProgressBar
var enemy_ghost: ProgressBar
var hero_status: Control
var enemy_status: Control
var unlock_hint: Node3D
var weak_tag: Node3D
var hint_tile := -1
var hint_tween: Tween
# camera pan and zoom
const ZOOM_MAX := 1.25
const PAN_LIMIT := 4.5
var zoom := 1.0
var pan := 0.0                 # sideways offset in world units along the screen's horizontal axis
var pan_drag := false
var pan_moved := 0.0
var pending_pad := -1
var touches := {}
var pinch_start := 0.0
var pinch_zoom := 1.0
var last_fire := {"element": "", "double": false, "weapon": ""}

var gold_label: Label
var _burst_active := false
var gold_hold := -1  # while coins fly to the top bar the bar keeps showing the number from before they land
var scroll_label: Label
var dust_label: Label
var node_label: Label
var rolls_label: Label  # rolls left, shown under the roll button
var rolls_bar: ProgressBar
var hero_bar: ProgressBar
var hero_bar_label: Label
var enemy_bar: ProgressBar
var enemy_bar_label: Label
var log_label: Label
var banner: Label
var roll_button: Button
var reroll_button: Button
var reroll_pressed := false
var dice_done := false
var rolls_pill: PanelContainer
var roll_icon: UiKit.Icon
var hero_nav: Button
var towers_nav: Button
var map_nav: Button
var shop_nav: Button
var hero_screen: HeroScreen
var tower_screen: TowerScreen
var map_screen: MapScreen
var profile: PlayerProfile
var world: Dictionary
var top_bars: Array = []
var shop: Shop
var ui_root: Control
var shop_screen: ShopScreen
var profile_screen: ProfileScreen
var toast_label: Label
var toast_tween: Tween
var end_panel: PanelContainer
var end_label: Label
var end_button: Button
var end_map_button: Button
var end_sub: Label
var end_rows: VBoxContainer
var end_progress: Label
var end_segments: HBoxContainer
var end_busy := false
var dbg_label: Label
var dbg_lines: Array = []
var dbg_event := ""  # the event being played back, for hang diagnosis
var _in_playback := false
var end_scroll: ScrollContainer
var end_dim: ColorRect
var end_banner: PanelContainer
var end_badge: TextureRect
var finale_spot := Vector3.ZERO
var finale_parts: Array = []
var end_reward_rows: Array = []


func _ready() -> void:
	if OS.has_feature("figures"):
		add_child(load("res://src/ui/figure_viewer.gd").new())
		return
	if OS.has_feature("viewer"):
		# an export built for the tower look viewer (custom feature tag "viewer"): show only the viewer
		add_child(load("res://src/ui/tower_viewer.gd").new())
		return
	data = GameEngine.load_data()
	engine_multiplier_tiles = (data.board.multiplierTiles as Array).map(func(t): return int(t))
	world = JSON.parse_string(FileAccess.open("res://data/world.json", FileAccess.READ).get_as_text())
	profile = PlayerProfile.new(world)
	vfx = Vfx.new(self)
	wfx = WeaponFx.new(self, vfx)
	hazard_fx = HazardFx.new(self, vfx)
	tfx = TowerFx.new(self, vfx, wfx, JSON.parse_string(FileAccess.open("res://data/vfx.json", FileAccess.READ).get_as_text()))
	_build_world()
	_build_ui()
	_start_level("level_01", {})
	if OS.has_feature("web"):
		var mode := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('autokill') || ''"))
		if mode.begins_with("shot:"):
			_shot_setup(mode.substr(5))
		elif mode == "3":
			_autowins()
		elif mode == "2":
			_autoplay()
		elif mode != "":
			_autokill()


# ------------------------------------------------------------------ layout helpers

func grid_of(i: int) -> Vector2:
	if i <= 5:
		return Vector2(0, 5 - i)
	if i <= 10:
		return Vector2(i - 5, 0)
	if i <= 15:
		return Vector2(5, i - 10)
	return Vector2(5 - (i - 15), 5)


func tile_pos(i: int) -> Vector3:
	var g := grid_of(i)
	return Vector3((g.x - 2.5) * TILE, 0.0, (g.y - 2.5) * TILE)


func outward(i: int) -> Vector3:
	if i >= 1 and i <= 4:
		return Vector3(-1, 0, 0)
	if i >= 6 and i <= 9:
		return Vector3(0, 0, -1)
	if i >= 11 and i <= 14:
		return Vector3(1, 0, 0)
	return Vector3(0, 0, 1)


func hero_chest() -> Vector3:
	return hero.position + Vector3(0, 1.0, 0)


func _material(c: Color, emissive := false) -> StandardMaterial3D:
	return Models.mat(c, 0.6 if emissive else 0.0)


# ---- tiny icon toolkit: everything the board says is shape and colour, not words

func _gem(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Models.unshaded(color)
	m.position = pos
	m.rotation_degrees = rot
	parent.add_child(m)
	return m


func _ball(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	return sm


## Fade every unshaded part of an icon group (and its numbers) to the given alpha.
func _fade(n: Node, a: float) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).material_override as StandardMaterial3D
			if m != null:
				# only blend while fading: blended parts can draw in the wrong order at full strength
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.99 else BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = a
		elif c is Label3D:
			(c as Label3D).modulate.a = a
			(c as Label3D).outline_modulate.a = a
		_fade(c, a)


func _face_cam(n: Node3D) -> void:
	if n != null and n.is_inside_tree():
		n.global_transform.basis = cam.global_transform.basis


## Role of a tower as a small badge: striker one bar, sweeper a fan, sniper a crosshair, breaker a block. A chevron marks anti-air.
func _role_icon(role: String, aa: bool) -> Node3D:
	var n := Node3D.new()
	_gem(n, Models.cyl(0.3, 0.3, 0.04, 20), Color("2a2418"), Vector3.ZERO, Vector3(90, 0, 0))
	match role:
		"sweeper":
			for k in 3:
				_gem(n, Models.box(Vector3(0.09, 0.3, 0.05)), Color("ffb347"), Vector3((k - 1) * 0.15, 0, 0.04), Vector3(0, 0, (k - 1) * -25))
		"sniper":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.1
			tm.outer_radius = 0.15
			_gem(n, tm, Color("6fd0ff"), Vector3(0, 0, 0.04), Vector3(90, 0, 0))
			_gem(n, _ball(0.04), Color("6fd0ff"), Vector3(0, 0, 0.05))
		"breaker":
			_gem(n, Models.box(Vector3(0.26, 0.26, 0.06)), Color("c28bff"), Vector3(0, 0, 0.04), Vector3(0, 0, 45))
		_:
			_gem(n, Models.box(Vector3(0.12, 0.42, 0.05)), Color("ff5a4a"), Vector3(0, 0, 0.04))
	if aa:
		var pr := PrismMesh.new()
		pr.size = Vector3(0.22, 0.2, 0.04)
		_gem(n, pr, Color("ffffff"), Vector3(0.32, 0.3, 0.05))
	return n


## A row of small balls: `have` lit out of `total`.
func _pips(parent: Node3D, have: int, total: int, on: Color, off := Color("3a3a3a"), r := 0.09, gap := 0.26) -> void:
	for c in parent.get_children():
		c.queue_free()
	for k in total:
		_gem(parent, _ball(r), on if k < have else off, Vector3((float(k) - float(total - 1) / 2.0) * gap, 0, 0))


func _hazard_glyph(kind: String, col: Color) -> Node3D:
	var n := Node3D.new()
	match kind:
		"freeze":
			for k in 3:
				_gem(n, Models.box(Vector3(0.5, 0.07, 0.07)), Color("e4f6ff"), Vector3.ZERO, Vector3(0, 0, k * 60))
		"scorch":
			_gem(n, Models.cyl(0.0, 0.2, 0.5, 6), Color("ff8a2a"))
			_gem(n, Models.cyl(0.0, 0.1, 0.3, 6), Color("ffe066"), Vector3(0, -0.05, 0.02))
		"poison":
			for k in 3:
				_gem(n, _ball(0.12 - 0.02 * k), Color("8fd04a"), Vector3((k - 1) * 0.2, 0.1 * (k % 2), 0))
		"rust":
			_gem(n, Models.box(Vector3(0.3, 0.3, 0.1)), Color("b8703a"), Vector3.ZERO, Vector3(0, 0, 45))
		"weaken":
			var pr := PrismMesh.new()
			pr.size = Vector3(0.4, 0.4, 0.06)
			_gem(n, pr, Color("b88aff"), Vector3.ZERO, Vector3(0, 0, 180))
		_:
			_gem(n, Models.cyl(0.0, 0.18, 0.5, 4), col.lightened(0.3), Vector3.ZERO, Vector3(180, 0, 0))
	return n


## The raised, glowing shape that stands on a hazard splat: bubbles, ice crystals, flames, a weaken badge.
## Returns null for kinds that keep the flat floating symbol. Moving parts animate on their own tweens.
func _hazard_raised(kind: String, col: Color) -> Node3D:
	var n := Node3D.new()
	var lit := col.lightened(0.35)
	match kind:
		"poison":
			for k in 4:
				var b := _gem(n, _ball(0.2 - 0.03 * k), lit, Vector3((k - 1.5) * 0.27, 0.2 + 0.1 * k, (k % 2) * 0.2 - 0.1))
				var tw := b.create_tween().set_loops()
				tw.tween_property(b, "position:y", b.position.y + 0.38, (0.9 + 0.2 * k) / anim_speed).set_trans(Tween.TRANS_SINE)
				tw.tween_property(b, "position:y", b.position.y, (0.9 + 0.2 * k) / anim_speed).set_trans(Tween.TRANS_SINE)
		"freeze":
			for k in 4:
				var h := 0.9 - 0.15 * k
				var c := _gem(n, Models.cyl(0.0, 0.17, h, 5), Color("c6f3ff").lerp(lit, 0.25), Vector3((k - 1.5) * 0.3, h / 2.0, (k % 2) * 0.25 - 0.12), Vector3(0, k * 30, (k - 1.5) * 8))
				var sm := c.material_override as StandardMaterial3D
				sm.albedo_color.a = 0.88
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"scorch":
			for k in 3:
				var h := 0.95 - 0.22 * k
				var f := _gem(n, Models.cyl(0.0, 0.24 - 0.04 * k, h, 6), Color("ff6a1a").lerp(Color("ffe36b"), 0.35 * k), Vector3((k - 1) * 0.34, h / 2.0, (k % 2) * 0.12))
				var tw := f.create_tween().set_loops()
				tw.tween_property(f, "scale", Vector3(1.15, 1.2, 1.15), (0.22 + 0.06 * k) / anim_speed)
				tw.tween_property(f, "scale", Vector3(0.9, 0.85, 0.9), (0.2 + 0.05 * k) / anim_speed)
		_:
			return null
	return n


func _label3d(text: String, size := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 12
	return l


func _flat_label(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.05, 0.0, 0.9)
	l.rotation_degrees = Vector3(-90, 90, 0)  # reads along -Z, rising to the right on screen
	return l


# ------------------------------------------------------------------ world

func _build_world() -> void:
	rig = Node3D.new()
	add_child(rig)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = VIEW_WIDTH
	cam.near = 0.5
	cam.far = 120.0
	rig.add_child(cam)
	cam.position = CAM_DIR.normalized() * 40.0
	cam.look_at_from_position(cam.position, Vector3.ZERO, Vector3.UP)
	cam.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1d6")
	e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	_build_island()
	_build_sky()

	hero = _make_hero()
	dice = Models.die()
	dice.position = DICE_REST
	add_child(dice)


func _make_hero() -> Node3D:
	var h := Models.hero()
	hero_body = h.body
	add_child(h.node)
	return h.node


func _build_island() -> void:
	var half := 7.3
	# earth and stone under the grass, like a floating island
	var earth := Models.add(self, Models.box(Vector3(half * 2 - 0.6, 1.1, half * 2 - 0.6)), Models.mat(BOARD_COLOR.darkened(0.35)), Vector3(0, -1.2, 0))
	earth.name = "earth"
	Models.add(self, Models.box(Vector3(half * 2 - 2.0, 0.9, half * 2 - 2.0)), Models.mat(BOARD_COLOR.darkened(0.5)), Vector3(0, -2.0, 0))
	Models.add(self, Models.box(Vector3(half * 2, 0.6, half * 2)), Models.mat(BOARD_COLOR), Vector3(0, -0.45, 0))
	# the sand road under the ring, and a lawn inside it
	Models.add(self, Models.box(Vector3(5 * TILE + TILE * 1.25, 0.06, 5 * TILE + TILE * 1.25)), Models.mat(BOARD_COLOR.lightened(0.1)), Vector3(0, -0.13, 0))
	Models.add(self, Models.box(Vector3(5 * TILE - TILE * 0.8, 0.07, 5 * TILE - TILE * 0.8)), Models.mat(BOARD_COLOR), Vector3(0, -0.12, 0))
	# the central sand is a patchy, irregular area made of overlapping blobs, not a perfect circle
	var arena := Node3D.new()
	arena.name = "arena"
	arena.position = Vector3(0, -0.09, 0)
	add_child(arena)
	_build_platforms()

	for i in GameEngine.RING:
		var kind := GameEngine.tile_kind(i)
		var col := Color("55585f")
		if kind == "start":
			col = Color("1f5a46")
		elif kind == "mini_game":
			col = Color("43306a")
		elif engine_multiplier_tiles.has(i):
			col = Color("ff2d95")
		var t := Models.tile_block(self, TILE * 0.975, col, tile_pos(i) + Vector3(0, -0.07, 0))
		t.name = "tile%d" % i
		if kind == "step" and engine_multiplier_tiles.has(i):
			var x2 := _flat_label("2X", 100, Color("0e0e12"))
			x2.position = tile_pos(i) + Vector3(0, 0.12, 0)
			add_child(x2)
			_register_2x_tile(i, t, x2)
		elif kind == "step":
			var emblem := MeshInstance3D.new()
			var quad := PlaneMesh.new()
			quad.size = Vector2(1.22, 1.22)
			emblem.mesh = quad
			emblem.material_override = _emblem_material()
			emblem.position = tile_pos(i) + Vector3(0, 0.115, 0)
			emblem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(emblem)
		else:
			if kind == "mini_game":
				var corner := Models.corner_tile(_corner_kind(i), TILE * 0.975)
				corner.position = tile_pos(i) + Vector3(0, 0.1, 0)
				add_child(corner)
			else:
				var l := _flat_label("START", 44, Color.WHITE)
				l.position = tile_pos(i) + Vector3(0, 0.11, 0)
				add_child(l)


var _emblem_mat: StandardMaterial3D


## Which of the three mini games sits on corner tile `i`.
func _corner_kind(i: int) -> String:
	if i == int(data.gifts.corner):
		return "gift"
	if i == int(data.crates.corner):
		return "crate"
	return "boost"


## The speaker-cone emblem printed on every step tile: a dark rim, a light surround ring, a dust cap and four studs. Drawn once into a texture and shared by all tiles.
func _emblem_material() -> StandardMaterial3D:
	if _emblem_mat:
		return _emblem_mat
	const N := 128
	var cream := Color("8e94a0")
	var tan := Color("1b1d22")
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var u := Vector2((float(x) + 0.5) / N - 0.5, (float(y) + 0.5) / N - 0.5) * 2.2
			var r := u.length()
			var col := Color(0, 0, 0, 0)
			if r < 1.0:
				col = tan if r > 0.86 else Color(0, 0, 0, 0)     # outer rim of a speaker cone
				if r > 0.55 and r < 0.64:
					col = cream                                    # surround ring
				if r < 0.34:
					col = cream                                    # dust cap
				if r < 0.2:
					col = tan
				for k in 4:                                        # four studs on the diagonals
					var sp := Vector2.from_angle(PI * 0.25 + k * PI * 0.5) * 0.76
					if u.distance_to(sp) < 0.075:
						col = cream
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_emblem_mat = StandardMaterial3D.new()
	_emblem_mat.albedo_texture = ImageTexture.create_from_image(img)
	_emblem_mat.albedo_color = Color(0.95, 0.93, 0.9)
	_emblem_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_emblem_mat.roughness = 1.0
	_emblem_mat.metallic_specular = 0.0
	_emblem_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _emblem_mat


func _build_sky() -> void:
	# open water around the island
	# no sea: the board sits on a dark ground with faint mottling, a few pebbles and hairline cracks
	var ground := MeshInstance3D.new()
	var gq := PlaneMesh.new()
	gq.size = Vector2.ONE * 160.0
	ground.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_texture = _ground_texture()
	gm.albedo_color = BG_COLOR.lightened(0.08)
	gm.uv1_scale = Vector3(9, 9, 1)
	ground.material_override = gm
	ground.position = Vector3(0, -2.47, 0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var contact := Models.shadow(10.8, 0.55)  # a soft dark halo where the board meets the ground
	contact.position = Vector3(0, -2.455, 0)
	add_child(contact)


## A seamless tile for the ground: very low-contrast mottling plus sparse pebbles and hairline cracks.
func _ground_texture() -> ImageTexture:
	const N := 512
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var fine := FastNoiseLite.new()
	fine.noise_type = FastNoiseLite.TYPE_CELLULAR
	fine.frequency = 0.05
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var v := 0.5 + 0.5 * noise.get_noise_2d(x, y)
			var f := 0.5 + 0.5 * fine.get_noise_2d(x, y)
			var k := 0.88 + 0.07 * v + 0.03 * f
			img.set_pixel(x, y, Color(k, k, k, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 38:  # pebbles: a pale top and a dark underside
		var c := Vector2i(rng.randi_range(8, N - 9), rng.randi_range(8, N - 9))
		var r := rng.randi_range(2, 4)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					var shade := 0.74 if (dx + dy) > 0 else 1.0
					img.set_pixel(c.x + dx, c.y + dy, Color(shade, shade, shade, 1.0))
	for i in 7:  # hairline cracks: short random walks
		var p := Vector2(rng.randf_range(20, N - 20), rng.randf_range(20, N - 20))
		var d := Vector2.from_angle(rng.randf() * TAU)
		for step in rng.randi_range(25, 60):
			d = d.rotated(rng.randf_range(-0.45, 0.45))
			p += d * 1.5
			var xi := clampi(int(p.x), 0, N - 1)
			var yi := clampi(int(p.y), 0, N - 1)
			img.set_pixel(xi, yi, Color(0.78, 0.78, 0.78, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The central ground: a soft, painterly pink-beige patch with irregular angular edges, a few pale
## flagstones and mottled colour, drawn into one texture with a soft transparent edge.
func _build_sand_patch(arena: Node3D) -> void:
	const SIDE := 8.0   # world units covered by the texture
	const N := 176      # texture resolution
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# the patch outline: one big angular polygon plus a few smaller overlapping ones
	var polys: Array = []
	var main := PackedVector2Array()
	for i in 11:
		var ang := TAU * float(i) / 11.0 + rng.randf_range(-0.12, 0.12)
		main.append(Vector2(cos(ang), sin(ang)) * rng.randf_range(2.9, 3.5))
	polys.append(main)
	for k in 4:
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.2, 3.0)
		var pg := PackedVector2Array()
		for i in 7:
			var ang := TAU * float(i) / 7.0 + rng.randf_range(-0.2, 0.2)
			pg.append(c + Vector2(cos(ang), sin(ang)) * rng.randf_range(0.8, 1.2))
		polys.append(pg)
	# pale flagstones around the middle, where the enemy stands
	var slabs: Array = []
	var slab_cores: Array = []  # each slab shrunk a little; the ring between is the dark joint
	for i in 0:  # flagstones removed
		var ang := TAU * float(i) / 7.0 + 0.3
		var c := Vector2.from_angle(ang) * rng.randf_range(0.5, 1.3)
		var sl := PackedVector2Array()
		for j in 5:
			var aj := TAU * float(j) / 5.0 + rng.randf_range(-0.25, 0.25)
			sl.append(c + Vector2(cos(aj), sin(aj)) * rng.randf_range(0.6, 0.85))
		slabs.append(sl)
		slab_cores.append(Geometry2D.offset_polygon(sl, -0.07))
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.9
	var fine := FastNoiseLite.new()
	fine.seed = 9
	fine.frequency = 3.5
	var mask: Array = []
	mask.resize(N * N)
	for y in N:
		for x in N:
			var w := Vector2((float(x) / N - 0.5) * SIDE, (float(y) / N - 0.5) * SIDE)
			var inside := 0.0
			for pg in polys:
				if Geometry2D.is_point_in_polygon(w, pg):
					inside = 1.0
					break
			mask[y * N + x] = inside
	# soften the edge twice with a small box blur
	for pass_i in 2:
		var soft: Array = mask.duplicate()
		for y in range(1, N - 1):
			for x in range(1, N - 1):
				var t := 0.0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						t += mask[(y + dy) * N + x + dx]
				soft[y * N + x] = t / 9.0
		mask = soft
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base := Color("5f6a64")
	for y in N:
		for x in N:
			var m: float = mask[y * N + x]
			if m <= 0.01:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var w := Vector2((float(x) / N - 0.5) * SIDE, (float(y) / N - 0.5) * SIDE)
			var n1 := noise.get_noise_2d(w.x * 2.0, w.y * 2.0)
			var n2 := fine.get_noise_2d(w.x, w.y)
			var col := base.lightened(0.10 * n1 + 0.05 * n2)
			col = col.lerp(Color("525d57"), clampf(n1 * 0.6, 0.0, 0.5))  # darker pinkish patches
			# flagstones: a paler grey, with a darker joint near each edge
			for si in slabs.size():
				var sl: PackedVector2Array = slabs[si]
				if Geometry2D.is_point_in_polygon(w, sl):
					col = Color("727d76").lightened(0.06 * n2)
					var joint := true
					for sp in slab_cores[si]:
						if Geometry2D.is_point_in_polygon(w, sp):
							joint = false
							break
					if joint:
						col = Color("4b5550")
					break
			col.a = clampf(m * 1.4 - 0.15, 0.0, 1.0)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var quad := PlaneMesh.new()
	quad.size = Vector2(SIDE, SIDE)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0, 0.03, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(mi)
	# a handful of small stones near the edge of the patch
	var stone := Models.mat(Color("5a655e"), 0.0, 0.9)
	var placed := 0
	while placed < 0:  # small stones removed
		var w2 := Vector2(rng.randf_range(-3.6, 3.6), rng.randf_range(-3.6, 3.6))
		if not Geometry2D.is_point_in_polygon(w2, main) or w2.length() < 2.4:
			continue
		placed += 1
		var st := Models.add(arena, Models.sphere(rng.randf_range(0.06, 0.12)), stone, Vector3(w2.x, 0.06, w2.y))
		st.scale = Vector3(1.3, 0.55, 1.0)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


const PLAT_TOP := 0.22           # height of the platforms the boss and the minions stand on
const BOSS_SPOT := Vector3(0, 0, -0.9)
## Where each minion group stands, and its colour. None of these is an element colour (orange, blue, teal, yellow)
## or the green and red used for up and down.
const MINION_GROUP := {"healer": "support", "shielder": "support", "bomber": "strike", "flyer": "strike", "swarmer": "gnaw", "biter": "gnaw", "blocker": "block"}
const GROUPS := {
	"support": {"col": "ff7ab8", "at": Vector3(-5.8, 0, -5.8), "side": -1.0},
	"gnaw": {"col": "8a4dff", "at": Vector3(-5.8, 0, -5.8), "side": 1.0},
	"strike": {"col": "f4f1e6", "at": Vector3(5.8, 0, 5.8), "side": -1.0},
	"block": {"col": "9aa3ad", "at": Vector3(5.8, 0, 5.8), "side": 1.0},
}
## Two platforms, top and bottom of the screen, so every minion is in view at the normal zoom. Each carries two groups:
## the top is the first group's colour and its rim the second's.
const MINION_PLATFORMS := [["support", "gnaw"], ["strike", "block"]]


## A round, black-outlined stone platform with a raised rim.
func _platform(at: Vector3, radius: float, top: Color, rim: Color) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(at.x, 0, at.z)
	add_child(root)
	var h := PLAT_TOP + 0.12
	var cy := (PLAT_TOP - 0.12) * 0.5
	Models.add(root, Models.cyl(radius + 0.14, radius + 0.14, h, 40), Models.mat(Color("0e0e12")), Vector3(0, cy - 0.02, 0))
	Models.add(root, Models.cyl(radius, radius, h + 0.02, 40), Models.mat(rim, 0.0, 0.9), Vector3(0, cy, 0))
	Models.add(root, Models.cyl(radius - 0.2, radius - 0.2, h + 0.05, 40), Models.mat(top, 0.0, 0.9), Vector3(0, cy, 0))
	return root


var minion_plats: Array = []   # the two minion platforms; hidden until a minion of that level stands on one


func _build_platforms() -> void:
	_platform(BOSS_SPOT, 2.5, Color("6f7886"), Color("3c434d"))
	for pair in MINION_PLATFORMS:
		var c1 := Color(str(GROUPS[pair[0]].col))
		var c2 := Color(str(GROUPS[pair[1]].col))
		var pl := _platform(GROUPS[pair[0]].at, 1.2, c1.darkened(0.38), c2.darkened(0.2))
		pl.visible = false
		minion_plats.append(pl)


## The platform a minion kind stands on rises out of the ground the first time one is summoned there.
func _show_platform_for(kind: String) -> void:
	var gname: String = MINION_GROUP.get(kind, "gnaw")
	for i in MINION_PLATFORMS.size():
		if MINION_PLATFORMS[i].has(gname) and not minion_plats[i].visible:
			var pl: Node3D = minion_plats[i]
			pl.scale = Vector3(1, 0.01, 1)
			pl.visible = true
			var tw := create_tween()
			tw.tween_property(pl, "scale", Vector3.ONE, 0.35 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			vfx.dust(pl.position + Vector3(0, 0.2, 0), 1.6, Color("cdbd9a"), 10)


func _build_pads() -> void:
	for p in pads.values():
		p.area.queue_free()
	pads.clear()
	for t in GameEngine.pad_tiles():
		var out := outward(t)
		var wide := Vector3(1.05, 0.16, 1.4) if absf(out.x) > 0.5 else Vector3(1.4, 0.16, 1.05)
		var area := Area3D.new()
		area.position = tile_pos(t) + out * TILE * 1.25
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.7, 2.4, 1.7)
		shape.shape = bs
		shape.position = Vector3(0, 1.0, 0)
		area.add_child(shape)
		var base := Models.add(area, Models.box(wide), _material(Color("9a8a6a")), Vector3(0, 0.0, 0))
		var rim := Models.add(area, Models.box(wide + Vector3(0.14, -0.08, 0.14)), Models.mat(Color("0e0e12")), Vector3(0, -0.04, 0))
		rim.name = "rim"
		var price := _flat_label("", 46, Color("ffffff"))
		price.outline_size = 12
		price.outline_modulate = Color(0.05, 0.05, 0.07)
		# pads on the left and right sides read along -Z, pads on the top and bottom sides along +X
		var along_z: bool = absf(out.x) > 0.5
		price.rotation_degrees = Vector3(-90, 90 if along_z else 0, 0)
		price.position = Vector3(0, 0.11, 0)
		area.add_child(price)
		var lock := _build_lock()
		lock.position = Vector3(0.0, 0.08, 0.0)
		area.add_child(lock)
		var brackets := _build_brackets(wide)
		area.add_child(brackets)
		var badge := _build_badge()
		badge.position = Vector3(0, 2.7, 0)
		area.add_child(badge.node)
		badge.node.position = Vector3(0, 2.7, 0)
		area.input_event.connect(_on_pad_input.bind(t))
		add_child(area)
		pads[t] = {"weapon_id": "", "area": area, "base": base, "price": price, "lock": lock, "weapon": null,
			"along_z": along_z, "brackets": brackets, "rim": rim, "badge": badge.node, "badge_text": badge.text, "badge_arrow": badge.arrow, "badge_plate": badge.plate, "wide": wide}


## The small gold coin under the price, lying flat.
## Put the coin and the number side by side on one line, centred on the pad, whatever the digit count.
func _layout_price(p: Dictionary) -> void:
	var digits: int = p.price.text.length()
	var num_w := 0.24 * digits
	var coin_w := 0.3
	var gap := 0.08
	var total := coin_w + gap + num_w
	var left := -total / 2.0
	# the text reads along -Z, so a position t along the line is z = -t
	var coin_t: float = left + coin_w / 2.0
	var num_t: float = left + coin_w + gap + num_w / 2.0
	if p.along_z:
		p.lock.get_node("coin").position = Vector3(0.0, 0.0, -coin_t)
		p.price.position = Vector3(0.0, 0.14, -num_t)
	else:
		p.lock.get_node("coin").position = Vector3(coin_t, 0.0, 0.0)
		p.price.position = Vector3(num_t, 0.14, 0.0)


func _build_lock() -> Node3D:
	var n := Node3D.new()
	var c := Models.coin(0.13)
	c.name = "coin"
	n.add_child(c)
	n.position = Vector3(0, 0.08, 0)
	return n


## White corner brackets that mark a build spot (shown on locked pads).
func _build_brackets(wide: Vector3) -> Node3D:
	var n := Node3D.new()
	var white := Models.unshaded(Color("ffffff"))
	var hx := wide.x / 2.0 - 0.1
	var hz := wide.z / 2.0 - 0.1
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Models.add(n, Models.box(Vector3(0.3, 0.02, 0.07)), white, Vector3(sx * (hx - 0.15), 0.0, sz * hz))
			Models.add(n, Models.box(Vector3(0.07, 0.02, 0.3)), white, Vector3(sx * hx, 0.0, sz * (hz - 0.15)))
	n.position = Vector3(0, 0.1, 0)
	return n


## The green "upgrade" plate floating over an unlocked weapon: arrow, coin and cost.
func _build_badge() -> Dictionary:
	var n := Node3D.new()
	var face := Node3D.new()
	face.rotation_degrees = Vector3(-35.0, 45.0, 0)
	n.add_child(face)
	var edge := MeshInstance3D.new()
	var q1 := QuadMesh.new()
	q1.size = Vector2(1.72, 0.66)
	edge.mesh = q1
	edge.material_override = Models.unshaded(Color("ffffff"))
	edge.position = Vector3(0, 0, -0.02)
	face.add_child(edge)
	var plate := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.6, 0.54)
	plate.mesh = q2
	plate.material_override = Models.unshaded(Color("b6ff2e"))
	face.add_child(plate)
	var arrow := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(0.3, 0.3, 0.02)
	arrow.mesh = pr
	arrow.material_override = Models.unshaded(Color("0e0e12"))
	arrow.position = Vector3(-0.62, 0.02, 0.02)
	face.add_child(arrow)
	var coin := MeshInstance3D.new()
	coin.mesh = Models.cyl(0.14, 0.14, 0.02, 16)
	coin.material_override = Models.unshaded(Color("ffc83d"))
	coin.rotation_degrees = Vector3(90, 0, 0)
	coin.position = Vector3(-0.28, 0.0, 0.02)
	face.add_child(coin)
	var txt := Label3D.new()
	txt.font_size = 56
	txt.pixel_size = 0.0075
	txt.outline_size = 8
	txt.outline_modulate = Color("b6ff2e")
	txt.modulate = Color("0e0e12")
	txt.position = Vector3(0.28, 0.0, 0.03)
	face.add_child(txt)
	Models.loop_prop(n, "position:y", 2.6, 2.85, 0.7)
	return {"node": n, "text": txt, "arrow": arrow, "plate": plate}


func _build_enemies() -> void:
	for en in enemy_nodes:
		en.node.queue_free()
	enemy_nodes.clear()
	for uid in minion_nodes.keys():
		minion_nodes[uid].node.queue_free()
	minion_nodes.clear()
	for pl in minion_plats:
		pl.visible = false   # the minion platforms only show once a minion is summoned in this level
	for p in finale_parts:
		if is_instance_valid(p):
			p.queue_free()
	finale_parts.clear()
	for t in charge_marks.keys():
		charge_marks[t].queue_free()
	charge_marks.clear()
	var n: int = engine.state.enemies.size()
	for i in n:
		var e: Dictionary = engine.state.enemies[i]
		var m := Models.enemy(e.element, str(e.id), float(e.get("scale", 1.0)))
		var node: Node3D = m.node
		var x := (float(i) - float(n - 1) / 2.0) * 3.0
		node.position = Vector3(x, PLAT_TOP, BOSS_SPOT.z)
		node.rotation.y = atan2(hero.position.x - x, hero.position.z - BOSS_SPOT.z)
		add_child(node)
		_stage_look(node, str(e.element), int(e.get("stage", 0)))
		var hud := Node3D.new()
		hud.position = Vector3(0, 3.9 * maxf(1.0, float(e.get("scale", 1.0))), 0)
		node.add_child(hud)
		enemy_nodes.append({"node": node, "mesh": m.body, "rig": m.rig, "hud": hud})


## The demon looks more dangerous at each node: sparkles, then a ground ring, then a second spinning ring.
func _stage_look(node: Node3D, element: String, stage: int) -> void:
	if stage < 2:
		return
	var col := vfx.color_of(element)
	var aura := vfx.ambient(element, col, 0.4)
	node.add_child(aura)
	for k in range(maxi(0, stage - 2)):
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.5 + 0.5 * k
		tm.outer_radius = 1.62 + 0.5 * k
		ring.mesh = tm
		var mt := Models.unshaded(col.lightened(0.2))
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color.a = 0.55
		ring.material_override = mt
		ring.position = Vector3(0, 0.08, 0)
		node.add_child(ring)
		var spin := ring.create_tween().set_loops()
		spin.tween_property(ring, "scale", Vector3(1.15, 1.0, 1.15), 0.9).set_trans(Tween.TRANS_SINE)
		spin.tween_property(ring, "scale", Vector3(0.9, 1.0, 0.9), 0.9).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------ camera

## Keep the same amount of board on screen whatever the window shape: fit the width on tall
## phones, and fit the height on wider or squarer windows so the board is not cropped.
func _fit_camera() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs.y <= 0.0:
		return
	var phone_ratio := 540.0 / 1170.0
	cam.v_offset = -BOARD_LIFT  # negative moves the board up the screen
	if vs.x / vs.y > phone_ratio:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = VIEW_WIDTH / phone_ratio / zoom
	else:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = VIEW_WIDTH / zoom


## A short memory report for the debug log: engine memory, graphics memory, textures, objects, nodes (MB), plus the browser's JS heap where it reports one.
func _mem() -> String:
	var mb := 1.0 / 1048576.0
	var txt := "mem %.0f vid %.0f tex %.0f obj %d nodes %d" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) * mb,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) * mb,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) * mb,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))]
	if OS.has_feature("web"):
		var heap := float(JavaScriptBridge.eval("(window.performance && performance.memory) ? performance.memory.usedJSHeapSize : 0"))
		if heap > 0.0:
			txt += " js %.0f" % (heap * mb)
	return txt


## Adds a timestamped line to the on-screen debug log (the last 14 lines are shown). Logging only.
func _dbg(msg: String) -> void:
	dbg_lines.append("%.1f %s" % [Time.get_ticks_msec() / 1000.0, msg])
	print("DBG ", msg)
	if dbg_lines.size() > 14:
		dbg_lines.pop_front()
	# kept in the browser's storage, so if the page freezes the last steps are still there after a reload
	if OS.has_feature("web"):
		JavaScriptBridge.eval("localStorage.setItem('dbg', %s)" % JSON.stringify("\n".join(dbg_lines)))


func _process(delta: float) -> void:
	_process_twox()
	_face_hero(delta)
	if dbg_label != null:
		dbg_label.text = "%s  %s  %dfps  ts%.2f  %s  t=%.1f\n%s\n%s" % ["busy" if busy else "idle", dbg_event, int(Engine.get_frames_per_second()), Engine.time_scale, engine.state.status, Time.get_ticks_msec() / 1000.0, _mem(), "\n".join(dbg_lines.slice(maxi(0, dbg_lines.size() - 9)))]
	if rig == null or hero == null:
		return
	_fit_camera()
	# follow the hero, but never let the enemies leave the screen
	var enemy_c := Vector3(0, 0, -0.5)
	var f := hero.position.lerp(enemy_c, 0.5)
	var d := f - enemy_c
	d.y = 0.0
	if d.length() > ENEMY_LEASH:
		f = enemy_c + d.normalized() * ENEMY_LEASH
	f.y = 0.0
	# the player's sideways pan is added on top, along the camera's horizontal axis
	var right := cam.global_transform.basis.x
	right.y = 0.0
	f += right.normalized() * pan
	rig.position = rig.position.lerp(f, 1.0 - exp(-3.5 * delta * minf(anim_speed, 8.0)))
	_declutter_pads()


## Tower prompts (upgrade price, role, health) stay out of the way: hidden while the hero rolls or walks,
## and faded when the hero stands behind them on screen.
func _declutter_pads() -> void:
	if panel != "board":
		return
	var hero_px := cam.unproject_position(hero.position + Vector3(0, 0.9, 0))
	for t in pads:
		var p: Dictionary = pads[t]
		if not p.has("role_tag"):
			continue
		# hidden while the hero moves; see-through when the hero stands anywhere near it on screen
		var badge_px := cam.unproject_position(p.area.position + Vector3(0, 2.7, 0))
		var near: bool = badge_px.distance_to(hero_px) < 190.0 or cam.unproject_position(p.area.position + Vector3(0, 1.8, 0)).distance_to(hero_px) < 150.0
		var k := 0.001 if busy else 1.0
		var a := 0.22 if near else 1.0
		(p.badge as Node3D).scale = Vector3.ONE * k
		p.role_tag.scale = Vector3.ONE * k
		p.hp_tag.scale = Vector3.ONE * k
		_fade(p.badge, a)
		_fade(p.role_tag, a)
		_fade(p.hp_tag, a)
		_face_cam(p.role_tag)
		_face_cam(p.hp_tag)
	for en in enemy_nodes:
		_face_cam(en.hud)
	for uid in minion_nodes:
		_face_cam(minion_nodes[uid].hud)


# ------------------------------------------------------------------ UI

## One currency in the top strip: a small 3D icon and a bold number, no frame.
func _pill(parent: Control, kind: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	h.add_child(UiKit.Icon.new(kind, 40))
	var l := Label.new()
	UiKit.outline_label(l, 24)
	l.custom_minimum_size = Vector2(70, 0)
	h.add_child(l)
	return l


func _strip_divider(parent: Control) -> void:
	var d := ColorRect.new()
	d.color = Color(1, 1, 1, 0.18)
	d.custom_minimum_size = Vector2(2, 30)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(d)


func _bar(parent: Control, fill: Color) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(0, 36)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(root)
	var b := ProgressBar.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.show_percentage = false
	b.add_theme_stylebox_override("background", UiKit.glass(14, 0.7))
	var f := UiKit.plate("green" if fill.g > fill.r else "red", 16.0)
	f.set_texture_margin_all(20)
	f.content_margin_left = 0
	f.content_margin_right = 0
	b.add_theme_stylebox_override("fill", f)
	root.add_child(b)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.outline_label(l, 17)
	root.add_child(l)
	return {"bar": b, "label": l}


## Puts a round badge on the outer end of a life bar (right end for the hero, left end for the enemy).
func _stick_on_end(n: Control, right_end: bool, w: float, nudge: float) -> void:
	n.anchor_top = 0.5
	n.anchor_bottom = 0.5
	var half := w * 0.5
	var lift := -2.0 + nudge
	n.offset_top = -half + lift
	n.offset_bottom = half + lift
	if right_end:
		n.anchor_left = 1.0
		n.anchor_right = 1.0
		n.offset_left = 6.0 - half + nudge
		n.offset_right = 6.0 + half + nudge
	else:
		n.anchor_left = 0.0
		n.anchor_right = 0.0
		n.offset_left = -6.0 - half + nudge
		n.offset_right = -6.0 + half + nudge


## A portrait that overlaps one end of a dark rounded pill with a life bar and the numbers under it.
func _status_pill(parent: Control, avatar_path: String, avatar_left: bool, icon_kind: String, fill: Color) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(0, 88)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	# punk sticker life bar: thick black outline, hard shadow, ten segments, the number inside
	var side := 94.0
	var far := 36.0
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_top = 24
	frame.offset_bottom = -24
	frame.offset_left = side if avatar_left else far
	frame.offset_right = -far if avatar_left else -side
	root.add_child(frame)
	var tilt := -1.5 if avatar_left else 1.5
	var shade := Panel.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = 4
	shade.offset_top = 4
	shade.offset_right = 4
	shade.offset_bottom = 4
	var shs := StyleBoxFlat.new()
	shs.bg_color = Color("0e0e12")
	shs.set_corner_radius_all(12)
	shade.add_theme_stylebox_override("panel", shs)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	var back := Panel.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bks := StyleBoxFlat.new()
	bks.bg_color = Color("26272f")
	bks.set_corner_radius_all(12)
	back.add_theme_stylebox_override("panel", bks)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(back)
	# the "ghost" behind trails down slowly after a hit so the lost life is visible
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.offset_left = 4
	holder.offset_top = 4
	holder.offset_right = -4
	holder.offset_bottom = -4
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	var ghost := ProgressBar.new()
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	ghost.show_percentage = false
	ghost.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var gf := StyleBoxFlat.new()
	gf.bg_color = Color("fff1c9")
	ghost.add_theme_stylebox_override("fill", gf)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ghost)
	var b := ProgressBar.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.show_percentage = false
	b.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill
	b.add_theme_stylebox_override("fill", fl)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(b)
	var segs := UiKit.SegLines.new()
	segs.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(segs)
	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var rms := StyleBoxFlat.new()
	rms.draw_center = false
	rms.set_corner_radius_all(12)
	rms.set_border_width_all(5)
	rms.border_color = Color("0e0e12")
	rim.add_theme_stylebox_override("panel", rms)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(rim)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.outline_label(l, 18)
	l.add_theme_constant_override("outline_size", 7)
	frame.add_child(l)
	frame.pivot_offset = Vector2(60, 20)
	frame.rotation_degrees = tilt
	# the icon badge on the outer end, stuck on the bar's end
	var badge_col := Color("ff2d95") if avatar_left else Color("7a2bff")
	var ic := UiKit.Icon.new(icon_kind, 22)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spec: Array in [[Color("0e0e12"), 3.0, 0, 20], [badge_col, 0.0, 4, 20]]:
		var disc := Panel.new()
		var ds := StyleBoxFlat.new()
		ds.bg_color = spec[0]
		ds.set_corner_radius_all(20)
		if spec[2] > 0:
			ds.set_border_width_all(spec[2])
			ds.border_color = Color("0e0e12")
		disc.add_theme_stylebox_override("panel", ds)
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(disc)
		_stick_on_end(disc, avatar_left, 40.0, float(spec[1]))
	frame.add_child(ic)
	_stick_on_end(ic, avatar_left, 22.0, 0.0)
	# a round portrait in a gold ring
	var av := Control.new()
	av.custom_minimum_size = Vector2(84, 82)
	av.size = Vector2(84, 82)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("e9e4d2")
	rs.set_corner_radius_all(41)
	rs.set_border_width_all(4)
	rs.border_color = Color("ff2d95")
	rs.shadow_color = Color(0, 0, 0, 0.3)
	rs.shadow_size = 3
	rs.shadow_offset = Vector2(0, 2)
	ring.add_theme_stylebox_override("panel", rs)
	ring.position = Vector2(1, 0)
	ring.size = Vector2(82, 82)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(ring)
	var pic := TextureRect.new()
	pic.texture = TopBar._circle_texture(avatar_path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.position = Vector2(5, 4)
	pic.size = Vector2(74, 74)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(pic)
	if avatar_left:
		av.set_anchors_preset(Control.PRESET_TOP_LEFT)
		av.position = Vector2(0, 3)
	else:
		av.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		av.offset_left = -84
		av.offset_right = 0
		av.offset_top = 3
		av.offset_bottom = 85
	root.add_child(av)
	return {"bar": b, "label": l, "ghost": ghost, "root": root, "avatar": av}


## Life-bar hit reaction: the bar drops at once, a pale ghost segment trails down after it, the bar flashes,
## the portrait jolts and the lost amount floats up off the bar.
func _life_hit(bar: ProgressBar, ghost: ProgressBar, label: Label, status: Control, value: float, max_v: float, amount: int) -> void:
	bar.max_value = max_v
	ghost.max_value = max_v
	label.text = "%d / %d" % [value, max_v]
	var tw := create_tween()
	tw.tween_property(bar, "value", value, 0.15 / anim_speed)
	var gt := create_tween()
	gt.tween_interval(0.55 / anim_speed)
	gt.tween_property(ghost, "value", value, 0.6 / anim_speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var ft := create_tween()
	bar.modulate = Color(3, 3, 3)
	ft.tween_property(bar, "modulate", Color.WHITE, 0.3 / anim_speed)
	# shake the whole status (portrait and pill), then settle
	var home := status.position
	var st := create_tween()
	for i in 5:
		st.tween_property(status, "position", home + Vector2(randf_range(-7, 7), randf_range(-4, 4)), 0.035 / anim_speed)
	st.tween_property(status, "position", home, 0.04 / anim_speed)
	# floating number
	var t := Label.new()
	t.text = "-%d" % amount
	UiKit.outline_label(t, 30)
	t.add_theme_color_override("font_color", Color("ff6b6b"))
	t.position = Vector2(status.size.x * 0.5 - 20, status.size.y - 20)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_child(t)
	var nt := create_tween().set_parallel(true)
	nt.tween_property(t, "position:y", t.position.y + 34, 0.9 / anim_speed).set_ease(Tween.EASE_OUT)
	nt.tween_property(t, "modulate:a", 0.0, 0.4 / anim_speed).set_delay(0.5 / anim_speed)
	nt.chain().tween_callback(t.queue_free)


func _plain_label(parent: Control, expand: bool) -> Label:
	var l := Label.new()
	UiKit.outline_label(l, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		l.custom_minimum_size = Vector2(150, 0)
	parent.add_child(l)
	return l


func _plaque(parent: Control, expand := true) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.glass(14))
	if expand:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var l := Label.new()
	UiKit.outline_label(l, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return l


const NAV_TINT := {"shop": Color("ffd400"), "hero": Color("ff2d95"), "towers": Color("19e3ff"), "map": Color("b6ff2e")}


func _nav_button(text: String, icon: String) -> Button:
	var b := Button.new()
	b.set_meta("tint", NAV_TINT.get(icon, Color("ffd400")))
	_flat_nav(b, false)
	b.custom_minimum_size = Vector2(0, 80)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	var ic := UiKit.Icon.new(icon, 44)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	_flat_nav(b, false)
	return b


## Nav buttons are flat on the wooden bar; the open one gets a warm glow.
func _nav_divider(parent: Control) -> void:
	var d := ColorRect.new()
	d.color = Color(0.45, 0.32, 0.18, 0.45)
	d.custom_minimum_size = Vector2(2, 0)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(d)


## The big middle button: a raised rounded square. Red dice on the board, gold "Play" on every other screen.
func _style_roll_button(play: bool) -> void:
	var face := Color("ffd400") if play else Color("ff2d95")
	var edge := Color("0e0e12")
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = face
		if st == "hover":
			sb.bg_color = face.lightened(0.08)
		elif st == "pressed":
			sb.bg_color = face.darkened(0.15)
		elif st == "disabled":
			sb.bg_color = face.lerp(Color("b4a090"), 0.4)
		sb.set_corner_radius_all(38)
		sb.set_border_width_all(7)
		sb.border_width_bottom = 11
		sb.border_color = edge
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 5)
		roll_button.add_theme_stylebox_override(st, sb)


func _flat_nav(b: Button, active: bool) -> void:
	var tint: Color = b.get_meta("tint", Color("ffd400"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint if active else Color(0, 0, 0, 0)
	sb.set_corner_radius_all(10)
	if active:
		sb.set_border_width_all(3)
		sb.border_color = Color("000000")
	sb.set_expand_margin_all(-3)
	for st in ["normal", "hover", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	var pr := StyleBoxFlat.new()
	pr.bg_color = Color(1, 1, 1, 0.16)
	pr.set_corner_radius_all(10)
	pr.set_expand_margin_all(-3)
	b.add_theme_stylebox_override("pressed", pr)
	if b.get_child_count() > 0:
		var v: Control = b.get_child(0)
		var ink := Color("0e0e12") if active else Color.WHITE
		(v.get_child(1) as Label).add_theme_color_override("font_color", ink)
		(v.get_child(0) as Control).modulate = ink if active else Color.WHITE


func _parchment_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 14
	p.offset_right = -14
	p.offset_top = 200
	p.offset_bottom = -322
	var psb := PopupKit.box(PopupKit.TAN, 18, 5, 6)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 16
	psb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", psb)
	p.visible = false
	return p


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	ui_root = root

	# top: three currencies, the node and roll counter, hero and enemy life side by side
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 12
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	# the profile (level and XP) and the thin currency bar, shared by every screen
	var topbar := TopBar.new()
	top.add_child(topbar)
	top_bars.append(topbar)
	topbar.set_profile(profile)
	TopBar.profile_handler = func():
		_show_panel("profile")
		profile_screen.rebuild(true)
	TopBar.plus_handler = func(k):
		_show_panel("shop")
		shop_screen.show_for(k)
	gold_label = topbar.gold_label
	scroll_label = topbar.scroll_label
	dust_label = topbar.dust_label
	# the node name now lives on the Map; keep the label so the rest of the code can still set it
	node_label = Label.new()
	# hero and enemy: a portrait with a dark pill holding the life bar and the numbers
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 10)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(status)
	var hb := _status_pill(status, "res://assets/ui/avatar_hero.png", true, "heart", Color("b4f20f"))
	hero_bar = hb.bar
	hero_bar_label = hb.label
	hero_ghost = hb.ghost
	hero_status = hb.root
	var eb := _status_pill(status, "res://assets/ui/avatar_enemy.png", false, "skull", Color("ff4d5e"))
	enemy_bar = eb.bar
	enemy_bar_label = eb.label
	enemy_ghost = eb.ghost
	enemy_status = eb.root
	boost_strip = HFlowContainer.new()
	boost_strip.add_theme_constant_override("h_separation", 6)
	boost_strip.add_theme_constant_override("v_separation", 4)
	boost_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# the chips start to the right of the gift button, which sits under the hero portrait
	var strip_row := HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 0)
	strip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip_gap := Control.new()
	strip_gap.custom_minimum_size = Vector2(116, 0)
	strip_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_row.add_child(strip_gap)
	strip_row.add_child(boost_strip)
	top.add_child(strip_row)
	gift_icon = GiftIcon.new()
	gift_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	gift_icon.offset_left = 13
	gift_icon.offset_top = 180
	gift_icon.offset_right = 109
	gift_icon.offset_bottom = 276
	gift_icon.pressed.connect(_open_inbox)
	root.add_child(gift_icon)

	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_CENTER)
	UiKit.outline_label(banner, 56)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)

	# a tiny readout of what the roll playback is doing, so a stall can be reported exactly
	dbg_label = Label.new()
	# anchored above the dice button (the screen height differs between phones), growing upwards
	dbg_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dbg_label.offset_left = 6
	dbg_label.offset_bottom = -225
	dbg_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dbg_label.custom_minimum_size = Vector2(528, 0)
	dbg_label.add_theme_font_size_override("font_size", 13)
	dbg_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	var dbg_bg := StyleBoxFlat.new()
	dbg_bg.bg_color = Color(0, 0, 0, 0.62)
	dbg_bg.set_content_margin_all(5)
	dbg_label.add_theme_stylebox_override("normal", dbg_bg)
	dbg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dbg_label)

	# cheat: jump straight into node 2 with 1000 gold
	var cheat := Button.new()
	cheat.text = "CHEAT: NODE 2 + 1000"
	cheat.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cheat.offset_left = 6
	cheat.offset_bottom = -410
	cheat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cheat.add_theme_font_size_override("font_size", 14)
	cheat.add_theme_color_override("font_color", Color("0e0e12"))
	cheat.add_theme_stylebox_override("normal", UiKit.style(Color("ffd400"), Color("0e0e12"), 8, 3))
	cheat.add_theme_stylebox_override("hover", UiKit.style(Color("ffd400"), Color("0e0e12"), 8, 3))
	cheat.add_theme_stylebox_override("pressed", UiKit.style(Color("ffe86b"), Color("0e0e12"), 8, 3))
	cheat.pressed.connect(_cheat_node2)
	cheat.add_to_group("cheat_button")
	root.add_child(cheat)
	if OS.has_feature("web"):
		var prev := str(JavaScriptBridge.eval("localStorage.getItem('dbg') || ''"))
		if prev != "":
			var pl := Label.new()
			pl.position = Vector2(8, 300)
			pl.add_theme_font_size_override("font_size", 12)
			pl.add_theme_color_override("font_color", Color(1, 0.85, 0.3, 0.8))
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pl.text = "LAST SESSION LOG (before reload):\n" + prev
			root.add_child(pl)

	log_label = Label.new()
	log_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	log_label.offset_top = -330
	log_label.offset_bottom = -272
	log_label.offset_left = 16
	log_label.offset_right = -16
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.outline_label(log_label, 19)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(log_label)

	_build_panels(root)

	# bottom menu: a stone bar with Hero, the big dice button, and Map
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -108
	bar.offset_left = -4
	bar.offset_right = 4
	bar.offset_bottom = 8
	bar.add_theme_stylebox_override("panel", UiKit.nav_bar())
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 8
	row.offset_right = -8
	row.offset_top = -94
	row.offset_bottom = -6
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	shop_nav = _nav_button("Shop", "shop")
	shop_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_nav.pressed.connect(func(): _show_panel("board" if panel == "shop" else "shop"))
	row.add_child(shop_nav)
	hero_nav = _nav_button("Hero", "hero")
	hero_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_nav.pressed.connect(func(): _show_panel("board" if panel == "hero" else "hero"))
	row.add_child(hero_nav)
	var gap := Control.new()  # room for the big button
	gap.custom_minimum_size = Vector2(176, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	towers_nav = _nav_button("Towers", "towers")
	towers_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	towers_nav.pressed.connect(func(): _show_panel("board" if panel == "towers" else "towers"))
	row.add_child(towers_nav)
	map_nav = _nav_button("Map", "map")
	map_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_nav.pressed.connect(func(): _show_panel("board" if panel == "map" else "map"))
	row.add_child(map_nav)
	# the dice button floats above the bar
	roll_button = Button.new()
	roll_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	roll_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	roll_button.offset_left = -66
	roll_button.offset_right = 66
	roll_button.offset_top = -196
	roll_button.offset_bottom = -64
	_style_roll_button(false)
	# glossy highlight on the top of the button
	var gloss := Panel.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(1, 1, 1, 0.20)
	gs.set_corner_radius_all(30)
	gloss.add_theme_stylebox_override("panel", gs)
	gloss.set_anchors_preset(Control.PRESET_TOP_WIDE)
	gloss.offset_left = 16
	gloss.offset_right = -16
	gloss.offset_top = 10
	gloss.offset_bottom = 40
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_button.add_child(gloss)
	roll_button.pressed.connect(_on_roll_pressed)
	roll_icon = UiKit.Icon.new("cube", 78)
	roll_icon.set_anchors_preset(Control.PRESET_CENTER)
	roll_icon.grow_horizontal = Control.GROW_DIRECTION_BOTH
	roll_icon.grow_vertical = Control.GROW_DIRECTION_BOTH
	roll_button.add_child(roll_icon)
	root.add_child(roll_button)
	reroll_button = Button.new()
	reroll_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	reroll_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	reroll_button.offset_left = -120
	reroll_button.offset_right = 120
	reroll_button.offset_top = -262
	reroll_button.offset_bottom = -206
	reroll_button.focus_mode = Control.FOCUS_NONE
	reroll_button.add_theme_font_size_override("font_size", 24)
	reroll_button.add_theme_color_override("font_color", Color("2a2418"))
	for st in ["normal", "hover", "pressed", "disabled"]:
		reroll_button.add_theme_stylebox_override(st, UiKit.style(Color("19e3ff"), Color("0e0e12"), 28, 4))
	reroll_button.visible = false
	reroll_button.pressed.connect(func(): reroll_pressed = true)
	root.add_child(reroll_button)
	# the rolls left, a bar tucked under the button
	var pill := PanelContainer.new()
	pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pill.offset_left = -92
	pill.offset_right = 92
	pill.offset_top = -52
	pill.offset_bottom = -18
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color("14151a")
	pill_sb.set_border_width_all(3)
	pill_sb.border_color = Color("000000")
	pill_sb.set_corner_radius_all(17)
	pill.add_theme_stylebox_override("panel", pill_sb)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pill)
	rolls_pill = pill
	rolls_bar = ProgressBar.new()
	rolls_bar.show_percentage = false
	rolls_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("ffb21f")
	fill_sb.set_corner_radius_all(17)
	rolls_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	rolls_bar.add_theme_stylebox_override("fill", fill_sb)
	pill.add_child(rolls_bar)
	var ph := HBoxContainer.new()
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 6)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(ph)
	var bolt := UiKit.Icon.new("bolt", 24)
	bolt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(bolt)
	rolls_label = Label.new()
	rolls_label.add_theme_font_size_override("font_size", 22)
	rolls_label.add_theme_color_override("font_color", Color("fff6dc"))
	rolls_label.add_theme_constant_override("outline_size", 6)
	rolls_label.add_theme_color_override("font_outline_color", Color("0e0e12"))
	ph.add_child(rolls_label)

	# paint thrown over the whole screen by the blast
	# the win popup dims everything under it, except the currency bar at the top
	end_dim = ColorRect.new()
	end_dim.color = Color(0, 0, 0, 0.6)
	end_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_dim.offset_top = 88
	end_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	end_dim.visible = false
	root.add_child(end_dim)
	# win / lose panel: a stamped headline, one row per reward earned, the region's progress and two buttons
	end_panel = PanelContainer.new()
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	end_panel.custom_minimum_size = Vector2(480, 0)
	var eps := _hard_box(Color("d2ccb6"), 18, 6, 9)
	eps.content_margin_top = 58
	eps.content_margin_bottom = 14
	eps.content_margin_left = 14
	eps.content_margin_right = 14
	end_panel.add_theme_stylebox_override("panel", eps)
	end_panel.visible = false
	# the game's rounded heavy font, the same as the Hero and Towers screens
	var efv := FontVariation.new()
	efv.base_font = load("res://assets/fonts/Nunito.ttf")
	efv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 900}
	var eth := Theme.new()
	eth.default_font = efv
	end_panel.theme = eth
	root.add_child(end_panel)
	# the stamped headline and the boss badge sit on the panel's top edge
	end_banner = PanelContainer.new()
	end_banner.theme = eth
	var ebs := _hard_box(Color("ff2d95"), 4, 5, 4)
	ebs.content_margin_left = 22
	ebs.content_margin_right = 22
	ebs.content_margin_top = 2
	ebs.content_margin_bottom = 6
	end_banner.add_theme_stylebox_override("panel", ebs)
	end_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_banner.visible = false
	end_banner.rotation = deg_to_rad(-4.0)
	root.add_child(end_banner)
	end_badge = TextureRect.new()
	end_badge.texture = load("res://assets/ui/avatar_enemy.png")
	end_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	end_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	end_badge.custom_minimum_size = Vector2(84, 82)
	end_badge.size = Vector2(84, 82)
	end_badge.modulate = Color(0.55, 0.55, 0.6)
	end_badge.rotation = deg_to_rad(10.0)
	end_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_badge.visible = false
	root.add_child(end_badge)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	end_panel.add_child(box)
	end_label = Label.new()
	UiKit.outline_label(end_label, 40, Color.WHITE)
	end_label.add_theme_constant_override("outline_size", 10)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_banner.add_child(end_label)
	end_sub = Label.new()
	end_sub.add_theme_font_size_override("font_size", 22)
	end_sub.add_theme_color_override("font_color", UiKit.INK)
	end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_sub)
	# the reward rows scroll when there are too many to fit, so the header and the buttons never leave the screen
	end_scroll = ScrollContainer.new()
	end_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	end_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(end_scroll)
	end_rows = VBoxContainer.new()
	end_rows.add_theme_constant_override("separation", 8)
	end_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_scroll.add_child(end_rows)
	end_progress = Label.new()
	end_progress.add_theme_font_size_override("font_size", 16)
	end_progress.add_theme_color_override("font_color", UiKit.INK)
	box.add_child(end_progress)
	end_segments = HBoxContainer.new()
	end_segments.add_theme_constant_override("separation", 4)
	box.add_child(end_segments)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	box.add_child(btns)
	end_map_button = Button.new()
	end_map_button.text = "MAP"
	end_map_button.custom_minimum_size = Vector2(120, 70)
	_flat_button(end_map_button, Color.WHITE, 24)
	end_map_button.pressed.connect(func(): _on_end_pressed(true))
	btns.add_child(end_map_button)
	end_button = Button.new()
	end_button.custom_minimum_size = Vector2(0, 70)
	end_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flat_button(end_button, Color("b6ff2e"), 26)
	end_button.pressed.connect(func(): _on_end_pressed(false))
	btns.add_child(end_button)


func _build_panels(root: Control) -> void:
	# the Hero screen: gear, stats and the collection live here, not on the board
	hero_screen = HeroScreen.new()
	root.add_child(hero_screen)
	hero_screen.setup(self)
	hero_screen.acted.connect(_report_prepare)
	tower_screen = TowerScreen.new()
	root.add_child(tower_screen)
	tower_screen.setup(self)
	tower_screen.acted.connect(_report_prepare)

	# the Shop screen: packs, exchanges and bags
	shop = Shop.new(data)
	shop_screen = ShopScreen.new()
	root.add_child(shop_screen)
	shop_screen.setup(self)
	profile_screen = ProfileScreen.new()
	root.add_child(profile_screen)
	profile_screen.setup(self)

	# the Map screen: the world, its regions, gates and levels
	map_screen = MapScreen.new()
	root.add_child(map_screen)
	map_screen.setup(self)
	map_screen.play_level.connect(choose_node)
	map_screen.open_shop.connect(func(): _show_panel("shop"))
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_top = 170
	toast_label.offset_left = -240
	toast_label.offset_right = 240
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.outline_label(toast_label, 22)
	toast_label.modulate.a = 0.0
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)


## A short message that fades away on its own.
func toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(1.8)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


# ------------------------------------------------------------------ the pick-one boost corner

## The little chips under the status pills: one per boost that is on, with the rolls or uses it has left.
func _refresh_boost_strip() -> void:
	if boost_strip == null:
		return
	for c in boost_strip.get_children():
		c.queue_free()
	for a in Boosts.active(engine):
		var col := BoostPopup.color_of(str(a.category), str(a.get("element", "")))
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := PopupKit.box(col, 9, 3, 2)
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		chip.add_theme_stylebox_override("panel", sb)
		var l := PopupKit.label("%s  %s" % [str(a.name).to_upper(), Boosts.chip_text(a)], 17)
		chip.add_child(l)
		boost_strip.add_child(chip)


## The gift corner: pass the parcel. A parcel lands on you; keep the prize, or pass it to a friend who answers a few rolls later.
func _play_gifts(e: Dictionary) -> void:
	if auto_boost or anim_speed >= 5.0:
		Gifts.keep(engine)
		refresh()
		return
	var offer := {"prize": int(e.prize), "ladder": e.ladder}
	var pop := ParcelPopup.new().setup(offer, GiftKit.friend_views(engine, int(e.prize)))
	ui_root.add_child(pop)
	var kept := 0
	var done := false
	while not done:
		var choice: String = await pop.decided
		if choice == "keep":
			var res := Gifts.keep(engine)
			kept = int(res[0].gold)
			pop.show_result("KEPT!", "It is yours.", "+%d gold" % kept, [])
			done = true
		else:
			var res2 := Gifts.pass_to(engine, choice)
			if res2[0].type == "error":
				continue
			var r: Dictionary = res2[0]
			pop.show_result("ON ITS WAY", "%s answers in a few rolls. If they keep it you earn a cut." % str(r.to), "?", ["YOU", str(r.to), "?"])
			done = true
	refresh()
	await pop.closed
	pop.queue_free()
	if kept > 0:
		_reward_popup(hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % kept, Color("ffd400"), 0.8)
	await _wait(0.3)


func _inbox_views() -> Array:
	return (engine.state.gifts.inbox as Array).map(func(it): return GiftKit.item_view(engine, it))


## The gift button: open the stack of everything friends sent. Only between rolls, on the board.
func _open_inbox() -> void:
	if _in_playback or panel != "board" or engine.state.status != "playing" or Gifts.active(engine):
		return
	var pop := InboxPopup.new().setup(_inbox_views(), func(prize): return GiftKit.friend_views(engine, int(prize)))
	ui_root.add_child(pop)
	pop.action.connect(func(kind: String, id: int, arg: String):
		var res: Array = []
		match kind:
			"collect":
				res = Gifts.collect(engine, id)
			"keep":
				res = Gifts.keep_item(engine, id)
			"pass":
				res = Gifts.pass_item(engine, id, arg)
		var msg := ""
		if not res.is_empty() and res[0].type == "gift_collected":
			msg = "+%d gold" % int(res[0].gold)
		elif not res.is_empty() and res[0].type == "parcel_sent":
			msg = "Sent to %s" % str(res[0].to)
		refresh()
		pop.rebuild(_inbox_views(), msg))
	await pop.closed
	pop.queue_free()
	refresh()


## The crate corner: six crates, tap one. Good ones are yours at once; a bad one ends the game. The things that happen
## on the board (a hazard, a minion bite, a repair) play after the popup closes.
func _play_crates(e: Dictionary) -> void:
	var world := []
	var infos := []
	var popup_types := ["crates_over", "crates_paid", "crate_opened"]
	if auto_boost or anim_speed >= 5.0:
		var evs := Crates.pick(engine, 0)
		if evs[0].type != "error":
			infos.append(evs[0])
			world.append_array(evs.filter(func(x): return not popup_types.has(x.type)))
		Crates.finish(engine)
	else:
		var pop := CratesPopup.new().setup(int(e.count), int(e.again_cost))
		ui_root.add_child(pop)
		var finished := false
		while not finished:
			var act: int = await pop.action
			if act < 0:
				pop.reveal_rest(Crates.finish(engine)[0].items)
				break
			var evs2 := Crates.pick(engine, act)
			if evs2[0].type == "error":
				pop.enable_taps()
				continue
			var info: Dictionary = evs2[0]
			infos.append(info)
			world.append_array(evs2.filter(func(x): return not popup_types.has(x.type)))
			refresh()
			await pop.open_crate(act, info)
			var over := evs2.filter(func(x): return x.type == "crates_over")
			if not over.is_empty():
				pop.reveal_rest(over[0].items)
				finished = true
			else:
				pop.ask_again(Crates.can_pick(engine))
		await pop.closed
		pop.queue_free()
	for info in infos:
		if str(info.kind) == "good":
			if int(info.get("gold", 0)) > 0:
				_gold_add(int(info.gold))
				_reward_popup(hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % int(info.gold), Color("ffd400"), 0.8)
			else:
				vfx.float_text(hero.position + Vector3(0, 2.4, 0), str(info.name).to_upper(), Color("b6ff2e"), 44)
		else:
			var word: String = {"freeze": "FROZEN", "burn": "BURNING", "weaken": "WEAKENED"}.get(str(info.id), "")
			if word != "":
				vfx.float_text(hero.position + Vector3(0, 2.4, 0), word, Color("ff6b6b"), 52)
	refresh()
	if not world.is_empty():
		await _play(world)
		_in_playback = true
	await _wait(0.3)


## The corner popup: three cards, tap one. The pick is applied and its effects shown.
func _play_boost_offer(e: Dictionary) -> void:
	var picked := 0
	if not (auto_boost or anim_speed >= 5.0):
		var pop := BoostPopup.new().setup(e.cards)
		ui_root.add_child(pop)
		picked = await pop.chosen
		pop.queue_free()
	var res := Boosts.pick(engine, picked)
	if res[0].type == "error":
		return
	var info: Dictionary = res[0]
	var col := BoostPopup.color_of(str(info.category), str(info.get("element", "")))
	vfx.float_text(hero.position + Vector3(0, 2.4, 0), str(info.name).to_upper(), col, 52)
	_say("Boost: %s. %s" % [info.name, info.text])
	if int(info.get("gold", 0)) > 0:
		_gold_add(int(info.gold))
		_reward_popup(hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % int(info.gold), Color("ffd400"), 0.8)
	for x in res.slice(1):
		if x.type == "hazard_expired":
			_remove_hazard(x.tile)
		elif x.type == "scroll_spawned":
			_sync_scroll(true)
	refresh()
	await _wait(0.5)


func _refresh_shop() -> void:
	if shop_screen != null and shop_screen.visible:
		shop_screen.rebuild()


## Days since 1970: the Shop's card offers change with it.
func shop_day() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


## After a Shop purchase: the wallet already changed in the engine; keep the saved starting points of this and
## the next level in step so a retry doesn't undo it, then refresh every screen.
func shop_applied(res: Dictionary) -> void:
	var seen := []
	for d in [last_carry, level_carry]:
		if d.is_empty() or seen.any(func(x): return is_same(x, d)):
			continue
		seen.append(d)
		for k in ["gold", "scrolls", "sundust"]:
			if d.has(k):
				d[k] = maxi(0, int(d[k]) + int(res.gain.get(k, 0)) - int(res.spent.get(k, 0)))
		if d.has("towers"):
			for c in res.gain.get("cards", []):
				Shop.add_cards_to(d.towers, c.id, int(c.n))
	refresh()


func _buy_keys(i: int) -> void:
	var spent := profile.buy_keys(i, engine.state.gold)
	if spent <= 0:
		return
	engine.state.gold -= spent
	# the gold also leaves the saved starting point of this and the next level, so a retry doesn't give it back
	var seen := []
	for d in [last_carry, level_carry]:
		if d.has("gold") and not seen.any(func(x): return is_same(x, d)):
			seen.append(d)
			d["gold"] = maxi(0, int(d["gold"]) - spent)
	toast("Got %d key%s!" % [profile.offers()[i].keys, "" if int(profile.offers()[i].keys) == 1 else "s"])
	_refresh_shop()
	refresh()


func level_info(id: String) -> Dictionary:
	for l in data.enemies.levels:
		if l.id == id:
			return l
	return {}


## The four levels of a region in play order.
func region_levels(rid: String) -> Array:
	var out: Array = data.enemies.levels.filter(func(l): return l.region == rid)
	out.sort_custom(func(a, b): return int(a.index) < int(b.index))
	return out


func region_cleared(rid: String) -> bool:
	return region_levels(rid).all(func(l): return cleared.has(l.id))


func _show_panel(which: String) -> void:
	panel = which
	_flat_nav(shop_nav, which == "shop")
	_flat_nav(hero_nav, which == "hero")
	_flat_nav(towers_nav, which == "towers")
	_flat_nav(map_nav, which == "map")
	shop_screen.visible = which == "shop"
	profile_screen.visible = which == "profile"
	hero_screen.visible = which == "hero"
	tower_screen.visible = which == "towers"
	map_screen.visible = which == "map"
	# the same red dice button everywhere; off the board it is lowered so it only just rises above the bar
	var on_board := which == "board"
	roll_button.offset_left = -66
	roll_button.offset_right = 66
	roll_button.offset_top = -196 if on_board else -138
	roll_button.offset_bottom = -64 if on_board else -6
	for c in roll_button.get_children():
		if c is Panel:
			c.visible = true
	rolls_pill.visible = which == "board"
	if gift_icon != null:
		gift_icon.visible = which == "board"
	if which == "map":
		map_screen.on_show()
	if which == "shop":
		_refresh_shop()
	refresh()


# ------------------------------------------------------------------ flow

func _start_level(lid: String, carry_in: Dictionary) -> void:
	level_id = lid
	gold_hold = -1
	_burst_active = false
	level_index = int(level_info(lid).index)
	level_carry = carry_in
	engine = GameEngine.new(data)
	engine.level_bonus = profile.bonus()
	engine.new_game(lid, randi(), carry_in)
	end_panel.visible = false
	end_banner.visible = false
	end_badge.visible = false
	end_dim.visible = false
	banner.text = ""
	log_label.text = "Tap a weapon pad to unlock it. Land on a 2X tile to double your next attack."
	log_label.visible = false
	for n in hazard_nodes.values():
		n.queue_free()
	hazard_nodes.clear()
	if scroll_node != null:
		scroll_node.queue_free()
		scroll_node = null
	if card_node != null:
		card_node.queue_free()
		card_node = null
	_build_pads()
	_build_chests()
	_build_enemies()
	hero.position = tile_pos(0)
	hero.rotation.y = atan2(tile_pos(1).x - tile_pos(0).x, tile_pos(1).z - tile_pos(0).z)
	rig.position = hero.position.lerp(Vector3(0, 0, -0.5), 0.5)
	dice.position = DICE_REST
	dice.rotation_degrees = Models.die_rotation(1)
	refresh()


func choose_node(lid: String) -> void:
	if not node_open(lid):
		return
	_start_level(lid, last_carry)
	_show_panel("board")


## A node opens when the node before it in the same region is cleared. Regions do not depend on each other.
func node_open(lid: String) -> bool:
	var l := level_info(lid)
	if l.is_empty():
		return false
	if int(l.index) == 0:
		return true
	return cleared.has(region_levels(l.region)[int(l.index) - 1].id)


## One chest beside each mystery tile, on the outer side like the tower pads, front turned toward the board.
func _build_chests() -> void:
	for c in chests.values():
		c.queue_free()
	chests.clear()
	for t in engine.mystery_tiles():
		var out := outward(t)
		var c := Models.chest("wood")
		c.position = tile_pos(t) + out * TILE * 1.25 + Vector3(0, 0.0, 0)
		c.rotation.y = atan2(out.x, out.z)
		var tag := _flat_label("", 80, Color("ffffff"))
		tag.outline_size = 14
		tag.outline_modulate = Color(0.1, 0.1, 0.15)
		tag.position = Vector3(0, 1.1, 0)
		tag.rotation_degrees = Vector3(0, 0, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.visible = false
		c.add_child(tag)
		c.set_meta("tag", tag)
		add_child(c)
		chests[t] = c
	_sync_chests()


## Chests stay on the board at one fixed size. While one recharges it is dimmed and shows how many rolls are left.
## (The engine is already ahead of the animation, so this only runs once a roll has finished playing.)
func _sync_chests() -> void:
	for t in chests:
		var left: int = int(engine.state.chest_ready_at.get(t, 0)) - engine.state.rolls_used
		var c: Node3D = chests[t]
		var tag: Label3D = c.get_meta("tag")
		var cooling := left > 0
		tag.visible = cooling
		tag.text = str(left)
		for m in c.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_overlay = CHEST_DIM if cooling else null
		if cooling:
			var lid: Node3D = c.get_meta("lid")
			lid.rotation.x = 0.0
			(c.get_meta("inner") as MeshInstance3D).visible = false


## The hero lands beside a chest: it rattles, the lid swings up, the reward rises out spinning and pops.
func _play_chest(e: Dictionary) -> void:
	var c: Node3D = chests.get(e.tile)
	if c == null:
		return
	var base: Vector3 = c.position
	var lid: Node3D = c.get_meta("lid")
	var inner: MeshInstance3D = c.get_meta("inner")
	var tint: Color = Models.CHESTS[e.rarity].glow
	var rt := create_tween()
	for i in 4:
		rt.tween_property(c, "rotation:z", 0.05 if i % 2 == 0 else -0.05, 0.05 / anim_speed)
	rt.tween_property(c, "rotation:z", 0.0, 0.04 / anim_speed)
	await rt.finished
	inner.visible = true
	var lt := create_tween()
	lt.tween_property(lid, "rotation:x", deg_to_rad(110.0), 0.25 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	vfx.confetti(base + Vector3(0, 0.9, 0), 26)
	vfx.sparkles(base + Vector3(0, 1.0, 0), tint, 8, 1.3)
	await lt.finished
	var kind: String = {"coins": "coins", "scroll": "ticket", "card": "card", "fire": "fire", "gem": "gem"}[e.reward]
	var rw := Models.reward(kind)
	rw.position = base + Vector3(0, 0.7, 0)
	rw.scale = Vector3.ONE * 0.3
	add_child(rw)
	var up := create_tween().set_parallel(true)
	up.tween_property(rw, "position:y", base.y + 2.3, 0.6 / anim_speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	up.tween_property(rw, "scale", Vector3.ONE * 1.9, 0.6 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.tween_property(rw, "rotation:y", TAU * 2.0, 0.9 / anim_speed)
	if e.reward == "gem":
		for i in 8:
			var co := Models.reward("coins")
			co.scale = Vector3.ONE * 0.6
			co.position = base + Vector3(0, 0.7, 0)
			add_child(co)
			var ang := float(i) / 8.0 * TAU
			var ct := create_tween().set_parallel(true)
			ct.tween_property(co, "position", base + Vector3(cos(ang) * 1.3, 0.2, sin(ang) * 1.3), 0.7 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ct.tween_property(co, "rotation:x", TAU * 2.0, 0.7 / anim_speed)
			ct.chain().tween_callback(co.queue_free).set_delay(0.3 / anim_speed)
	await _wait(0.75)
	var label := ""
	match e.reward:
		"coins": label = "+%d PICKS" % e.gold
		"gem": label = "JACKPOT! +%d PICKS" % e.gold
		"scroll": label = "+1 GIG TICKET"
		"card": label = "NEW TOWER!" if e.found else "+1 CARD"
		"fire": label = "FREE ATTACK!"
	match e.reward:
		"coins": _reward_popup(base + Vector3(0, 3.3, 0), "res://assets/ui/icon_coin.png", "+%d" % int(e.gold), Color("ffd400"))
		"gem": _reward_popup(base + Vector3(0, 3.3, 0), "res://assets/ui/icon_coin.png", "+%d" % int(e.gold), Color("ff2d95"))
		"scroll": _reward_popup(base + Vector3(0, 3.3, 0), "res://assets/ui/icon_scroll.png", "+1", Color("b6ff2e"))
		"card": _reward_popup(base + Vector3(0, 3.3, 0), "res://assets/ui/icon_card.png", "+1", Color("19e3ff"))
		_: vfx.float_text(base + Vector3(0, 3.3, 0), label, Color("ffd23f"), 56)
	vfx.sparkles(rw.position, Color("ffd400"), 10, 1.4)
	if e.reward == "coins" or e.reward == "gem":
		_fly_gold_burst(rw.position, int(e.gold), 8 if e.reward == "coins" else 12)
	elif e.reward == "scroll":
		_fly_to_hud(rw.position, "res://assets/ui/icon_scroll.png", "scroll")
	elif e.reward == "card":
		_fly_to_hud(rw.position, "res://assets/ui/icon_card.png", "profile")
	rw.queue_free()
	lid.rotation.x = 0.0
	inner.visible = false
	_say("Mystery chest: %s" % label)
	refresh()
	await _wait(0.3)


## "icon +N" popping up over a chest: it scales in, hangs for a moment, drifts up and fades out.
func _reward_popup(pos: Vector3, icon_path: String, amount: String, color: Color, size := 1.0) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var spr := Sprite3D.new()
	spr.texture = load(icon_path)
	spr.pixel_size = 0.85 / float(spr.texture.get_width())
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.no_depth_test = true
	spr.shaded = false
	spr.position = Vector3(-0.85, 0, 0)
	n.add_child(spr)
	var l := Label3D.new()
	l.text = amount
	l.font_size = 96
	l.pixel_size = 0.011
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 24
	l.outline_modulate = Color("0e0e12")
	l.modulate = color
	l.position = Vector3(0.25, 0, 0)
	n.add_child(l)
	n.scale = Vector3.ONE * 0.2 * size
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 1.15 * size, 0.25 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector3.ONE * size, 0.1 / anim_speed)
	tw.tween_interval(0.5 / anim_speed)
	tw.set_parallel(true)
	tw.tween_property(n, "position:y", pos.y + 1.2, 0.7 / anim_speed).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "modulate:a", 0.0, 0.7 / anim_speed)
	tw.tween_property(l, "modulate:a", 0.0, 0.7 / anim_speed)
	tw.chain().tween_callback(n.queue_free)


func _gold_now() -> int:
	return gold_hold if gold_hold >= 0 else int(engine.state.gold)


## One gold event of the roll being played back: the bar goes up by that amount.
func _gold_add(amount: int) -> void:
	if gold_hold >= 0:
		gold_hold += amount
	_show_gold(_gold_now())


func _show_gold(v: int) -> void:
	gold_label.text = str(v)
	for tb in top_bars:
		tb.gold_label.text = str(v)


## Coins pour out of a chest and fly one after another to the gold cell. The number in the bar stays put until
## the first coin lands, then counts up with every coin, and ends on the real amount.
func _fly_gold_burst(world_pos: Vector3, amount: int, coins: int) -> void:
	var start := gold_hold if gold_hold >= 0 else int(engine.state.gold) - amount
	gold_hold = start
	_burst_active = true
	var landed := [0]
	for i in coins:
		get_tree().create_timer(0.07 * float(i) / anim_speed).timeout.connect(func():
			var jitter := Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.5), randf_range(-0.6, 0.6))
			_fly_to_hud(world_pos + jitter, "res://assets/ui/icon_coin.png", "coin", func():
				landed[0] += 1
				if landed[0] >= coins:
					_burst_active = false
					gold_hold = -1
					_show_gold(int(engine.state.gold))
				else:
					_show_gold(start + int(round(float(amount) * float(landed[0]) / float(coins))))))


## A pickup lifts off the board and flies in an arc to the top bar ("profile" or a currency), which bumps on arrival.
func _fly_to_hud(world_pos: Vector3, icon_path: String, kind: String, on_arrive := Callable()) -> void:
	var bar: TopBar = null
	for tb in top_bars:
		if tb.is_visible_in_tree():
			bar = tb
			break
	if bar == null or cam == null:
		if on_arrive.is_valid():
			on_arrive.call()
		return
	_fly_from_screen(cam.unproject_position(world_pos), icon_path, kind, on_arrive)


## The same flight from a point on the screen (used by the win panel's reward rows).
func _fly_from_screen(from2: Vector2, icon_path: String, kind: String, on_arrive := Callable()) -> void:
	var bar: TopBar = null
	for tb in top_bars:
		if tb.is_visible_in_tree():
			bar = tb
			break
	if bar == null:
		if on_arrive.is_valid():
			on_arrive.call()
		return
	var to2 := bar.target_center(kind)
	var spr := TextureRect.new()
	spr.texture = load(icon_path)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.size = Vector2(64, 64)
	spr.pivot_offset = Vector2(32, 32)
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spr.z_index = 200
	spr.top_level = true
	bar.add_child(spr)
	spr.global_position = from2 - Vector2(32, 32)
	var mid := (from2 + to2) * 0.5 + Vector2(-80 if to2.x < from2.x else 80, 40)
	var tw := create_tween()
	tw.tween_interval(0.35 / anim_speed)
	tw.tween_method(func(t: float):
		if not is_instance_valid(spr):
			return
		var a := from2.lerp(mid, t)
		var b := mid.lerp(to2, t)
		spr.global_position = a.lerp(b, t) - Vector2(32, 32)
		spr.scale = Vector2.ONE * lerpf(1.15, 0.5, t)
		spr.rotation = t * TAU * 0.6, 0.0, 1.0, 0.7 / anim_speed).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(spr):
			spr.queue_free()
		if is_instance_valid(bar):
			bar.bump(kind)
		if on_arrive.is_valid():
			on_arrive.call())


func _region_name() -> String:
	for r in world.regions:
		if r.id == level_info(level_id).region:
			return r.name
	return "Node"


func refresh() -> void:
	var s := engine.state
	if (twox_glow != null or twox_chip != null) and float(s.get("attack_mult", 1.0)) <= 1.0:
		_twox_off("quiet")
	node_label.text = "%s  %d  %s" % [_region_name(), level_index + 1, level_info(level_id).node]
	gold_label.text = str(_gold_now())
	scroll_label.text = str(s.scrolls)
	dust_label.text = str(s.sundust)
	for tb in top_bars:
		tb.gold_label.text = str(_gold_now())
		tb.scroll_label.text = str(s.scrolls)
		tb.dust_label.text = str(s.sundust)
		tb._update()
	if map_screen != null:
		map_screen.refresh()
	_refresh_boost_strip()
	if gift_icon != null:
		gift_icon.set_count(Gifts.inbox_count(engine))
	rolls_label.text = "%d / %d" % [maxi(0, s.round_limit - s.rolls_used), s.round_limit]
	rolls_bar.max_value = s.round_limit
	rolls_bar.value = maxi(0, s.round_limit - s.rolls_used)
	_update_bars()
	_update_unlock_hint()

	for t in pads:
		var pad: Dictionary = s.pads[t]
		if pad.weapon == "":  # its tower was taken off in the Towers tab
			var pe: Dictionary = pads[t]
			if pe.weapon != null:
				pe.weapon.queue_free()
				pe.weapon = null
			pe.weapon_id = ""
			pe["look"] = ""
			pe.base.material_override = Models.mat(Color("2a2d36"), 0.0, 0.8)
			pe.rim.visible = false
			pe.price.visible = false
			pe.lock.visible = false
			pe.brackets.visible = true
			pe.badge.visible = false
			continue
		var w := engine.weapon_def(pad.weapon)
		var col: Color = ELEMENT_COLORS[w.element]
		var p: Dictionary = pads[t]
		var base: MeshInstance3D = p.base
		var look := "%s:%d" % [pad.weapon, clampi(int(pad.level), 1, 5)]
		if p.weapon != null and p.get("look", "") != look:  # a different tower, or a new level: rebuild it
			p.weapon.queue_free()
			p.weapon = null
		p.weapon_id = pad.weapon
		if pad.unlocked:
			base.material_override = Models.mat(Color("23252c"), 0.0, 0.6)
			p.rim.material_override = Models.mat(col, 0.9, 0.4)
			p.price.visible = false
			p.lock.visible = false
			p.brackets.visible = false
			p.rim.visible = true
			if p.weapon == null:
				var wn := TowerModels.build(str(w.element), Threats.role_of(engine, str(w.id)), Threats.anti_air(engine, str(w.id)), int(w.get("tier", 1)), int(pad.level))
				p["look"] = look
				wn.rotation.y = atan2(outward(t).x, outward(t).z)  # the weapon faces the middle of the board
				wn.position = Vector3(0, 0.08, 0)
				p.area.add_child(wn)
				p.weapon = wn
				wn.scale = Vector3.ONE * 0.05
				create_tween().tween_property(wn, "scale", Vector3.ONE, 0.35 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if p.weapon.scale.x > 0.5:
				p.weapon.scale = Vector3.ONE
			p.badge.visible = true
			var maxed: bool = pad.level >= engine.pad_max_level(t)
			p.badge_text.text = "MAX" if maxed else str(engine.pad_upgrade_cost(t))
			p.badge_arrow.visible = not maxed
			_pad_state_look(t, p, pad)
		else:
			base.material_override = Models.mat(Color("2a2d36"), 0.0, 0.8)
			p.brackets.visible = true
			p.rim.visible = false
			p.price.visible = true
			p.price.text = "%d" % engine.pad_unlock_cost(t)
			_layout_price(p)
			p.lock.visible = true
			p.badge.visible = false

	hero_screen.refresh()
	tower_screen.refresh()
	HeroGear.dress_if_changed(hero, engine)
	_update_weak_tag()

	for i in enemy_nodes.size():
		# while a roll plays back the state is already at its end: a boss the roll kills (a chest's free attack, say)
		# must stay on screen until its own defeat animation, not vanish before the attack that kills it
		if _in_playback and s.enemies[i].life <= 0:
			continue
		enemy_nodes[i].node.visible = s.enemies[i].life > 0 and not s.enemies[i].get("burrowed", false)
	_update_boss_tags()

	# while a roll is being played back the state is already at the end of the roll, so drawing the hazards now would
	# show them before the demon throws them (or after they were cleansed); the events add and remove them in order
	if not _in_playback:
		for t in hazard_nodes.keys():
			if not s.hazards.has(t):
				hazard_nodes[t].queue_free()
				hazard_nodes.erase(t)
		for t in s.hazards:
			if not hazard_nodes.has(t):
				_add_hazard_node(t, s.hazards[t].element, s.hazards[t].kind, false, int(s.hazards[t].get("tier", 0)))
	_sync_2x(false)
	_sync_scroll(false)
	_sync_card(false)

	var locked: bool = busy or s.status != "playing"
	roll_button.disabled = locked and panel == "board"
	roll_button.modulate = Color(1, 1, 1, 0.65) if roll_button.disabled else Color.WHITE


func _tint_button(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override("normal", UiKit.plate("tint", 22.0, color))
	var hv := UiKit.plate("tint", 22.0, color)
	hv.modulate_color = Color(1.08, 1.08, 1.08)
	b.add_theme_stylebox_override("hover", hv)
	var pr := UiKit.plate("tint", 22.0, color)
	pr.modulate_color = Color(0.8, 0.78, 0.75)
	b.add_theme_stylebox_override("pressed", pr)
	var ds := UiKit.plate("tint", 22.0, color)
	ds.modulate_color = Color(0.7, 0.7, 0.7)
	b.add_theme_stylebox_override("disabled", ds)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("e8e0d0"))
	b.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.0, 0.85))
	b.add_theme_constant_override("outline_size", 5)


## When the hero stands on a locked weapon tile, make that pad pulse and say "tap to unlock".
func _update_unlock_hint() -> void:
	if unlock_hint == null:
		unlock_hint = Node3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(0.55, 0.5, 0.1)
		var arrow := _gem(unlock_hint, pr, Color("ffe066"), Vector3(0, 2.1, 0), Vector3(0, 45, 180))
		Models.loop_prop(arrow, "position:y", 2.0, 2.3, 0.5)
		add_child(unlock_hint)
		unlock_hint.visible = false
	var here: int = engine.state.hero.pos
	var show: bool = engine.state.status == "playing" and engine.state.pads.has(here) and not engine.state.pads[here].unlocked \
		and pads.has(here) and not busy
	unlock_hint.visible = show
	# the white corner brackets around the coin and price pulse while the hero stands on the pad
	var want: int = here if show else -1
	if want != hint_tile:
		if hint_tween != null:
			hint_tween.kill()
			hint_tween = null
		if hint_tile >= 0 and pads.has(hint_tile):
			pads[hint_tile].brackets.scale = Vector3.ONE
		hint_tile = want
		if want >= 0:
			var br: Node3D = pads[want].brackets
			hint_tween = br.create_tween().set_loops()  # bound to the pad brackets so it ends if they are deleted
			hint_tween.tween_property(br, "scale", Vector3(1.22, 1.0, 1.22), 0.45).set_trans(Tween.TRANS_SINE)
			hint_tween.tween_property(br, "scale", Vector3(0.92, 1.0, 0.92), 0.45).set_trans(Tween.TRANS_SINE)
	if show:
		unlock_hint.position = pads[here].area.position + Vector3(0, 0.25, 0)
		var afford: bool = engine.state.gold >= engine.pad_unlock_cost(here)
		((unlock_hint.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("ffe066") if afford else Color("ff6b6b")


## Role icon, health pips and a broken look for one unlocked tower pad.
func _pad_state_look(t: int, p: Dictionary, pad: Dictionary) -> void:
	var role: String = Threats.role_of(engine, pad.weapon)
	var aa: bool = Threats.anti_air(engine, pad.weapon)
	var key := "%s|%s" % [role, aa]
	if not p.has("role_tag") or p.get("role_key", "") != key:
		if p.has("role_tag"):
			p.role_tag.queue_free()
		var rt := _role_icon(role, aa)
		rt.position = Vector3(0, 2.15, 0)
		p.area.add_child(rt)
		p["role_tag"] = rt
		p["role_key"] = key
	if not p.has("hp_tag"):
		var ht := Node3D.new()
		ht.position = Vector3(0, 1.7, 0)
		p.area.add_child(ht)
		p["hp_tag"] = ht
	var broken: bool = pad.get("broken", false)
	var wrecked: bool = pad.get("destroyed", false)
	var hurt: bool = Threats.pad_needs_repair(engine, t)
	if wrecked and not p.has("rubble"):
		# a destroyed pad: the tower is gone for good, a heap of scrap stays
		p.weapon.visible = false
		var heap := Node3D.new()
		p.area.add_child(heap)
		for k in 5:
			var chunk := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.45, 0.28, 0.4) * (0.6 + 0.2 * k)
			chunk.mesh = cm
			chunk.material_override = Models.mat([Color("2c2f36"), Color("8a8f9c"), Color("e9e4d2"), Color("ffe03a"), Color("2c2f36")][k], 0.0, 0.8)
			chunk.position = Vector3(cos(k * 1.9) * 0.35, 0.2 + 0.07 * k, sin(k * 1.9) * 0.3)
			chunk.rotation = Vector3(0.3 * k, k * 1.3, 0.2 * k)
			heap.add_child(chunk)
		p["rubble"] = heap
	elif not wrecked and p.has("rubble"):
		p.rubble.queue_free()
		p.erase("rubble")
		p.weapon.visible = true
	# a damaged tower leans more the more it is hurt; a broken one slumps and smokes
	var miss := 1.0 - float(pad.hp) / maxf(1.0, float(pad.max_hp))
	var tilt := 24.0 if broken else (5.0 + 13.0 * miss if hurt else 0.0)
	if int(p.get("tilt_node", 0)) != p.weapon.get_instance_id():
		p["tilt_node"] = p.weapon.get_instance_id()
		p["tilt"] = 0.0
	if absf(float(p.tilt) - tilt) > 0.1:
		p["tilt"] = tilt
		var lean := create_tween().set_parallel(true)
		lean.tween_property(p.weapon, "rotation_degrees:z", tilt, 0.35 / anim_speed).set_trans(Tween.TRANS_BACK)
		lean.tween_property(p.weapon, "rotation_degrees:x", tilt * 0.35, 0.35 / anim_speed)
	# a hurt, jammed or wrecked tower leaves a crack in the floor that stays until it is repaired
	var cracked: bool = hurt or wrecked
	if cracked and not p.has("floor_cracks"):
		p["floor_cracks"] = _floor_cracks(p.area, t)
	elif not cracked and p.has("floor_cracks"):
		if is_instance_valid(p.floor_cracks):
			p.floor_cracks.queue_free()
		p.erase("floor_cracks")
	var smoke_key := 2 if broken else (1 if hurt else 0)
	if int(p.get("smoke_key", 0)) != smoke_key:
		p["smoke_key"] = smoke_key
		if p.has("smoke") and is_instance_valid(p.smoke):
			p.smoke.queue_free()
			p.erase("smoke")
		if smoke_key > 0:
			p["smoke"] = vfx.dust(p.area.position + Vector3(0, 1.1, 0), 0.5 if smoke_key == 1 else 0.9, Color("6a6560"), 4 if smoke_key == 1 else 8, true)
	p.hp_tag.visible = hurt and not wrecked
	var frac: float = float(pad.hp) / maxf(1.0, float(pad.max_hp))
	_pips(p.hp_tag, int(pad.hp), int(pad.max_hp), Color("ff6b6b") if frac <= 0.34 else (Color("ffd27a") if frac < 1.0 else Color("7dff9a")), Color("3a3a3a"), 0.08, 0.22)
	var plate: StandardMaterial3D = p.badge_plate.material_override
	plate.albedo_color = Color("4a4d55") if wrecked else (Color("d9542a") if hurt else Color("3aa845"))
	if wrecked:
		p.badge_text.text = "X"
		p.badge_arrow.visible = false
	elif hurt:
		p.badge_text.text = str(Threats.repair_cost(engine, t))
		p.badge_arrow.visible = false


## A crack in the floor under a tower: dark lines spreading out from the middle, with a few short branches. They grow in
## when the tower is first hurt and then stay (they live under the pad, so they go when the tower is repaired).
func _floor_cracks(area: Node3D, tile: int) -> Node3D:
	var root_n := Node3D.new()
	root_n.position = Vector3(0, 0.1, 0)
	area.add_child(root_n)
	var rng := RandomNumberGenerator.new()
	rng.seed = tile * 977 + 5
	var mat := Models.unshaded(Color("0e0e12"))
	var rays := 7
	for i in rays:
		var a := float(i) / rays * TAU + rng.randf_range(-0.25, 0.25)
		var length := rng.randf_range(0.9, 1.5)
		_crack_line(root_n, Vector2.ZERO, a, length, 0.09, mat)
		if i % 2 == 0:  # a short branch off the middle of the ray
			var at := Vector2(cos(a), sin(a)) * length * rng.randf_range(0.4, 0.6)
			_crack_line(root_n, at, a + rng.randf_range(0.5, 0.9) * (1.0 if i % 4 == 0 else -1.0), length * 0.45, 0.06, mat)
	root_n.scale = Vector3(0.05, 1.0, 0.05)
	create_tween().tween_property(root_n, "scale", Vector3.ONE, 0.3 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root_n


func _crack_line(parent: Node3D, from: Vector2, angle: float, length: float, width: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.02, width)
	m.mesh = bm
	m.material_override = mat
	m.position = Vector3(from.x + cos(angle) * length * 0.5, 0, from.y + sin(angle) * length * 0.5)
	m.rotation.y = -angle
	parent.add_child(m)


## Riot plates: four pink riot shields circle the demon while a shield rig protects it. Each plate is a pink slab with a
## black outline, a white handle strip and a rivet, like the plates the Shield Rigs carry. Pink is not an element colour.
func _shield_bubble(i: int, on: bool) -> void:
	var en: Dictionary = enemy_nodes[i]
	if on and not en.has("bubble"):
		var b := Node3D.new()
		b.position = Vector3(0, 1.2, 0)
		en.node.add_child(b)
		for k in 4:
			var holder := Node3D.new()
			holder.rotation.y = k * PI * 0.5
			b.add_child(holder)
			var plate := Node3D.new()
			plate.position = Vector3(0, 0, 1.75)
			holder.add_child(plate)
			var out := MeshInstance3D.new()
			var om := BoxMesh.new()
			om.size = Vector3(0.9, 1.2, 0.2)
			out.mesh = om
			var omat := Models.unshaded(Color("0e0e12"))
			omat.cull_mode = BaseMaterial3D.CULL_FRONT
			out.material_override = omat
			plate.add_child(out)
			var slab := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.74, 1.04, 0.14)
			slab.mesh = sm
			slab.material_override = Models.unshaded(Color("ff7ab8"))
			plate.add_child(slab)
			var strip := MeshInstance3D.new()
			var stm := BoxMesh.new()
			stm.size = Vector3(0.12, 0.6, 0.02)
			strip.mesh = stm
			strip.material_override = Models.unshaded(Color("ffffff"))
			strip.position = Vector3(-0.2, -0.05, 0.08)
			plate.add_child(strip)
			var rivet := MeshInstance3D.new()
			var rm := SphereMesh.new()
			rm.radius = 0.07
			rm.height = 0.14
			rivet.mesh = rm
			rivet.material_override = Models.unshaded(Color("0e0e12"))
			rivet.position = Vector3(0.18, 0.28, 0.08)
			plate.add_child(rivet)
			# the plates bob a little, each out of step with the next
			var bob := plate.create_tween().set_loops()
			bob.tween_property(plate, "position:y", 0.12, (0.8 + 0.1 * k) / anim_speed).set_trans(Tween.TRANS_SINE)
			bob.tween_property(plate, "position:y", -0.12, (0.8 + 0.1 * k) / anim_speed).set_trans(Tween.TRANS_SINE)
		en["bubble"] = b
		b.scale = Vector3.ONE * 0.2
		var bt := b.create_tween()
		bt.tween_property(b, "scale", Vector3.ONE, 0.45 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_callback(func():
			var spin := b.create_tween().set_loops()
			spin.tween_property(b, "rotation:y", b.rotation.y + TAU, 7.0 / anim_speed))
		vfx.sparkles(en.node.position + Vector3(0, 1.3, 0), Color("ff7ab8"), 6, 1.4, 0.26)
	elif not on and en.has("bubble"):
		vfx.burst(en.node.position + Vector3(0, 1.4, 0), "water", 1.6)
		for k in 8:
			vfx.junk(en.node.position + Vector3(0, 1.3, 0), 3, 1.0, [Color("ff7ab8"), Color("0e0e12"), Color("ffffff")])
		en.bubble.queue_free()
		en.erase("bubble")


## A hit on the plates: they swell and snap back.
func _plates_clang(i: int) -> void:
	if not enemy_nodes.has(i) or not enemy_nodes[i].has("bubble"):
		return
	var b: Node3D = enemy_nodes[i].bubble
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3.ONE * 1.18, 0.07 / anim_speed)
	tw.tween_property(b, "scale", Vector3.ONE, 0.16 / anim_speed).set_trans(Tween.TRANS_BACK)


## A flat ring (or an arc of one, between two angles in radians) in the XY plane.
static func _ring_mesh(r_out: float, r_in: float, a0 := 0.0, a1 := TAU) -> ArrayMesh:
	var verts := PackedVector3Array()
	var steps := 48
	for i in steps:
		var t0 := lerpf(a0, a1, float(i) / steps)
		var t1 := lerpf(a0, a1, float(i + 1) / steps)
		var o0 := Vector3(cos(t0), sin(t0), 0) * r_out
		var o1 := Vector3(cos(t1), sin(t1), 0) * r_out
		var i0 := Vector3(cos(t0), sin(t0), 0) * r_in
		var i1 := Vector3(cos(t1), sin(t1), 0) * r_in
		verts.append_array([o0, o1, i0, o1, i1, i0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Over each demon, in pictures: form pips, armour plates, altitude bar, phase flames and its current element.
func _update_boss_tags() -> void:
	for i in enemy_nodes.size():
		var en: Dictionary = engine.state.enemies[i]
		var hud: Node3D = enemy_nodes[i].hud
		for c in hud.get_children():
			c.queue_free()
		# the plates are up while a shield rig is alive and its shield has not been ripped off (Fan Cannon)
		var shielded := not Threats._shielders(engine).is_empty()
		_shield_bubble(i, shielded and en.life > 0)
		if en.life <= 0:
			continue
		var y := 0.0
		if int(en.get("stage", 0)) > 0:
			var row := Node3D.new()
			hud.add_child(row)
			_pips(row, int(en.stage), 4, Color("ffd23f"))
			y += 0.35
		if en.has("plates") and not (en.plates as Dictionary).is_empty():
			var k := 0
			var n_pl: int = (en.max_plates as Dictionary).size()
			for el in en.max_plates:
				var left := int(en.plates.get(el, 0))
				var frac := float(left) / maxf(1.0, float(en.max_plates[el]))
				var pos := Vector3((float(k) - float(n_pl - 1) / 2.0) * 0.5, y, 0)
				if left > 0:
					_gem(hud, Models.cyl(0.2, 0.2, 0.05, 16), vfx.color_of(str(el)).lightened(0.1), pos, Vector3(90, 0, 0))
					_gem(hud, Models.cyl(0.26, 0.26, 0.03, 16), Color("e8e8f0"), pos + Vector3(0, 0, -0.03), Vector3(90, 0, 0)).scale = Vector3(1, 1, 0.6 + 0.4 * frac)
				else:
					_gem(hud, _ball(0.06), Color("555555"), pos)
				k += 1
			y += 0.4
		if en.has("max_altitude"):
			var grounded := int(en.get("grounded", 0)) > 0
			var frac2 := 1.0 if grounded else float(en.altitude) / maxf(1.0, float(en.max_altitude))
			_gem(hud, Models.box(Vector3(1.0, 0.12, 0.04)), Color("2a2a2a"), Vector3(0, y, 0))
			var fill := _gem(hud, Models.box(Vector3(1.0, 0.12, 0.05)), Color("ff6b6b") if grounded else Color("8fd8ff"), Vector3(-0.5 * (1.0 - frac2), y, 0.01))
			fill.scale.x = maxf(0.02, frac2)
			y += 0.3
		if int(en.get("phase", 1)) > 1:
			for k in int(en.phase) - 1:
				_gem(hud, Models.cyl(0.0, 0.11, 0.3, 5), Color("ff6a2a"), Vector3((float(k) - float(int(en.phase) - 2) / 2.0) * 0.28, y, 0))
			y += 0.3
		if en.has("cycle") and (en.powers.has("cycle") or (en.powers.has("phases") and int(en.get("phase", 1)) == 3)):
			_gem(hud, _ball(0.17), vfx.color_of(str(en.cycle)), Vector3(0, y, 0))
			y += 0.3
		_face_cam(hud)


## A purple tag over the hero while a weakening splash is in effect for the next roll.
func _update_weak_tag() -> void:
	if weak_tag == null:
		# a purple ring that turns slowly above the head while the next weapon hit is weakened
		weak_tag = Node3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.36
		_gem(weak_tag, tm, Color("b88aff"))
		_gem(weak_tag, _ball(0.1), Color("d9c2ff"))
		weak_tag.position = Vector3(0, 2.3, 0)
		hero.add_child(weak_tag)
		var spin := weak_tag.create_tween().set_loops()
		spin.tween_property(weak_tag, "rotation:y", TAU, 1.6)
	var h: Dictionary = engine.state.hero
	weak_tag.visible = h.weak > 0.0
	_status_fx(int(h.get("burn", 0)) > 0, int(h.get("frozen", 0)) > 0)


## Flames and ice that stay on the hero for as long as the status lasts.
func _status_fx(burning: bool, frozen: bool) -> void:
	if burning and hero_fire == null:
		hero_fire = vfx.ambient("fire", Color("ff8a2a"), 0.2)
		hero_fire.position = Vector3(0, 0.6, 0)
		hero.add_child(hero_fire)
	elif not burning and hero_fire != null:
		hero_fire.queue_free()
		hero_fire = null
	if frozen and hero_ice == null:
		hero_ice = Node3D.new()
		var shell := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.8
		sm.height = 1.6
		shell.mesh = sm
		var mt := Models.mat(Color("bfeaff"), 0.4, 0.2)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color.a = 0.5
		shell.material_override = mt
		shell.position = Vector3(0, 0.8, 0)
		hero_ice.add_child(shell)
		for i in 5:
			var spike := MeshInstance3D.new()
			spike.mesh = Models.cyl(0.0, 0.16, 0.7, 5)
			spike.material_override = Models.mat(Color("e4f6ff"), 0.5, 0.2)
			var a := float(i) / 5.0 * TAU
			spike.position = Vector3(cos(a) * 0.7, 0.35, sin(a) * 0.7)
			spike.rotation_degrees = Vector3(sin(a) * 25.0, 0, -cos(a) * 25.0)
			hero_ice.add_child(spike)
		hero.add_child(hero_ice)
	elif not frozen and hero_ice != null:
		vfx.burst(hero.position + Vector3(0, 0.8, 0), "water", 1.4)
		hero_ice.queue_free()
		hero_ice = null


func _update_bars() -> void:
	var s := engine.state
	hero_bar.max_value = engine.max_life()
	hero_bar.value = s.hero.life
	hero_ghost.max_value = hero_bar.max_value
	hero_ghost.value = s.hero.life
	hero_bar_label.text = "%d / %d" % [s.hero.life, engine.max_life()]
	var target := {}
	for e in s.enemies:
		if e.life > 0:
			target = e
			break
	if target.is_empty():
		target = s.enemies[s.enemies.size() - 1]
	enemy_bar.max_value = target.max_life
	enemy_bar.value = target.life
	enemy_ghost.max_value = enemy_bar.max_value
	enemy_ghost.value = target.life
	enemy_bar_label.text = "%d / %d" % [target.life, target.max_life]


func _sync_scroll(pop: bool) -> void:
	var t: int = engine.state.scroll_tile
	if t < 0:
		if scroll_node != null:
			scroll_node.queue_free()
			scroll_node = null
	elif scroll_node == null:
		scroll_node = Models.scroll()
		scroll_node.position = tile_pos(t) + Vector3(0, 0.1, 0)
		add_child(scroll_node)
		if pop:
			scroll_node.scale = Vector3.ONE * 0.05
			create_tween().tween_property(scroll_node, "scale", Vector3.ONE, 0.4 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync_card(pop: bool) -> void:
	var t: int = engine.state.card_tile
	var id: String = engine.state.card_tower
	if t < 0 or (card_node != null and card_node_tower != id):
		if card_node != null:
			card_node.queue_free()
			card_node = null
	if t >= 0 and card_node == null:
		card_node_tower = id
		card_node = Models.tower_card(engine.weapon_def(id).element)
		card_node.position = tile_pos(t) + Vector3(0, 0.1, 0)
		add_child(card_node)
		if pop:
			card_node.scale = Vector3.ONE * 0.05
			create_tween().tween_property(card_node, "scale", Vector3.ONE, 0.4 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_hazard_node(tile: int, element: String, kind: String, pop := false, tier := 0) -> void:
	_remove_hazard(tile, false)
	var node := Node3D.new()
	# an irregular splat on the tile, like a blob that landed and splashed: a dark layer under a lighter one
	var tex: Texture2D = load("res://assets/ui/splat.png")
	var m := MeshInstance3D.new()
	var edge := MeshInstance3D.new()
	var base_col: Color = Models.hazard_color(element, kind, tier)
	var spin := randf() * TAU
	for layer in 2:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (1.65 if layer == 0 else 1.2)
		q.orientation = PlaneMesh.FACE_Y
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = tex
		sm.albedo_color = base_col.darkened(0.08) if layer == 0 else base_col
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.roughness = 0.3
		sm.emission_enabled = true
		sm.emission = base_col
		sm.emission_energy_multiplier = 0.35 if layer == 0 else 0.2
		var mi := m if layer == 0 else edge
		mi.mesh = q
		mi.material_override = sm
		mi.rotation.y = spin + (0.0 if layer == 0 else 1.9)
		mi.position.y = 0.0 if layer == 0 else 0.015
		node.add_child(mi)
	# the tile under a hazard dims, so the splat stands out on grey and on gold alike
	var wash := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2.ONE * TILE * 0.93
	wq.orientation = PlaneMesh.FACE_Y
	wash.mesh = wq
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(0.02, 0.02, 0.05, 0.55)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wash.material_override = wm
	wash.position.y = -0.006
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(wash)
	# glowing splat: the top layer is brighter and self-lit
	var em := edge.material_override as StandardMaterial3D
	em.albedo_color = base_col
	em.emission = base_col
	em.emission_energy_multiplier = 0.45
	# the sparkle sits above the splat, in a lighter shade of it, so the splat does not hide it
	node.add_child(vfx.ambient(element, base_col, 0.45))
	var raised := _hazard_raised(kind, base_col)
	var glyph := _hazard_glyph(kind, base_col)
	if raised != null:
		node.add_child(raised)
		glyph.queue_free()
		glyph = null
	else:
		glyph.position = Vector3(0, 1.0, 0)
		if kind == "weaken":
			# a dark badge behind the arrow so it reads against any tile
			_gem(glyph, Models.cyl(0.36, 0.36, 0.04, 16), Color("5a22b8"), Vector3(0, 0, -0.04), Vector3(90, 0, 0))
		node.add_child(glyph)
	node.position = tile_pos(tile) + Vector3(0, 0.14, 0)
	add_child(node)
	if glyph != null:
		_face_cam(glyph)
	hazard_nodes[tile] = node
	_set_2x_disabled(tile, true, true)
	# a gentle pulse so it reads as "live"
	var loop := node.create_tween().set_loops()
	loop.tween_property(edge, "scale", Vector3(1.1, 1.0, 1.1), 0.7 / anim_speed).set_trans(Tween.TRANS_SINE)
	loop.tween_property(edge, "scale", Vector3(0.92, 1.0, 0.92), 0.7 / anim_speed).set_trans(Tween.TRANS_SINE)
	if pop:
		node.scale = Vector3.ONE * 0.05
		var bounce := create_tween()
		bounce.tween_property(node, "scale", Vector3.ONE * 1.25, 0.2 / anim_speed).set_ease(Tween.EASE_OUT)
		bounce.tween_property(node, "scale", Vector3.ONE * 0.94, 0.1 / anim_speed)
		bounce.tween_property(node, "scale", Vector3.ONE, 0.1 / anim_speed)
		# the whole tile flashes white, then a white shockwave runs out across the board
		var fl := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = Vector2.ONE * TILE * 0.95
		fq.orientation = PlaneMesh.FACE_Y
		fl.mesh = fq
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1, 1, 1, 0.85)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fl.material_override = fm
		fl.position = Vector3(0, 0.02, 0)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(fl)
		var ft := fl.create_tween()
		ft.tween_property(fm, "albedo_color:a", 0.0, 0.5 / anim_speed)
		ft.tween_callback(fl.queue_free)
		vfx.dust(tile_pos(tile) + Vector3(0, 0.2, 0), 0.6, Color("e8e4d4"), 4)


func _register_2x_tile(tile: int, block: MeshInstance3D, label: Label3D) -> void:
	var top := block.get_child(0) as MeshInstance3D
	var cross := Node3D.new()
	cross.position = tile_pos(tile) + Vector3(0, 0.15, 0)
	cross.rotation_degrees = Vector3(0, 0, 0)
	for sgn in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.03, 0.14)
		bar.mesh = bm
		bar.material_override = Models.unshaded(Color("0e0e12"))
		bar.rotation_degrees = Vector3(0, 45.0 * sgn, 0)
		cross.add_child(bar)
	cross.visible = false
	add_child(cross)
	x2_tiles[tile] = {"block": block, "top": top, "label": label, "cross": cross, "off": false,
		"col_block": (block.material_override as StandardMaterial3D).albedo_color,
		"col_top": (top.material_override as StandardMaterial3D).albedo_color}


## A hazard on a 2X tile switches its bonus off: the tile goes grey, the 2X is struck through. It comes back when the hazard is gone.
func _set_2x_disabled(tile: int, off: bool, animate := true) -> void:
	if not x2_tiles.has(tile):
		return
	var d: Dictionary = x2_tiles[tile]
	if d.off == off:
		return
	d.off = off
	var grey := Color("4a4d55")
	var cb: Color = grey.darkened(0.3) if off else d.col_block
	var ct: Color = grey if off else d.col_top
	var lc: Color = Color("2a2c33") if off else Color("0e0e12")
	var mb := (d.block as MeshInstance3D).material_override as StandardMaterial3D
	var mt := (d.top as MeshInstance3D).material_override as StandardMaterial3D
	var lab: Label3D = d.label
	var cross: Node3D = d.cross
	if not animate:
		mb.albedo_color = cb
		mt.albedo_color = ct
		lab.modulate = lc
		cross.visible = off
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mb, "albedo_color", cb, 0.3 / anim_speed)
	tw.tween_property(mt, "albedo_color", ct, 0.3 / anim_speed)
	tw.tween_property(lab, "modulate", lc, 0.3 / anim_speed)
	var tp := tile_pos(tile)
	if off:
		cross.visible = true
		cross.scale = Vector3.ONE * 2.2
		tw.tween_property(cross, "scale", Vector3.ONE, 0.25 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		vfx.dust(tp + Vector3(0, 0.3, 0), 0.9, Color("8a8f9c"), 6)
		var blk: MeshInstance3D = d.block
		var sh := create_tween()
		for i in 4:
			sh.tween_property(blk, "position:x", tp.x + (0.06 if i % 2 == 0 else -0.06), 0.04 / anim_speed)
		sh.tween_property(blk, "position:x", tp.x, 0.04 / anim_speed)
	else:
		cross.visible = false
		vfx.sparkles(tp + Vector3(0, 0.5, 0), Color("ff2d95"), 8, 1.0)
		var blk2: MeshInstance3D = d.block
		var pop := create_tween()
		pop.tween_property(blk2, "scale", Vector3.ONE * 1.1, 0.1 / anim_speed)
		pop.tween_property(blk2, "scale", Vector3.ONE, 0.12 / anim_speed)


func _sync_2x(animate := false) -> void:
	for t in x2_tiles:
		_set_2x_disabled(t, engine.state.hazards.has(t), animate)


func _remove_hazard(tile: int, restore := true) -> void:
	if restore:
		_set_2x_disabled(tile, false)
	if hazard_nodes.has(tile):
		if is_instance_valid(hazard_nodes[tile]):
			hazard_nodes[tile].queue_free()
		hazard_nodes.erase(tile)


func _wait(t: float) -> void:
	await get_tree().create_timer(t / anim_speed).timeout


func _say(text: String) -> void:
	# the line of text above the roll button was removed from the design; keep the text for tests only
	log_label.text = text
	log_label.visible = false


func _flash_banner(_text: String, _color := Color.WHITE) -> void:
	banner.text = ""  # no words over the board: the effects and icons carry the message


# ------------------------------------------------------------------ input

func _on_pad_input(_cam: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _idx: int, tile: int) -> void:
	if busy or panel != "board" or engine.state.status != "playing":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pending_pad = tile  # acted on at release, unless the finger turned out to be dragging the board


## Drag sideways to pan the board; wheel, trackpad pinch or a two-finger pinch zooms in by up to 25%.
func _unhandled_input(event: InputEvent) -> void:
	if panel != "board":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
		if touches.size() == 2:
			pinch_start = _pinch_dist()
			pinch_zoom = zoom
			pan_drag = false
		return
	if event is InputEventScreenDrag:
		touches[event.index] = event.position
		if touches.size() >= 2 and pinch_start > 1.0:
			zoom = clampf(pinch_zoom * _pinch_dist() / pinch_start, 1.0, ZOOM_MAX)
			pending_pad = -1
		return
	if event is InputEventMagnifyGesture:
		zoom = clampf(zoom * event.factor, 1.0, ZOOM_MAX)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom = minf(zoom + 0.05, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom = maxf(zoom - 0.05, 1.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pan_drag = touches.size() < 2
				pan_moved = 0.0
			else:
				pan_drag = false
				_release_pad()
	elif event is InputEventMouseMotion and pan_drag and touches.size() < 2:
		pan_moved += absf(event.relative.x) + absf(event.relative.y)
		if pan_moved > 12.0 and not busy:
			pending_pad = -1  # it is a drag, not a tap on a pad
			var vs := get_viewport().get_visible_rect().size
			var per_px := cam.size / (vs.y if cam.keep_aspect == Camera3D.KEEP_HEIGHT else vs.x)
			pan = clampf(pan - event.relative.x * per_px, -PAN_LIMIT, PAN_LIMIT)


func _pinch_dist() -> float:
	var pts := touches.values()
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2) if pts.size() >= 2 else 0.0


## The pad that was pressed is activated when the press ends, if the pointer did not drag.
func _release_pad() -> void:
	var t := pending_pad
	pending_pad = -1
	if t >= 0 and pan_moved <= 12.0 and not busy and panel == "board" and engine.state.status == "playing":
		press_pad(t)


func press_pad(tile: int) -> void:
	if not engine.state.pads.has(tile):
		return
	var ev: Array
	if Threats.pad_needs_repair(engine, tile):
		ev = engine.repair_pad(tile)
	elif engine.state.pads[tile].unlocked:
		ev = engine.upgrade_pad(tile)
	else:
		ev = engine.unlock_pad(tile)
	_report_prepare(ev)


func _on_gear_pressed(slot: String) -> void:
	press_gear(slot)


func press_gear(slot: String) -> void:
	_report_prepare(engine.upgrade_gear(slot))


func _report_prepare(ev: Array) -> void:
	for e in ev:
		match e.type:
			"error":
				_say(e.message)
			"pad_unlocked":
				var wd := engine.weapon_def(e.weapon)
				_say("Unlocked %s (%s) for %d picks." % [wd.name, wd.element, e.cost])
				var pos: Vector3 = pads[e.tile].area.position + Vector3(0, 0.3, 0)
				vfx.paint_up(pos, vfx.color_of(wd.element))
				vfx.sparkles(pos + Vector3(0, 1.4, 0), Color("ffd400"), 6, 0.9)
			"rerolled":
				_say("Re-rolled for %d sundust." % e.cost)
			"pad_repaired":
				_say("Tower repaired for %d gold." % e.cost)
				var rp: Vector3 = pads[e.tile].area.position
				vfx.paint_up(rp, Color("8a8f9c"))
				vfx.sparkles(rp + Vector3(0, 1.4, 0), Color("7dd3ff"), 6, 0.9)
				vfx.float_text(rp + Vector3(0, 2.0, 0), "REPAIRED", Color("7dd3ff"), 44)
			"pad_upgraded":
				_say("Weapon upgraded to level %d." % e.level)
				var pp: Vector3 = pads[e.tile].area.position
				vfx.paint_up(pp, Color("7dff9a"))
				vfx.sparkles(pp + Vector3(0, 1.6, 0), Color("ffd400"), 6, 0.9)
				if pads[e.tile].weapon != null:
					vfx.pulse(pads[e.tile].weapon, 1.14, 0.35)
				vfx.float_text(pp + Vector3(0, 2.0, 0), "Lv %d" % e.level, Color("7dff9a"), 44)
			"tower_upgraded":
				_say("%s upgraded to level %d. Its pads can now go up to level %d." % [engine.weapon_def(e.id).name, e.level, e.level])
			"tower_equipped":
				_say("%s is on the board. Tap its pads to unlock them." % engine.weapon_def(e.id).name)
			"tower_unequipped":
				_say("%s is off the board. Pick another tower before you roll." % engine.weapon_def(e.id).name)
			"gear_upgraded":
				_say("%s upgraded to level %d." % [engine.gear_def(e.id).name, e.level])
			"gear_equipped":
				_say("%s equipped." % engine.gear_def(e.id).name)
			"gear_unequipped":
				_say("%s taken off." % engine.gear_def(e.id).name)
	refresh()


func _on_roll_pressed() -> void:
	if busy:
		return
	if panel != "board":
		_show_panel("board")
		return
	if not engine.loadout_full():
		_need_towers_popup()
		return
	do_roll()


## The board needs four towers. Rolling with a slot empty opens this, with a button to the Towers tab.
func _need_towers_popup() -> void:
	var pop := PopupKit.Sticker.new("PICK YOUR TOWERS")
	ui_root.add_child(pop)
	pop.closed.connect(pop.queue_free)
	var n := 0
	for id in engine.state.loadout:
		if id != "":
			n += 1
	pop.body.add_child(PopupKit.wrap(PopupKit.label("You have %d of 4 towers on the board. Choose %d more in the Towers tab before you roll." % [n, 4 - n], 24)))
	var go := PopupKit.button("GO TO TOWERS", "lime", 30, 76)
	go.pressed.connect(func():
		pop.queue_free()
		_show_panel("towers")
		tower_screen.refresh())
	pop.body.add_child(go)


func do_roll(forced := 0) -> void:
	busy = true
	pan = 0.0  # the camera goes back to following the hero
	banner.text = ""
	refresh()
	dice_done = false
	if forced <= 0:
		# the die is thrown first. If you have sundust, a button offers one re-roll before the hero moves.
		var v := engine.begin_roll()
		await _roll_dice(v)
		dice_done = true
		if engine.can_reroll():
			reroll_pressed = false
			reroll_button.text = "RE-ROLL  %d sundust" % engine.reroll_cost()
			reroll_button.visible = true
			await get_tree().create_timer(1.1 / anim_speed).timeout
			reroll_button.visible = false
			if reroll_pressed:
				_report_prepare(engine.reroll())
				dust_label.text = str(engine.state.sundust)
				vfx.float_text(DICE_REST + Vector3(0, 1.6, 0), "RE-ROLL", Color("d9b8ff"), 44)
				await _roll_dice(int(engine.state.pending_roll))
	_dbg("roll: playback start")
	var gold_before := int(engine.state.gold)
	var roll_events := engine.roll(forced)
	if not _burst_active:
		gold_hold = gold_before  # the bar adds gold up as the events play, instead of jumping to the end of the roll
	await _play(roll_events)
	_dbg("roll: playback returned")
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	busy = false
	banner.text = ""
	_dbg("roll: refresh")
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	refresh()
	_dbg("roll: refresh done")
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	_check_end()


# ------------------------------------------------------------------ playback

func _roll_dice(value: int) -> void:
	var final_rot := Models.die_rotation(value)
	var yaw := randf_range(-40.0, 40.0)
	dice.position = DICE_REST + Vector3(0, 6.0, 0)
	dice.rotation_degrees = final_rot + Vector3(720.0 + randf() * 180.0, 540.0, 360.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dice, "position:y", DICE_REST.y, 0.7 / anim_speed).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(dice, "rotation_degrees", Vector3(final_rot.x, yaw, final_rot.z), 0.8 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	vfx.dust(Vector3(DICE_REST.x, 0.1, DICE_REST.z), 0.7, Color("d8cba8"), 5)
	vfx.sparkles(DICE_REST + Vector3(0, 0.4, 0), Color("ffd400"), 3, 0.6, 0.22)


func _play(events: Array) -> void:
	_in_playback = true
	_callouts.clear()
	_summoned = false
	for e in events:
		dbg_event = str(e.type)
		_dbg("event " + dbg_event)
		vfx.stain_mult = 1.25 if str(e.type) in ["weapon_fire", "enemy_hit", "enemy_defeated", "minion_hit", "minion_defeated"] else 1.0
		match e.type:
			"roll":
				_say("Rolled %d, moving %d." % [e.value, e.move])
				if not dice_done:
					await _roll_dice(e.value)
				dice_done = false
				if e.weakened:
					vfx.float_text(DICE_REST + Vector3(0, 1.4, 0), "WEAKENED: weapons hit softer", Color("c9a6ff"), 34)
				await _wait(0.35)
			"step":
				var target := tile_pos(e.tile)
				var dir := target - hero.position
				if dir.length() > 0.1:
					# turn to face the way he is about to hop, and stay that way after landing
					var from_a := hero.rotation.y
					var to_a := atan2(dir.x, dir.z)
					var turn := create_tween()
					turn.tween_method(func(k: float): hero.rotation.y = lerp_angle(from_a, to_a, k), 0.0, 1.0, 0.1 / anim_speed)
				var tw := create_tween()
				tw.tween_property(hero, "position", target + Vector3(0, 0.55, 0), 0.08 / anim_speed)
				tw.tween_property(hero, "position", target, 0.08 / anim_speed)
				await tw.finished
				vfx.dust(target + Vector3(0, 0.1, 0), 0.32, Color("d8cba8"), 3)
			"start_passed":
				var before := profile.level
				profile.add_xp(int(world.rules.xpPerStart))
				for tb in top_bars:
					tb._update()
				vfx.float_text(tile_pos(0) + Vector3(0, 2.4, 0), "+%d XP" % int(world.rules.xpPerStart), Color("8fe3ff"), 40)
				if profile.level > before:
					engine.set_level_bonus(profile.bonus())
					refresh()
					_flash_banner("LEVEL %d!" % profile.level, Color("8fe3ff"))
					for tb in top_bars:
						tb._update()
					toast("Level %d: +%d%% attack and life. Gift ready: tap your picture to collect it" % [profile.level, int(round(profile.bonus() * 100.0))])
					await _wait(0.6)
					banner.text = ""
			"gold":
				_gold_add(int(e.amount))
				_reward_popup(tile_pos(e.tile) + Vector3(0, 1.4, 0), "res://assets/ui/icon_coin.png", "+%d" % int(e.amount), Color("ffd400"), 0.6)
			"scroll_spawned":
				_sync_scroll(true)
				_say("A gig ticket appeared on the board!")
			"multiplier_armed":
				_twox_on()
				var up := tile_pos(e.tile) + Vector3(0, 1.8, 0)
				var mult_word := "%dX!" % int(round(float(e.value)))
				vfx.float_text(up, mult_word, Color("ffd400"), 96)
				_comic(up + Vector3(0.9, 0.9, 0), mult_word, Color("ffd400"), Color("0e0e12"))
				await _wait(0.35)
				_say("Your next weapon attack does double damage.")
				await _wait(0.3)
			"multiplier_blocked":
				# the hero stands on a 2X tile that a hazard switched off: show it clearly, then let it come back
				_set_2x_disabled(e.tile, true, true)
				var off := tile_pos(e.tile) + Vector3(0, 1.4, 0)
				vfx.float_text(off, "NO 2X", Color("ff5a4a"), 58)
				vfx.float_text(off + Vector3(0, 0.9, 0), "hazard switched it off", Color("c8d0e0"), 28)
				_say("The hazard switched this 2X tile off. No double damage.")
				await _wait(0.9)
				_set_2x_disabled(e.tile, false, true)
			"multiplier_expired":
				_twox_off("expired")
				await _wait(0.7)
			"chest_opened":
				await _play_chest(e)
			"scroll_collected":
				var sp := tile_pos(e.tile)
				vfx.sparkles(sp + Vector3(0, 0.8, 0), Color("ffd400"), 8, 0.9)
				_sync_scroll(false)
				_fly_to_hud(sp + Vector3(0, 1.2, 0), "res://assets/ui/icon_scroll.png", "scroll", func(): scroll_label.text = str(engine.state.scrolls))
				_say("You grabbed a gig ticket. Spend it on gear in the Hero menu.")
			"card_spawned":
				_sync_card(true)
				_say("A tower card appeared on the board!")
			"card_collected":
				var cp := tile_pos(e.tile)
				var cel: String = engine.weapon_def(e.tower).element
				vfx.sparkles(cp + Vector3(0, 0.8, 0), vfx.color_of(cel), 8, 0.9)
				_sync_card(false)
				_fly_to_hud(cp + Vector3(0, 1.2, 0), "res://assets/ui/icon_card.png", "profile")
				_say(("You found the %s! Open Towers to use it." if e.found else "A %s card. Spend cards in the Towers menu.") % engine.weapon_def(e.tower).name)
			"mini_game":
				if str(e.get("game", "")) == "placeholder":
					_gold_add(int(e.reward))
					_say("Mini-game corner (placeholder): +%d picks." % e.reward)
					await _wait(0.4)
			"boost_offer":
				await _play_boost_offer(e)
			"crates_offer":
				await _play_crates(e)
			"gifts_offer":
				await _play_gifts(e)
			"gift_arrived":
				gift_icon.wiggle()
				vfx.float_text(hero.position + Vector3(0, 2.6, 0), "GIFT FROM " + str(e.from), Color("ff9acb"), 40)
			"gift_expired":
				vfx.float_text(hero.position + Vector3(0, 2.6, 0), "+%d GOLD" % int(e.gold), Color("ffd400"), 40)
			"crate_hazard":
				_add_hazard_node(int(e.tile), str(e.element), str(e.kind), true, int(e.tier))
				_say("A hazard lands on the path ahead!")
				await _wait(0.4)
			"tower_blocked":
				vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.8, 0), "BLOCKED", Color("ff6b6b"), 52)
				vfx.dust(tile_pos(e.tile) + Vector3(0, 0.8, 0), 1.0, Color("5b5f66"), 6)
				_say("The gears are jammed: that tower does not fire this time.")
				await _wait(0.4)
			"pad_shielded":
				var sp := tile_pos(e.tile) + Vector3(0, 1.6, 0)
				vfx.float_text(sp, "BLOCKED", Color("8fe3ff"), 52)
				_say("%s: the attack on your tower was stopped." % e.boost)
				await _wait(0.3)
			"hazard_negated":
				vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.6, 0), "SAFE", Color("b6ff2e"), 56)
				_say("Safe step: the hazard did nothing.")
				await _wait(0.3)
			"blocker_dodged":
				vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.6, 0), "DODGED", Color("b6ff2e"), 52)
				await _wait(0.3)
			"second_wind":
				vfx.float_text(hero.position + Vector3(0, 2.2, 0), "SECOND WIND", Color("ffd400"), 56)
				_say("Second wind! You survive with 1 life.")
				refresh()
				await _wait(0.5)
			"boost_gold":
				_gold_add(int(e.amount))
				vfx.float_text(tile_pos(e.tile) + Vector3(0, 2.0, 0), "+%d" % int(e.amount), Color("ffd400"), 44)
			"boost_expired":
				_say("Boost ended: %s." % e.name)
				_refresh_boost_strip()
			"pad_revived":
				refresh()
			"hazard_hit":
				await _play_hazard_hit(e)
			"weapon_fire":
				await _play_fire(e)
			"enemy_hit":
				await _play_enemy_hit(e)
			"enemy_defeated":
				await _play_defeated(e)
				_dbg("defeated returned")
				await get_tree().process_frame  # lets the log line be drawn before the next step runs
				dust_label.text = str(engine.state.sundust)
			"enemy_stunned":
				_say("%s is stunned and skips its attack." % engine.state.enemies[e.enemy].name)
			"enemy_attack":
				await _play_enemy_attack(e)
			"hazard_expired":
				_remove_hazard(e.tile)
			"minion_spawned":
				_spawn_minion_node(e)
				await _wait(0.55 if not _summoned else 0.3)
			"minion_attack":
				await _play_minion_attack(e)
			"minion_fuse":
				_minion_fuse(e)
			"minion_exploded":
				await _minion_exploded(e)
			"minion_hit":
				_minion_hit(e)
			"minion_defeated":
				await _minion_gone(e.uid, "+%d" % int(e.gold), true)
				_gold_add(int(e.gold))
			"minion_left":
				await _minion_gone(e.uid, "", false)
			"enemy_healed":
				_play_healed(e)
			"status":
				_play_status(e)
				if str(e.get("status", "")) == "strip":
					_update_boss_tags()
				await _wait(0.12)
			"burn_tick":
				_play_burn_tick(e)
				await _wait(0.3)
			"minion_frozen", "minion_stunned":
				_minion_skips(e)
			"enemy_slowed":
				if enemy_nodes.has(e.enemy):
					vfx.float_text(enemy_nodes[e.enemy].node.position + Vector3(0, 2.4, 0), "SLOWED", Color("6fd0ff"), 44)
			"pad_damaged":
				_pad_hurt(e.tile, "")
				refresh()
			"pad_broken":
				_pad_broke(e.tile, str(e.get("source", "")))
				refresh()
			"pad_destroyed":
				_pad_destroyed(e.tile, str(e.get("source", "")))
				refresh()
			"pad_skipped":
				if bool(e.get("destroyed", false)):
					vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.8, 0), "DESTROYED", Color("ff6b6b"), 40)
					_say("That pad was destroyed. Nothing can be built on it this level.")
				else:
					vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.8, 0), "JAMMED", Color("ff6b6b"), 40)
					_comic(tile_pos(e.tile) + Vector3(0, 3.0, 0), _comic_word("jam"), Color("9aa3ad"))
					vfx.dust(tile_pos(e.tile) + Vector3(0, 0.8, 0), 1.2, Color("5b5f66"), 8)
					_say("That tower is jammed and cannot shoot. Tap it to repair it, or the next attack destroys it.")
			"pad_repaired":
				refresh()
			"boulder_strike":
				await _play_boulder(e)
			"blocker_hit":
				if minion_nodes.has(e.uid):
					vfx.hit_flash(minion_nodes[e.uid].mesh, 4.0)
					vfx.pulse(minion_nodes[e.uid].node, 1.4, 0.3)
					vfx.float_text(minion_nodes[e.uid].node.position + Vector3(0, 2.8, 0), "SMASH!", Color("ffb347"), 44)
				_hero_hurt_amount(e.amount, e.life, "GUARDIAN HIT")
				await _wait(0.4)
			"foe_burn":
				_hero_hurt_amount(e.amount, e.life, "BURNING")
				await _wait(0.3)
			"gold_skipped":
				vfx.float_text(tile_pos(e.tile) + Vector3(0, 1.4, 0), "FROZEN: no gold", Color("8fd3f0"), 36)
			"plate_broken":
				var pb: Vector3 = enemy_nodes[e.enemy].node.position + Vector3(0, 2.2, 0)
				vfx.float_text(pb, "PLATE BROKEN!", Color("ffd23f"), 52)
				vfx.burst(pb, str(e.element), 1.6)
				vfx.camera_shake(cam, 0.3, 0.3)
				await _wait(0.3)
			"boss_burrow":
				await _play_burrow(e)
			"charge_start":
				await _enemy_stomp(e.enemy)
				_charge_mark(e.tile)
				_flash_banner("DANGER! CHARGING", Color("ff6b6b"))
				await _wait(0.5)
				banner.text = ""
			"charge_hit":
				await _play_charge(e)
			"boss_fall":
				await _play_altitude(e.enemy, false)
			"boss_rise":
				await _play_altitude(e.enemy, true)
			"boss_phase":
				_flash_banner("PHASE %d!" % int(e.phase), Color("ff9d3a"))
				vfx.hit_flash(enemy_nodes[e.enemy].mesh, 5.0)
				vfx.camera_shake(cam, 0.5, 0.5)
				await _wait(0.7)
				banner.text = ""
			"boss_cycle":
				var cn: Node3D = enemy_nodes[e.enemy].node
				_flash_banner("NOW %s!" % str(e.element).to_upper(), vfx.color_of(str(e.element)))
				vfx.burst(cn.position + Vector3(0, 1.5, 0), str(e.element), 2.0)
				await _wait(0.6)
				banner.text = ""
			"game_won", "game_lost":
				pass
	_dbg("play: events done, sync chests")
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	_sync_chests()
	_dbg("play: boss tags")
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	_update_boss_tags()
	_in_playback = false
	if not _burst_active:
		gold_hold = -1  # whatever the events did not add one by one (other sources) shows now
	_dbg("playback finished " + _mem())
	await get_tree().process_frame  # lets the log line be drawn before the next step runs


# --- enemy throws hazards onto the board

## Where the demon's raised hand is, in world space.
func _hand_local(idx: int) -> Vector3:
	return Vector3(0.95, 2.0, 0.5) * float(engine.state.enemies[idx].get("scale", 1.0))


func _lean(node: Node3D, x: float, secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(node, "rotation:x", x, secs / anim_speed).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _play_enemy_attack(e: Dictionary) -> void:
	if e.hazards.is_empty():
		return
	var en: Dictionary = enemy_nodes[e.enemy]
	var enemy: Dictionary = engine.state.enemies[e.enemy]
	var node: Node3D = en.node
	_say("%s attacks the board!" % enemy.name)
	var base: Vector3 = node.position
	vfx.dust(base + Vector3(0, 0.1, 0), 1.1, Color("cdbd9a"), 6)
	# the demon winds up, an orb swelling in its raised hand, then throws it overhand. One orb per hazard.
	var pending := {"n": e.hazards.size()}
	for h in e.hazards:
		var shade := Models.hazard_color(h.element, h.kind, int(h.get("tier", 0)))
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.3
		sm.height = 0.6
		orb.mesh = sm
		orb.material_override = vfx.glow(shade.lightened(0.25), 0.95)
		orb.position = _hand_local(e.enemy) * Vector3(1, 0.7, 1)
		orb.scale = Vector3.ONE * 0.15
		node.add_child(orb)
		var up := create_tween().set_parallel(true)
		up.tween_property(orb, "scale", Vector3.ONE, 0.22 / anim_speed)
		up.tween_property(orb, "position", _hand_local(e.enemy), 0.22 / anim_speed)
		vfx.hit_flash(en.mesh, 2.5)
		await _lean(node, -0.3, 0.22)
		await _lean(node, 0.38, 0.09)   # the throw
		var from := orb.global_position
		orb.queue_free()
		var landing := tile_pos(h.tile) + Vector3(0, 0.2, 0)
		vfx.launch(from, landing, enemy.element, 0.34, 0.6, 3.4, func():
			_hazard_impact(h)
			pending.n -= 1, shade)
		await _lean(node, 0.0, 0.12)
	var guard := 0
	while pending.n > 0 and guard < 900:
		guard += 1
		await get_tree().process_frame


static var _stamp_tex: ImageTexture


## The painted ring for the floor stamp: black edge, pink band, dark centre.
static func _stamp_texture() -> ImageTexture:
	if _stamp_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
				var wob := 1.0 + 0.015 * sin(atan2(y - n * 0.5, x - n * 0.5) * 7.0)
				d *= wob
				var c := Color(0, 0, 0, 0)
				if d < 0.98:
					c = Color("0e0e12")
				if d < 0.93:
					c = Color("ff2d95")
				if d < 0.76:
					c = Color("0e0e12")
				if d < 0.71:
					c = Color("1d1f26")
				c.a *= clampf((0.99 - d) * 40.0, 0.0, 1.0)
				img.set_pixel(x, y, c)
		_stamp_tex = ImageTexture.create_from_image(img)
	return _stamp_tex


func _process_twox() -> void:
	if twox_glow != null and is_instance_valid(twox_glow) and hero != null:
		twox_glow.global_position = Vector3(hero.global_position.x, 0.0, hero.global_position.z)


## The 2X bonus is on: a "2X" mark is spray-painted on the floor under the hero (it follows them) and a pink chip
## sits by their portrait.
func _twox_on() -> void:
	_twox_off("quiet")
	var g := Node3D.new()
	add_child(g)
	g.global_position = Vector3(hero.global_position.x, 0.0, hero.global_position.z)
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 1.9)
	disc.mesh = pm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_texture = _stamp_texture()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.render_priority = 6
	disc.material_override = dm
	disc.position = Vector3(0, 0.14, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(disc)
	var tag := Label3D.new()
	tag.text = "2X"
	tag.font_size = 130
	tag.pixel_size = 0.0056
	tag.modulate = Color("ffd400")
	tag.outline_size = 24
	tag.outline_modulate = Color("0e0e12")
	tag.rotation_degrees = Vector3(-90, 45, 0)
	tag.position = Vector3(0.4, 0.16, 0.4)
	tag.render_priority = 7
	tag.outline_render_priority = 6
	tag.shaded = false
	g.add_child(tag)
	g.set_meta("mats", [dm])
	g.set_meta("label", tag)
	twox_glow = g
	# it is sprayed on: pops in big, settles, with paint mist and a few drops
	g.scale = Vector3.ONE * 0.15
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector3.ONE * 1.3, 0.2 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(g, "scale", Vector3.ONE, 0.15 / anim_speed)
	vfx.dust(g.global_position + Vector3(0, 0.3, 0), 1.2, Color("ff2d95"), 8)
	vfx.paint_burst(g.global_position + Vector3(0, 0.3, 0), Color("ff2d95"), 0.7, 80.0, false)
	vfx.sparkles(g.global_position + Vector3(0, 0.8, 0), Color("ffd400"), 8, 1.3)
	# the chip by the portrait
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.style(Color("ff2d95"), Color("000000"), 9, 3))
	var l := Label.new()
	l.text = "2X"
	UiKit.outline_label(l, 24)
	chip.add_child(l)
	chip.top_level = true
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_status.add_child(chip)
	chip.global_position = hero_status.global_position + Vector2(66, hero_status.size.y - 6)
	chip.pivot_offset = Vector2(26, 18)
	chip.scale = Vector2.ZERO
	twox_chip = chip
	var ct := chip.create_tween()
	ct.tween_property(chip, "scale", Vector2(1.5, 1.5), 0.18 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ct.tween_property(chip, "scale", Vector2.ONE, 0.12 / anim_speed)
	ct.tween_callback(func():
		var cp := chip.create_tween().set_loops()
		cp.tween_property(chip, "scale", Vector2(1.1, 1.1), 0.45)
		cp.tween_property(chip, "scale", Vector2.ONE, 0.45))


## The 2X bonus goes away. "used": the floor mark bursts outward as the tower fires. "expired": it goes grey and shrinks and
## the chip greys out and falls. "quiet": cleared without any show (new level, tidy up).
func _twox_off(how: String) -> void:
	var g := twox_glow
	var chip := twox_chip
	twox_glow = null
	twox_chip = null
	if g != null and is_instance_valid(g):
		if how == "quiet":
			g.queue_free()
		else:
			var mats: Array = g.get_meta("mats")
			var lab: Label3D = g.get_meta("label")
			var tw := g.create_tween()
			if how == "used":
				# the mark flares white and bursts outward with pink drops: it was spent on the attack
				vfx.paint_burst(g.global_position + Vector3(0, 0.3, 0), Color("ff2d95"), 0.9, 80.0, false)
				vfx.sparkles(g.global_position + Vector3(0, 0.8, 0), Color("ffd400"), 12, 1.6, 0.36)
				tw.tween_property(g, "scale", Vector3.ONE * 1.8, 0.25 / anim_speed).set_ease(Tween.EASE_OUT)
				tw.parallel().tween_property(mats[0], "albedo_color:a", 0.0, 0.25 / anim_speed)
				tw.parallel().tween_property(lab, "modulate:a", 0.0, 0.25 / anim_speed)
			else:
				# it fizzles: the paint goes grey and dull, then shrinks away with a puff of smoke
				tw.tween_property(mats[0], "albedo_color", Color(0.45, 0.45, 0.5, 1.0), 0.3 / anim_speed)
				tw.parallel().tween_property(lab, "modulate", Color(0.55, 0.55, 0.6, 1.0), 0.3 / anim_speed)
				tw.tween_callback(func(): vfx.dust(g.global_position + Vector3(0, 0.3, 0), 1.1, Color("8a8f9c"), 7))
				tw.tween_property(g, "scale", Vector3.ONE * 0.1, 0.35 / anim_speed).set_ease(Tween.EASE_IN)
				tw.parallel().tween_property(mats[0], "albedo_color:a", 0.0, 0.35 / anim_speed)
				tw.parallel().tween_property(lab, "modulate:a", 0.0, 0.35 / anim_speed)
			tw.tween_callback(g.queue_free)
	if chip != null and is_instance_valid(chip):
		if how == "quiet":
			chip.queue_free()
		else:
			var ct := chip.create_tween()
			if how == "used":
				ct.tween_property(chip, "scale", Vector2(1.7, 1.7), 0.12 / anim_speed)
				ct.parallel().tween_property(chip, "modulate:a", 0.0, 0.3 / anim_speed)
			else:
				chip.modulate = Color(0.55, 0.55, 0.6)
				var y0 := chip.position.y
				for i in 3:
					ct.tween_property(chip, "position:x", chip.position.x + (6 if i % 2 == 0 else -6), 0.05 / anim_speed)
				ct.tween_property(chip, "position:y", y0 + 24, 0.4 / anim_speed).set_ease(Tween.EASE_IN)
				ct.parallel().tween_property(chip, "modulate:a", 0.0, 0.4 / anim_speed)
			ct.tween_callback(chip.queue_free)


func _hazard_impact(h: Dictionary) -> void:
	var col := Models.hazard_color(h.element, h.kind, int(h.get("tier", 0)))
	var pos := tile_pos(h.tile) + Vector3(0, 0.2, 0)
	vfx.dark = true
	vfx.dust(pos, 0.7, Color("cdbd9a"), 4)
	var p := vfx.particles(col.lightened(0.2), 22, 0.7, 0.12, true)  # a splash of droplets
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.0, 0)
	p.position = pos
	add_child(p)
	p.emitting = true
	vfx._free_later(p, 1.0)
	vfx.dark = false
	_add_hazard_node(h.tile, h.element, h.kind, true, int(h.get("tier", 0)))


# --- the hero lands on a hazard tile (crossing one does nothing)

func _play_hazard_hit(e: Dictionary) -> void:
	var tier: int = int(e.get("tier", 0))
	var col := Models.hazard_color(e.element, e.kind, tier)
	var pos: Vector3 = hero_chest()
	_remove_hazard(e.tile, false)  # a 2X tile stays off until the "blocked" beat has been shown
	# no blast: the paint does something to the hero (see HazardFx)
	var fx := {"done": false}
	(func():
		await hazard_fx.play(str(e.kind), str(e.element), int(e.tile), col, tier)
		fx.done = true).call()
	if e.kind == "freeze":
		_say("Frozen! Your next step earns no picks.")
		vfx.float_text(pos + Vector3(0, 1.0, 0), "FROZEN", Color("8fd3f0"), 56)
		vfx.float_text(pos + Vector3(0, 1.9, 0), "next step: no gold", Color("d6f1ff"), 30)
	elif e.kind == "rust" or e.kind == "poison":
		_say("You cleaned the %s off the tower." % e.kind)
		vfx.float_text(pos + Vector3(0, 1.0, 0), "CLEANSED", Color("7dff9a"), 52)
		vfx.float_text(pos + Vector3(0, 1.9, 0), "tower is safe from the %s" % e.kind, Color("d6ffe0"), 28)
	elif e.kind == "damage" or e.kind == "scorch":
		_life_hit(hero_bar, hero_ghost, hero_bar_label, hero_status, e.life, engine.max_life(), e.amount)
		_say("Landed on a %s splash! -%d life." % [e.element, e.amount])
		vfx.float_text(pos + Vector3(0, 1.0, 0), "-%d" % e.amount, Color("ff6b6b"), 64)
		_comic_hero(pos)
		if e.kind == "damage":
			vfx.float_text(pos + Vector3(0, 1.9, 0), "%s SPLASH" % str(e.element).to_upper(), col.lightened(0.4), 30)
		if e.kind == "scorch":
			vfx.float_text(pos + Vector3(0, 1.9, 0), "BURNING for 2 rolls", Color("ffb347"), 30)
	else:
		_say("Landed on a weakening splash: your next weapon hit is %d%% weaker." % int(round((1.0 - e.factor) * 100.0)))
		vfx.float_text(pos + Vector3(0, 1.0, 0), "WEAKENED", Color("c9a6ff"), 52)
		vfx.float_text(pos + Vector3(0, 1.9, 0), "next weapon hit -%d%%" % int(round((1.0 - e.factor) * 100.0)), Color("e3d3ff"), 30)
		hero_tag_pop()
	_update_weak_tag()
	while not fx.done:
		await get_tree().process_frame
	await _wait(0.2)


## Purple wisps that spiral up around the hero when they are weakened.
func _weak_swirl() -> void:
	vfx.dark = true
	for i in 3:
		vfx.ring(hero.position + Vector3(0, 0.2 + 0.5 * i, 0), Models.WEAKEN_COLOR.lightened(0.2), 1.3 - 0.15 * i, 0.7, 0.1)
	var p := vfx.particles(Models.WEAKEN_COLOR.lightened(0.3), 24, 1.0, 0.1, true)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.5
	p.gravity = Vector3.ZERO
	p.position = hero.position + Vector3(0, 0.3, 0)
	add_child(p)
	p.emitting = true
	vfx._free_later(p, 1.3)
	vfx.dark = false
	vfx.hit_flash(hero_body, 2.0)


func hero_tag_pop() -> void:
	_update_weak_tag()
	vfx.pulse(weak_tag, 1.3, 0.3)


# --- the hero lands on an unlocked weapon tile and the weapon attacks

func _play_fire(e: Dictionary) -> void:
	var tile: int = e.tile
	var pad_node: Area3D = pads[tile].area
	var col := vfx.color_of(e.element)
	var tpos := tile_pos(tile)
	var ppos := pad_node.position + Vector3(0, 0.7, 0)
	last_fire = {"element": e.element, "double": e.double, "weapon": e.weapon, "prev": e.prev_element}

	if float(e.get("multiplier", 1.0)) > 1.0:
		_twox_off("used")
		_flash_banner("%dX DAMAGE!" % int(e.multiplier), Color("ffd23f"))
	# 1. the tower wakes up: a rune ring on its base, a column of light up its body, a swell and a glow. Nothing on the hero.
	var base_p := pad_node.position
	vfx.dust(base_p + Vector3(0, 0.15, 0), 0.8, Color("d8cba8"), 6)
	vfx.eq_bars(base_p + Vector3(0, 1.9, 0), col, 0.6)
	if pads[tile].weapon != null:
		vfx.thump(pads[tile].weapon, 1.12)
	await _wait(0.3)

	# 2. the weapon pad charges up
	wfx.weapon_anim(pads[tile].weapon, e.weapon)
	vfx.sparkles(ppos + Vector3(0, 0.4, 0), col, 5, 0.7, 0.26)
	_say("%s fires!" % engine.weapon_def(e.weapon).name)
	if e.weakened:
		vfx.float_text(ppos + Vector3(0, 1.6, 0), "WEAKENED", Color("c9a6ff"), 40)
	if e.double:
		var col2 := vfx.color_of(e.prev_element)
		_flash_banner("DOUBLE!\n" + e.combo, col)
		_say("Double activation: %s!" % e.combo)
		vfx.camera_shake(cam, 0.25, 0.4)
		vfx.ring(tpos + Vector3(0, 0.05, 0), col2, 2.6, 0.7, 0.18)
		vfx.ring(ppos, col, 2.2, 0.6, 0.18)
		vfx.burst(tpos + Vector3(0, 0.5, 0), e.prev_element, 1.4)
		vfx.beam(tpos, col2, 5.0, 0.9)
		await _wait(0.45)
	await _wait(0.15)

	# 3. fire at every target. The look depends on the pad's level; a double plays the combo's own attack.
	var from := ppos + Vector3(0, 0.5, 0)
	var wnode: Node3D = pads[tile].weapon
	if wnode != null and wnode.has_meta("muzzle"):
		from = wfx.muzzle_of(wnode)
		wfx.weapon_release(wnode)
		if str(wnode.get_meta("kind")) == "catapult":
			await _wait(0.24)
	var pending := {"n": 0}
	var level: int = int(e.get("level", 1))
	var aim: Array = []
	for ti in e.targets:
		aim.append(enemy_nodes[ti].node.position + Vector3(0, 1.0, 0))
	for uid in e.get("minion_targets", []):
		if minion_nodes.has(uid):
			aim.append(minion_nodes[uid].node.position + Vector3(0, 0.8, 0))
	# mark who is being shot at, so a shot at a minion standing beside the hero or a tower is never mistaken for a miss
	var marks: Array = []
	for ti in e.targets:
		marks.append(_target_mark(enemy_nodes[ti].node.position, col, 1.3))
	for uid in e.get("minion_targets", []):
		if minion_nodes.has(uid):
			var mn: Dictionary = minion_nodes[uid]
			marks.append(_target_mark(mn.node.position, col, 0.9))
			vfx.float_text(mn.node.position + Vector3(0, 2.7, 0), "TARGET: %s" % str(MINION_INFO.get(str(mn.kind), ["MINION"])[0]), Color("ffd23f"), 34)
	var spec: Dictionary = tfx.combo_spec(e.prev_element, e.element, level) if e.double else tfx.weapon_spec(e.weapon, level)
	last_fire["thrown"] = spec.get("kind", "") == "throw"
	if not spec.is_empty():
		pending.n += 1
		tfx.deliver(spec, from, aim, e.element, e.prev_element if e.double else "", func(): pending.n -= 1)
	else:
		for to in aim:
			pending.n += 1
			wfx.shoot(e.weapon, from, to, func(): pending.n -= 1)
			if e.double:
				pending.n += 1
				wfx.shoot(WeaponFx.DEFAULT_WEAPON[e.prev_element], from, to, func(): pending.n -= 1)
	var guard := 0
	while pending.n > 0 and guard < 900:
		guard += 1
		await get_tree().process_frame
	for mk in marks:
		if is_instance_valid(mk):
			mk.queue_free()
	banner.text = ""


## A flat star (or ring) in the XY plane, for billboards: comic starbursts and the shield outline.
static func _star_mesh(r_out: float, r_in: float, spikes: int, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts: Array = []
	for i in spikes * 2:
		var a := PI * float(i) / float(spikes)
		var rr := (r_out if i % 2 == 0 else r_in) * rng.randf_range(0.93, 1.07)
		pts.append(Vector3(cos(a) * rr, sin(a) * rr * 0.82, 0))
	var verts := PackedVector3Array()
	for i in pts.size():
		verts.append(Vector3.ZERO)
		verts.append(pts[i])
		verts.append(pts[(i + 1) % pts.size()])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _billboard_mat(c: Color, prio := 0) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = c
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.billboard_keep_scale = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.no_depth_test = true
	mt.render_priority = prio
	if c.a < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt


const COMIC_WORDS := {
	"hit": ["POW!", "BAM!", "WHAM!"],
	"fire": ["WHOOSH!"], "water": ["SPLASH!"], "air": ["FWOOSH!"], "shock": ["ZAP!"],
	"crit": ["KA-POW!", "CRITICAL!"], "big": ["KABOOM!"],
	"hero": ["OUCH!", "OOF!", "BONK!"],
	"shield": ["CLANG!", "BLOCKED!"], "burrowed": ["THUD!"], "airborne": ["WHIFF!"], "element": ["FIZZLE!"],
	"jam": ["CLUNK!", "JAMMED!"],
}
const COMIC_ELEMENT := {"fire": "ff8a2a", "water": "3da5ff", "air": "19d9c1", "shock": "ffe94a"}


## A comic starburst with a word in it pops over a spot, wobbles, holds and shrinks away.
func _comic(pos: Vector3, text: String, fill: Color, text_col := Color.WHITE, size := 1.0) -> void:
	if anim_speed > 8.0:
		return   # the automatic tests run the game much faster than anyone could read this
	size *= 0.8
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var seed_v := text.hash()
	var shadow := MeshInstance3D.new()
	shadow.mesh = _star_mesh(1.75, 1.2, 10, seed_v)
	shadow.material_override = _billboard_mat(Color("0e0e12"), 1)
	shadow.position = Vector3(0.12, -0.14, 0)
	root.add_child(shadow)
	var outline := MeshInstance3D.new()
	outline.mesh = _star_mesh(1.72, 1.17, 10, seed_v)
	outline.material_override = _billboard_mat(Color("0e0e12"), 2)
	root.add_child(outline)
	var star := MeshInstance3D.new()
	star.mesh = _star_mesh(1.55, 1.02, 10, seed_v)
	star.material_override = _billboard_mat(fill, 3)
	root.add_child(star)
	var l := Label3D.new()
	l.text = text
	l.font = _comic_font(text)
	l.font_size = 96
	l.pixel_size = 0.0088 if text.length() < 7 else 0.0066
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.outline_render_priority = 4
	l.outline_size = 18
	l.outline_modulate = Color("0e0e12") if text_col.get_luminance() > 0.5 else Color.WHITE
	l.modulate = text_col
	root.add_child(l)
	root.scale = Vector3.ONE * 0.15 * size
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * 1.25 * size, 0.12 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3.ONE * 0.95 * size, 0.08 / anim_speed)
	tw.tween_property(root, "scale", Vector3.ONE * 1.05 * size, 0.08 / anim_speed)
	tw.tween_interval(0.55 / anim_speed)
	tw.tween_property(root, "scale", Vector3.ONE * 0.05, 0.18 / anim_speed).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


## One lettering per kind of word, like a comic page: Bangers for hits on the enemy, Luckiest Guy for hits on the hero,
## Knewave (brush) for attacks on towers, Permanent Marker (scrawl) for jams, Bungee (blocky) for shield blocks.
const COMIC_FONTS := {
	"OUCH!": "LuckiestGuy", "OOF!": "LuckiestGuy", "BONK!": "LuckiestGuy",
	"CHOMP!": "Knewave", "NIBBLE!": "Knewave", "SWOOP!": "Knewave", "BOOM!": "Knewave", "KRAKOOM!": "Knewave",
	"CLUNK!": "PermanentMarker", "JAMMED!": "PermanentMarker", "SPUTTER...": "PermanentMarker",
	"CLANG!": "Bungee", "BLOCKED!": "Bungee", "THUD!": "Bungee", "WHIFF!": "Bungee", "FIZZLE!": "Bungee",
}
static var _comic_font_cache := {}


static func _comic_font(text: String) -> Font:
	var key: String = str(COMIC_FONTS.get(text, "Bangers"))
	if not _comic_font_cache.has(key):
		_comic_font_cache[key] = load("res://assets/fonts/%s-Regular.ttf" % key)
	return _comic_font_cache[key]


func _comic_word(kind: String) -> String:
	var l: Array = COMIC_WORDS[kind]
	return str(l[randi() % l.size()])


## The word for a tower's hit on the enemy: by element most of the time, otherwise a plain POW.
func _comic_enemy_hit(pos: Vector3, elem: String, crit: bool, big: bool) -> void:
	if crit:
		_comic(pos, _comic_word("crit"), Color("ff2d95"), Color.WHITE, 1.15)
	elif big:
		_comic(pos, _comic_word("big"), Color("ff8a2a"), Color.WHITE, 1.15)
	elif COMIC_ELEMENT.has(elem) and randf() < 0.6:
		var c := Color(str(COMIC_ELEMENT[elem]))
		_comic(pos, _comic_word(elem), c, Color("0e0e12") if elem == "shock" else Color.WHITE)
	else:
		_comic(pos, _comic_word("hit"), Color("ffd400"), Color.WHITE)


func _comic_hero(pos: Vector3) -> void:
	_comic(pos + Vector3(-0.3, 1.6, 0), _comic_word("hero"), Color("ff2d95"))


## A pulsing ring on the ground under whatever a tower is about to hit. The caller frees it.
func _target_mark(at: Vector3, col: Color, size: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, 0.22, at.z)
	add_child(n)
	# a black outline ring under a bright solid ring, flat on the ground like the rest of the sticker art
	for layer in 2:
		var m := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = (0.50 if layer == 0 else 0.54) * size
		tm.outer_radius = (0.80 if layer == 0 else 0.76) * size
		m.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("0e0e12") if layer == 0 else col.lightened(0.3)
		m.material_override = mat
		m.scale = Vector3(1, 0.3, 1)
		m.position = Vector3(0, 0.0 if layer == 0 else 0.03, 0)
		n.add_child(m)
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "scale", Vector3(1.2, 1, 1.2), 0.25 / anim_speed)
	tw.tween_property(n, "scale", Vector3.ONE, 0.25 / anim_speed)
	return n


func _play_enemy_hit(e: Dictionary) -> void:
	var en: Dictionary = enemy_nodes[e.enemy]
	var enemy: Dictionary = engine.state.enemies[e.enemy]
	var elem: String = last_fire.element
	if str(e.get("immune", "")) != "":
		var why := {"burrowed": "UNDERGROUND", "shield": "SHIELDED", "airborne": "TOO HIGH: use Air/Shock", "element": "WRONG ELEMENT"}
		var ip: Vector3 = en.node.position + Vector3(0, 1.6, 0)
		vfx.float_text(ip, "IMMUNE", Color("c8d0e0"), 56)
		vfx.float_text(ip + Vector3(0, 0.9, 0), str(why.get(e.immune, "")), Color("9aa0b5"), 30)
		vfx.sparkles(ip, Color("e8ecf5"), 6, 0.9, 0.3)
		if str(e.immune) == "shield":
			_plates_clang(int(e.enemy))
		_comic(ip + Vector3(0.9, 0.9, 0), _comic_word(str(e.immune)) if COMIC_WORDS.has(str(e.immune)) else _comic_word("element"), Color("ff7ab8") if e.immune == "shield" else Color("9aa3ad"), Color.WHITE)
		await _wait(0.5)
		return
	var col := vfx.color_of(elem)
	var big: bool = last_fire.double
	var pos: Vector3 = en.node.position + Vector3(0, 1.0, 0)

	if last_fire.get("thrown", false):
		# the thrown object already played its own impact: only add a tight spark on the enemy
		vfx.burst(pos, elem, 0.9)
	else:
		wfx.impact(last_fire.weapon, pos, big)
	if big:
		wfx.impact(WeaponFx.DEFAULT_WEAPON[last_fire.get("prev", elem)], pos + Vector3(0, 0.2, 0), false)
	vfx.hit_flash(en.mesh, 2.5)
	# every hit leaves paint on the enemy that then runs down it, thrown weapons included
	vfx.body_splats(en.node, vfx.paint_of(elem), 4 if big else 3)
	var crit: bool = e.get("crit", false)
	if crit:
		# a critical hit: bigger gold number, a CRITICAL tag, extra sparks, ring and shake
		vfx.float_text(pos + Vector3(0, 0.9, 0), "-%d" % e.damage, Color("ffd23f"), 92)
		vfx.float_text(pos + Vector3(0, 2.1, 0), "CRITICAL!", Color("ff5a2a"), 56)
		vfx.burst(pos, elem, 2.2)
		vfx.sparkles(pos + Vector3(0, 0.6, 0), Color("ffd23f"), 8, 1.2)
		vfx.pulse(en.node, 1.25, 0.25)
	else:
		vfx.float_text(pos + Vector3(0, 0.9, 0), "-%d" % e.damage, Color("ffffff"), 64 if big else 56)
	if e.effect == "strong":
		vfx.float_text(pos + Vector3(0, 1.9, 0), "STRONG!", Color("7dff7d"), 40)
	elif e.effect == "weak":
		vfx.float_text(pos + Vector3(0, 1.9, 0), "RESISTED", Color("9aa0b5"), 36)
	_comic_enemy_hit(pos + Vector3(0.9, 1.7, 0), elem, crit, big)
	vfx.camera_shake(cam, 0.5 if crit else (0.35 if big else 0.18), 0.3)
	_life_hit(enemy_bar, enemy_ghost, enemy_bar_label, enemy_status, e.life, enemy.max_life, e.damage)
	_say("Hit for %d!" % e.damage)
	await _hit_react(en, elem, big or crit)


## The killing blow: a short slow-motion and a quick zoom in. Skipped when tests run the game fast.
func _finisher() -> void:
	if anim_speed > 3.0 or not is_inside_tree():
		return
	var base := cam.size
	Engine.time_scale = 0.25
	_dbg("finisher: ts 0.25")
	var tw: Tween = create_tween()
	tw.tween_property(cam, "size", base * 0.86, 0.05)  # tweens run in game time, which is slowed to 25%
	await get_tree().create_timer(0.95, true, false, true).timeout
	Engine.time_scale = 1.0
	_dbg("finisher: ts back to 1.0")
	var tb := create_tween()
	tb.tween_property(cam, "size", base, 0.3)


func _play_defeated(e: Dictionary) -> void:
	if engine.state.status == "won" and anim_speed <= 3.0:
		await _finale_burst(e.enemy)
		return
	await _finisher()
	var en: Dictionary = enemy_nodes[e.enemy]
	var elem: String = engine.state.enemies[e.enemy].element
	var col := vfx.color_of(elem)
	var pos: Vector3 = en.node.position + Vector3(0, 1.0, 0)
	vfx.burst(pos, elem, 3.0)
	vfx.dust(en.node.position + Vector3(0, 0.3, 0), 3.0, Color("cdbd9a"), 18)
	vfx.ring(en.node.position + Vector3(0, 0.2, 0), col, 4.0, 0.7, 0.2)
	vfx.beam(en.node.position, col, 6.0, 0.9)
	vfx.flash(pos, col, 6.0, 0.5)
	vfx.camera_shake(cam, 0.45, 0.4)
	_flash_banner("DEFEATED!", Color("7dff7d"))
	var tw := create_tween()
	tw.tween_property(en.node, "scale", Vector3.ONE * 0.05, 0.4 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tw.finished
	en.node.visible = false
	en.node.scale = Vector3.ONE
	await _wait(0.4)
	banner.text = ""


## The boss keeps turning to look at the hero, wherever he walks.
func _face_hero(delta: float) -> void:
	if hero == null:
		return
	for en in enemy_nodes:
		var node: Node3D = en.node
		if not is_instance_valid(node) or node.has_meta("no_face"):
			continue
		var d := hero.position - node.position
		if absf(d.x) + absf(d.z) < 0.1:
			continue
		node.rotation.y = lerp_angle(node.rotation.y, atan2(d.x, d.z), clampf(delta * 8.0 * minf(anim_speed, 4.0), 0.0, 1.0))


## The demon reacts differently to each element: fire rocks it back, water squashes it like jelly,
## shock makes it judder and flicker, air spins it round.
func _hit_react(en: Dictionary, elem: String, heavy: bool) -> void:
	var node: Node3D = en.node
	node.set_meta("no_face", true)   # the air hit spins it; do not fight that by turning to the hero
	var k := 1.5 if heavy else 1.0
	var sp := anim_speed
	var pos0 := node.position
	var tw := create_tween()
	match elem:
		"fire":
			vfx.dust(pos0 + Vector3(0, 1.0, 0), 0.8 * k, Color("5a4a40"), 5)  # scorched smoke
			tw.tween_property(node, "rotation:x", -0.32 * k, 0.09 / sp).set_trans(Tween.TRANS_BACK)
			tw.tween_property(node, "position:z", pos0.z - 0.25 * k, 0.09 / sp)
			tw.tween_property(node, "rotation:x", 0.0, 0.25 / sp)
			tw.parallel().tween_property(node, "position:z", pos0.z, 0.25 / sp)
		"water":
			tw.tween_property(node, "scale", Vector3(1.0 + 0.25 * k, 1.0 - 0.28 * k, 1.0 + 0.25 * k), 0.07 / sp)
			tw.tween_property(node, "scale", Vector3(1.0 - 0.12 * k, 1.0 + 0.18 * k, 1.0 - 0.12 * k), 0.1 / sp)
			tw.tween_property(node, "scale", Vector3(1.0 + 0.06, 1.0 - 0.06, 1.0 + 0.06), 0.08 / sp)
			tw.tween_property(node, "scale", Vector3.ONE, 0.1 / sp)
		"shock":
			for i in 6:
				var x := (0.16 if i % 2 == 0 else -0.16) * k
				tw.tween_property(node, "position:x", pos0.x + x, 0.03 / sp)
				if i % 2 == 0:
					tw.parallel().tween_callback(func(): vfx.hit_flash(en.mesh, 5.0))
			tw.tween_property(node, "position:x", pos0.x, 0.03 / sp)
		_:  # air
			vfx.dust(pos0 + Vector3(0, 0.15, 0), 1.3 * k, Color("e8e4d8"), 8)
			tw.tween_property(node, "position:z", pos0.z - 0.4 * k, 0.1 / sp)
			tw.parallel().tween_property(node, "rotation:y", node.rotation.y + 0.7 * k, 0.1 / sp)
			tw.tween_property(node, "position:z", pos0.z, 0.2 / sp)
			tw.parallel().tween_property(node, "rotation:y", node.rotation.y, 0.2 / sp)
	await tw.finished
	if is_instance_valid(node):
		node.remove_meta("no_face")


func _shake(node: Node3D) -> void:
	var origin := node.position
	var tw := create_tween()
	for i in 3:
		tw.tween_property(node, "position", origin + Vector3(0.15, 0, 0), 0.03 / anim_speed)
		tw.tween_property(node, "position", origin - Vector3(0.15, 0, 0), 0.03 / anim_speed)
	tw.tween_property(node, "position", origin, 0.03 / anim_speed)
	await tw.finished


# --- minions, tower damage and boss powers

const ARENA_KINDS := ["swarmer", "healer", "shielder"]
const MINION_INFO := {
	"swarmer": ["GREMLIN", "nibbles your towers"], "biter": ["CHOMPER", "gnaws one tower"], "blocker": ["BLOCKER", "blocks the path"],
	"bomber": ["BOMBER", "will blow up a tower"], "healer": ["MEDIC", "heals the boss"], "shielder": ["SHIELD RIG", "protects the boss"],
	"flyer": ["DRONE", "dives on towers"]}


## Every minion waits on the corner platform of its group, a few of them standing round its middle.
func _minion_home(kind: String, _tile: int, _pad: int) -> Vector3:
	var gname: String = MINION_GROUP.get(kind, "gnaw")
	var g: Dictionary = GROUPS[gname]
	var idx := 0
	for uid in minion_nodes:
		if MINION_GROUP.get(minion_nodes[uid].kind, "") == gname:
			idx += 1
	# each group keeps to its own side of the platform, standing in a short column
	var across := Vector3(1, 0, -1).normalized()
	var along := Vector3(1, 0, 1).normalized()
	var at: Vector3 = g.at + across * float(g.side) * (0.55 + 0.3 * float(idx / 3)) + along * (float(idx % 3) - 1.0) * 0.5
	at.y = PLAT_TOP
	if kind == "flyer":
		at.y = 3.0
	return at


## Hop (or glide) a minion to a spot, facing the way it goes, with a small puff of dust where it lands.
func _minion_travel(node: Node3D, to: Vector3, secs: float, hop := 0.35) -> void:
	var from := node.position
	var dir := to - from
	if dir.length() < 0.05:
		return
	node.rotation.y = atan2(dir.x, dir.z)
	var hops := maxf(1.0, dir.length() * 1.2)
	if node.has_meta("travel"):
		(node.get_meta("travel") as Tween).kill()
	var tw := node.create_tween()   # bound to the minion, so it stops if the minion is removed
	node.set_meta("travel", tw)
	var landed := {"n": 0}
	tw.tween_method(func(k: float):
		node.position = from.lerp(to, k) + Vector3(0, absf(sin(k * PI * hops)) * hop, 0)
		# paint flecks kick up each time the minion lands from a hop
		var n := int(floor(k * hops))
		if n > landed.n and hop > 0.0 and node.position.y < 1.0:
			landed.n = n
			vfx.flecks(Vector3(node.position.x, minf(from.y, to.y) + 0.05, node.position.z)), 0.0, 1.0, secs / anim_speed)
	await tw.finished
	if is_instance_valid(node) and to.y < 1.0 and dir.length() > 0.5:
		vfx.flecks(Vector3(to.x, to.y + 0.05, to.z), 7)


func _minion_busy(mn: Dictionary) -> void:
	mn["gen"] = int(mn.get("gen", 0)) + 1
	if mn.node.has_meta("travel"):
		(mn.node.get_meta("travel") as Tween).kill()
	if mn.has("idle") and mn.idle != null:
		mn.idle.kill()
		mn.idle = null
	mn.node.scale = Vector3.ONE


## Idle life: each minion mills about near its post in its own rhythm, so a group reads as a huddle, not a line.
func _minion_idle(mn: Dictionary) -> void:
	_minion_busy(mn)
	if str(mn.kind) == "blocker":
		var br := (mn.node as Node3D).create_tween().set_loops()
		br.tween_property(mn.node, "scale", Vector3.ONE * 1.05, 0.7 / anim_speed)
		br.tween_property(mn.node, "scale", Vector3.ONE, 0.7 / anim_speed)
		mn["idle"] = br
		return
	_wander(mn, int(mn.gen))


func _wander(mn: Dictionary, gen: int) -> void:
	var node: Node3D = mn.node
	var kind := str(mn.kind)
	var radius := {"swarmer": 0.3, "bomber": 0.2, "biter": 0.2, "healer": 0.2, "shielder": 0.2, "flyer": 0.8}.get(kind, 0.4) as float
	await get_tree().create_timer(randf_range(0.0, 0.8) / anim_speed).timeout
	while is_instance_valid(node) and minion_nodes.has(mn.uid) and int(mn.gen) == gen:
		var home: Vector3 = mn.home
		var off := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)) * radius
		if kind == "flyer":
			off.y = randf_range(-0.3, 0.4)
		await _minion_travel(node, home + off, randf_range(0.5, 0.95), 0.0 if kind == "flyer" else 0.22)
		if not is_instance_valid(node) or int(mn.gen) != gen:
			return
		await get_tree().create_timer(randf_range(0.25, 1.0) / anim_speed).timeout


## A purple summoning circle on the ground that pulses and fades.
func _summon_circle(pos: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.78
	ring.mesh = tm
	var mt := vfx.glow(Color("b98aff"), 0.9)
	ring.material_override = mt
	ring.position = Vector3(pos.x, 0.1, pos.z)
	ring.scale = Vector3.ONE * 0.2
	add_child(ring)
	var disc := MeshInstance3D.new()
	disc.mesh = Models.cyl(0.62, 0.62, 0.01, 20)
	var dm := vfx.glow(Color("7a4fc0"), 0.5)
	disc.material_override = dm
	disc.position = Vector3(0, 0.0, 0)
	ring.add_child(disc)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 1.2, 0.35 / anim_speed).set_trans(Tween.TRANS_BACK)
	tw.tween_property(ring, "rotation:y", 3.0, 0.9 / anim_speed)
	tw.tween_property(mt, "albedo_color:a", 0.0, 0.4 / anim_speed).set_delay(0.55 / anim_speed)
	tw.tween_property(dm, "albedo_color:a", 0.0, 0.4 / anim_speed).set_delay(0.55 / anim_speed)
	tw.chain().tween_callback(ring.queue_free)


## The demon rears up, shakes and gathers power before minions appear (once per roll).
func _summon_pose() -> void:
	var idx := 0
	for i in enemy_nodes.size():
		if engine.state.enemies[i].life > 0:
			idx = i
			break
	var node: Node3D = enemy_nodes[idx].node
	var col := Color("b98aff")
	vfx.dust(node.position + Vector3(0, 0.3, 0), 2.0, col, 8)
	vfx.dust(node.position + Vector3(0, 0.1, 0), 1.6, Color("9a86b8"), 10)
	vfx.burst(node.position + Vector3(0, 2.0, 0), "shock", 0.8)
	vfx.hit_flash(enemy_nodes[idx].mesh, 4.0)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(0.94, 1.2, 0.94), 0.22 / anim_speed).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(node, "rotation:x", -0.22, 0.22 / anim_speed)
	for i in 4:
		tw.tween_property(node, "position:x", node.position.x + (0.1 if i % 2 == 0 else -0.1), 0.04 / anim_speed)
	tw.tween_property(node, "position:x", node.position.x, 0.04 / anim_speed)
	tw.tween_property(node, "scale", Vector3.ONE, 0.2 / anim_speed)
	tw.parallel().tween_property(node, "rotation:x", 0.0, 0.2 / anim_speed)
	await tw.finished


func _spawn_minion_node(e: Dictionary) -> void:
	if not _summoned:
		_summoned = true
		await _summon_pose()
	var m := Models.minion(str(e.kind))
	var node: Node3D = m.node
	_show_platform_for(str(e.kind))
	var home := _minion_home(str(e.kind), int(e.tile), int(e.pad))
	var info: Array = MINION_INFO.get(str(e.kind), ["?", ""])
	var flyer: bool = e.kind == "flyer"
	if flyer:
		(node.get_child(1) as Node3D).visible = false  # no shadow on the ground under a hovering hawk
		var src := Vector3(0, 2.0, -0.9)
		for i in enemy_nodes.size():
			if engine.state.enemies[i].life > 0:
				src = enemy_nodes[i].node.position + Vector3(0, 2.0, 0)
				break
		node.position = src
		node.scale = Vector3.ONE * 0.3
	else:
		# it climbs out of a summoning circle in the ground
		node.position = home + Vector3(0, -1.3, 0)
		node.scale = Vector3.ONE * 0.6
		_summon_circle(home)
	add_child(node)
	var hud := Node3D.new()
	hud.position = Vector3(0, 2.1, 0)
	node.add_child(hud)
	_gem(hud, Models.box(Vector3(0.8, 0.12, 0.03)), Color("2a2a2a"))
	var fill := _gem(hud, Models.box(Vector3(0.76, 0.08, 0.04)), Color("7dff9a"), Vector3(0, 0, 0.01))
	var mn := {"node": node, "mesh": m.body, "kind": e.kind, "uid": e.uid, "hud": hud, "fill": fill, "max": maxi(1, int(e.life)), "tile": e.tile, "pad": e.pad, "home": home, "idle": null, "gen": 0}
	minion_nodes[e.uid] = mn
	# a ring in the colour of its group at its feet, so the corner it belongs to is clear at a glance
	var gcol := Color(str(GROUPS[MINION_GROUP.get(str(e.kind), "gnaw")].col))
	if not flyer:
		var foot := MeshInstance3D.new()
		var ftm := TorusMesh.new()
		ftm.inner_radius = 0.42
		ftm.outer_radius = 0.6
		foot.mesh = ftm
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = gcol
		foot.material_override = fmat
		foot.scale = Vector3(1, 0.25, 1)
		foot.position = Vector3(0, 0.04, 0)
		node.add_child(foot)
	node.rotation.y = atan2(-home.x, -home.z + 0.5)
	if flyer:
		var grow := create_tween()
		grow.tween_property(node, "scale", Vector3.ONE, 0.3 / anim_speed)
		vfx.dust(node.position, 0.9, Color("9a86b8"), 6)
		await _minion_travel(node, home, 0.6, 0.0)
	else:
		await get_tree().create_timer(0.25 / anim_speed).timeout
		var rise := create_tween().set_parallel(true)
		rise.tween_property(node, "position:y", home.y, 0.42 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rise.tween_property(node, "scale", Vector3.ONE, 0.42 / anim_speed)
		vfx.dust(home + Vector3(0, 0.1, 0), 1.0, Color("cdbd9a"), 8)
		await rise.finished
	if is_instance_valid(node):
		node.rotation.y = atan2(-home.x, -home.z)
		if str(e.kind) == "blocker" and int(e.tile) >= 0:
			# its job is to block the path: it leaves its corner and stands on its tile
			mn.home = tile_pos(int(e.tile))
			await _minion_travel(node, mn.home, 0.9, 0.35)
		if is_instance_valid(node):
			_minion_idle(mn)


func _play_minion_attack(e: Dictionary) -> void:
	if not minion_nodes.has(e.uid) or not pads.has(e.tile):
		return
	var mn: Dictionary = minion_nodes[e.uid]
	var node: Node3D = mn.node
	_minion_busy(mn)
	var home: Vector3 = mn.home
	var pad: Vector3 = pads[e.tile].area.position
	var word := "NIBBLE" if mn.kind == "swarmer" else ("GNAW" if mn.kind == "biter" else "DIVE!")
	if mn.kind == "flyer":
		var top := node.position
		var low := pad + Vector3(0, 1.1, 0)
		node.rotation.y = atan2(pad.x - top.x, pad.z - top.z)
		var tw := create_tween()
		tw.tween_method(func(k: float):
			if is_instance_valid(node):
				node.position = top.lerp(low, 1.0 - absf(2.0 * k - 1.0)), 0.0, 1.0, 0.7 / anim_speed)
		await get_tree().create_timer(0.35 / anim_speed).timeout
		vfx.burst(pad + Vector3(0, 0.9, 0), "air", 1.0)
		vfx.float_text(pad + Vector3(0, 3.0, 0), word, Color("ffb347"), 40)
		_comic(pad + Vector3(0, 2.2, 0), "SWOOP!", Color("f4f1e6"), Color("0e0e12"))
		if tw.is_valid() and tw.is_running():  # after a long frame the dive may already be over; waiting then would never end
			await tw.finished
	else:
		var stand := pad + outward(e.tile) * 0.9
		await _minion_travel(node, stand, 0.8, 0.35)
		node.rotation.y = atan2(pad.x - node.position.x, pad.z - node.position.z)
		vfx.float_text(pad + Vector3(0, 3.0, 0), word, Color("ffb347"), 40)
		_comic(pad + Vector3(0, 2.2, 0), "NIBBLE!" if mn.kind == "swarmer" else "CHOMP!", Color("8a4dff"), Color.WHITE)
		for i in 3:
			var ch := create_tween()
			ch.tween_property(node, "scale", Vector3(1.2, 0.7, 1.2), 0.07 / anim_speed)
			ch.tween_property(node, "scale", Vector3.ONE, 0.07 / anim_speed)
			vfx.burst(pad + Vector3(0, 0.7, 0), "fire", 0.5)
			await _wait(0.14)
		await _minion_travel(node, home, 0.7, 0.35)
	if is_instance_valid(node):
		node.rotation.y = atan2(-home.x, -home.z)
		_minion_idle(mn)


func _pad_hurt(tile: int, text: String) -> void:
	if not pads.has(tile):
		return
	var pp: Vector3 = pads[tile].area.position
	vfx.dust(pp + Vector3(0, 0.5, 0), 1.0, Color("cdbd9a"), 7)
	vfx.junk(pp + Vector3(0, 0.6, 0), 4, 0.6, [Color("ffe03a"), Color("2c2f36"), Color("e9e4d2")])
	var w: Node3D = pads[tile].weapon
	if w != null:
		vfx.hit_flash(Models._first_mesh(w), 3.0)
		var z0 := w.rotation_degrees.z
		var wob := create_tween()
		wob.tween_property(w, "rotation_degrees:z", z0 + 9.0, 0.06 / anim_speed)
		wob.tween_property(w, "rotation_degrees:z", z0 - 6.0, 0.08 / anim_speed)
		wob.tween_property(w, "rotation_degrees:z", z0, 0.08 / anim_speed)
	vfx.camera_shake(cam, 0.15, 0.2)


## Attacks that already pop their own comic word (CHOMP!, SWOOP!, BOOM!, KRAKOOM!) so the jam adds only smoke, no second word.
const SELF_WORDED := ["swarmer", "biter", "bomber", "flyer", "boulder"]


func _pad_broke(tile: int, source := "") -> void:
	if not pads.has(tile):
		return
	var pp: Vector3 = pads[tile].area.position
	vfx.dust(pp + Vector3(0, 0.4, 0), 2.0, Color("b9a78a"), 12)
	vfx.junk(pp + Vector3(0, 0.8, 0), 7, 0.8, [Color("ffe03a"), Color("2c2f36"), Color("e9e4d2"), Color("8a8f9c")])
	vfx.dust(pp + Vector3(0, 1.4, 0), 1.0, Color("6a6560"), 6)
	vfx.camera_shake(cam, 0.25, 0.25)
	if not SELF_WORDED.has(source):
		_comic(pp + Vector3(0, 2.4, 0), _comic_word("jam"), Color("9aa3ad"))
	_say("A tower jammed! It cannot shoot. Repair it, or the next attack destroys it.")


func _pad_destroyed(tile: int, source := "") -> void:
	if not pads.has(tile):
		return
	var pp: Vector3 = pads[tile].area.position
	vfx.dust(pp + Vector3(0, 0.4, 0), 2.6, Color("b9a78a"), 16)
	vfx.junk(pp + Vector3(0, 0.8, 0), 12, 1.1, [Color("ffe03a"), Color("2c2f36"), Color("e9e4d2"), Color("8a8f9c")])
	vfx.burst(pp + Vector3(0, 1.0, 0), "fire", 1.6)
	vfx.camera_shake(cam, 0.45, 0.4)
	if not SELF_WORDED.has(source):
		_comic(pp + Vector3(0, 2.4, 0), "KRAKOOM!", Color("ff8a2a"), Color.WHITE, 1.15)
	_say("A tower was destroyed! That pad is gone for this level.")


func _minion_fuse(e: Dictionary) -> void:
	if not minion_nodes.has(e.uid):
		return
	var node: Node3D = minion_nodes[e.uid].node
	vfx.float_text(node.position + Vector3(0, 2.4, 0), "BOOM IN %d" % int(e.fuse), Color("ffb347"), 44)
	vfx.hit_flash(minion_nodes[e.uid].mesh, 4.0)
	_minion_busy(minion_nodes[e.uid])
	node.scale = Vector3.ONE * (1.0 + 0.18 * float(3 - int(e.fuse)))
	vfx.sparkles(node.position + Vector3(0, 1.4, 0), Color("ffb347"), 4, 0.6, 0.22)


func _minion_exploded(e: Dictionary) -> void:
	if minion_nodes.has(e.uid):
		var node: Node3D = minion_nodes[e.uid].node
		if pads.has(e.tile) and is_instance_valid(node):
			# the bomber runs from its corner to the tower it is going to blow up
			_minion_busy(minion_nodes[e.uid])
			await _minion_travel(node, pads[e.tile].area.position + outward(e.tile) * 0.9, 0.8, 0.35)
		await _minion_gone(e.uid, "", false)
		var _n := node
	if pads.has(e.tile):
		var pp: Vector3 = pads[e.tile].area.position + Vector3(0, 0.6, 0)
		vfx.burst(pp, "fire", 2.6)
		vfx.ring(Vector3(pp.x, 0.2, pp.z), Color("ff9d3a"), 2.6, 0.5)
		vfx.flash(pp, Color("ffb347"), 4.0, 0.4)
		vfx.camera_shake(cam, 0.4, 0.35)
		_comic(pp + Vector3(0, 1.6, 0), "BOOM!", Color("f4f1e6"), Color("0e0e12"), 1.2)
	await _wait(0.3)


## What a status looks like when it lands: a tag over the target in the status's own colour and a small burst.
const STATUS_LOOK := {
	"burn": ["BURNING", "fire"], "slow": ["SLOWED", "water"], "freeze": ["FROZEN", "water"], "stun": ["STUNNED", "shock"],
	"push": ["PUSHED", "air"], "strip": ["SHIELD OFF", "air"],
}


func _status_pos(e: Dictionary) -> Vector3:
	if e.has("uid"):
		if minion_nodes.has(e.uid):
			return minion_nodes[e.uid].node.position + Vector3(0, 1.4, 0)
	elif enemy_nodes.has(e.get("enemy", -1)):
		return enemy_nodes[e.enemy].node.position + Vector3(0, 2.4, 0)
	return Vector3.INF


func _play_status(e: Dictionary) -> void:
	var at := _status_pos(e)
	if at == Vector3.INF or not STATUS_LOOK.has(e.status):
		return
	var look: Array = STATUS_LOOK[e.status]
	vfx.burst(at, look[1], 0.7)
	vfx.float_text(at + Vector3(0, 0.4, 0), look[0], vfx.paint_of(look[1]), 40)


func _play_burn_tick(e: Dictionary) -> void:
	var at := _status_pos(e)
	if at == Vector3.INF:
		return
	vfx.burst(at, "fire", 0.5)
	vfx.float_text(at, "-%d" % int(e.damage), Color("ff8a2a"), 40)
	if e.has("uid") and minion_nodes.has(e.uid):
		var mn: Dictionary = minion_nodes[e.uid]
		var frac := clampf(float(e.life) / float(mn.max), 0.0, 1.0)
		mn.fill.scale.x = maxf(0.02, frac)
		mn.fill.position.x = -0.38 * (1.0 - frac)
		vfx.hit_flash(mn.mesh, 2.0)
	elif e.has("enemy"):
		refresh()


func _minion_skips(e: Dictionary) -> void:
	if not minion_nodes.has(e.uid):
		return
	var mn: Dictionary = minion_nodes[e.uid]
	var frozen: bool = e.type == "minion_frozen"
	vfx.float_text(mn.node.position + Vector3(0, 1.4, 0), "FROZEN" if frozen else "ZAP", Color("6fd0ff") if frozen else Color("ffe94a"), 36)


func _minion_hit(e: Dictionary) -> void:
	if not minion_nodes.has(e.uid):
		return
	var mn: Dictionary = minion_nodes[e.uid]
	var pos: Vector3 = mn.node.position + Vector3(0, 1.2, 0)
	vfx.hit_flash(mn.mesh, 3.0)
	vfx.burst(pos, last_fire.element if last_fire.element != "" else "fire", 0.9)
	vfx.float_text(pos + Vector3(0, 0.6, 0), "-%d" % int(e.damage), Color("ffd23f") if e.get("crit", false) else Color("ffffff"), 48)
	var frac := clampf(float(e.life) / float(mn.max), 0.0, 1.0)
	mn.fill.scale.x = maxf(0.02, frac)
	mn.fill.position.x = -0.38 * (1.0 - frac)


func _minion_gone(uid: int, text: String, reward: bool) -> void:
	if not minion_nodes.has(uid):
		return
	var mn: Dictionary = minion_nodes[uid]
	minion_nodes.erase(uid)
	var node: Node3D = mn.node
	var pos := node.position + Vector3(0, 1.0, 0)
	if reward:
		vfx.burst(pos, "shock", 1.6)
		if text != "":
			vfx.float_text(pos + Vector3(0, 1.0, 0), text, Color("ffd23f"), 44)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3.ONE * 0.05, 0.25 / anim_speed).set_ease(Tween.EASE_IN)
	await tw.finished
	node.queue_free()


func _play_healed(e: Dictionary) -> void:
	var en: Dictionary = enemy_nodes[e.enemy]
	var pos: Vector3 = en.node.position + Vector3(0, 1.6, 0)
	vfx.heal_mist(pos)
	if minion_nodes.has(e.get("uid", -1)):
		var mn: Dictionary = minion_nodes[e.uid]
		vfx.hit_flash(mn.mesh, 2.0)
		vfx.pulse(mn.node, 1.3, 0.3)
		var pending := {"n": 1}
		vfx.launch(mn.node.position + Vector3(0, 1.4, 0), pos, "water", 0.25, 0.45, 1.5, func(): pending.n -= 1, Color("7dff9a"))
		var guard := 0
		while pending.n > 0 and guard < 600:
			guard += 1
			await get_tree().process_frame
		vfx.float_text(pos, "+%d" % int(e.amount), Color("7dff9a"), 56)
	_update_bars()


func _play_boulder(e: Dictionary) -> void:
	var en: Dictionary = enemy_nodes[e.enemy]
	var node: Node3D = en.node
	var sc := float(engine.state.enemies[e.enemy].get("scale", 1.0))
	var landing := tile_pos(e.tile) + Vector3(0, 0.2, 0)
	if pads.has(e.tile):
		landing = pads[e.tile].area.position + Vector3(0, 0.4, 0)
	# the demon stoops, lifts a big rock over its head with both hands, then heaves it
	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.62
	sm.height = 1.1
	rock.mesh = sm
	rock.material_override = Models.mat(Color("8a7a66"), 0.0, 0.95)
	rock.position = Vector3(0, 0.5, 0.5) * sc
	rock.scale = Vector3.ONE * 0.2
	node.add_child(rock)
	vfx.dust(node.position + Vector3(0, 0.1, 0.4), 1.4, Color("b9a78a"), 10)
	var lift := create_tween().set_parallel(true)
	lift.tween_property(rock, "position", Vector3(0, 3.4, 0.1) * sc, 0.5 / anim_speed).set_trans(Tween.TRANS_SINE)
	lift.tween_property(rock, "scale", Vector3.ONE, 0.5 / anim_speed)
	lift.tween_property(node, "scale", Vector3(0.96, 1.14, 0.96), 0.5 / anim_speed)
	await _lean(node, -0.32, 0.5)
	await _lean(node, 0.45, 0.14)
	var from := rock.global_position
	rock.queue_free()
	var settle := create_tween().set_parallel(true)
	settle.tween_property(node, "scale", Vector3.ONE, 0.2 / anim_speed)
	settle.tween_property(node, "rotation:x", 0.0, 0.25 / anim_speed)
	var pending := {"n": 1}
	vfx.launch(from, landing, "fire", 0.55, 0.84, 4.2, func(): pending.n -= 1, Color("7a6a58"))
	var guard := 0
	while pending.n > 0 and guard < 900:
		guard += 1
		await get_tree().process_frame
	vfx.dust(landing, 2.0, Color("b9a78a"), 14)
	vfx.cracks(Vector3(landing.x, 0, landing.z), 1.8)
	vfx.camera_shake(cam, 0.35, 0.3)
	_comic(landing + Vector3(0, 2.2, 0), "KRAKOOM!", Color("ff8a2a"), Color.WHITE, 1.2)
	_say("A boulder smashes a tower!")
	await _wait(0.2)


func _hero_hurt_amount(amount: int, life: int, label: String) -> void:
	var pos: Vector3 = hero_chest()
	vfx.hit_flash(hero_body, 3.0)
	vfx.float_text(pos + Vector3(0, 1.0, 0), "-%d" % amount, Color("ff6b6b"), 64)
	vfx.float_text(pos + Vector3(0, 1.9, 0), label, Color("ffb347"), 30)
	_comic_hero(pos)
	vfx.camera_shake(cam, 0.25, 0.3)
	_life_hit(hero_bar, hero_ghost, hero_bar_label, hero_status, life, engine.max_life(), amount)


func _play_burrow(e: Dictionary) -> void:
	var en: Dictionary = enemy_nodes[e.enemy]
	var node: Node3D = en.node
	var base := Vector3(node.position.x, PLAT_TOP, node.position.z)
	vfx.dust(base + Vector3(0, 0.2, 0), 2.4, Color("d2b57e"), 16)
	vfx.junk(base + Vector3(0, 0.3, 0), 7, 0.9, [Color("6b5a44"), Color("8a7456"), Color("4a4033")])
	if e.burrowed:
		_flash_banner("IT BURROWS!", Color("c9a86a"))
		var tw := create_tween()
		tw.tween_property(node, "position:y", -2.6, 0.4 / anim_speed).set_ease(Tween.EASE_IN)
		await tw.finished
		node.visible = false
	else:
		node.visible = true
		var tw2 := create_tween()
		tw2.tween_property(node, "position:y", PLAT_TOP, 0.35 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw2.finished
		vfx.camera_shake(cam, 0.4, 0.3)
	await _wait(0.3)
	banner.text = ""


func _play_altitude(idx: int, up: bool) -> void:
	var en: Dictionary = enemy_nodes[idx]
	var node: Node3D = en.node
	var rig: Node3D = en.rig
	if up:
		_flash_banner("IT TAKES FLIGHT!", Color("9fd8e8"))
	else:
		_flash_banner("GROUNDED! Hit it with anything!", Color("7dff9a"))
		vfx.camera_shake(cam, 0.4, 0.3)
		vfx.dust(Vector3(node.position.x, 0.2, node.position.z), 2.0, Color("cfe8ee"), 10)
	var tw := create_tween()
	tw.tween_property(node, "position:y", PLAT_TOP + (1.6 if up else 0.0), 0.5 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	await _wait(0.4)
	banner.text = ""
	rig.position.y = rig.position.y


## The demon crouches and stamps: the ground shakes and dust rolls out.
func _enemy_stomp(idx: int) -> void:
	var node: Node3D = enemy_nodes[idx].node
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(1.1, 0.8, 1.1), 0.18 / anim_speed)
	tw.tween_property(node, "scale", Vector3(0.95, 1.18, 0.95), 0.1 / anim_speed)
	tw.tween_property(node, "scale", Vector3.ONE, 0.12 / anim_speed)
	await get_tree().create_timer(0.28 / anim_speed).timeout
	vfx.dust(node.position + Vector3(0, 0.1, 0), 2.4, Color("c8b48a"), 14)
	vfx.cracks(Vector3(node.position.x, 0, node.position.z), 2.2)
	vfx.camera_shake(cam, 0.3, 0.3)
	await get_tree().create_timer(0.15 / anim_speed).timeout


func _charge_mark(tile: int) -> void:
	if charge_marks.has(tile):
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.75
	ring.mesh = tm
	ring.material_override = Models.unshaded(Color("ff3b3b"))
	var pp: Vector3 = pads[tile].area.position if pads.has(tile) else tile_pos(tile)
	ring.position = Vector3(pp.x, 0.2, pp.z)
	add_child(ring)
	var loop := ring.create_tween().set_loops()
	loop.tween_property(ring, "scale", Vector3(1.4, 1.0, 1.4), 0.4)
	loop.tween_property(ring, "scale", Vector3(0.8, 1.0, 0.8), 0.4)
	charge_marks[tile] = ring
	vfx.float_text(ring.position + Vector3(0, 2.4, 0), "INCOMING!", Color("ff6b6b"), 44)


func _play_charge(e: Dictionary) -> void:
	if charge_marks.has(e.tile):
		charge_marks[e.tile].queue_free()
		charge_marks.erase(e.tile)
	if pads.has(e.tile):
		var pp: Vector3 = pads[e.tile].area.position + Vector3(0, 0.6, 0)
		vfx.dust(pp + Vector3(0, -0.3, 0), 2.2, Color("c8b48a"), 14)
		vfx.burst(pp, "fire", 1.2)
		vfx.ring(Vector3(pp.x, 0.2, pp.z), Color("ff6b6b"), 3.0, 0.5)
		vfx.camera_shake(cam, 0.5, 0.4)
	await _wait(0.4)


# ------------------------------------------------------------------ end of level

func _check_end() -> void:
	var s := engine.state
	if s.status == "playing":
		return
	_dbg("check_end: %s, %s" % [s.status, _mem()])
	await get_tree().process_frame  # lets the log line be drawn before the next step runs
	end_panel.visible = true
	end_panel.modulate.a = 0.0
	end_scroll.custom_minimum_size.y = 0
	end_scroll.scroll_vertical = 0
	end_busy = false
	_end_intro()
	_dbg("check_end: intro started, clearing rows")
	for c in end_rows.get_children():
		c.queue_free()
	for c in end_segments.get_children():
		c.queue_free()
	end_reward_rows = []
	if s.status == "won":
		cleared[level_id] = true
		_dbg("check_end: carry over")
		last_carry = engine.carry_over()
		var rid: String = level_info(level_id).region
		_dbg("check_end: region check")
		var done := region_cleared(rid)
		(end_banner.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PopupKit.PINK
		end_label.text = "REGION CLEARED!" if done else "BOSS DOWN!"
		end_label.add_theme_font_size_override("font_size", 32 if done else 40)
		end_sub.text = ("%s is yours · won in %d rolls" % [_region_name(), s.rolls_used]) if done else "Won in %d rolls" % s.rolls_used
		end_button.text = "BACK TO MAP" if done else "COLLECT"
		end_map_button.visible = not done
		_dbg("check_end: gains")
		var gains := engine.run_gains()
		_dbg("check_end: rows")
		_fill_reward_rows(gains)
		_dbg("check_end: rows done")
		var levels := region_levels(rid)
		end_progress.text = "%s · %d OF %d CLEARED" % [_region_name().to_upper(), levels.filter(func(l): return cleared.has(l.id)).size(), levels.size()]
		for l in levels:
			var seg := Panel.new()
			seg.custom_minimum_size = Vector2(0, 16)
			seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var col := Color("b6ff2e") if cleared.has(l.id) else Color("ffffff")
			if l.id == level_id and not done:
				col = Color("ff2d95")
			seg.add_theme_stylebox_override("panel", UiKit.style(col, Color("0e0e12"), 6, 3))
			end_segments.add_child(seg)
			if col == Color("ff2d95"):
				# bound to the segment: a looping tween left running on a deleted node spins forever in release builds
				var blink := seg.create_tween().set_loops()
				blink.tween_property(seg, "modulate:a", 0.45, 0.5)
				blink.tween_property(seg, "modulate:a", 1.0, 0.5)
		end_progress.visible = true
		end_segments.visible = true
		_dbg("check_end: done")
	else:
		end_label.text = "DEFEATED"
		(end_banner.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PopupKit.RED
		end_label.add_theme_font_size_override("font_size", 40)
		end_sub.text = "Try again."
		end_button.text = "Retry node"
		end_map_button.visible = false
		end_progress.visible = false
		end_segments.visible = false


## One row per reward the run really earned: gold, spray paint, tickets and each tower's cards.
func _fill_reward_rows(g: Dictionary) -> void:
	if int(g.gold) > 0:
		_reward_row("res://assets/ui/icon_coin.png", "Gold", "steps, minions, chests", int(g.gold), "coin")
	if int(g.sundust) > 0:
		_reward_row("res://assets/ui/icon_sundust.png", "Spray paint", "boss kill", int(g.sundust), "dust")
	if int(g.scrolls) > 0:
		_reward_row("res://assets/ui/icon_scroll.png", "Tickets", "found on the board", int(g.scrolls), "scroll")
	for c in g.cards:
		var d: Dictionary = engine.weapon_def(c.id)
		var note := "Place it on a pad next run"
		if not c.found:
			note = "Ready to level up in Towers" if int(c.have) >= int(c.need) else "Cards: %d / %d" % [int(c.have), int(c.need)]
		_reward_row("", ("NEW TOWER!  " if c.found else "") + str(d.name), note, int(c.n), "profile", c.id, float(c.have) / maxf(1.0, float(c.need)))


func _reward_row(icon: String, title: String, note: String, amount: int, kind: String, tower := "", fill := -1.0) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _hard_box(Color.WHITE, 12, 4, 3))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var tex := TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if tower != "":
		tex.texture = TowerScreen.icon_of(tower)
		tex.custom_minimum_size = Vector2(60, 72)
	else:
		tex.texture = load(icon)
		tex.custom_minimum_size = Vector2(52, 52)
	h.add_child(tex)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	h.add_child(mid)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", UiKit.INK)
	mid.add_child(t)
	var n := Label.new()
	n.text = note
	n.add_theme_font_size_override("font_size", 14)
	n.add_theme_color_override("font_color", Color("5b5b64"))
	mid.add_child(n)
	if fill >= 0.0:
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 12)
		pb.value = clampf(fill, 0.0, 1.0) * 100.0
		pb.add_theme_stylebox_override("background", UiKit.style(Color("dddddd"), Color("0e0e12"), 6, 3))
		pb.add_theme_stylebox_override("fill", UiKit.style(Color("19e3ff"), Color("19e3ff"), 4, 0))
		mid.add_child(pb)
	var v := Label.new()
	v.text = "+%d" % amount
	v.add_theme_font_size_override("font_size", 30)
	v.add_theme_color_override("font_color", UiKit.INK)
	h.add_child(v)
	end_rows.add_child(row)
	end_reward_rows.append({"node": tex, "kind": kind, "amount": amount, "icon": icon if tower == "" else "res://assets/ui/icon_card.png"})
	row.modulate.a = 0.0
	v.text = "+0"
	var tw := create_tween()
	tw.tween_interval((0.9 + 0.45 * (end_reward_rows.size() - 1)) / anim_speed)
	tw.tween_property(row, "modulate:a", 1.0, 0.25 / anim_speed)
	tw.tween_method(func(x: float): v.text = "+%d" % int(round(x)), 0.0, float(amount), 0.5 / anim_speed)


func _on_end_pressed(_to_map := false) -> void:
	var s := engine.state
	if end_busy:
		return
	if s.status != "won":
		_start_level(level_id, level_carry)
		return
	end_busy = true
	var g := engine.run_gains()
	# the top bar shows the totals as they were before this win, then they land one reward at a time
	gold_label.text = str(int(s.gold) - int(g.gold))
	scroll_label.text = str(int(s.scrolls) - int(g.scrolls))
	dust_label.text = str(int(s.sundust) - int(g.sundust))
	var latest := 0.0
	for r in end_reward_rows:
		var node: Control = r.node
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var from2: Vector2 = node.get_global_rect().get_center()
		var kind: String = r.kind
		var icon: String = r.icon
		var count := int(r.amount) if int(r.amount) <= 10 else int(r.amount) / 40
		var n := mini(10, maxi(2, count))
		for i in n:
			var delay := latest + 0.07 * i
			var last := i == n - 1
			get_tree().create_timer(delay / anim_speed).timeout.connect(func():
				_fly_from_screen(from2, icon, kind, func():
					if not last:
						return
					if kind == "coin":
						gold_label.text = str(s.gold)
					elif kind == "scroll":
						scroll_label.text = str(s.scrolls)
					elif kind == "dust":
						dust_label.text = str(s.sundust)))
		latest += 0.07 * n + 0.2
	end_panel.modulate.a = 1.0
	var fade := create_tween()
	fade.tween_interval(0.4 / anim_speed)
	fade.tween_property(end_panel, "modulate:a", 0.0, 0.3 / anim_speed)
	fade.parallel().tween_property(end_banner, "modulate:a", 0.0, 0.3 / anim_speed)
	fade.parallel().tween_property(end_badge, "modulate:a", 0.0, 0.3 / anim_speed)
	fade.parallel().tween_property(end_dim, "modulate:a", 0.0, 0.3 / anim_speed)
	await get_tree().create_timer((latest + 1.0) / anim_speed).timeout
	gold_label.text = str(s.gold)
	scroll_label.text = str(s.scrolls)
	dust_label.text = str(s.sundust)
	end_busy = false
	end_panel.visible = false
	end_banner.visible = false
	end_badge.visible = false
	end_dim.visible = false
	end_panel.modulate.a = 1.0
	_show_panel("map")


# ------------------------------------------------------------------ the finale: burst, KILL, blast, skulls

## The boss and every minion burst where they stand; their parts fall and lie on the floor until the KILL is tapped.
func _finale_burst(idx: int) -> void:
	dbg_event = "burst:slowmo"
	_dbg("burst start " + _mem())
	await _finisher()
	dbg_event = "burst:parts"
	_dbg("slowmo done ts=%.2f" % Engine.time_scale)
	var en: Dictionary = enemy_nodes[idx]
	var elem: String = engine.state.enemies[idx].element
	var col := vfx.color_of(elem)
	finale_spot = (en.node as Node3D).position
	var pos: Vector3 = finale_spot + Vector3(0, 1.0, 0)
	vfx.burst(pos, elem, 3.0)
	vfx.dust(finale_spot + Vector3(0, 0.3, 0), 3.0, Color("cdbd9a"), 18)
	vfx.ring(finale_spot + Vector3(0, 0.2, 0), col, 4.0, 0.7, 0.2)
	vfx.flash(pos, col, 6.0, 0.5)
	vfx.camera_shake(cam, 0.6, 0.45)
	_spawn_model_parts(en.node, 2.1)
	dbg_event = "burst:minions"
	_dbg("boss parts: %d pieces, %s" % [finale_parts.size(), _mem()])
	(en.node as Node3D).visible = false
	for uid in minion_nodes.keys():
		var mn: Dictionary = minion_nodes[uid]
		var node: Node3D = mn.node
		vfx.burst(node.position + Vector3(0, 0.8, 0), elem, 1.2)
		_spawn_model_parts(node, 1.0)
		node.queue_free()
	minion_nodes.clear()
	dbg_event = "burst:settle"
	_dbg("minion parts: %d pieces, %s" % [finale_parts.size(), _mem()])
	await _wait(1.5)  # the pieces land and lie there, then the win popup comes straight in
	_dbg("settle wait done " + _mem())
	await get_tree().process_frame  # lets the log line be drawn before the next step runs


func _spawn_parts(origin: Vector3, count: int, smin: float, smax: float, colors: Array, radius: float) -> void:
	for i in count:
		var sz := randf_range(smin, smax)
		var mi := MeshInstance3D.new()
		mi.mesh = Models.box(Vector3(sz, sz * randf_range(0.5, 1.3), sz * randf_range(0.6, 1.2)), 0.2, 0.04)
		mi.material_override = Models.mat(colors[i % colors.size()], 0.0, 0.7)
		add_child(mi)
		var a := randf() * TAU
		var r := randf_range(0.3, radius)
		var start := origin + Vector3(randf_range(-0.3, 0.3), randf_range(0.5, 1.6), randf_range(-0.3, 0.3))
		var land := origin + Vector3(cos(a) * r, sz * 0.4 + 0.05, sin(a) * r)
		mi.position = start
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		finale_parts.append(mi)
		var spin := Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		var tw := create_tween()
		var secs := randf_range(0.5, 0.8) / anim_speed
		tw.tween_method(func(t: float):
			if is_instance_valid(mi):
				mi.position = start.lerp(land, t) + Vector3(0, sin(PI * t) * 1.6, 0)
				mi.rotation += spin * 0.016, 0.0, 1.0, secs)
		tw.tween_property(mi, "position:y", land.y + 0.14, 0.09 / anim_speed)
		tw.tween_property(mi, "position:y", land.y, 0.09 / anim_speed)


## A flat sticker box: solid colour, black outline and a hard black shadow, like the reference.
func _hard_box(col: Color, radius: int, width: int, shadow: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color("0e0e12")
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color("000000")
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(shadow, shadow)
	return sb


func _flat_button(b: Button, col: Color, font: int) -> void:
	b.add_theme_stylebox_override("normal", _hard_box(col, 12, 4, 3))
	b.add_theme_stylebox_override("hover", _hard_box(col.lightened(0.08), 12, 4, 3))
	b.add_theme_stylebox_override("pressed", _hard_box(col.darkened(0.12), 12, 4, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("0e0e12"))
	b.add_theme_color_override("font_hover_color", Color("0e0e12"))
	b.add_theme_color_override("font_pressed_color", Color("0e0e12"))
	b.add_theme_font_size_override("font_size", font)
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/Nunito.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 900}
	b.add_theme_font_override("font", fv)


## Pop the panel in, stamp the headline onto it and settle the badge, like the reference.
func _end_intro() -> void:
	_dbg("popup intro start")
	await get_tree().process_frame
	_dbg("intro frame 1")
	await get_tree().process_frame
	_dbg("intro frame 2")
	end_scroll.custom_minimum_size.y = minf(end_rows.get_combined_minimum_size().y, 500.0)
	end_panel.reset_size()
	_dbg("intro reset size")
	await get_tree().process_frame
	_dbg("intro frame 3")
	await get_tree().process_frame
	_dbg("intro frame 4")
	# centre it on the screen, a little above the middle so the headline has room
	var vs := get_viewport().get_visible_rect().size
	end_panel.position = Vector2((vs.x - end_panel.size.x) * 0.5, (vs.y - end_panel.size.y) * 0.5 - 20.0)
	_dbg("popup intro laid out")
	end_panel.scale = Vector2.ONE
	end_panel.pivot_offset = end_panel.size * 0.5
	var pr := end_panel.get_global_rect()
	var big := 1.1  # the whole popup is drawn 10% larger
	end_banner.size = Vector2.ZERO
	end_banner.reset_size()
	end_banner.pivot_offset = end_banner.size * 0.5
	end_banner.global_position = Vector2(pr.get_center().x - end_banner.size.x * 0.5, pr.get_center().y - pr.size.y * 0.5 * big - end_banner.size.y * 0.5 - 6)
	end_banner.visible = true
	end_badge.visible = end_label.text != "DEFEATED"
	end_badge.pivot_offset = end_badge.size * 0.5
	end_badge.global_position = Vector2(pr.get_center().x + pr.size.x * 0.5 * big - 92, pr.get_center().y - pr.size.y * 0.5 * big - 70)
	if not end_dim.visible:
		end_dim.modulate.a = 0.0
		end_dim.visible = true
	create_tween().tween_property(end_dim, "modulate:a", 1.0, 0.45 / anim_speed)
	end_panel.scale = Vector2.ONE * 0.4
	end_panel.modulate.a = 0.0
	end_banner.scale = Vector2.ONE * 2.4
	end_banner.modulate.a = 0.0
	end_badge.modulate.a = 0.0
	end_badge.scale = Vector2.ONE * big
	var k := 1.0 / anim_speed
	var tw := create_tween().set_parallel(true)
	tw.tween_property(end_panel, "scale", Vector2.ONE * big, 0.45 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(end_panel, "modulate:a", 1.0, 0.2 * k)
	tw.tween_property(end_banner, "scale", Vector2.ONE * big, 0.35 * k).set_delay(0.25 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(end_banner, "modulate:a", 1.0, 0.1 * k).set_delay(0.25 * k)
	tw.tween_property(end_badge, "modulate:a", 1.0, 0.3 * k).set_delay(0.4 * k)
	# the headline lands with a thud, then the reward rows slam in one after another
	get_tree().create_timer(0.45 * k).timeout.connect(func(): vfx.camera_shake(cam, 0.3, 0.2))
	var ri := 0
	for r in end_rows.get_children():
		var row := r as Control
		row.modulate.a = 0.0
		row.pivot_offset = row.size * 0.5
		row.scale = Vector2.ONE * 0.8
		var rd := (0.5 + 0.12 * ri) * k
		tw.tween_property(row, "modulate:a", 1.0, 0.12 * k).set_delay(rd)
		tw.tween_property(row, "scale", Vector2.ONE, 0.25 * k).set_delay(rd).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ri += 1


# ------------------------------------------------------------------ real body parts for the burst

## Pieces by mesh name: the head, the body, an arm with its hand, a leg with its boot, and anything else the model carries.
const PIECE_OF := {
	"helmet": "head", "visor": "head", "flame_eyes": "head", "brows": "head", "jaw": "head", "horn": "head", "guard": "head", "crown": "head",
	"skin": "body", "badge": "body", "badge_y": "body", "belt": "body", "studs": "body", "buckle": "body", "plate": "body", "plate_studs": "body", "stripes": "body", "pads": "body",
	"arms": "arm", "hands": "arm", "legs": "leg", "boots": "leg", "soles": "leg",
	"shield": "shield", "shield_band": "shield", "shield_rim": "shield", "sign": "sign", "sign_bar": "sign",
}


## Splits a mesh into its left and right halves by triangle position, keeping the colours. Returns [] if it cannot.
func _split_halves(mesh: Mesh) -> Array:
	if not (mesh is ArrayMesh) or mesh.get_surface_count() == 0:
		return []
	var cx: float = mesh.get_aabb().get_center().x
	var halves := [ArrayMesh.new(), ArrayMesh.new()]
	for sidx in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(sidx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size()))
		var side := [PackedInt32Array(), PackedInt32Array()]
		for t in range(0, idx.size() - 2, 3):
			var c := (verts[idx[t]].x + verts[idx[t + 1]].x + verts[idx[t + 2]].x) / 3.0
			var k := 0 if c < cx else 1
			side[k].append(idx[t])
			side[k].append(idx[t + 1])
			side[k].append(idx[t + 2])
		for k in 2:
			if side[k].is_empty():
				continue
			var a := arrays.duplicate()
			a[Mesh.ARRAY_INDEX] = side[k]
			(halves[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var m: Material = mesh.surface_get_material(sidx)
			if m != null:
				(halves[k] as ArrayMesh).surface_set_material((halves[k] as ArrayMesh).get_surface_count() - 1, m)
	if (halves[0] as ArrayMesh).get_surface_count() == 0 or (halves[1] as ArrayMesh).get_surface_count() == 0:
		return []
	return halves


func _used_aabb(mesh: Mesh) -> AABB:
	var box := AABB()
	var first := true
	for sidx in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(sidx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var used: Array = idx if not idx.is_empty() else range(verts.size())
		for i in used:
			if first:
				box = AABB(verts[i], Vector3.ZERO)
				first = false
			else:
				box = box.expand(verts[i])
	return box


## Breaks a creature's model into its real pieces and throws them out to lie on the floor. Returns nothing; the pieces
## are kept in finale_parts so the blast can clear them.
func _spawn_model_parts(model: Node3D, radius: float) -> void:
	var groups := {}  # piece name -> [{"mi": MeshInstance3D, "mesh": Mesh}]
	for c in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or String(mi.name).begins_with("@") or mi.get_aabb().size.y < 0.001:
			continue
		var key: String = PIECE_OF.get(String(mi.name), String(mi.name))
		if key == "arm" or key == "leg":
			var halves := _split_halves(mi.mesh)
			if halves.size() == 2:
				for k in 2:
					var gk := "%s_%d" % [key, k]
					if not groups.has(gk):
						groups[gk] = []
					groups[gk].append({"mi": mi, "mesh": halves[k]})
				continue
		if not groups.has(key):
			groups[key] = []
		groups[key].append({"mi": mi, "mesh": mi.mesh})
	var names := groups.keys()
	var n := names.size()
	var spin0 := randf() * TAU
	for gi in n:
		var members: Array = groups[names[gi]]
		# the world-space box of the whole piece
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for mb in members:
			var bb := _used_aabb(mb.mesh)
			for cx in [0, 1]:
				for cy in [0, 1]:
					for cz in [0, 1]:
						var p: Vector3 = (mb.mi as MeshInstance3D).global_transform * (bb.position + bb.size * Vector3(cx, cy, cz))
						lo = lo.min(p)
						hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		var size := hi - lo
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.global_position = centre
		for mb in members:
			var d := MeshInstance3D.new()
			d.mesh = mb.mesh
			d.material_override = (mb.mi as MeshInstance3D).material_override
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(d)
			d.global_transform = (mb.mi as MeshInstance3D).global_transform
		finale_parts.append(pivot)
		# where it lands: spread round the spot, the head and the body closest
		var ang := spin0 + TAU * float(gi) / float(maxi(1, n)) + randf_range(-0.25, 0.25)
		var dist := radius * (0.35 if names[gi] in ["body", "head"] else randf_range(0.7, 1.0))
		var ground_y := model.global_position.y
		var lie := size.y > 1.3 * minf(size.x, size.z) and not String(names[gi]).begins_with("shield")
		var land := Vector3(model.global_position.x + cos(ang) * dist, ground_y + (size.x if lie else size.y) * 0.5 + 0.04, model.global_position.z + sin(ang) * dist)
		var target := Vector3(randf_range(-0.12, 0.12), randf() * TAU, (PI * 0.5 * (1.0 if randf() < 0.5 else -1.0)) if lie else randf_range(-0.2, 0.2))
		var spin := Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
		var start := centre
		var secs := randf_range(0.8, 1.2) / anim_speed
		var tw := create_tween()
		tw.tween_method(func(t: float):
			if is_instance_valid(pivot):
				pivot.position = start.lerp(land, t) + Vector3(0, sin(PI * t) * randf_range(1.2, 1.2) * (1.0 + size.y * 0.5), 0)
				pivot.rotation = target * t + spin * (1.0 - t) * t, 0.0, 1.0, secs)
		tw.tween_property(pivot, "position:y", land.y + 0.18, 0.1 / anim_speed)
		tw.tween_property(pivot, "position:y", land.y, 0.1 / anim_speed)



## Diagnostics only (web, ?autokill=1): spawns minions and kills the boss through the normal playback, printing each step to the browser console.
func _autokill() -> void:
	auto_boost = true
	await get_tree().create_timer(3.0).timeout
	for k in ["swarmer", "biter", "blocker", "shielder", "bomber", "healer", "flyer"]:
		var ev := []
		Threats.spawn_minion(engine, k, ev)
		for x in ev:
			if x.type == "minion_spawned":
				_spawn_minion_node(x)
	await get_tree().create_timer(1.0).timeout
	print("AUTOKILL: killing the boss, time_scale=", Engine.time_scale)
	engine.state.enemies[0].life = 0
	engine.state.status = "won"
	busy = true
	await _play([{"type": "enemy_defeated", "enemy": 0, "sundust": 5}])
	print("AUTOKILL: playback finished, time_scale=", Engine.time_scale)
	busy = false
	refresh()
	_check_end()
	await get_tree().create_timer(3.0).timeout
	print("AUTOKILL: popup visible=", end_panel.visible)


## Diagnostics only (web, ?autokill=2): plays node 2 for real (minions, boulders, towers) until the fight ends, printing each roll.
func _autoplay() -> void:
	await get_tree().create_timer(3.0).timeout
	_start_level("level_02", {})
	_show_panel("board")
	await get_tree().create_timer(1.0).timeout
	engine.state.gold = 9999
	var i := 0
	for t in engine.state.pads:
		engine.state.pads[t].unlocked = true
		engine.state.pads[t].level = 1
		engine.state.pads[t].weapon = ["w_fire", "w_water", "w_shock", "w_air", "w_water2", "w_air2", "w_shock2", "w_fire2"][i % 8]
		i += 1
	engine.state.enemies[0].life = 260
	engine.state.enemies[0].max_life = 260
	refresh()
	var guard := 0
	while engine.state.status == "playing" and guard < 40:
		guard += 1
		print("AUTOPLAY: roll ", guard, " minions=", engine.state.minions.size(), " boss=", engine.state.enemies[0].life)
		do_roll(1 + randi() % 6)
		var t0 := Time.get_ticks_msec()
		while busy and Time.get_ticks_msec() - t0 < 90000:
			await get_tree().process_frame
		if busy:
			print("AUTOPLAY: STUCK in roll ", guard, " event=", dbg_event)
			return
		await get_tree().create_timer(0.3).timeout
	print("AUTOPLAY: fight ended status=", engine.state.status, " popup=", end_panel.visible)
	await get_tree().create_timer(4.0).timeout
	print("AUTOPLAY: popup visible=", end_panel.visible)


## Cheat button: starts node 2 right now with 1000 gold, from any screen.
func _cheat_node2() -> void:
	if busy:
		return
	_start_level("level_02", {})
	_show_panel("board")
	await get_tree().process_frame
	engine.state.gold = 1000
	refresh()
	_say("Cheat: node 2 with 1000 gold.")


## Diagnostics only (web, ?autokill=3): wins node 2 three times in a row, collecting each time, and reports frames and memory.
func _autowins() -> void:
	await get_tree().create_timer(3.0).timeout
	for win in 3:
		_start_level("level_02", {})
		_show_panel("board")
		await get_tree().create_timer(1.0).timeout
		engine.state.gold = 9999
		var i := 0
		for t in engine.state.pads:
			engine.state.pads[t].unlocked = true
			engine.state.pads[t].level = 2
			engine.state.pads[t].weapon = ["w_fire", "w_water", "w_shock", "w_air", "w_water2", "w_air2", "w_shock2", "w_fire2"][i % 8]
			i += 1
		engine.state.enemies[0].life = 150
		engine.state.enemies[0].max_life = 150
		refresh()
		var guard := 0
		while engine.state.status == "playing" and guard < 40:
			guard += 1
			do_roll(1 + randi() % 6)
			while busy:
				await get_tree().process_frame
			await get_tree().create_timer(0.3).timeout
		print("AUTOWIN ", win + 1, ": status=", engine.state.status, " rolls=", guard, " frames=", Engine.get_process_frames(), " ", _mem())
		for k in 8:
			await get_tree().create_timer(1.0).timeout
			print("AUTOWIN ", win + 1, ": +", k + 1, "s popup=", end_panel.visible, " frames=", Engine.get_process_frames())
		if end_panel.visible:
			await _on_end_pressed(true)
		print("AUTOWIN ", win + 1, ": collected ", _mem())
	print("AUTOWIN: all done")


## Diagnostics only (web, ?autokill=shot:NAME): opens one popup or sheet so it can be photographed. Prints "SHOT READY" when done.
## yaw offset, lean (z) in degrees, lift, scale: used by the portrait shots so each figure strikes its own pose
const PORTRAIT_POSES := [[-25.0, 0.0, 0.0, 1.0], [20.0, -8.0, 0.0, 1.0], [-15.0, 6.0, 0.0, 1.0], [25.0, 0.0, 0.0, 1.0]]


func _shot_setup(name: String) -> void:
	anim_speed = 6.0
	dbg_label.visible = false
	for c in get_tree().get_nodes_in_group("cheat_button"):
		(c as Control).visible = false
	await get_tree().create_timer(3.0).timeout
	engine.state.gold = 1200
	engine.state.scrolls = 3
	if name.begins_with("poses_"):
		# diagnostics: the boss and three minions in each pose, front on, for the pose mock page
		set_process(false)
		var pc := Vector3(300, 0, 300)
		var prig := cam.get_parent() as Node3D
		prig.position = pc
		cam.size = 26.0
		for c in get_children():
			if c is CanvasLayer:
				c.visible = false
		var pfloor := Models.add(self, Models.box(Vector3(30, 0.2, 30), 0.1, 0.1), Models.mat(Color("ffffff") if name.ends_with("_w") else Color("000000"), 0.0, 0.9), pc + Vector3(0, -0.15, 0))
		pfloor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pr := cam.global_transform.basis.x
		pr.y = 0.0
		pr = pr.normalized()
		var pf := -cam.global_transform.basis.z
		pf.y = 0.0
		pf = pf.normalized()
		var pose_names: Array = ["idle", "roar", "charge", "hurt", "taunt"]
		var rows: Array = [["boss", "shock", "d_meadow"], ["minion", "swarmer", ""], ["minion", "shielder", ""], ["minion", "biter", ""]]
		for r in rows.size():
			for c in pose_names.size():
				var fig: Node3D = Models.enemy(rows[r][1], rows[r][2], 1.0).node if rows[r][0] == "boss" else Models.minion(rows[r][1]).node
				var inner := fig.get_child(0).get_child(0) as Node3D if fig.get_child(0).get_child_count() > 0 else null
				fig.position = pc + pr * (c - 2.0) * 2.5 + pf * (r - 1.5) * -4.2
				fig.rotation.y = deg_to_rad(45.0)
				add_child(fig)
				if inner != null:
					Poses.apply(inner, pose_names[c])
				await get_tree().process_frame
				print("PORTRAIT ", r, " ", c, " ", cam.unproject_position(fig.global_position + Vector3(0, 1.0, 0)))
		await get_tree().create_timer(0.5).timeout
		print("SHOT READY")
		return
	if name.begins_with("portraits_"):
		# diagnostics: the demons, minions and towers in a grid, so they can be cut out as portraits for mock pages
		set_process(false)
		var center := Vector3(300, 0, 300)
		var rig := cam.get_parent() as Node3D
		rig.position = center
		cam.size = 26.0
		for c in get_children():
			if c is CanvasLayer:
				c.visible = false
		var floor_box := Models.add(self, Models.box(Vector3(30, 0.2, 30), 0.1, 0.1), Models.mat(Color("ffffff") if name.ends_with("_w") else (Color("000000") if name.ends_with("_k") else Color("3a3d45")), 0.0, 0.9), center + Vector3(0, -0.15, 0))
		floor_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var made: Array = []
		if name.begins_with("portraits_a"):
			for b in [["shock", "d_meadow"], ["water", "d_north"], ["fire", "d_east"], ["air", "d_south"], ["shock", "d_west"]]:
				made.append(Models.enemy(b[0], b[1], 1.0).node)
			for k in ["swarmer", "biter", "blocker", "bomber", "healer", "shielder", "flyer"]:
				made.append(Models.minion(k).node)
		else:
			for w in engine.data.weapons.weapons:
				made.append(TowerModels.build(str(w.element), Threats.role_of(engine, str(w.id)), Threats.anti_air(engine, str(w.id)), int(w.get("tier", 1)), 3))
		for i in made.size():
			var n: Node3D = made[i]
			var right := cam.global_transform.basis.x
			right.y = 0.0
			right = right.normalized()
			var fwd := -cam.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			n.position = center + right * (i % 4 - 1.5) * 3.0 + fwd * (i / 4 - 1.0) * 5.4
			var rd := name.rfind("_r")
			var base_rot := PI * 0.75
			var rs := name.substr(rd + 2).split("_")[0]
			if rd > 0 and rs.is_valid_int():
				base_rot = deg_to_rad(float(rs))
			n.rotation.y = base_rot
			var pz: Array = PORTRAIT_POSES[i % PORTRAIT_POSES.size()] if name.contains("_pose") else [0.0, 0.0, 0.0, 1.0]
			n.rotation.y += deg_to_rad(float(pz[0]))
			n.rotation.z = deg_to_rad(float(pz[1]))
			n.position.y += float(pz[2])
			n.scale = Vector3.ONE * float(pz[3])
			add_child(n)
			await get_tree().process_frame
			print("PORTRAIT ", i, " ", cam.unproject_position(n.global_position + Vector3(0, 1.0, 0)))
		await get_tree().create_timer(0.5).timeout
		print("SHOT READY")
		return
	if name.begins_with("tw_"):
		# diagnostics: "tw_w_torch+w_frost+w_tesla+w_fan" builds those four towers on the board and shows it
		var ids: PackedStringArray = name.substr(3).replace(" ", "+").split("+")
		engine.state.gold = 99999
		for k in ids.size():
			engine.state.towers[ids[k]].level = maxi(1, int(engine.state.towers[ids[k]].level))
			engine.equip_tower(ids[k], k)
		for t in GameEngine.pad_tiles():
			press_pad(t)
		refresh()
		await get_tree().create_timer(0.6).timeout
		return
	match name:
		"map_locked", "map_ready", "lair_a", "lair_b", "lair_d", "region_open":
			_show_panel("map")
			await get_tree().create_timer(1.0).timeout
			var m: MapScreen = map_screen
			m.set_zoom(0.3)
			m.center = Vector2(1180, 1540)
			m._apply_camera()
			if name == "map_locked":
				m.show_region_sheet("north")
			elif name == "map_ready":
				profile.level = 3
				profile.keys = 1
				m.show_region_sheet("north")
			elif name == "lair_a":
				m.show_lair_sheet("meadow", 0)
			elif name == "lair_b":
				cleared["level_01"] = true
				m.show_lair_sheet("meadow", 1)
			elif name == "lair_d":
				cleared["level_01"] = true
				cleared["level_02"] = true
				cleared["level_03"] = true
				m.show_lair_sheet("meadow", 3)
		"map_cleared":
			# level 1 cleared and a second region open: the hero moves on and every playable node blinks
			_show_panel("map")
			await get_tree().create_timer(1.0).timeout
			cleared["level_01"] = true
			if not profile.unlocked.has("north"):
				profile.unlocked.append("north")
			_show_panel("towers")
			await get_tree().create_timer(0.3).timeout
			_show_panel("map")
			await get_tree().create_timer(2.2).timeout
			var m2: MapScreen = map_screen
			m2.set_zoom(0.62)
			m2.center = m2.hero_spot() + Vector2(0, 60)
			m2._apply_camera()
		"comics":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			for t in GameEngine.pad_tiles():
				press_pad(t)
			var evs2 := []
			Threats.spawn_minion(engine, "shielder", evs2)
			for x in evs2:
				if x.type == "minion_spawned":
					await _spawn_minion_node(x)
			refresh()
			await get_tree().create_timer(0.8).timeout
			anim_speed = 0.2
			last_fire = {"element": "fire", "double": false, "weapon": "w_fire", "prev": "", "thrown": true}
			_comic_enemy_hit(enemy_nodes[0].node.position + Vector3(0.9, 2.7, 0), "fire", false, false)
			_comic(enemy_nodes[0].node.position + Vector3(-1.6, 3.6, 0), "CLANG!", Color("ff7ab8"), Color.WHITE)
			_hero_hurt_amount(5, 140, "TEST")
			var ft2: int = GameEngine.pad_tiles()[2]
			_comic(pads[ft2].area.position + Vector3(0, 2.2, 0), "CHOMP!", Color("8a4dff"), Color.WHITE)
			var ft3: int = GameEngine.pad_tiles()[5]
			_comic(pads[ft3].area.position + Vector3(0, 2.4, 0), "CLUNK!", Color("9aa3ad"), Color.WHITE)
			await get_tree().create_timer(0.1).timeout
		"minion_run":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			var evs3 := []
			Threats.spawn_minion(engine, "biter", evs3)
			for x in evs3:
				if x.type == "minion_spawned":
					await _spawn_minion_node(x)
			await get_tree().create_timer(0.8).timeout
			anim_speed = 0.3
			for uid in minion_nodes:
				_minion_travel(minion_nodes[uid].node, Vector3(0.5, PLAT_TOP, -2.0), 3.0, 0.35)
			await get_tree().create_timer(0.2).timeout
		"plates", "wreck":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			for t in GameEngine.pad_tiles():
				press_pad(t)
			if name == "plates":
				var evs4 := []
				Threats.spawn_minion(engine, "shielder", evs4)
				for x in evs4:
					if x.type == "minion_spawned":
						await _spawn_minion_node(x)
				refresh()
			else:
				var tl: Array = GameEngine.pad_tiles()
				engine.state.rolls_used = 1
				Threats.damage_pad(engine, tl[1], 1, "t", [])
				Threats.damage_pad(engine, tl[2], 1, "t", [])
				engine.state.rolls_used = 2
				Threats.damage_pad(engine, tl[2], 1, "t", [])
				refresh()
			await get_tree().create_timer(0.3).timeout
		"all_minions":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			for k in ["swarmer", "swarmer", "biter", "blocker", "shielder", "bomber", "healer", "flyer"]:
				var evs := []
				Threats.spawn_minion(engine, k, evs)
				for x in evs:
					if x.type == "minion_spawned":
						await _spawn_minion_node(x)
			refresh()
			await get_tree().create_timer(1.2).timeout
		"fire_minion":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			for t in GameEngine.pad_tiles():
				press_pad(t)
			var ft: int = GameEngine.pad_tiles()[0]
			await _spawn_minion_node({"kind": "biter", "uid": 99, "tile": -1, "pad": ft, "life": 30})
			anim_speed = 0.12
			_play_fire({"type": "weapon_fire", "tile": ft, "weapon": engine.state.pads[ft].weapon, "element": "fire", "level": 1, "multiplier": 1.0,
				"double": false, "weakened": false, "prev_element": "", "combo": "", "role": "sweeper", "targets": [0], "minion_targets": [99]})
			await get_tree().create_timer(4.2).timeout
		"hit_paint":
			# a thrown weapon's hit on the boss: paint should land on the body and run down it
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			last_fire = {"element": "water", "double": false, "weapon": "w_water", "prev": "", "thrown": true}
			anim_speed = 0.5  # slow, so the paint is still on the body when the picture is taken
			_play_enemy_hit({"enemy": 0, "damage": 12, "life": 40.0, "effect": "", "crit": false, "immune": ""})
		"tower_a":
			_show_panel("towers")
			await get_tree().create_timer(1.0).timeout
			tower_screen._open_detail("w_water2")
		"tower_tab":
			_show_panel("towers")
			await get_tree().create_timer(1.0).timeout
			tower_screen.refresh()
		"tower_b":
			_show_panel("towers")
			await get_tree().create_timer(1.0).timeout
			tower_screen._open_detail("w_frost")
		"tower_full", "tower_anim":
			_show_panel("towers")
			await get_tree().create_timer(1.0).timeout
			engine.state.towers["w_water"].cards = engine.tower_card_cost("w_water")
			engine.state.gold = 1200
			tower_screen._open_detail("w_water")
			tower_screen.refresh()
			if name == "tower_anim":
				anim_speed = 1.0
				await get_tree().create_timer(0.8).timeout
				tower_screen._do_upgrade()
				await get_tree().create_timer(0.55).timeout
				print("SHOT READY ", name)
				return
		"hero_full", "hero_anim":
			engine.equip("g_b2")
			_show_panel("hero")
			await get_tree().create_timer(1.0).timeout
			hero_screen._open_detail("g_b2")
			hero_screen.refresh()
			if name == "hero_anim":
				anim_speed = 1.0
				await get_tree().create_timer(0.8).timeout
				hero_screen._do_upgrade()
				await get_tree().create_timer(0.65).timeout
				print("SHOT READY ", name)
				return
		"tower_c", "tower_d":
			_show_panel("towers")
			await get_tree().create_timer(1.0).timeout
			tower_screen._open_detail("w_water" if name == "tower_c" else "w_fire")
		"hero_a", "hero_b":
			engine.equip("g_b2")
			_show_panel("hero")
			await get_tree().create_timer(1.0).timeout
			hero_screen._open_detail("g_b2" if name == "hero_a" else "g_h5")
		"profile", "profile_path", "profile_name", "profile_collect":
			profile.level = 4
			profile.claimed = [2]
			profile_screen.rebuild(true)
			await get_tree().create_timer(0.3).timeout
			profile.xp = 120
			for tb in top_bars:
				tb._update()
			TopBar.profile_handler.call()
			await get_tree().create_timer(0.6).timeout
			if name == "profile":
				profile_screen.scroll.scroll_vertical = 0
			if name == "profile_path":
				profile_screen.scroll.scroll_vertical = 520
			if name == "profile_collect":
				profile_screen.scroll.scroll_vertical = 520
				await get_tree().create_timer(0.3).timeout
				profile_screen._collect(3, profile_screen.scroll)
				await get_tree().create_timer(0.5).timeout
			if name == "profile_name":
				profile_screen.scroll.scroll_vertical = 0
				profile_screen.edit_name()
		"plus_coin", "plus_scroll", "plus_dust":
			engine.state.sundust = 400
			await get_tree().create_timer(0.5).timeout
			TopBar.plus_handler.call(name.trim_prefix("plus_"))
		"shop", "shop_packs", "shop_exchange", "shop_bags", "shop_result":
			engine.state.sundust = 400
			_show_panel("shop")
			shop_screen.rebuild()
			await get_tree().create_timer(0.5).timeout
			if name == "shop_exchange":
				shop_screen.scroll.scroll_vertical = int(shop_screen.sections.exchange.position.y)
			elif name == "shop_bags":
				shop_screen.scroll.scroll_vertical = int(shop_screen.sections.bags.position.y)
			if name == "shop_result":
				shop_screen._apply(shop.open_bag(engine, "shock", false) if engine.state.gold >= 4000 else shop.buy_pack(engine, "pack_shock"), true, "SHOCK PACK")
		"reroll":
			_show_panel("board")
			await get_tree().create_timer(0.5).timeout
			reroll_button.text = "RE-ROLL  3 sundust"
			reroll_button.visible = true
		"board":
			_show_panel("board")
		"boost", "boost_strip":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			for bid in ["water_surge", "minion_guard", "thick_skin", "gold_100"]:
				engine.state.pending_boost = {"options": [bid]}
				Boosts.pick(engine, 0)
			refresh()
			if name == "boost":
				var offer_ev := []
				offer_ev.append({"type": "boost_offer", "cards": ["fire_surge", "shock_surge", "second_wind"].map(func(id): return Boosts.card(engine, Boosts.def_of(engine, id)))})
				anim_speed = 1.0
				_play_boost_offer(offer_ev[0])
		"crates", "crates_end":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			engine.state.hero.pos = int(data.crates.corner) - 2
			var crate_ev := engine.roll(2)
			anim_speed = 1.0
			_in_playback = true
			var crate_offer: Dictionary = crate_ev.filter(func(x): return x.type == "crates_offer")[0]
			_play_crates(crate_offer)
		"gifts":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			engine.state.hero.pos = int(data.gifts.corner) - 2
			var gift_ev := engine.roll(2)
			anim_speed = 1.0
			_in_playback = true
			_play_gifts(gift_ev.filter(func(x): return x.type == "gifts_offer")[0])
		"corner10":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			cam.position = CAM_DIR.normalized() * 40.0 + tile_pos(int(data.boosts.corner))
			cam.look_at_from_position(cam.position, tile_pos(int(data.boosts.corner)), Vector3.UP)
			cam.size = 9.0
		"gifticon", "inbox":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			var seed_ev := []
			Gifts._add(engine, {"kind": "parcel", "from": "REX", "color": "8a4dff", "prize": 375, "passes": 1, "chain": ["REX"]}, seed_ev)
			Gifts._add(engine, {"kind": "cut", "from": "JO", "color": "ff7a1a", "amount": 56, "prize": 560}, seed_ev)
			Gifts._add(engine, {"kind": "cut", "from": "JO", "color": "ff7a1a", "amount": 30, "prize": 300}, seed_ev)
			Gifts._add(engine, {"kind": "thanks", "from": "MIA", "color": "19d3c5", "amount": 20}, seed_ev)
			refresh()
			if name == "inbox":
				_open_inbox()
		"win", "win_cards", "region", "defeat":
			_start_level("level_02", {})
			_show_panel("board")
			await get_tree().create_timer(1.0).timeout
			if name == "region":
				for l in region_levels(level_info(level_id).region):
					cleared[l.id] = true
			engine.state.gold += 300
			engine.state.sundust += 5
			engine.state.scrolls += 1
			if name == "win_cards" or name == "region":
				for id in ["w_water2", "w_air", "w_frost"]:
					engine._note_card(id, id == "w_frost")
					engine.state.towers[id].cards = 2
			engine.state.enemies[0].life = 0
			engine.state.status = "lost" if name == "defeat" else "won"
			_check_end()
			await get_tree().create_timer(2.5).timeout
	await get_tree().create_timer(1.5).timeout
	print("SHOT READY ", name)
