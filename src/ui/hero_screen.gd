class_name HeroScreen
extends Control
## The Hero screen: the 3D hero with four gear slots, totals, and a filterable collection of gear.
## Tapping a piece opens a detail sheet (stats, special traits, compare, upgrade, equip).
## Rules live in GameEngine; this file only reads state and calls equip / unequip / upgrade_item.

signal acted(events: Array)

const RARITY := {
	1: {"name": "Common", "a": Color("9aa0ac"), "b": Color("7a808c"), "e": Color("0e0e12")},
	2: {"name": "Uncommon", "a": Color("b6ff2e"), "b": Color("8fd41a"), "e": Color("0e0e12")},
	3: {"name": "Rare", "a": Color("19e3ff"), "b": Color("10b4cc"), "e": Color("0e0e12")},
	4: {"name": "Epic", "a": Color("ff2d95"), "b": Color("cc1a76"), "e": Color("0e0e12")},
	5: {"name": "Legendary", "a": Color("ffd400"), "b": Color("e0b800"), "e": Color("0e0e12")},
}
const ELEMENTS := ["water", "air", "shock", "fire"]
const EL_COLOR := {"water": Color("2a8cff"), "air": Color("22dccd"), "shock": Color("ffe03a"), "fire": Color("ff5418")}
const SLOTS := ["helmet", "armor", "bracelet", "anklet"]
const SLOT_NAME := {"helmet": "Headgear", "armor": "Jacket", "bracelet": "Gloves", "anklet": "Shoes"}
const TAB_ICON := {"helmet": "crown", "armor": "armor", "bracelet": "bracelet", "anklet": "anklet"}
const SORTS := ["Quality", "Level", "Element"]
const PANEL := Color("e9e4d2")
const PANEL_EDGE := Color("0e0e12")
const CARD := Color("f6f2e4")
const CARD_EDGE := Color("0e0e12")
const TAN := Color("d2ccb6")
const TAN_EDGE := Color("0e0e12")
const GOLD_ON := Color("ffd400")
const GOLD_EDGE := Color("0e0e12")
const INK := Color("14151a")
const MUTED := Color("5b5b64")
const BADGE := Color("d8d2bd")
const PILL := Color("14151a")
const PILL_TEXT := Color("f2f0e6")
const UP_GREEN := Color("7ad61b")


static func _flat_panel(radius := 18) -> StyleBoxFlat:
	var sb := UiKit.style(PANEL, PANEL_EDGE, radius, 3)
	sb.shadow_color = Color(0, 0, 0, 0.2)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func _edge_button(face: Color, edge: Color) -> StyleBoxFlat:
	var sb := UiKit.style(face, edge, 16, 0)
	sb.border_width_bottom = 5
	sb.border_color = edge
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func tex(name: String) -> Texture2D:
	return load("res://assets/ui/gear/%s.png" % name)


## One piece of gear drawn as a rarity-coloured tile (or an empty slot when `info` is empty).
class ItemCell extends Control:
	signal pressed
	var info := {}
	var slot := ""
	var selected := false
	var show_pill := true
	var tint := Color(0, 0, 0, 0)  # popup: the tile takes the element colour
	var plain := false  # just the art: no element badge, upgrade arrow or worn tick (the big one in the popup)
	var _icon: Texture2D
	var _down := Vector2.ZERO

	func _init(min_size := Vector2(90, 96)) -> void:
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_info(d: Dictionary, s: String) -> void:
		info = d
		slot = s
		_icon = HeroScreen.tex("g_" + s)
		if d.has("id") and ResourceLoader.exists("res://assets/ui/gear/%s.png" % d.id):
			_icon = HeroScreen.tex(d.id)  # this piece's own icon
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
			elif ev.position.distance_to(_down) < 14.0:
				pressed.emit()

	func _draw() -> void:
		var u := minf(size.x, size.y)
		var rad := int(u * 0.15)
		var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - 4.0))
		if info.is_empty():
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 0.16)
			sb.border_color = Color("ecdcb8")
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(rad)
			draw_style_box(sb, body)
			var c := body.get_center()
			draw_line(c + Vector2(-u * 0.14, 0), c + Vector2(u * 0.14, 0), Color("ecdcb8"), 4.0, true)
			draw_line(c + Vector2(0, -u * 0.14), c + Vector2(0, u * 0.14), Color("ecdcb8"), 4.0, true)
			return
		var rar: Dictionary = HeroScreen.RARITY[int(info.rarity)]
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.3)
		shadow.set_corner_radius_all(rad)
		draw_style_box(shadow, Rect2(Vector2(0, 4), body.size))
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = rar.b
		sb2.border_color = rar.e
		if plain and tint.a > 0.0:
			sb2.bg_color = tint
			sb2.border_color = tint.darkened(0.55)
		sb2.set_border_width_all(maxi(3, int(u * 0.05)))
		sb2.set_corner_radius_all(rad)
		draw_style_box(sb2, body)
		var hi := StyleBoxFlat.new()
		hi.bg_color = Color((rar.a as Color).r, (rar.a as Color).g, (rar.a as Color).b, 0.62)
		hi.set_corner_radius_all(maxi(2, rad - 3))
		var bw := u * 0.05 + 1.0
		if not (plain and tint.a > 0.0):
			draw_style_box(hi, Rect2(Vector2(bw, bw), Vector2(size.x - bw * 2.0, (size.y - 4.0) * 0.52)))
		if _icon:
			var box := Rect2(size.x * 0.06, u * 0.06, size.x * 0.88, u * 0.76)
			var ar := float(_icon.get_width()) / float(_icon.get_height())
			var w := minf(box.size.x, box.size.y * ar)
			var h := w / ar
			draw_texture_rect(_icon, Rect2(box.get_center() - Vector2(w, h) / 2.0, Vector2(w, h)), false)
		# element badge, top left
		var br := u * 0.17
		if plain:
			return
		var bc := Vector2(u * 0.04, u * 0.04)
		draw_circle(bc, br, HeroScreen.BADGE)
		draw_arc(bc, br - 1.5, 0, TAU, 28, HeroScreen.EL_COLOR[info.element], 3.0, true)
		var ei: Texture2D = HeroScreen.tex("el_" + String(info.element))
		draw_texture_rect(ei, Rect2(bc - Vector2(br, br) * 0.62, Vector2(br, br) * 1.24), false)
		# upgrade arrow, top right
		if info.get("can_up", false):
			var ax := size.x - u * 0.2
			var tri := PackedVector2Array([Vector2(ax, u * 0.04), Vector2(ax - u * 0.13, u * 0.22), Vector2(ax - u * 0.05, u * 0.22),
				Vector2(ax - u * 0.05, u * 0.3), Vector2(ax + u * 0.05, u * 0.3), Vector2(ax + u * 0.05, u * 0.22), Vector2(ax + u * 0.13, u * 0.22)])
			draw_colored_polygon(tri, HeroScreen.UP_GREEN)
			var closed := tri.duplicate()
			closed.append(tri[0])
			draw_polyline(closed, Color("14502a"), 2.0, true)
		# level pill, bottom centre
		if show_pill:
			var f := get_theme_default_font()
			var fs := int(u * 0.17)
			var txt := "Lv.%d" % int(info.level)
			var pw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x + u * 0.22
			var ph := u * 0.22
			var pr := Rect2((size.x - pw) / 2.0, size.y - 4.0 - ph * 0.7, pw, ph)
			var psb := StyleBoxFlat.new()
			psb.bg_color = HeroScreen.PILL
			psb.set_corner_radius_all(int(ph / 2.0))
			draw_style_box(psb, pr)
			draw_string(f, Vector2(pr.position.x, pr.position.y + ph * 0.5 + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, pw, fs, HeroScreen.PILL_TEXT)
		# equipped tick, right edge
		if info.get("equipped", false):
			var cc := Vector2(size.x - u * 0.13, size.y - 4.0 - u * 0.3)
			draw_circle(cc, u * 0.11, Color("2fa55a"))
			draw_arc(cc, u * 0.11, 0, TAU, 20, Color("f6ecd2"), 2.5, true)
			draw_polyline(PackedVector2Array([cc + Vector2(-u * 0.05, 0), cc + Vector2(-u * 0.01, u * 0.04), cc + Vector2(u * 0.06, -u * 0.04)]), Color("f6ecd2"), 2.5, true)
		if selected:
			var ring := StyleBoxFlat.new()
			ring.bg_color = Color(0, 0, 0, 0)
			ring.border_color = Color("ffd23f")
			ring.set_border_width_all(4)
			ring.set_corner_radius_all(rad + 3)
			draw_style_box(ring, body.grow(3))


## A small padlock for traits that are not unlocked yet.
class Lock extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var ink := Color("8a6a45")
		draw_arc(c + Vector2(0, -3), 7.0, PI, TAU, 14, ink, 3.0, true)
		draw_rect(Rect2(c + Vector2(-9, -3), Vector2(18, 14)), ink)
		draw_circle(c + Vector2(0, 3), 2.2, Color("d9c397"))


## The sand platform under the hero.
class Platform extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var rx := size.x / 2.0
		var ry := size.y / 2.0 - 8.0
		for step in [[Vector2(0, 14), Color("0e0e12")], [Vector2(0, 0), Color("b6ff2e")]]:
			var pts := PackedVector2Array()
			for i in 48:
				var a := TAU * i / 48.0
				pts.append(c + step[0] + Vector2(cos(a) * rx, sin(a) * ry))
			draw_colored_polygon(pts, step[1])
		var inner := PackedVector2Array()
		for i in 48:
			var a2 := TAU * i / 48.0
			inner.append(c + Vector2(cos(a2) * rx * 0.88, sin(a2) * ry * 0.84))
		draw_colored_polygon(inner, Color("1d1f26"))


var main: Node
var engine: GameEngine
var data: Dictionary

var f_slot := "all"
var f_el := "all"
var f_sort := 0
var f_up := false
var selected_id := ""
var detail_open := false

var gold_label: Label
var scroll_label: Label
var dust_label: Label
var hero_view: SubViewport
var hero_model: Node3D
var spin := 0.0
var dragging := false
var slot_cells := {}
var attack_label: Label
var life_label: Label
var chip_labels := {}
var count_label: Label
var el_buttons := {}
var up_button: Button
var sort_button: Button
var grid: GridContainer
var sheet: Control
var detail_popup: PopupKit.Sticker
var up_btn: Button
var count_pill: PopupKit.CountPill
var level_sticker: PopupKit.LevelSticker
var art_tile: Control
var have_label: Label
var _hold := false  # an upgrade animation is playing: keep the popup as it is


func setup(main_node: Node) -> void:
	main = main_node
	data = main.data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -108
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/Nunito.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 800}
	var th := Theme.new()
	th.default_font = fv
	theme = th
	_build()
	visible = false


func _process(delta: float) -> void:
	if hero_model and visible and not dragging:
		hero_model.rotation.y += delta * 0.5


# ------------------------------------------------------------------ building

func _build() -> void:
	var sky := ColorRect.new()
	sky.color = Color("2e3331")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	var glow := ColorRect.new()  # a lighter top, like the sky on the board
	glow.color = Color("ff2d95", 0.10)
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 330
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 12
	col.offset_right = -12
	col.offset_top = 12
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 8)
	add_child(col)

	# currencies
	var bar := TopBar.new()
	col.add_child(bar)
	main.top_bars.append(bar)
	bar.set_profile(main.profile)
	gold_label = bar.gold_label
	scroll_label = bar.scroll_label
	dust_label = bar.dust_label

	# stage: platform, 3D hero, four slots
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 330)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stage)
	var plat := Platform.new()
	plat.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	plat.custom_minimum_size = Vector2(250, 76)
	plat.offset_left = -125
	plat.offset_right = 125
	plat.offset_top = -86
	plat.offset_bottom = -10
	plat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(plat)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	svc.offset_left = -135
	svc.offset_right = 135
	svc.offset_top = -330
	svc.offset_bottom = 0
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(svc)
	_build_hero_view(svc)
	var drag := Control.new()  # transparent area over the hero: drag to turn it
	drag.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	drag.offset_left = -135
	drag.offset_right = 135
	drag.offset_top = -330
	drag.offset_bottom = 0
	drag.gui_input.connect(_on_hero_drag)
	stage.add_child(drag)
	var hint := PanelContainer.new()
	var hsb := UiKit.glass(16, 0.7)
	hsb.content_margin_top = 3
	hsb.content_margin_bottom = 3
	hint.add_theme_stylebox_override("panel", hsb)
	hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hl := Label.new()
	hl.text = "drag to turn"
	hl.add_theme_font_size_override("font_size", 15)
	hl.add_theme_color_override("font_color", Color("f2f0e6"))
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(hl)
	stage.add_child(hint)
	var left_slots := ["helmet", "armor"]
	var right_slots := ["bracelet", "anklet"]
	for i in 2:
		_add_slot(stage, left_slots[i], true, 36 + i * 148)
		_add_slot(stage, right_slots[i], false, 36 + i * 148)

	# totals
	var totals := PanelContainer.new()
	totals.add_theme_stylebox_override("panel", _flat_panel())
	col.add_child(totals)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	totals.add_child(tv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	tv.add_child(top)
	attack_label = _stat_plate(top, "i_attack", "Attack")
	life_label = _stat_plate(top, "i_life", "Life")
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	tv.add_child(chips)
	for e in ELEMENTS:
		chip_labels[e] = _element_chip(chips, e)

	# collection
	var coll := PanelContainer.new()
	coll.add_theme_stylebox_override("panel", _flat_panel())
	coll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(coll)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	coll.add_child(cv)
	var head := HBoxContainer.new()
	cv.add_child(head)
	var title := Label.new()
	title.text = "My Collection"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 17)
	count_label.add_theme_color_override("font_color", MUTED)
	head.add_child(count_label)

	var filt := HBoxContainer.new()
	filt.add_theme_constant_override("separation", 6)
	cv.add_child(filt)
	var any_b := _toggle_button("Any", 17)
	any_b.custom_minimum_size = Vector2(60, 44)
	any_b.pressed.connect(func(): _set_el("all"))
	filt.add_child(any_b)
	el_buttons["all"] = any_b
	for e in ELEMENTS:
		var b := _toggle_button("", 17)
		b.icon = tex("el_" + e)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 28)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(56, 44)
		b.pressed.connect(_set_el.bind(e))
		filt.add_child(b)
		el_buttons[e] = b
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filt.add_child(sp)
	up_button = _toggle_button("Ready", 17)
	up_button.custom_minimum_size = Vector2(78, 44)
	up_button.pressed.connect(func():
		f_up = not f_up
		refresh())
	filt.add_child(up_button)
	sort_button = _toggle_button("Quality", 17)
	sort_button.custom_minimum_size = Vector2(96, 44)
	sort_button.pressed.connect(func():
		f_sort = (f_sort + 1) % SORTS.size()
		refresh())
	filt.add_child(sort_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(scroll)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(grid)

	# the detail popup lives in this holder, over everything
	sheet = Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	add_child(sheet)


func _build_hero_view(parent: Control) -> void:
	hero_view = SubViewport.new()
	hero_view.size = Vector2i(270, 330)
	hero_view.own_world_3d = true
	hero_view.transparent_bg = true
	hero_view.msaa_3d = Viewport.MSAA_4X
	hero_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(hero_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff4e0")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	hero_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	hero_view.add_child(sun)
	var h: Dictionary = Models.hero()
	hero_model = h.node
	hero_model.rotation_degrees.y = 12
	hero_view.add_child(hero_model)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.4
	hero_view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.45, 4.6), Vector3(0, 1.0, 0), Vector3.UP)


func _on_hero_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		dragging = ev.pressed
	elif ev is InputEventMouseMotion and dragging and hero_model:
		hero_model.rotation.y += ev.relative.x * 0.012


func _currency(parent: Control, kind: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(h)
	h.add_child(UiKit.Icon.new(kind, 40))
	var l := Label.new()
	UiKit.outline_label(l, 24)
	l.custom_minimum_size = Vector2(70, 0)
	h.add_child(l)
	return l


func _divider(parent: Control) -> void:
	var d := ColorRect.new()
	d.color = Color(1, 1, 1, 0.18)
	d.custom_minimum_size = Vector2(2, 30)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(d)


func _add_slot(stage: Control, slot: String, left: bool, y: int) -> void:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 2)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_TOP_LEFT if left else Control.PRESET_TOP_RIGHT)
	holder.offset_left = 8 if left else -104
	holder.offset_right = 104 if left else -8
	holder.offset_top = y
	stage.add_child(holder)
	var cell := ItemCell.new(Vector2(96, 96))
	cell.pressed.connect(_on_slot_pressed.bind(slot))
	holder.add_child(cell)
	var l := Label.new()
	l.text = SLOT_NAME[slot]
	UiKit.outline_label(l, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color("f0e1b8"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(l)
	slot_cells[slot] = cell


func _stat_plate(parent: Control, icon: String, label: String) -> Label:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiKit.style(TAN, Color(0, 0, 0, 0), 14, 0))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var t := TextureRect.new()
	t.texture = tex(icon)
	t.custom_minimum_size = Vector2(34, 34)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var n := Label.new()
	n.text = label
	n.add_theme_font_size_override("font_size", 19)
	n.add_theme_color_override("font_color", INK)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var v := Label.new()
	v.add_theme_font_size_override("font_size", 24)
	v.add_theme_color_override("font_color", INK)
	h.add_child(v)
	return v


func _element_chip(parent: Control, e: String) -> Dictionary:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiKit.style(Color("f8efd6"), EL_COLOR[e], 14, 3))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var out := {}
	for k in ["ward", "hunt"]:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 6)
		v.add_child(h)
		var t := TextureRect.new()
		t.texture = tex(("shield_" if k == "ward" else "swords_") + e)
		t.custom_minimum_size = Vector2(26, 26)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(t)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", INK)
		l.custom_minimum_size = Vector2(50, 0)
		h.add_child(l)
		out[k] = l
	return out


func _toggle_button(text: String, font: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, INK)
	_style_toggle(b, false)
	return b


func _style_toggle(b: Button, on: bool) -> void:
	var sb := UiKit.style(GOLD_ON if on else TAN, GOLD_EDGE if on else TAN_EDGE, 14, 3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _edge_style(b: Button, face: Color, edge: Color, text: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	for n in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(n, _edge_button(face, edge))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, text)


func _plate_button(b: Button, kind: String, font := 26) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UiKit.plate(kind, 20.0))
	b.add_theme_stylebox_override("hover", UiKit.plate_shaded(kind, Color(1.06, 1.06, 1.06), 20.0))
	b.add_theme_stylebox_override("pressed", UiKit.plate_shaded(kind, Color(0.82, 0.78, 0.74), 20.0))
	b.add_theme_stylebox_override("disabled", UiKit.plate_shaded(kind, Color(0.7, 0.7, 0.7, 0.9), 20.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, INK if kind != "green" and kind != "dark" else Color("fdf3d6"))
	b.add_theme_font_size_override("font_size", font)


# ------------------------------------------------------------------ state -> view

func _info(id: String) -> Dictionary:
	var d := engine.gear_def(id)
	var lvl := engine.item_level(id)
	return {"id": id, "slot": d.slot, "rarity": int(d.rarity), "element": d.element, "level": lvl,
		"equipped": engine.is_equipped(id), "can_up": _can_upgrade(id)}


func _can_upgrade(id: String) -> bool:
	return engine.item_level(id) < engine.item_max_level(id) \
		and engine.state.gold >= engine.item_upgrade_cost(id) \
		and engine.state.scrolls >= int(data.board.gearScrollCost)


func refresh() -> void:
	engine = main.engine
	if engine == null or not visible:
		return
	var s := engine.state
	gold_label.text = str(s.gold)
	scroll_label.text = str(s.scrolls)
	dust_label.text = str(s.sundust)
	if hero_model != null:
		HeroGear.dress_if_changed(hero_model, engine)

	for slot in SLOTS:
		var cell: ItemCell = slot_cells[slot]
		if s.hero.gear.has(slot):
			cell.set_info(_info(s.hero.gear[slot].id), slot)
		else:
			cell.set_info({}, slot)
		cell.selected = detail_open and selected_id != "" and s.hero.gear.has(slot) and s.hero.gear[slot].id == selected_id
		cell.queue_redraw()

	attack_label.text = "+%d" % int(round(engine.gear_attack_bonus()))
	life_label.text = "%d" % engine.max_life()
	for e in ELEMENTS:
		chip_labels[e].ward.text = "%d%%" % int(round(engine.gear_ward(e) * 100.0))
		chip_labels[e].hunt.text = "%d%%" % int(round(engine.gear_hunt(e) * 100.0))

	for k in el_buttons:
		_style_toggle(el_buttons[k], k == f_el)
	_style_toggle(up_button, f_up)
	sort_button.text = SORTS[f_sort]

	var items: Array = []
	for g in data.gear.gear:
		if f_slot != "all" and g.slot != f_slot:
			continue
		if f_el != "all" and g.element != f_el:
			continue
		if f_up and not _can_upgrade(g.id):
			continue
		items.append(g)
	items.sort_custom(_sorter)
	count_label.text = "%d of %d" % [items.size(), data.gear.gear.size()]
	for c in grid.get_children():
		c.queue_free()
		grid.remove_child(c)
	for g in items:
		var cell := ItemCell.new(Vector2(84, 84))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.set_info(_info(g.id), g.slot)
		cell.selected = detail_open and selected_id == g.id
		cell.pressed.connect(_open_detail.bind(g.id))
		grid.add_child(cell)
	if items.is_empty():
		var none := Label.new()
		none.text = "Nothing matches these filters"
		none.add_theme_color_override("font_color", MUTED)
		none.add_theme_font_size_override("font_size", 20)
		grid.add_child(none)
	if detail_open:
		if not _hold:
			_build_detail()
	sheet.visible = detail_open


func _sorter(a: Dictionary, b: Dictionary) -> bool:
	var la := engine.item_level(a.id)
	var lb := engine.item_level(b.id)
	match f_sort:
		1:
			if la != lb:
				return la > lb
			return int(a.rarity) > int(b.rarity)
		2:
			var ea := ELEMENTS.find(a.element)
			var eb := ELEMENTS.find(b.element)
			if ea != eb:
				return ea < eb
			return int(a.rarity) > int(b.rarity)
	if int(a.rarity) != int(b.rarity):
		return int(a.rarity) > int(b.rarity)
	return la > lb


func _set_el(e: String) -> void:
	f_el = e
	refresh()


func _on_slot_pressed(slot: String) -> void:
	if engine.state.hero.gear.has(slot):
		_open_detail(engine.state.hero.gear[slot].id)
	else:
		f_el = "all"
		detail_open = false
		refresh()


func _open_detail(id: String) -> void:
	selected_id = id
	detail_open = true
	refresh()


func _close_detail() -> void:
	detail_open = false
	refresh()


# ------------------------------------------------------------------ the detail sheet

func _label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build_detail() -> void:
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var id := selected_id
	var d := engine.gear_def(id)
	var rar: Dictionary = RARITY[int(d.rarity)]
	var lvl := engine.item_level(id)
	var maxed := lvl >= engine.item_max_level(id)
	var equipped := engine.is_equipped(id)
	var pop := PopupKit.Sticker.new(String(d.name).to_upper())
	pop.closed.connect(_close_detail)
	sheet.add_child(pop)
	detail_popup = pop
	var box := pop.body

	# the item with its level sticker under it; rarity, slot, element and the scroll count beside it
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	head.add_child(left)
	var big := ItemCell.new(Vector2(160, 160))
	big.show_pill = false
	big.plain = true
	big.tint = EL_COLOR[d.element].darkened(0.1)
	big.set_info(_info(id), d.slot)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(big)
	art_tile = big
	level_sticker = PopupKit.LevelSticker.new(lvl, maxed)
	level_sticker.custom_minimum_size = Vector2(160, 94)
	left.add_child(level_sticker)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	head.add_child(info)
	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 6)
	pills.add_theme_constant_override("v_separation", 4)
	info.add_child(pills)
	PopupKit.pill(pills, rar.name, rar.a)
	PopupKit.pill(pills, SLOT_NAME[d.slot], Color.WHITE)
	PopupKit.pill(pills, String(d.element).capitalize(), EL_COLOR[d.element], PopupKit.INK, tex("el_" + String(d.element)))
	count_pill = null
	have_label = null
	var need := int(data.board.gearScrollCost)
	var have := int(engine.state.scrolls)
	if maxed:
		count_pill = PopupKit.CountPill.new(0, 1, "scroll", true)
		info.add_child(count_pill)
	else:
		info.add_child(PopupKit.label("SCROLLS FOR LEVEL %d" % (lvl + 1), 19, PopupKit.MUTED))
		count_pill = PopupKit.CountPill.new(have, need, "scroll")
		info.add_child(count_pill)
		var hv := PopupKit.label("You have %d  ·  need %d" % [have, need], 20, PopupKit.GOOD if have >= need else PopupKit.BAD)
		info.add_child(hv)
		have_label = hv

	# stats: this piece, and how it compares with what is worn in that slot
	var worn_id := ""
	if engine.state.hero.gear.has(d.slot):
		worn_id = engine.state.hero.gear[d.slot].id
	if not equipped and worn_id != "":
		box.add_child(PopupKit.label("CHANGE VS WHAT YOU WEAR NOW", 18, PopupKit.MUTED))
	var vis := PanelContainer.new()
	vis.add_theme_stylebox_override("panel", PopupKit.box(Color.WHITE, 12, 3, 0))
	box.add_child(vis)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 8)
	vis.add_child(vv)
	for pair in [["attack", "i_attack", Color("ff7a2b")], ["life", "i_life", Color("ff3d6e")]]:
		var now := engine.item_stat(id, pair[0])
		if now <= 0.0 and float(d[pair[0]].perLevel) <= 0.0:
			continue
		var top := engine.item_stat(id, pair[0], engine.item_max_level(id))
		var gain := 0.0
		var note := ""
		var ncol := PopupKit.GOOD
		if equipped:
			if not maxed:
				gain = engine.item_stat(id, pair[0], lvl + 1) - now
				note = "+%d" % int(round(gain))
		elif worn_id != "":
			var dv := int(round(now - engine.item_stat(worn_id, pair[0])))
			note = ("+%d" % dv) if dv > 0 else ("%d" % dv if dv < 0 else "=")
			ncol = PopupKit.GOOD if dv >= 0 else PopupKit.BAD
		PopupKit.meter_row(vv, tex(pair[1]), "+%d" % int(round(now)), now / maxf(top, 1.0), gain / maxf(top, 1.0), pair[2], note, ncol, pair[0].to_upper())

	# special traits: one labelled row each, in the element's colour
	for t in d.traits:
		var unlock := int(t.get("unlockLevel", 1))
		var ward: bool = t.kind == "ward"
		var tel := String(t.element)
		var pc := int(t.pct)
		var nm := ("%s splashes" % tel.capitalize()) if ward else ("%s enemies" % tel.capitalize())
		var nt := ("take %d%% less damage" % pc) if ward else ("deal %d%% more damage" % pc)
		if lvl < unlock:
			PopupKit.info_row(vv, tex(("shield_" if ward else "swords_") + tel), EL_COLOR[tel].lightened(0.35), "LOCKED TRAIT", nm, "unlocks at level %d" % unlock, "", 0, true)
		else:
			PopupKit.info_row(vv, tex(("shield_" if ward else "swords_") + tel), EL_COLOR[tel].lightened(0.35), "WARD TRAIT" if ward else "HUNTER TRAIT", nm, nt, ("-%d%%" if ward else "+%d%%") % pc, 1)

	# buttons: gold only on Upgrade, off until the scrolls (and gold) are enough
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	box.add_child(btns)
	if maxed:
		up_btn = PopupKit.button("MAXED", "dis", 28, 84)
	else:
		var gcost := engine.item_upgrade_cost(id)
		up_btn = PopupKit.cost_button("UPGRADE", gcost, _can_upgrade(id), engine.state.gold >= gcost)
		up_btn.pressed.connect(_do_upgrade)
	btns.add_child(up_btn)
	var eq: Button
	if equipped:
		eq = PopupKit.button("UNEQUIP", "brown", 28, 84)
	else:
		eq = PopupKit.button("EQUIP", "lime", 30, 84)
	eq.pressed.connect(_do_equip)
	btns.add_child(eq)


func _do_upgrade() -> void:
	if main.busy or _hold:
		return
	var id := selected_id
	var pop := detail_popup
	if not _can_upgrade(id):
		if pop != null and up_btn != null:
			pop.shake(up_btn)
			if count_pill != null and engine.state.scrolls < int(data.board.gearScrollCost):
				pop.blink(count_pill)
		return
	var lvl := engine.item_level(id)
	var coin_from := pop.center_of((up_btn.get_meta("coin") as Control))
	var scroll_from := count_pill.icon_center()
	var art_at := art_tile.get_global_rect().get_center()
	var gcost := engine.item_upgrade_cost(id)
	var have := int(engine.state.scrolls)
	var ev := engine.upgrade_item(id)
	for e in ev:
		if e.type == "error":
			acted.emit(ev)
			return
	_hold = true
	pop.set_busy(true)
	acted.emit(ev)
	var k := 0.6 / maxf(1.0, float(main.anim_speed))
	var gold_to: Vector2 = coin_from
	var scroll_to: Vector2 = scroll_from
	if not main.top_bars.is_empty():
		gold_to = main.top_bars[0].target_center("coin")
		scroll_to = main.top_bars[0].target_center("scroll")
	var tw := up_btn.create_tween()
	up_btn.pivot_offset = up_btn.size * 0.5
	tw.tween_property(up_btn, "scale", Vector2(0.93, 0.93), 0.08 * k)
	tw.tween_property(up_btn, "scale", Vector2.ONE, 0.1 * k)
	pop.fly(load("res://assets/ui/icon_coin.png"), coin_from, gold_to, 30.0, 5, 0.1 * k, 0.8 * k, 40.0, func(): _bump("coin"))
	pop.float_text("-%d" % gcost, gold_to + Vector2(0, 34), Color("ff6a5e"), 0.7 * k)
	var sc_cost := int(data.board.gearScrollCost)
	pop.fly(PopupKit.SCROLL_TEX, scroll_from, scroll_to, 38.0, sc_cost, 0.15 * k, 0.9 * k, -30.0, func(): _bump("scroll"))
	pop.float_text("-%d" % sc_cost, scroll_to + Vector2(0, 34), Color("ff6a5e"), 0.8 * k)
	var drain := count_pill.create_tween()
	drain.tween_interval(0.25 * k)
	drain.tween_method(func(v: float):
		count_pill.have = int(round(v))
		count_pill.queue_redraw()
		if have_label != null:
			have_label.text = "You have %d  ·  need %d" % [count_pill.have, sc_cost], float(have), float(have - sc_cost), 0.6 * k)
	await get_tree().create_timer(1.25 * k).timeout
	if not is_instance_valid(pop):
		_hold = false
		return
	level_sticker.set_level(lvl + 1, lvl + 1 >= engine.item_max_level(id))
	pop.punch(level_sticker, 1.6, 0.5 * k)
	pop.burst(art_at, 0.0)
	pop.float_text("LEVEL UP!", level_sticker.get_global_rect().get_center() + Vector2(150, 62), Color.WHITE, 0.05 * k, 30)
	await get_tree().create_timer(1.0 * k).timeout
	_hold = false
	pop.set_busy(false)
	if detail_open and is_instance_valid(pop):
		_build_detail()


func _bump(kind: String) -> void:
	for tb in main.top_bars:
		tb.bump(kind)


func _do_equip() -> void:
	if main.busy:
		return
	if engine.is_equipped(selected_id):
		acted.emit(engine.unequip(engine.slot_of(selected_id)))
	else:
		acted.emit(engine.equip(selected_id))
