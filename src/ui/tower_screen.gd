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
	signal drag_begin(card)
	var info := {}
	var tint := Color(0, 0, 0, 0)  # popup: the tile takes the element colour
	var plain := false  # just the tile, no banner or bar (the big one in the detail sheet)
	var selected := false
	var _down := Vector2.ZERO
	var draggable := false  # can be picked up and dropped on a slot
	var immediate := false  # a slot: moving the finger picks it up; a list card needs a short hold, so the list can still scroll
	var _pressing := false
	var _hold_id := 0

	func _init(min_size := Vector2(100, 160)) -> void:
		custom_minimum_size = min_size
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion and _pressing and ev.position.distance_to(_down) > 14.0:
			_hold_id += 1
			if immediate and draggable:
				_pressing = false
				drag_begin.emit(self)
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
				_pressing = true
				_hold_id += 1
				if draggable and not immediate:
					var mine := _hold_id
					get_tree().create_timer(0.3).timeout.connect(func():
						if _pressing and mine == _hold_id:
							_pressing = false
							drag_begin.emit(self))
			else:
				_pressing = false
				_hold_id += 1
				if ev.position.distance_to(_down) < 14.0:
					pressed.emit()

	func _draw() -> void:
		if info.is_empty():
			return
		if info.get("empty", false):
			var eb := StyleBoxFlat.new()
			eb.bg_color = Color("1d2024")
			eb.border_color = PopupKit.LIME if info.get("pulse", false) else Color("6b6f78")
			eb.set_border_width_all(4)
			eb.set_corner_radius_all(int(minf(size.x, size.y) * 0.13))
			draw_style_box(eb, Rect2(Vector2.ZERO, size - Vector2(0, 4)))
			var ef := get_theme_default_font()
			var plus := "+"
			draw_string(ef, Vector2(0, size.y * 0.5), plus, HORIZONTAL_ALIGNMENT_CENTER, size.x, 54, eb.border_color)
			draw_string(ef, Vector2(0, size.y * 0.5 + 34), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color("9aa0aa"))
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
		if plain and tint.a > 0.0:
			sb.bg_color = tint
			sb.border_color = tint.darkened(0.55)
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
		if plain and tint.a > 0.0:
			hi.bg_color = Color(1, 1, 1, 0.16)  # a soft shine in the same hue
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
var detail_popup: PopupKit.Sticker
var up_btn: Button
var count_pill: PopupKit.CountPill
var level_sticker: PopupKit.LevelSticker
var art_tile: Control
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
	sub_label = _label("Drag to equip or unequip", 17, MUTED)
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
		card.draggable = true
		card.immediate = true
		card.drag_begin.connect(_begin_drag)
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

	# the detail popup lives in this holder, over everything
	sheet = Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	add_child(sheet)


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
		var inf := {"empty": true} if id == "" else _info(id, true)
		inf["pulse"] = swap_id != "" or _drag_id != ""
		card.info = inf
		card.draggable = id != ""
		card.selected = detail_open and id != "" and selected_id == id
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
		card.draggable = engine.tower_level(w.id) > 0
		card.drag_begin.connect(_begin_drag)
		grid.add_child(card)
	if detail_open and not _hold:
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
	if engine.state.loadout[i] == "":
		main.toast("Empty slot: hold a tower below and drag it here, or tap a tower and press EQUIP")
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

func _build_detail() -> void:
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var id := selected_id
	var d := engine.weapon_def(id)
	var lvl := engine.tower_level(id)
	var owned := lvl > 0
	var maxed := owned and lvl >= engine.tower_max_level(id)
	var tier: Dictionary = TIER[int(d.get("tier", 1))]
	var shown_lvl := maxi(1, lvl)
	var pop := PopupKit.Sticker.new(String(d.name).to_upper() if owned else "? ? ?")
	pop.closed.connect(_close_detail)
	sheet.add_child(pop)
	detail_popup = pop
	var box := pop.body

	# the art with its level sticker under it, and the tier, element and card count beside it
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	head.add_child(left)
	var big := TowerCard.new(Vector2(160, 160))
	big.plain = true
	big.tint = EL_COLOR[d.element].darkened(0.1)
	big.info = _info(id)
	big.info["placed"] = false
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(big)
	art_tile = big
	level_sticker = PopupKit.LevelSticker.new(shown_lvl, maxed, not owned)
	level_sticker.custom_minimum_size = Vector2(160, 94)
	left.add_child(level_sticker)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	head.add_child(info)
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	info.add_child(pills)
	PopupKit.pill(pills, tier.name, Color.WHITE)
	PopupKit.pill(pills, String(d.element).capitalize(), EL_COLOR[d.element], PopupKit.INK, HeroScreen.tex("el_" + String(d.element)))
	count_pill = null
	if not owned:
		info.add_child(PopupKit.wrap(PopupKit.label("Not found yet. Find its card on the board.", 22, PopupKit.MUTED)))
	elif maxed:
		count_pill = PopupKit.CountPill.new(0, 1, "arrow", true)
		info.add_child(count_pill)
	else:
		info.add_child(PopupKit.label("CARDS FOR LEVEL %d" % (lvl + 1), 19, PopupKit.MUTED))
		count_pill = PopupKit.CountPill.new(engine.tower_cards(id), engine.tower_card_cost(id), "arrow")
		info.add_child(count_pill)

	# damage as a bar (the next level's gain striped in green), then the matchups and the unlock price as chips
	var spec: Dictionary = d.damage
	var max_lvl := engine.tower_max_level(id)
	var dmg := int(round(float(spec.base) + float(spec.perLevel) * float(shown_lvl - 1)))
	var dmg_max := float(spec.base) + float(spec.perLevel) * float(max_lvl - 1)
	var gain := float(spec.perLevel) if owned and not maxed else 0.0
	var vis := PanelContainer.new()
	vis.add_theme_stylebox_override("panel", PopupKit.box(Color.WHITE, 12, 3, 0))
	box.add_child(vis)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 8)
	vis.add_child(vv)
	PopupKit.meter_row(vv, HeroScreen.tex("i_attack"), str(dmg), float(dmg) / dmg_max, gain / dmg_max, EL_COLOR[d.element], ("+%d" % int(gain)) if gain > 0.0 else "", PopupKit.GOOD, "DAMAGE PER HIT")
	var prey := _prey_of(String(d.element))
	var pred := _predator_of(String(d.element))
	var mult: Dictionary = data.elements.multipliers
	if prey != "":
		var pct := int(round((float(mult.strong) - 1.0) * 100.0))
		PopupKit.info_row(vv, HeroScreen.tex("el_" + prey), EL_COLOR[prey].lightened(0.35), "HITS HARDER", "%s enemies" % prey.capitalize(), "deals %d%% more damage" % pct, "+%d%%" % pct, 1)
	if pred != "":
		var pct2 := int(round((1.0 - float(mult.weak)) * 100.0))
		PopupKit.info_row(vv, HeroScreen.tex("el_" + pred), EL_COLOR[pred].lightened(0.35), "HITS WEAKER", "%s enemies" % pred.capitalize(), "deals %d%% less damage" % pct2, "-%d%%" % pct2, -1)

	# buttons: gold only on Upgrade, and it is off until the cards are enough
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	box.add_child(btns)
	up_btn = null
	if not owned:
		btns.add_child(PopupKit.button("LOCKED", "dis", 28))
		return
	if maxed:
		up_btn = PopupKit.button("MAXED", "dis", 28, 84)
	else:
		var gcost := engine.tower_gold_cost(id)
		up_btn = PopupKit.cost_button("UPGRADE", gcost, _can_upgrade(id), engine.state.gold >= gcost)
		up_btn.pressed.connect(_do_upgrade)
	btns.add_child(up_btn)
	var eq: Button
	if engine.in_loadout(id):
		eq = PopupKit.button("UNEQUIP", "brown", 28, 84)
		eq.pressed.connect(_do_unequip)
	else:
		eq = PopupKit.button("EQUIP", "lime", 30, 84)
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
	if main.busy or _hold:
		return
	var id := selected_id
	var pop := detail_popup
	if not _can_upgrade(id):
		if pop != null and up_btn != null:
			pop.shake(up_btn)
			if count_pill != null and engine.tower_cards(id) < engine.tower_card_cost(id):
				pop.blink(count_pill)
		return
	var lvl := engine.tower_level(id)
	var coin_from := pop.center_of((up_btn.get_meta("coin") as Control))
	var card_from := count_pill.icon_center()
	var art_at := art_tile.get_global_rect().get_center()
	var gcost := engine.tower_gold_cost(id)
	var have := engine.tower_cards(id)
	var ev := engine.upgrade_tower(id)
	for e in ev:
		if e.type == "error":
			acted.emit(ev)
			return
	_hold = true
	pop.set_busy(true)
	acted.emit(ev)
	var k := 0.6 / maxf(1.0, float(main.anim_speed))
	var gold_to: Vector2 = main.top_bars[0].target_center("coin") if not main.top_bars.is_empty() else coin_from
	var tw := up_btn.create_tween()
	tw.tween_property(up_btn, "scale", Vector2(0.93, 0.93), 0.08 * k)
	tw.tween_property(up_btn, "scale", Vector2.ONE, 0.1 * k)
	up_btn.pivot_offset = up_btn.size * 0.5
	pop.fly(load("res://assets/ui/icon_coin.png"), coin_from, gold_to, 30.0, 5, 0.1 * k, 0.8 * k, 40.0, func(): _bump("coin"))
	pop.float_text("-%d" % gcost, gold_to + Vector2(0, 34), Color("ff6a5e"), 0.7 * k)
	pop.fly(PopupKit.CARD_TEX, card_from, art_at, 34.0, 3, 0.2 * k, 0.85 * k, -30.0)
	var drain := count_pill.create_tween()
	drain.tween_interval(0.25 * k)
	drain.tween_method(func(v: float):
		count_pill.have = int(round(v))
		count_pill.queue_redraw(), float(have), 0.0, 0.8 * k)
	await get_tree().create_timer(1.25 * k).timeout
	if not is_instance_valid(pop):
		_hold = false
		return
	level_sticker.set_level(lvl + 1, lvl + 1 >= engine.tower_max_level(id))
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


func _do_unequip() -> void:
	if main.busy:
		return
	var slot: int = engine.state.loadout.find(selected_id)
	detail_open = false
	acted.emit(engine.unequip_tower(slot))
	refresh()


# ------------------------------------------------------------------ drag and drop

var _drag_id := ""
var _drag_from := -1
var _ghost: TowerCard


## Picks a tower up: from a slot (drop it on another slot to swap, or off the slots to unequip) or from the list.
func _begin_drag(card: TowerCard) -> void:
	if main.busy or _drag_id != "" or card.info.is_empty() or card.info.get("empty", false):
		return
	_drag_id = String(card.info.id)
	_drag_from = slot_cards.find(card)
	detail_open = false
	swap_id = ""
	_ghost = TowerCard.new(Vector2(110, 150))
	_ghost.info = card.info.duplicate()
	_ghost.info["blue"] = false
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.size = Vector2(110, 150)
	_ghost.modulate = Color(1, 1, 1, 0.92)
	_ghost.scale = Vector2(1.12, 1.12)
	_ghost.pivot_offset = Vector2(55, 75)
	add_child(_ghost)
	_ghost.global_position = get_global_mouse_position() - Vector2(55, 75)
	refresh()


func _input(ev: InputEvent) -> void:
	if _drag_id == "":
		return
	if ev is InputEventMouseMotion:
		_ghost.global_position = ev.global_position - Vector2(55, 75)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		get_viewport().set_input_as_handled()
		_drop(ev.global_position)


func _drop(pos: Vector2) -> void:
	var id := _drag_id
	var from := _drag_from
	_drag_id = ""
	_drag_from = -1
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var target := -1
	for i in slot_cards.size():
		if (slot_cards[i] as Control).get_global_rect().has_point(pos):
			target = i
	if target >= 0:
		acted.emit(engine.equip_tower(id, target))
	elif from >= 0:
		acted.emit(engine.unequip_tower(from))
	refresh()


func _do_equip() -> void:
	if main.busy:
		return
	swap_id = selected_id
	detail_open = false
	refresh()
