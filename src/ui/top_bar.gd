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
var _profile: PlayerProfile
static var _round_avatar: ImageTexture


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# the thin currency bar, to the right of the profile
	var strip := PanelContainer.new()
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_left = 70
	strip.offset_bottom = 46
	strip.add_theme_stylebox_override("panel", UiKit.glass(10, 0.58))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	var cur := HBoxContainer.new()
	cur.add_theme_constant_override("separation", 4)
	cur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(cur)
	gold_label = _currency(cur, "coin")
	_divider(cur)
	scroll_label = _currency(cur, "scroll")
	_divider(cur)
	dust_label = _currency(cur, "dust")
	# the profile: a round picture with a gold ring ...
	var ring := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("ecdcb8")
	rs.set_corner_radius_all(30)
	rs.set_border_width_all(4)
	rs.border_color = Color("d9a032")
	rs.shadow_color = Color(0, 0, 0, 0.3)
	rs.shadow_size = 3
	rs.shadow_offset = Vector2(0, 2)
	ring.add_theme_stylebox_override("panel", rs)
	ring.position = Vector2(2, 0)
	ring.size = Vector2(60, 60)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	var av := TextureRect.new()
	av.texture = _circle_texture()
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_SCALE
	av.position = Vector2(6, 4)
	av.size = Vector2(52, 52)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(av)
	# ... and the level and XP bar hanging under it
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.position = Vector2(0, 52)
	xp_bar.size = Vector2(68, 18)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("1a3342")
	bg.set_corner_radius_all(9)
	bg.set_border_width_all(2)
	bg.border_color = Color("3f6b80")
	var fl := StyleBoxFlat.new()
	fl.bg_color = Color("55c4ee")
	fl.set_corner_radius_all(9)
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
static func _circle_texture() -> ImageTexture:
	if _round_avatar != null:
		return _round_avatar
	var img: Image = (load(AVATAR) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var n := mini(img.get_width(), img.get_height())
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
	_round_avatar = ImageTexture.create_from_image(out)
	return _round_avatar


func _currency(parent: Control, kind: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	var ic := UiKit.Icon.new(kind, 36)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := Label.new()
	UiKit.outline_label(l, 22)
	l.custom_minimum_size = Vector2(44, 0)
	h.add_child(l)
	return l


func _divider(parent: Control) -> void:
	var d := ColorRect.new()
	d.color = Color(1, 1, 1, 0.18)
	d.custom_minimum_size = Vector2(2, 26)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(d)


func _on_bar_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		show_numbers = not show_numbers
		_update()


func set_profile(p: PlayerProfile) -> void:
	_profile = p
	_update()


func _update() -> void:
	if _profile == null:
		return
	xp_bar.max_value = _profile.xp_needed()
	xp_bar.value = _profile.xp
	level_label.text = ("%d/%d" % [_profile.xp, _profile.xp_needed()]) if show_numbers else ("Lv %d" % _profile.level)
