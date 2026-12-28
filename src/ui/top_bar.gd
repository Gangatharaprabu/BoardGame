class_name TopBar
extends Control
## The strip at the top of every screen: the player's profile on the left (round picture with the level and XP
## bar under it) and, apart from it, a thin bar with the three currencies. Keys live in the Shop, not here.

const AVATAR := "res://assets/ui/avatar_hero.png"
const HEIGHT := 64

var gold_label: Label
var scroll_label: Label
var dust_label: Label
var level_label: Label
var xp_bar: ProgressBar
var show_numbers := false
var cells := {}
var medallion: Control
var gift_dot: Control
var _profile: PlayerProfile
static var _round_cache := {}


## Set by the main scene: called with the currency kind when a "+" is tapped (opens the Shop).
static var plus_handler := Callable()
## Set by the main scene: called when the profile picture or the level bar is tapped (opens the Player screen).
static var profile_handler := Callable()
const CELL_COLORS := {"coin": Color("ffd400"), "scroll": Color("b6ff2e"), "dust": Color("19e3ff")}


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# three equal currency cells to the right of the profile: icon, number, "+"
	var cur := HBoxContainer.new()
	cur.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cur.offset_left = 78
	cur.offset_bottom = 52
	cur.add_theme_constant_override("separation", 8)
	cur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cur)
	gold_label = _cell(cur, "coin")
	scroll_label = _cell(cur, "scroll")
	dust_label = _cell(cur, "dust")
	# the profile badge: the hero's portrait in a pink ring ...
	var med := Medallion.new()
	med.position = Vector2(0, 0)
	med.size = Vector2(68, 56)
	add_child(med)
	medallion = med
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.position = Vector2(0, 0)
	tap.size = Vector2(68, 54)
	tap.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	tap.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	tap.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	tap.pressed.connect(func():
		if profile_handler.is_valid():
			profile_handler.call())
	add_child(tap)
	# a red dot when a level gift is waiting to be collected
	gift_dot = GiftDot.new()
	gift_dot.position = Vector2(46, 0)
	gift_dot.size = Vector2(22, 22)
	gift_dot.visible = false
	add_child(gift_dot)
	# ... and the level and XP bar hanging under it
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.position = Vector2(0, 54)
	xp_bar.size = Vector2(68, 18)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("14151a")
	bg.set_corner_radius_all(4)
	bg.set_border_width_all(2)
	bg.border_color = Color("000000")
	var fl := StyleBoxFlat.new()
	fl.bg_color = Color("19e3ff")
	fl.set_corner_radius_all(3)
	xp_bar.add_theme_stylebox_override("background", bg)
	xp_bar.add_theme_stylebox_override("fill", fl)
	xp_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	xp_bar.gui_input.connect(_on_bar_input)
	add_child(xp_bar)
	level_label = Label.new()
	UiKit.outline_label(level_label, 13)
	level_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bar.add_child(level_label)


## The picture cut into a circle once, shared by every top bar.
static func _circle_texture(path := AVATAR) -> ImageTexture:
	if _round_cache.has(path):
		return _round_cache[path]
	var img: Image = (load(path) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	# the pictures come with a white frame: cut a little in from every side so none of it shows in the circle
	var full := mini(img.get_width(), img.get_height())
	var n := int(full * 0.8)
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ox := (img.get_width() - n) / 2
	var oy := (img.get_height() - n) / 2
	var c := (n - 1) / 2.0
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length()
			var col := img.get_pixel(x + ox, y + oy)
			col.a *= clampf(c - d + 0.5, 0.0, 1.0)
			out.set_pixel(x, y, col)
	_round_cache[path] = ImageTexture.create_from_image(out)
	return _round_cache[path]


func _cell(parent: Control, kind: String) -> Label:
	var col: Color = CELL_COLORS[kind]
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 52)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiKit.style(Color("1d1f26"), col, 10, 3)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	cells[kind] = p
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", UiKit.style(Color("0e0e12"), Color("0e0e12"), 8, 0))
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(well)
	var ic := UiKit.Icon.new(kind, 30)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	well.add_child(ic)
	var l := Label.new()
	UiKit.outline_label(l, 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	var plus := Button.new()
	plus.custom_minimum_size = Vector2(32, 32)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var ps := UiKit.style(col if st != "pressed" else col.darkened(0.2), Color("000000"), 7, 2)
		ps.content_margin_left = 0
		ps.content_margin_right = 0
		plus.add_theme_stylebox_override(st, ps)
	plus.text = "+"
	plus.add_theme_font_size_override("font_size", 26)
	plus.add_theme_color_override("font_color", Color("0e0e12"))
	plus.add_theme_color_override("font_hover_color", Color("0e0e12"))
	plus.add_theme_color_override("font_pressed_color", Color("0e0e12"))
	plus.pressed.connect(func():
		if plus_handler.is_valid():
			plus_handler.call(kind))
	h.add_child(plus)
	return l


func _on_bar_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		if profile_handler.is_valid():
			profile_handler.call()


## Where a flying pickup should land (screen position): the profile picture for "profile", else that currency cell.
func target_center(kind: String) -> Vector2:
	var c: Control = medallion if kind == "profile" else cells.get(kind)
	if c == null:
		return Vector2.ZERO
	if kind == "profile":
		return c.global_position + Vector2(c.size.x * 0.5, 26.0)
	return c.get_global_rect().get_center()


## A little squash-and-pop on arrival.
func bump(kind: String) -> void:
	var c: Control = medallion if kind == "profile" else cells.get(kind)
	if c == null or not c.is_inside_tree():
		return
	c.pivot_offset = Vector2(c.size.x * 0.5, 26.0 if kind == "profile" else c.size.y * 0.5)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.25, 1.25), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.14)


func set_profile(p: PlayerProfile) -> void:
	_profile = p
	_update()


func _update() -> void:
	if _profile == null:
		return
	xp_bar.max_value = _profile.xp_needed()
	xp_bar.value = _profile.xp
	gift_dot.visible = _profile.unclaimed_count() > 0
	level_label.text = ("%d/%d" % [_profile.xp, _profile.xp_needed()]) if show_numbers else ("Lv %d" % _profile.level)


## The red "something to collect" dot on the profile picture.
class GiftDot extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(size * 0.5, 11.0, Color.BLACK)
		draw_circle(size * 0.5, 8.0, Color("ff3b30"))
		draw_circle(size * 0.5 + Vector2(-2, -2), 2.5, Color(1, 1, 1, 0.7))


## The Riot Dice die icon (a rounded square with its own outline and shadow). Redrawn small once, so it stays sharp.
class Medallion extends Control:
	static var _tex: ImageTexture

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func _icon() -> ImageTexture:
		if _tex == null:
			var img: Image = (load("res://assets/ui/app_icon.png") as Texture2D).get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(112, 112, Image.INTERPOLATE_LANCZOS)
			_tex = ImageTexture.create_from_image(img)
		return _tex

	func _draw() -> void:
		draw_texture_rect(_icon(), Rect2(Vector2(size.x * 0.5 - 28.0, -1.0), Vector2(56, 56)), false)
