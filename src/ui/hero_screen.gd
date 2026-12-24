class_name HeroScreen
extends Control
## The Hero screen: the 3D hero with four gear slots, totals, and a filterable collection of gear.
## Tapping a piece opens a detail sheet (stats, special traits, compare, upgrade, equip).
## Rules live in GameEngine; this file only reads state and calls equip / unequip / upgrade_item.

signal acted(events: Array)

const RARITY := {
	1: {"name": "Common", "a": Color("8d969c"), "b": Color("6a737a"), "e": Color("4d555b")},
	2: {"name": "Uncommon", "a": Color("52b06f"), "b": Color("2f7d4a"), "e": Color("1f5a33")},
	3: {"name": "Rare", "a": Color("5b94cc"), "b": Color("2f6197"), "e": Color("1f4770")},
	4: {"name": "Epic", "a": Color("9a70c6"), "b": Color("6a4796"), "e": Color("4b3070")},
	5: {"name": "Legendary", "a": Color("efc25a"), "b": Color("b8821f"), "e": Color("8a5f12")},
}
const ELEMENTS := ["water", "air", "shock", "fire"]
const EL_COLOR := {"water": Color("4a90d4"), "air": Color("86cde0"), "shock": Color("e6b83c"), "fire": Color("e5693b")}
const SLOTS := ["helmet", "armor", "bracelet", "anklet"]
const SLOT_NAME := {"helmet": "Helmet", "armor": "Armor", "bracelet": "Bracelets", "anklet": "Anklets"}
const TAB_ICON := {"helmet": "crown", "armor": "armor", "bracelet": "bracelet", "anklet": "anklet"}
const SORTS := ["Quality", "Level", "Element"]
const PANEL := Color("ecdcb8")
const PANEL_EDGE := Color("c4a56c")
const CARD := Color("f6ecd2")
const CARD_EDGE := Color("d3bb8a")
const TAN := Color("d9c397")
const TAN_EDGE := Color("b8955c")
const GOLD_ON := Color("f2b84a")
const GOLD_EDGE := Color("b8821f")
const INK := Color("5a3d24")
const MUTED := Color("8a6a45")
const BADGE := Color("e2cf9e")
const PILL := Color("3a2a1c")
const PILL_TEXT := Color("f0e1b8")
const UP_GREEN := Color("4dd26b")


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
	var _icon: Texture2D
	var _down := Vector2.ZERO

	func _init(min_size := Vector2(90, 96)) -> void:
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_info(d: Dictionary, s: String) -> void:
		info = d
		slot = s
		_icon = HeroScreen.tex("g_" + s)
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
		sb2.set_border_width_all(maxi(3, int(u * 0.05)))
		sb2.set_corner_radius_all(rad)
		draw_style_box(sb2, body)
		var hi := StyleBoxFlat.new()
		hi.bg_color = Color((rar.a as Color).r, (rar.a as Color).g, (rar.a as Color).b, 0.62)
		hi.set_corner_radius_all(maxi(2, rad - 3))
		var bw := u * 0.05 + 1.0
		draw_style_box(hi, Rect2(Vector2(bw, bw), Vector2(size.x - bw * 2.0, (size.y - 4.0) * 0.52)))
		if _icon:
			var box := Rect2(size.x * 0.06, u * 0.06, size.x * 0.88, u * 0.76)
			var ar := float(_icon.get_width()) / float(_icon.get_height())
			var w := minf(box.size.x, box.size.y * ar)
			var h := w / ar
			draw_texture_rect(_icon, Rect2(box.get_center() - Vector2(w, h) / 2.0, Vector2(w, h)), false)
		# element badge, top left
		var br := u * 0.17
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
		for step in [[Vector2(0, 14), Color("9b7a48")], [Vector2(0, 0), Color("dcc08c")]]:
			var pts := PackedVector2Array()
			for i in 48:
				var a := TAU * i / 48.0
				pts.append(c + step[0] + Vector2(cos(a) * rx, sin(a) * ry))
			draw_colored_polygon(pts, step[1])
		var inner := PackedVector2Array()
		for i in 48:
			var a2 := TAU * i / 48.0
			inner.append(c + Vector2(cos(a2) * rx * 0.88, sin(a2) * ry * 0.84))
		draw_colored_polygon(inner, Color("e8cfa0"))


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
var tab_buttons := {}
var el_buttons := {}
var up_button: Button
var sort_button: Button
var grid: GridContainer
var sheet: Control
var sheet_box: VBoxContainer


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
	sky.color = Color("4d9cc3")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	var glow := ColorRect.new()  # a lighter top, like the sky on the board
	glow.color = Color("7fc4e4", 0.45)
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
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UiKit.glass(10, 0.58))
	col.add_child(strip)
	var cur := HBoxContainer.new()
	cur.add_theme_constant_override("separation", 6)
	strip.add_child(cur)
	gold_label = _currency(cur, "coin")
	_divider(cur)
	scroll_label = _currency(cur, "scroll")
	_divider(cur)
	dust_label = _currency(cur, "dust")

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
	hl.text = "Live 3D hero  -  drag to turn"
	hl.add_theme_font_size_override("font_size", 15)
	hl.add_theme_color_override("font_color", Color("e6f3f8"))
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

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	cv.add_child(tabs)
	var all_b := _toggle_button("All", 22)
	all_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all_b.custom_minimum_size = Vector2(0, 54)
	all_b.pressed.connect(func(): _set_slot("all"))
	tabs.add_child(all_b)
	tab_buttons["all"] = all_b
	for s in SLOTS:
		var b := _toggle_button("", 22)
		b.icon = tex("tab_" + TAB_ICON[s])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 38)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 54)
		b.pressed.connect(_set_slot.bind(s))
		tabs.add_child(b)
		tab_buttons[s] = b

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
	pad.add_theme_constant_override("margin_bottom", 90)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(grid)

	# the detail sheet, over everything
	sheet = Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.visible = false
	add_child(sheet)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.12, 0.17, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_detail())
	sheet.add_child(dim)
	var sp2 := PanelContainer.new()
	var sheet_sb := _flat_panel(28)
	sheet_sb.corner_radius_bottom_left = 0
	sheet_sb.corner_radius_bottom_right = 0
	sheet_sb.border_width_bottom = 0
	sheet_sb.content_margin_left = 16
	sheet_sb.content_margin_right = 16
	sp2.add_theme_stylebox_override("panel", sheet_sb)
	sp2.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sp2.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sp2.offset_left = 0
	sp2.offset_right = 0
	sp2.offset_bottom = -76
	sheet.add_child(sp2)
	sheet_box = VBoxContainer.new()
	sheet_box.add_theme_constant_override("separation", 10)
	sp2.add_child(sheet_box)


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
	hero_model.rotation_degrees.y = 25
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

	for k in tab_buttons:
		_style_toggle(tab_buttons[k], k == f_slot)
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


func _set_slot(s: String) -> void:
	f_slot = s
	refresh()


func _set_el(e: String) -> void:
	f_el = e
	refresh()


func _on_slot_pressed(slot: String) -> void:
	if engine.state.hero.gear.has(slot):
		_open_detail(engine.state.hero.gear[slot].id)
	else:
		f_slot = slot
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


func _card() -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.style(CARD, CARD_EDGE, 14, 2))
	sheet_box.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


func _pill(parent: Control, text: String, bg: Color, fg := Color("f0e1b8")) -> void:
	var p := PanelContainer.new()
	var sb := UiKit.style(bg, Color(0, 0, 0, 0), 12, 0)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_label(text, 15, fg))
	parent.add_child(p)


func _build_detail() -> void:
	for c in sheet_box.get_children():
		sheet_box.remove_child(c)
		c.queue_free()
	var id := selected_id
	var d := engine.gear_def(id)
	var rar: Dictionary = RARITY[int(d.rarity)]
	var lvl := engine.item_level(id)
	var maxed := lvl >= engine.item_max_level(id)
	var equipped := engine.is_equipped(id)

	var grab := ColorRect.new()
	grab.color = TAN_EDGE
	grab.custom_minimum_size = Vector2(60, 6)
	grab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet_box.add_child(grab)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	sheet_box.add_child(head)
	var big := ItemCell.new(Vector2(116, 116))
	big.show_pill = false
	big.set_info(_info(id), d.slot)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(big)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	head.add_child(info)
	info.add_child(_label(d.name, 28))
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	info.add_child(pills)
	_pill(pills, rar.name, rar.e)
	_pill(pills, SLOT_NAME[d.slot], TAN, INK)
	_pill(pills, String(d.element).capitalize(), EL_COLOR[d.element], Color("2a2418"))
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	info.add_child(lv)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = engine.item_max_level(id)
	bar.value = lvl
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UiKit.style(Color("c9b284"), Color(0, 0, 0, 0), 8, 0))
	bar.add_theme_stylebox_override("fill", UiKit.style(Color("3aa85f"), Color(0, 0, 0, 0), 8, 0))
	lv.add_child(bar)
	lv.add_child(_label("Lv %d / %d" % [lvl, engine.item_max_level(id)], 20))
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(48, 48)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", INK)
	close.add_theme_stylebox_override("normal", UiKit.style(TAN, TAN_EDGE, 24, 3))
	close.add_theme_stylebox_override("hover", UiKit.style(TAN, TAN_EDGE, 24, 3))
	close.add_theme_stylebox_override("pressed", UiKit.style(TAN_EDGE, TAN_EDGE, 24, 3))
	close.pressed.connect(_close_detail)
	head.add_child(close)

	# base stats, compared with what is worn in that slot
	var stats := _card()
	stats.add_child(_label("BASE STATS", 15, MUTED))
	var worn_id := ""
	if engine.state.hero.gear.has(d.slot):
		worn_id = engine.state.hero.gear[d.slot].id
	for pair in [["life", "Life"], ["attack", "Attack"]]:
		var now := engine.item_stat(id, pair[0])
		if now <= 0.0 and float(d[pair[0]].perLevel) <= 0.0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		stats.add_child(row)
		var nm := _label(pair[1], 21)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		if not maxed:
			row.add_child(_label("next Lv +%d" % int(round(engine.item_stat(id, pair[0], lvl + 1) - now)), 17, MUTED))
		row.add_child(_label("+%d" % int(round(now)), 24))
		var delta := _label("", 18)
		delta.custom_minimum_size = Vector2(80, 0)
		delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if equipped:
			delta.text = "worn"
			delta.add_theme_color_override("font_color", MUTED)
		elif worn_id != "":
			var dv := int(round(now - engine.item_stat(worn_id, pair[0])))
			delta.text = ("+%d" % dv) if dv > 0 else ("%d" % dv if dv < 0 else "same")
			delta.add_theme_color_override("font_color", Color("2a8a4a") if dv >= 0 else Color("b03a2a"))
		row.add_child(delta)

	# special traits
	var traits := _card()
	traits.add_child(_label("SPECIAL TRAITS", 15, MUTED))
	if d.traits.is_empty():
		traits.add_child(_label("No special traits", 19, MUTED))
	for t in d.traits:
		var unlock := int(t.get("unlockLevel", 1))
		var locked := lvl < unlock
		if locked:
			var lrow := HBoxContainer.new()
			lrow.add_theme_constant_override("separation", 12)
			lrow.modulate = Color(1, 1, 1, 0.7)
			traits.add_child(lrow)
			var lbox := PanelContainer.new()
			lbox.add_theme_stylebox_override("panel", UiKit.style(Color("d9c397"), Color("8a6a45"), 12, 2))
			lrow.add_child(lbox)
			var lock := Lock.new()
			lock.custom_minimum_size = Vector2(36, 36)
			lbox.add_child(lock)
			lrow.add_child(_label("A trait unlocks at Lv %d" % unlock, 17, MUTED))
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.modulate = Color(1, 1, 1, 0.55) if locked else Color.WHITE
		traits.add_child(row)
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UiKit.style(Color("f3e8c8"), EL_COLOR[t.element], 12, 3))
		row.add_child(box)
		var ic := TextureRect.new()
		ic.texture = tex(("shield_" if t.kind == "ward" else "swords_") + t.element)
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		row.add_child(tv)
		var el := String(t.element).capitalize()
		if t.kind == "ward":
			tv.add_child(_label("%s Ward  -%d%%" % [el, int(t.pct)], 19))
			var txt := _label("Take %d%% less damage from %s splashes." % [int(t.pct), t.element], 17, Color("7a5a3a"))
			txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(txt)
		else:
			tv.add_child(_label("%s Hunter  +%d%%" % [el, int(t.pct)], 19))
			var txt2 := _label("Your weapons deal %d%% more damage to %s enemies." % [int(t.pct), t.element], 17, Color("7a5a3a"))
			txt2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(txt2)
		if locked:
			tv.add_child(_label("Unlocks at Lv %d" % unlock, 16, Color("a3401f")))

	# actions
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	sheet_box.add_child(btns)
	var up := Button.new()
	up.custom_minimum_size = Vector2(0, 68)
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.size_flags_stretch_ratio = 1.8
	var affordable := _can_upgrade(id)
	_edge_style(up, Color("f2b84a") if affordable else Color("c9bfa5"), Color("b8821f") if affordable else Color("a39a82"), INK)
	up.disabled = false
	btns.add_child(up)
	var inner := HBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	up.add_child(inner)
	if maxed:
		inner.add_child(_label("MAX LEVEL", 24))
	else:
		inner.add_child(_label("Upgrade", 24))
		inner.add_child(UiKit.Icon.new("coin", 30))
		inner.add_child(_label(str(engine.item_upgrade_cost(id)), 24, Color("a3401f") if engine.state.gold < engine.item_upgrade_cost(id) else INK))
		inner.add_child(UiKit.Icon.new("scroll", 30))
		inner.add_child(_label(str(int(data.board.gearScrollCost)), 24, Color("a3401f") if engine.state.scrolls < int(data.board.gearScrollCost) else INK))
	up.pressed.connect(_do_upgrade)
	var eq := Button.new()
	eq.custom_minimum_size = Vector2(0, 68)
	eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq.text = "Unequip" if equipped else "Equip"
	_edge_style(eq, Color("a8704a") if equipped else Color("35b563"), Color("7a4a2a") if equipped else Color("1f7a40"), Color("fdf3d6"))
	eq.add_theme_font_size_override("font_size", 26)
	eq.pressed.connect(_do_equip)
	btns.add_child(eq)


func _do_upgrade() -> void:
	if main.busy:
		return
	acted.emit(engine.upgrade_item(selected_id))


func _do_equip() -> void:
	if main.busy:
		return
	if engine.is_equipped(selected_id):
		acted.emit(engine.unequip(engine.slot_of(selected_id)))
	else:
		acted.emit(engine.equip(selected_id))
