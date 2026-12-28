extends Node3D
## A 3D viewer for the twelve tower looks (element colour, role shape, radar dish for anti-air).
## Drag to turn the view, pinch or the + and - buttons to zoom, the arrows step through the towers, ALL shows the lineup.
## Runs when the export carries the "viewer" feature tag (see main.gd).

const TOWERS := [
	["Water Cannon", "water", "striker", false, 1], ["Flame Brazier", "fire", "striker", false, 1],
	["Thunder Spear", "shock", "striker", true, 2], ["Cyclone Bow", "air", "sweeper", true, 2],
	["Tidal Cannon", "water", "sweeper", false, 2], ["Gale Bow", "air", "sniper", true, 1],
	["Storm Spear", "shock", "sniper", true, 1], ["Inferno Brazier", "fire", "breaker", false, 2],
	["Torch Pit", "fire", "burner", false, 1], ["Frost Pump", "water", "controller", false, 1],
	["Tesla Coil", "shock", "stunner", true, 1], ["Fan Cannon", "air", "pusher", true, 1],
]
const ROLE_TEXT := {
	"striker": "STRIKER: one heavy barrel", "sweeper": "SWEEPER: three barrels in a fan", "sniper": "SNIPER: long barrel and a scope",
	"breaker": "BREAKER: a spiked hammer", "burner": "BURNER: a flaming drum", "controller": "CONTROLLER: a tank and a nozzle",
	"stunner": "STUNNER: a stacked coil", "pusher": "PUSHER: a big fan",
}
const SPACING := 3.4

var cam: Camera3D
var yaw := PI + 0.55
var pitch := 0.62
var dist := 16.0
var target := Vector3.ZERO
var want_target := Vector3.ZERO
var want_dist := 20.0
var selected := -1
var level := 3
var holders: Array = []
var towers: Array = []
var info: Label
var touches := {}
var pinch_last := 0.0
var drag_total := 0.0


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15151a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1d6")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 40.0
	cam.far = 200.0
	add_child(cam)
	var floor_mesh := Models.add(self, Models.box(Vector3(SPACING * 3 + 1.6, 0.4, SPACING * 4 + 1.6), 0.1, 0.1), Models.mat(Color("3a3d45"), 0.0, 0.9), Vector3(0, -0.25, 0))
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_towers()
	_build_ui()
	_apply_view(true)


func _slot(i: int) -> Vector3:
	return Vector3((i % 3 - 1.0) * SPACING, 0.0, (i / 3 - 1.5) * SPACING)


func _build_towers() -> void:
	for h in holders:
		h.queue_free()
	holders.clear()
	towers.clear()
	for i in TOWERS.size():
		var d: Array = TOWERS[i]
		var col: Color = Models.ELEMENT_COLORS[d[1]]
		var holder := Node3D.new()
		holder.position = _slot(i)
		add_child(holder)
		# the element-coloured floor plate under every tower, with a black edge
		Models.add(holder, Models.cyl(1.32, 1.36, 0.1, 40), Models.mat(Color("0e0e12"), 0.0, 0.9), Vector3(0, 0.0, 0))
		Models.add(holder, Models.cyl(1.2, 1.24, 0.12, 40), Models.vivid(col, 0.35, 0.6), Vector3(0, 0.02, 0))
		var t := TowerModels.build(d[1], d[2], d[3], d[4], level)
		t.position = Vector3(0, 0.08, 0)
		holder.add_child(t)
		var name_l := Label3D.new()
		name_l.text = d[0]
		name_l.font_size = 72
		name_l.pixel_size = 0.0042
		name_l.outline_size = 18
		name_l.outline_modulate = Color("0e0e12")
		name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_l.no_depth_test = true
		name_l.position = Vector3(0, 0.05, 1.75)
		name_l.rotation_degrees = Vector3(-90, 180, 0)
		name_l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		name_l.modulate = Color("ffffff")
		holder.add_child(name_l)
		holders.append(holder)
		towers.append(t)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	info = Label.new()
	info.anchor_right = 1.0
	info.offset_left = 10
	info.offset_right = -10
	info.offset_top = 16
	info.offset_bottom = 150
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 30)
	info.add_theme_color_override("font_color", Color("ffffff"))
	info.add_theme_color_override("font_outline_color", Color("0e0e12"))
	info.add_theme_constant_override("outline_size", 10)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -190
	bar.offset_bottom = -110
	bar.offset_left = 12
	bar.offset_right = -12
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	for spec in [["<", -1], ["ALL", -2], [">", -3], ["-", -4], ["+", -5]]:
		var b := _btn(str(spec[0]), Vector2(spec[0].length() * 40 + 40 if spec[0].length() > 1 else 72, 76))
		b.pressed.connect(_on_nav.bind(int(spec[1])))
		bar.add_child(b)
	var lv := HBoxContainer.new()
	lv.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	lv.offset_top = -96
	lv.offset_bottom = -20
	lv.offset_left = 12
	lv.offset_right = -12
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 8)
	root.add_child(lv)
	var lab := Label.new()
	lab.text = "LEVEL"
	lab.add_theme_font_size_override("font_size", 26)
	lab.add_theme_color_override("font_color", Color("ffffff"))
	lab.add_theme_color_override("font_outline_color", Color("0e0e12"))
	lab.add_theme_constant_override("outline_size", 8)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.add_child(lab)
	for n in 5:
		var b := _btn(str(n + 1), Vector2(76, 76))
		b.pressed.connect(_on_level.bind(n + 1))
		lv.add_child(b)
	_refresh_info()


func _btn(text: String, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 34)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffd400")
	sb.set_border_width_all(5)
	sb.border_color = Color("0e0e12")
	sb.set_corner_radius_all(14)
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, sb)
	b.add_theme_color_override("font_color", Color("0e0e12"))
	b.add_theme_color_override("font_hover_color", Color("0e0e12"))
	b.add_theme_color_override("font_pressed_color", Color("0e0e12"))
	return b


func _on_nav(code: int) -> void:
	match code:
		-1:
			selected = (selected - 1 + TOWERS.size()) % TOWERS.size() if selected >= 0 else TOWERS.size() - 1
		-2:
			selected = -1
		-3:
			selected = (selected + 1) % TOWERS.size() if selected >= 0 else 0
		-4:
			want_dist = minf(want_dist * 1.25, 40.0)
			return
		-5:
			want_dist = maxf(want_dist * 0.8, 3.0)
			return
	_apply_view(false)
	_refresh_info()


func _on_level(n: int) -> void:
	level = n
	_build_towers()
	_refresh_info()


func _apply_view(instant: bool) -> void:
	if selected < 0:
		want_target = Vector3(0, 0.4, 0)
		want_dist = 16.5
	else:
		want_target = _slot(selected) + Vector3(0, 1.2, 0)
		want_dist = 7.5
	if instant:
		target = want_target
		dist = want_dist


func _refresh_info() -> void:
	if selected < 0:
		info.text = "12 TOWERS  -  LEVEL %d\nColour = element, shape = role, dish = hits flyers" % level
		info.add_theme_font_size_override("font_size", 24)
		return
	var d: Array = TOWERS[selected]
	var flyers := "HITS FLYERS (radar dish)" if d[3] else "ground only"
	info.add_theme_font_size_override("font_size", 28)
	info.text = "%s  -  %s\n%s\n%s" % [d[0].to_upper(), str(d[1]).to_upper(), ROLE_TEXT[d[2]], flyers]


func _process(delta: float) -> void:
	var k := minf(1.0, delta * 6.0)
	target = target.lerp(want_target, k)
	dist = lerpf(dist, want_dist, k)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = target + dir * dist
	cam.look_at(target, Vector3.UP)
	for i in towers.size():
		towers[i].rotation.y += delta * (0.9 if i == selected else 0.0)
		if selected < 0:
			towers[i].rotation.y = lerp_angle(towers[i].rotation.y, 0.0, delta * 3.0)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_orbit(ev.relative)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			want_dist = maxf(want_dist * 0.9, 3.0)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			want_dist = minf(want_dist * 1.1, 40.0)
	elif ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
		pinch_last = 0.0
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position
		if touches.size() >= 2:
			var pts: Array = touches.values()
			var dd: float = (pts[0] as Vector2).distance_to(pts[1])
			if pinch_last > 0.0:
				want_dist = clampf(want_dist * pinch_last / maxf(dd, 1.0), 3.0, 40.0)
			pinch_last = dd
		else:
			_orbit(ev.relative)


func _orbit(rel: Vector2) -> void:
	yaw -= rel.x * 0.008
	pitch = clampf(pitch + rel.y * 0.006, 0.12, 1.4)
