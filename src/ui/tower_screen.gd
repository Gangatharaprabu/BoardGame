class_name TowerScreen
extends Control
## The Towers screen: the four towers on the board, and a collection of every tower.
## Towers are found and levelled with cards that drop on the board; the tower's level caps how far its pads can be upgraded with gold.
## Rules live in GameEngine; this file only reads state and calls upgrade_tower / equip_tower.

signal acted(events: Array)

const ELEMENTS := ["water", "air", "shock", "fire"]
const EL_COLOR := {"water": Color("2a8cff"), "air": Color("22dccd"), "shock": Color("ffe03a"), "fire": Color("ff5418")}
const TIER := {
	1: {"name": "Tier I", "a": Color("46a2ae"), "b": Color("2b7a88"), "e": Color("1b4f5c")},
	2: {"name": "Tier II", "a": Color("a46ccc"), "b": Color("7142a0"), "e": Color("4b2a78")},
}
const SLOT_TILE := {"a": Color("19e3ff"), "b": Color("10b4cc"), "e": Color("0e0e12")}
const LOCKED_TILE := {"a": Color("8a909b"), "b": Color("6a7180"), "e": Color("0e0e12")}
const INK := Color("14151a")
const MUTED := Color("5b5b64")
const CREAM := Color("f6f2e4")
const TAN := Color("d2ccb6")
const TAN_EDGE := Color("0e0e12")
const BAR_BG := Color("14151a")
const BAR_BLUE := Color("19e3ff")
const BAR_GREEN := Color("b6ff2e")
const ICON_FILE := {"w_water": "water", "w_water2": "water2", "w_air": "air", "w_air2": "air", "w_shock": "shock", "w_shock2": "shock", "w_fire": "fire", "w_fire2": "fire", "w_torch": "torch", "w_frost": "frost", "w_tesla": "tesla", "w_fan": "fan"}


const ICONS := {
	"water": preload("res://assets/ui/towers/tw_water.png"), "water2": preload("res://assets/ui/towers/tw_water2.png"),
	"air": preload("res://assets/ui/towers/tw_air.png"), "shock": preload("res://assets/ui/towers/tw_shock.png"),
	"fire": preload("res://assets/ui/towers/tw_fire.png"),
	"torch": preload("res://assets/ui/towers/tw_torch.png"), "frost": preload("res://assets/ui/towers/tw_frost.png"),
	"tesla": preload("res://assets/ui/towers/tw_tesla.png"), "fan": preload("res://assets/ui/towers/tw_fan.png"),
}


static func icon_of(id: String) -> Texture2D:
	return ICONS[ICON_FILE[id]]


## One tower drawn as a card: a tinted tile with the art, a level banner, and the cards bar under it.
class TowerCard extends Control:
	signal pressed
	var info := {}
	var plain := false  # just the tile, no banner or bar (the big one in the detail sheet)
	var selected := false
	var _down := Vector2.ZERO

	func _init(min_size := Vector2(100, 160)) -> void:
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
			elif ev.position.distance_to(_down) < 14.0:
				pressed.emit()

	func _draw() -> void:
		if info.is_empty():
			return
		var f := get_theme_default_font()
		var w := size.x
		var bar_h := 0.0 if plain else clampf(size.y * 0.19, 26.0, 40.0)
		var tile_h := size.y - bar_h - (0.0 if plain else 4.0)
		var u := minf(w, tile_h)
		var rad := int(u * 0.13)
		var owned: bool = int(info.level) > 0
		var pal: Dictionary = TowerScreen.TIER[int(info.tier)]
		if not owned:
			pal = TowerScreen.LOCKED_TILE
		elif info.get("blue", false):
			pal = TowerScreen.SLOT_TILE
		var bw := maxi(3, int(u * 0.045))

		var sb := StyleBoxFlat.new()
		sb.bg_color = pal.b
		sb.border_color = pal.e
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(rad)
		if not plain:
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_bottom = 0
		else:
			var shadow := StyleBoxFlat.new()
			shadow.bg_color = Color(0, 0, 0, 0.3)
			shadow.set_corner_radius_all(rad)
			draw_style_box(shadow, Rect2(Vector2(0, 4), Vector2(w, tile_h)))
		var body := Rect2(Vector2.ZERO, Vector2(w, tile_h))
		draw_style_box(sb, body)
		var hi := StyleBoxFlat.new()
		hi.bg_color = Color((pal.a as Color).r, (pal.a as Color).g, (pal.a as Color).b, 0.62)
		hi.set_corner_radius_all(maxi(2, rad - 3))
		draw_style_box(hi, Rect2(Vector2(bw, bw), Vector2(w - bw * 2.0, tile_h * 0.52)))

		var art_h := tile_h * (0.96 if plain else 0.8)
		var box := Rect2(w * 0.04, tile_h * 0.03, w * 0.92, art_h)
		var tex: Texture2D = TowerScreen.icon_of(info.id)
		var ar := float(tex.get_width()) / float(tex.get_height())
		var iw := minf(box.size.x, box.size.y * ar)
		var ih := iw / ar
		var irect := Rect2(box.get_center() - Vector2(iw, ih) / 2.0, Vector2(iw, ih))
		if owned:
			draw_texture_rect(tex, irect, false)
		else:
			draw_texture_rect(tex, irect, false, Color(0, 0, 0, 0.35))

		# element badge, top left, hanging over the corner
		var br := u * (0.2 if plain else 0.17)
		var bc := Vector2(u * 0.03, u * 0.03)
		draw_circle(bc, br, HeroScreen.BADGE)
		draw_arc(bc, br - 1.5, 0, TAU, 28, TowerScreen.EL_COLOR[info.element], 3.0, true)
		var ei: Texture2D = HeroScreen.tex("el_" + String(info.element))
		draw_texture_rect(ei, Rect2(bc - Vector2(br, br) * 0.62, Vector2(br, br) * 1.24), false)

		if info.get("placed", false):
			var cc := Vector2(w - u * 0.12, u * 0.1)
			draw_circle(cc, u * 0.14, Color("2fa55a"))
			draw_arc(cc, u * 0.14, 0, TAU, 24, CREAM, 2.5, true)
			draw_polyline(PackedVector2Array([cc + Vector2(-u * 0.06, 0), cc + Vector2(-u * 0.01, u * 0.05), cc + Vector2(u * 0.07, -u * 0.05)]), CREAM, 3.0, true)

		if not plain:
			var bh := tile_h * 0.2
			draw_rect(Rect2(0, tile_h - bh, w, bh), Color(0.08, 0.05, 0.016, 0.55) if owned else Color(0.08, 0.09, 0.11, 0.6))
			var maxed: bool = owned and int(info.level) >= int(info.max)
			var txt := "Locked" if not owned else ("Level %d (max)" % int(info.level) if maxed else "Level %d" % int(info.level))
			_centered(f, txt, Rect2(0, tile_h - bh, w, bh), int(bh * 0.66), CREAM)

			# the cards bar, joined to the tile
			var bar := Rect2(0, tile_h, w, bar_h)
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = TowerScreen.BAR_BG
			bsb.border_color = pal.e
			bsb.set_border_width_all(bw)
			bsb.border_width_top = 0
			bsb.corner_radius_bottom_left = rad
			bsb.corner_radius_bottom_right = rad
			draw_style_box(bsb, bar)
			var ready: bool = info.get("can_up", false)
			var need: int = maxi(1, int(info.need))
			var pct := 1.0 if maxed else (0.0 if not owned else clampf(float(info.cards) / float(need), 0.0, 1.0))
			if pct > 0.0:
				var fill := StyleBoxFlat.new()
				fill.bg_color = TowerScreen.BAR_GREEN if ready else TowerScreen.BAR_BLUE
				fill.corner_radius_bottom_left = maxi(2, rad - bw)
				if pct >= 0.999:
					fill.corner_radius_bottom_right = maxi(2, rad - bw)
				draw_style_box(fill, Rect2(bw, tile_h, (w - bw * 2.0) * pct, bar_h - bw))
			var ac := Color("7be08e") if ready else (Color("58b6f2") if owned else Color("8a949c"))
			var ax := bw + bar_h * 0.34
			var ay := tile_h + bar_h * 0.5 - 1.0
			var ts := bar_h * 0.26
			draw_colored_polygon(PackedVector2Array([Vector2(ax, ay - ts), Vector2(ax + ts * 1.1, ay + ts * 0.8), Vector2(ax - ts * 1.1, ay + ts * 0.8)]), ac)
			var label := "MAX" if maxed else ("%d/%d" % [mini(int(info.cards), need), need] if owned else "0/1")
			_centered(f, label, Rect2(0, tile_h, w, bar_h - bw * 0.5), int(bar_h * 0.56), Color("fff6dc"))

		if selected:
			var ring := StyleBoxFlat.new()
			ring.bg_color = Color(0, 0, 0, 0)
			ring.border_color = Color("ffd23f")
			ring.set_border_width_all(4)
			ring.set_corner_radius_all(rad + 3)
			draw_style_box(ring, Rect2(Vector2.ZERO, Vector2(w, tile_h + bar_h)).grow(3))
		elif info.get("pulse", false):
			var pr := StyleBoxFlat.new()
			pr.bg_color = Color(0, 0, 0, 0)
			pr.border_color = Color("ffd23f", 0.55)
			pr.set_border_width_all(3)
			pr.set_corner_radius_all(rad + 3)
			draw_style_box(pr, Rect2(Vector2.ZERO, Vector2(w, tile_h + bar_h)).grow(3))

	func _centered(f: Font, text: String, r: Rect2, fs: int, col: Color) -> void:
		var ty := r.position.y + r.size.y * 0.5 + fs * 0.35
		draw_string(f, Vector2(r.position.x + 1, ty + 1), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0, 0, 0, 0.55))
		draw_string(f, Vector2(r.position.x, ty), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


## An element filter button: just the icon, with a gold ring when picked.
class ElChip extends Control:
	signal pressed
	var element := ""
	var on := false
	var _down := Vector2.ZERO

	func _init(e := "water") -> void:
		element = e
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
			elif ev.position.distance_to(_down) < 14.0:
				pressed.emit()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 4.0
		if on:
			draw_arc(c, r + 3.0, 0, TAU, 40, Color("f2b84a"), 4.0, true)
		var ei: Texture2D = HeroScreen.tex("el_" + element)
		draw_texture_rect(ei, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)


## A little card, used next to card counts.
class CardChip extends Control:
	func _init(h := 28) -> void:
		custom_minimum_size = Vector2(h * 0.72, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("ecdcb8")
		sb.border_color = Color("4b2a78")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(4)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


var main: Node
var engine: GameEngine
var data: Dictionary

var f_el := "all"
var selected_id := ""
var detail_open := false
var swap_id := ""  # a tower waiting to be put into a slot

var gold_label: Label
var scroll_label: Label
var dust_label: Label
var slot_cards: Array = []
var sub_label: Label
var sub_button: Button
var count_label: Label
var el_chips := {}
var any_button: Button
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


# ------------------------------------------------------------------ building

func _build() -> void:
	var sky := ColorRect.new()
	sky.color = Color("2e3331")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	var glow := ColorRect.new()
	glow.color = Color("19e3ff", 0.07)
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
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	var bar := TopBar.new()
	col.add_child(bar)
	main.top_bars.append(bar)
	bar.set_profile(main.profile)
	gold_label = bar.gold_label
	scroll_label = bar.scroll_label
	dust_label = bar.dust_label

	# on the board
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", HeroScreen._flat_panel())
	col.add_child(board)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	board.add_child(bv)
	var bh := HBoxContainer.new()
	bv.add_child(bh)
	var bt := _label("On the board: pick 4", 24)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(bt)
	sub_label = _label("Your 4 active towers", 17, MUTED)
	bh.add_child(sub_label)
	sub_button = Button.new()  # shown while a tower waits for a slot: tap to cancel
	sub_button.flat = true
	sub_button.focus_mode = Control.FOCUS_NONE
	sub_button.add_theme_font_size_override("font_size", 17)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		sub_button.add_theme_color_override(c, Color("a3401f"))
	sub_button.pressed.connect(func():
		swap_id = ""
		refresh())
	bh.add_child(sub_button)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	var slots_pad := MarginContainer.new()
	slots_pad.add_theme_constant_override("margin_left", 8)
	slots_pad.add_theme_constant_override("margin_right", 8)
	slots_pad.add_theme_constant_override("margin_top", 10)
	slots_pad.add_theme_constant_override("margin_bottom", 4)
	slots_pad.add_child(slots)
	bv.add_child(slots_pad)
	for i in GameEngine.LOADOUT_SIZE:
		var card := TowerCard.new(Vector2(0, 176))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_slot_pressed.bind(i))
		slots.add_child(card)
		slot_cards.append(card)

	# my towers
	var coll := PanelContainer.new()
	coll.add_theme_stylebox_override("panel", HeroScreen._flat_panel())
	coll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(coll)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	coll.add_child(cv)
	var head := HBoxContainer.new()
	cv.add_child(head)
	var title := _label("My Towers", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	count_label = _label("", 17, MUTED)
	head.add_child(count_label)

	var filt := HBoxContainer.new()
	filt.add_theme_constant_override("separation", 6)
	cv.add_child(filt)
	any_button = Button.new()
	any_button.text = "Any"
	any_button.custom_minimum_size = Vector2(60, 44)
	any_button.focus_mode = Control.FOCUS_NONE
	any_button.add_theme_font_size_override("font_size", 17)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		any_button.add_theme_color_override(c, INK)
	any_button.pressed.connect(func(): _set_el("all"))
	filt.add_child(any_button)
	for e in ELEMENTS:
		var chip := Button.new()
		chip.icon = HeroScreen.tex("el_" + e)
		chip.expand_icon = true
		chip.add_theme_constant_override("icon_max_width", 28)
		chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.custom_minimum_size = Vector2(56, 44)
		chip.focus_mode = Control.FOCUS_NONE
		chip.pressed.connect(_set_el.bind(e))
		filt.add_child(chip)
		el_chips[e] = chip

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(scroll)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 18)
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
	var sp := PanelContainer.new()
	var ssb := HeroScreen._flat_panel(28)
	ssb.corner_radius_bottom_left = 0
	ssb.corner_radius_bottom_right = 0
	ssb.border_width_bottom = 0
	ssb.content_margin_left = 16
	ssb.content_margin_right = 16
	sp.add_theme_stylebox_override("panel", ssb)
	sp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sp.offset_left = 0
	sp.offset_right = 0
	sp.offset_bottom = 0
	sheet.add_child(sp)
	sheet_box = VBoxContainer.new()
	sheet_box.add_theme_constant_override("separation", 10)
	sp.add_child(sheet_box)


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


func _label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _style_toggle(b: Button, on: bool) -> void:
	var sb := UiKit.style(HeroScreen.GOLD_ON if on else TAN, HeroScreen.GOLD_EDGE if on else TAN_EDGE, 16, 3)
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _edge_style(b: Button, face: Color, edge: Color, text: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	for n in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(n, HeroScreen._edge_button(face, edge))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, text)


# ------------------------------------------------------------------ state -> view

func _info(id: String, blue := false) -> Dictionary:
	var d := engine.weapon_def(id)
	var lvl := engine.tower_level(id)
	return {"id": id, "element": d.element, "tier": int(d.get("tier", 1)), "level": lvl, "max": engine.tower_max_level(id),
		"cards": engine.tower_cards(id), "need": engine.tower_card_cost(id), "can_up": _can_upgrade(id),
		"placed": engine.in_loadout(id) and not blue, "blue": blue}


func _can_upgrade(id: String) -> bool:
	return engine.tower_level(id) > 0 and engine.tower_level(id) < engine.tower_max_level(id) \
		and engine.tower_cards(id) >= engine.tower_card_cost(id) and engine.state.gold >= engine.tower_gold_cost(id)


func refresh() -> void:
	engine = main.engine
	if engine == null or not visible:
		return
	var s := engine.state
	gold_label.text = str(s.gold)
	scroll_label.text = str(s.scrolls)
	dust_label.text = str(s.sundust)

	for i in GameEngine.LOADOUT_SIZE:
		var id: String = s.loadout[i]
		var card: TowerCard = slot_cards[i]
		var inf := _info(id, true)
		inf["pulse"] = swap_id != ""
		card.info = inf
		card.selected = detail_open and selected_id == id
		card.queue_redraw()
	if swap_id != "":
		sub_label.visible = false
		sub_button.visible = true
		sub_button.text = "Tap a slot for %s   (cancel)" % engine.weapon_def(swap_id).name
	else:
		sub_label.visible = true
		sub_button.visible = false

	_style_toggle(any_button, f_el == "all")
	for e in el_chips:
		_style_toggle(el_chips[e], f_el == e)

	var items: Array = []
	for w in data.weapons.weapons:
		if f_el != "all" and w.element != f_el:
			continue
		items.append(w)
	items.sort_custom(func(a, b):
		var oa := engine.tower_level(a.id) > 0
		var ob := engine.tower_level(b.id) > 0
		if oa != ob:
			return oa
		return int(a.get("tier", 1)) > int(b.get("tier", 1)))
	var found := 0
	for w in data.weapons.weapons:
		if engine.tower_level(w.id) > 0:
			found += 1
	count_label.text = "%d of %d found" % [found, data.weapons.weapons.size()]
	for c in grid.get_children():
		c.queue_free()
		grid.remove_child(c)
	for w in items:
		var card := TowerCard.new(Vector2(0, 168))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.info = _info(w.id)
		card.selected = detail_open and selected_id == w.id
		card.pressed.connect(_open_detail.bind(w.id))
		grid.add_child(card)
	if detail_open:
		_build_detail()
	sheet.visible = detail_open


func _set_el(e: String) -> void:
	f_el = e
	refresh()


func _on_slot_pressed(i: int) -> void:
	if swap_id != "":
		if main.busy:
			return
		var id := swap_id
		swap_id = ""
		acted.emit(engine.equip_tower(id, i))
		refresh()
		return
	_open_detail(engine.state.loadout[i])


func _open_detail(id: String) -> void:
	selected_id = id
	detail_open = true
	swap_id = ""
	refresh()


func _close_detail() -> void:
	detail_open = false
	refresh()


# ------------------------------------------------------------------ the detail sheet

func _card() -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.style(CREAM, Color("d3bb8a"), 14, 2))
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
	var d := engine.weapon_def(id)
	var lvl := engine.tower_level(id)
	var owned := lvl > 0
	var maxed := owned and lvl >= engine.tower_max_level(id)
	var tier: Dictionary = TIER[int(d.get("tier", 1))]
	var shown_lvl := maxi(1, lvl)

	var grab := ColorRect.new()
	grab.color = TAN_EDGE
	grab.custom_minimum_size = Vector2(60, 6)
	grab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet_box.add_child(grab)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	sheet_box.add_child(head)
	var big := TowerCard.new(Vector2(130, 130))
	big.plain = true
	big.info = _info(id)
	big.info["placed"] = false
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big_pad := MarginContainer.new()
	big_pad.add_theme_constant_override("margin_left", 8)
	big_pad.add_theme_constant_override("margin_top", 8)
	big_pad.add_child(big)
	head.add_child(big_pad)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	head.add_child(info)
	info.add_child(_label(d.name if owned else "???", 28))
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	info.add_child(pills)
	_pill(pills, tier.name, tier.e)
	_pill(pills, String(d.element).capitalize(), EL_COLOR[d.element], Color("2a2418"))
	if owned:
		var lv := HBoxContainer.new()
		lv.add_theme_constant_override("separation", 10)
		info.add_child(lv)
		lv.add_child(_bar(float(lvl) / float(engine.tower_max_level(id)), Color("3aa85f"), 16))
		lv.add_child(_label("Lv %d / %d" % [lvl, engine.tower_max_level(id)], 20))
	else:
		var nf := _label("Not found yet. Find its card on the board.", 17, MUTED)
		nf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(nf)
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

	# when it fires
	var fire := _card()
	fire.add_child(_label("WHEN IT FIRES", 15, MUTED))
	var dmg := HBoxContainer.new()
	dmg.add_theme_constant_override("separation", 12)
	fire.add_child(dmg)
	var dn := _label("Damage per hit", 21)
	dn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dmg.add_child(dn)
	var spec: Dictionary = d.damage
	if owned and not maxed:
		dmg.add_child(_label("next Lv +%d" % int(spec.perLevel), 17, MUTED))
	dmg.add_child(_label("%d" % int(round(float(spec.base) + float(spec.perLevel) * float(shown_lvl - 1))), 24))
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 8)
	fire.add_child(gold_row)
	var gn := _label("Gold to unlock on the board", 21)
	gn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_row.add_child(gn)
	gold_row.add_child(UiKit.Icon.new("coin", 30))
	gold_row.add_child(_label(str(engine.tower_unlock_gold(id)), 24))
	var cap := _label("Board upgrades (gold) stop at this tower's level, Lv %d." % shown_lvl, 16, MUTED)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fire.add_child(cap)
	var strong := HBoxContainer.new()
	strong.add_theme_constant_override("separation", 12)
	fire.add_child(strong)
	var sbox := PanelContainer.new()
	sbox.add_theme_stylebox_override("panel", UiKit.style(Color("f3e8c8"), EL_COLOR[d.element], 12, 3))
	strong.add_child(sbox)
	var sic := TextureRect.new()
	sic.texture = HeroScreen.tex("swords_" + String(d.element))
	sic.custom_minimum_size = Vector2(36, 36)
	sic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sbox.add_child(sic)
	var stv := VBoxContainer.new()
	stv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stv.add_theme_constant_override("separation", 0)
	strong.add_child(stv)
	var prey := _prey_of(String(d.element))
	var pred := _predator_of(String(d.element))
	var mult: Dictionary = data.elements.multipliers
	stv.add_child(_label("Strong vs %s enemies" % prey.capitalize(), 19))
	var stxt := _label("Deals %d%% more damage to %s enemies and %d%% less to %s enemies." % [
		int(round((float(mult.strong) - 1.0) * 100.0)), prey, int(round((1.0 - float(mult.weak)) * 100.0)), pred], 17, Color("7a5a3a"))
	stxt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stv.add_child(stxt)

	if not owned:
		var nb := _card()
		var nt := _label("Its first card unlocks it. Cards drop while you play the board.", 18, Color("7a5a3a"))
		nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nb.add_child(nt)
		return

	if not maxed:
		var cards := _card()
		var crow := HBoxContainer.new()
		cards.add_child(crow)
		var cn := _label("Cards", 19)
		cn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crow.add_child(cn)
		crow.add_child(_label("%d / %d" % [mini(engine.tower_cards(id), engine.tower_card_cost(id)), engine.tower_card_cost(id)], 19))
		cards.add_child(_bar(float(engine.tower_cards(id)) / float(engine.tower_card_cost(id)), Color("9a70c6"), 16))
		var cnote := _label("Cards drop while you play the board. Upgrading spends cards and gold.", 16, Color("7a5a3a"))
		cnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cards.add_child(cnote)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	sheet_box.add_child(btns)
	var up := Button.new()
	up.custom_minimum_size = Vector2(0, 68)
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.size_flags_stretch_ratio = 1.8
	_edge_style(up, Color("b9b09a") if maxed else Color("f2b84a"), Color("8f8670") if maxed else Color("b8821f"), INK)
	btns.add_child(up)
	var inner := HBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	up.add_child(inner)
	var short := Color("a3401f")
	if maxed:
		inner.add_child(_label("MAX LEVEL", 24))
	else:
		var need := engine.tower_card_cost(id)
		var gcost := engine.tower_gold_cost(id)
		inner.add_child(_label("Upgrade", 24))
		inner.add_child(CardChip.new(28))
		inner.add_child(_label(str(need), 24, short if engine.tower_cards(id) < need else INK))
		inner.add_child(UiKit.Icon.new("coin", 30))
		inner.add_child(_label(str(gcost), 24, short if engine.state.gold < gcost else INK))
	up.pressed.connect(_do_upgrade)
	var eq := Button.new()
	eq.custom_minimum_size = Vector2(0, 68)
	eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq.add_theme_font_size_override("font_size", 26)
	if engine.in_loadout(id):
		eq.text = "On the board"
		_edge_style(eq, Color("a8704a"), Color("7a4a2a"), Color("fdf3d6"))
		eq.disabled = true
	else:
		eq.text = "Equip"
		_edge_style(eq, Color("35b563"), Color("1f7a40"), Color("fdf3d6"))
		eq.pressed.connect(_do_equip)
	btns.add_child(eq)


func _bar(frac: float, color: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(frac, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, h)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UiKit.style(Color("c9b284"), Color(0, 0, 0, 0), h / 2, 0))
	bar.add_theme_stylebox_override("fill", UiKit.style(color, Color(0, 0, 0, 0), h / 2, 0))
	return bar


func _prey_of(el: String) -> String:
	var m: Dictionary = data.elements.matchups
	return String(m[el].strongAgainst[0]) if m.has(el) and not m[el].strongAgainst.is_empty() else ""


func _predator_of(el: String) -> String:
	var m: Dictionary = data.elements.matchups
	for k in m:
		if el in m[k].strongAgainst:
			return k
	return ""


func _do_upgrade() -> void:
	if main.busy:
		return
	acted.emit(engine.upgrade_tower(selected_id))


func _do_equip() -> void:
	if main.busy:
		return
	swap_id = selected_id
	detail_open = false
	refresh()
