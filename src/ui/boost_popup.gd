class_name BoostPopup
extends Control
## The corner mini game: three gig tickets, tap one to mark it, then take it.
## Each ticket has a paint splat and a drawn symbol on its stub (the splat colour is the boost's category),
## the name and text on the right, and a pill row with the category, how long it lasts and its rarity.

signal chosen(index: int)

const COLORS := {"element": "ffffff", "role": "c28cff", "gold": "ffc83a", "defence": "ff2d95", "hero": "b6ff2e",
	"boss": "8a4dff", "luck": "19d3c5", "minion": "ff4a3d", "curse": "ff4a3d"}
const PAPER := Color("f3ecd2")
const INK := Color("0e0e12")

var _tickets: Array = []
var _selected := -1
var _take: Button
var _names: Array = []


const ELEMENT_COLORS := {"fire": "ff7a1a", "water": "2b9bff", "air": "19d3c5", "shock": "ffd400"}


## Element boosts wear their element's colour (one colour per element); the rest wear their category colour.
static func color_of(category: String, element := "") -> Color:
	if element != "" and ELEMENT_COLORS.has(element):
		return Color(str(ELEMENT_COLORS[element]))
	return Color(str(COLORS.get(category, "ffffff")))


func setup(cards: Array) -> BoostPopup:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = PopupKit.font_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(500, 0)
	col.add_theme_constant_override("separation", 6)
	cc.add_child(col)

	var title := PanelContainer.new()
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := PopupKit.box(PopupKit.PINK, 6, 4, 4)
	tb.content_margin_left = 26
	tb.content_margin_right = 26
	tb.content_margin_top = 0
	tb.content_margin_bottom = 4
	title.add_theme_stylebox_override("panel", tb)
	var tl := Label.new()
	tl.text = "PICK ONE"
	UiKit.outline_label(tl, 46)
	title.add_child(tl)
	col.add_child(tilted(title, -2.0, 74))
	var sub := PopupKit.label("Gig tickets. Tear one off.", 22, Color.WHITE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	for i in cards.size():
		var t := _ticket(cards[i], i)
		col.add_child(tilted(t, [-1.4, 1.1, -0.9][i % 3], 204, 6))
		_tickets.append(t)
		_names.append(str(cards[i].name))

	_take = PopupKit.button("PICK A TICKET", "dis", 34, 70)
	_take.disabled = true
	_take.pressed.connect(_confirm)
	col.add_child(_take)
	return self


## Containers reset rotation, so a tilted piece sits inside a plain box that holds its place.
static func tilted(piece: Control, degrees: float, height: float, margin := 0.0) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, height)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(piece)
	if margin > 0.0:
		piece.set_anchors_preset(Control.PRESET_FULL_RECT)
		piece.offset_left = margin
		piece.offset_right = -margin
		piece.offset_top = margin
		piece.offset_bottom = -margin
	else:
		piece.set_anchors_preset(Control.PRESET_CENTER)
		piece.grow_horizontal = Control.GROW_DIRECTION_BOTH
		piece.grow_vertical = Control.GROW_DIRECTION_BOTH
	piece.resized.connect(func(): piece.pivot_offset = piece.size / 2.0)
	piece.rotation_degrees = degrees
	return box


func _style(selected: bool) -> StyleBoxFlat:
	var sb := PopupKit.box(PAPER, 20, 4, 5)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	if selected:
		sb.border_color = PopupKit.YEL
		sb.set_border_width_all(8)
	return sb


func _ticket(card: Dictionary, index: int) -> PanelContainer:
	var col := color_of(str(card.category), str(card.get("element", "")))
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0, 190)
	p.clip_contents = true
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _style(false))
	p.gui_input.connect(func(ev):
		var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
			or (ev is InputEventScreenTouch and ev.pressed)
		if tap:
			_select(index, true))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	var stub := Stub.new()
	stub.setup(str(card.category) if str(card.get("element", "")) == "" else "el_" + str(card.element), col, index + int(str(card.name).length()))
	h.add_child(stub)
	var cut := Cut.new()
	h.add_child(cut)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	h.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(v)
	var nm := PopupKit.label(str(card.name).to_upper(), 32)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(nm)
	v.add_child(PopupKit.wrap(PopupKit.label(str(card.text), 19, PopupKit.MUTED)))
	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 6)
	pills.add_theme_constant_override("v_separation", 4)
	pills.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(pills)
	PopupKit.pill(pills, str(card.category_name).to_upper(), col)
	PopupKit.pill(pills, str(card.duration), INK, Color.WHITE)
	if str(card.rarity) != "common":
		PopupKit.pill(pills, str(card.rarity).to_upper(), PopupKit.LIME if str(card.rarity) == "rare" else PopupKit.PINK)
	for c in pills.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A first tap marks the ticket; a second tap on it (or the big button) takes it.
func _select(index: int, tap := false) -> void:
	if tap and index == _selected:
		_confirm()
		return
	_selected = index
	for i in _tickets.size():
		(_tickets[i] as PanelContainer).add_theme_stylebox_override("panel", _style(i == index))
	_take.disabled = false
	_take.text = "TAKE  " + _names[index].to_upper()
	PopupKit.style_button(_take, "lime", 30)


func _confirm() -> void:
	if _selected >= 0:
		var i := _selected
		_selected = -1
		chosen.emit(i)


## The dashed tear line between the stub and the text.
class Cut extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(6, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := 22.0
		while y < size.y - 22.0:
			draw_line(Vector2(3, y), Vector2(3, minf(y + 9.0, size.y - 22.0)), INK, 3.0)
			y += 16.0
		# the two bites out of the ticket where it tears
		for yy in [0.0, size.y]:
			draw_circle(Vector2(3, yy), 17.0, Color("1a1b20"))
			draw_arc(Vector2(3, yy), 17.0, 0.0, TAU, 24, INK, 4.0)


## The splat and the symbol of one category.
class Stub extends Control:
	var category := ""
	var paint := Color.WHITE
	var seed_ := 0
	var _radii := PackedFloat32Array()

	func setup(cat: String, col: Color, s: int, width := 150.0) -> void:
		category = cat
		paint = col
		seed_ = s
		custom_minimum_size = Vector2(width, 0)
		mouse_filter = Control.MOUSE_FILTER_PASS
		var r := RandomNumberGenerator.new()
		r.seed = s * 7919 + 13
		var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
		_radii.resize(48)
		for i in 48:
			var a := float(i) / 48.0 * TAU
			_radii[i] = 1.0 + 0.10 * sin(3.0 * a + ph[0]) + 0.07 * sin(5.0 * a + ph[1]) + 0.04 * sin(7.0 * a + ph[2])

	func _draw() -> void:
		var c := size / 2.0
		var rad := minf(size.x, size.y) * 0.44
		var pts := PackedVector2Array()
		for i in 48:
			var a := float(i) / 48.0 * TAU
			pts.append(c + Vector2(cos(a), sin(a)) * rad * _radii[i])
		draw_colored_polygon(pts, paint)
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, INK, 4.0, true)
		# a few paint drops
		for k in 3:
			var a2 := seed_ * 1.7 + k * 2.1
			var dp := c + Vector2(cos(a2), sin(a2)) * rad * 1.12
			draw_circle(dp, 6.0 - k, paint)
			draw_arc(dp, 6.0 - k, 0.0, TAU, 12, INK, 2.5)
		_glyph(c, rad * 0.66)

	func _out(poly: PackedVector2Array, fill := Color.WHITE) -> void:
		draw_colored_polygon(poly, fill)
		var l := poly.duplicate()
		l.append(poly[0])
		draw_polyline(l, INK, 4.0, true)

	func _glyph(c: Vector2, r: float) -> void:
		match category:
			"gold", "card", "scroll", "dust":
				var tex: Texture2D = load("res://assets/ui/icon_%s.png" % {"gold": "coin", "card": "card", "scroll": "scroll", "dust": "sundust"}[category])
				draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
			"blob":  # the splat alone: a letter is laid on top of it
				pass
			"gift":  # a little wrapped box
				var bx := Rect2(c + Vector2(-r * 0.85, -r * 0.35), Vector2(r * 1.7, r * 1.2))
				draw_rect(bx, Color("c98a4b"))
				draw_rect(bx, INK, false, 4.0)
				draw_rect(Rect2(c.x - r * 0.17, bx.position.y, r * 0.34, bx.size.y), Color("ff2e93"))
				draw_rect(Rect2(bx.position.x, c.y + r * 0.1, bx.size.x, r * 0.3), Color("ff2e93"))
				draw_circle(c + Vector2(-r * 0.25, -r * 0.55), r * 0.28, Color("ff2e93"))
				draw_circle(c + Vector2(r * 0.25, -r * 0.55), r * 0.28, Color("ff2e93"))
				draw_arc(c + Vector2(-r * 0.25, -r * 0.55), r * 0.28, 0.0, TAU, 16, INK, 3.0)
				draw_arc(c + Vector2(r * 0.25, -r * 0.55), r * 0.28, 0.0, TAU, 16, INK, 3.0)
			"wrench":
				draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.5, -r * 0.5), INK, 16.0)
				draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.5, -r * 0.5), Color.WHITE, 8.0)
				draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.42, INK)
				draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.3, Color.WHITE)
				draw_circle(c + Vector2(r * 0.7, -r * 0.7), r * 0.16, paint)
			"skull":
				draw_circle(c + Vector2(0, -r * 0.1), r * 0.75, INK)
				draw_circle(c + Vector2(0, -r * 0.1), r * 0.62, Color.WHITE)
				_out(PackedVector2Array([c + Vector2(-r * 0.35, r * 0.4), c + Vector2(r * 0.35, r * 0.4), c + Vector2(r * 0.3, r * 0.85), c + Vector2(-r * 0.3, r * 0.85)]))
				draw_circle(c + Vector2(-r * 0.27, -r * 0.1), r * 0.2, INK)
				draw_circle(c + Vector2(r * 0.27, -r * 0.1), r * 0.2, INK)
			"lock":
				draw_arc(c + Vector2(0, -r * 0.2), r * 0.45, PI, TAU, 16, INK, 10.0)
				_out(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.2), c + Vector2(r * 0.7, -r * 0.2), c + Vector2(r * 0.7, r * 0.85), c + Vector2(-r * 0.7, r * 0.85)]))
				draw_circle(c + Vector2(0, r * 0.35), r * 0.14, INK)
			"ice":
				for k in 3:
					var a4 := float(k) / 3.0 * PI
					draw_line(c - Vector2(cos(a4), sin(a4)) * r, c + Vector2(cos(a4), sin(a4)) * r, INK, 12.0)
				for k in 3:
					var a5 := float(k) / 3.0 * PI
					draw_line(c - Vector2(cos(a5), sin(a5)) * r * 0.92, c + Vector2(cos(a5), sin(a5)) * r * 0.92, Color.WHITE, 5.0)
			"el_fire":  # a flame
				_out(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r * 0.45, -r * 0.3), c + Vector2(r * 0.8, r * 0.25), c + Vector2(r * 0.5, r * 0.85),
					c + Vector2(0, r * 1.0), c + Vector2(-r * 0.5, r * 0.85), c + Vector2(-r * 0.8, r * 0.25), c + Vector2(-r * 0.4, -r * 0.1), c + Vector2(-r * 0.2, -r * 0.5)]))
			"el_air":  # three gusts
				for k in 3:
					var yy := c.y + (k - 1) * r * 0.6
					draw_line(Vector2(c.x - r * 0.9, yy), Vector2(c.x + r * (0.7 - 0.2 * k), yy), INK, 12.0)
					draw_line(Vector2(c.x - r * 0.9, yy), Vector2(c.x + r * (0.7 - 0.2 * k), yy), Color.WHITE, 5.0)
			"el_shock":  # a bolt
				_out(PackedVector2Array([c + Vector2(r * 0.2, -r * 1.1), c + Vector2(-r * 0.7, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
					c + Vector2(-r * 0.25, r * 1.1), c + Vector2(r * 0.7, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]))
			"el_water", "element":  # a drop
				var cc := c + Vector2(0, r * 0.25)
				var d := PackedVector2Array([c + Vector2(0, -r * 1.1)])
				for i in 25:
					var a := lerpf(-PI / 2.0 + 0.75, 1.5 * PI - 0.75, float(i) / 24.0)
					d.append(cc + Vector2(cos(a), sin(a)) * r * 0.72)
				_out(d)
			"role":  # a crosshair
				draw_circle(c, r * 0.72, Color.WHITE)
				draw_arc(c, r * 0.72, 0.0, TAU, 28, INK, 4.0)
				draw_circle(c, r * 0.22, INK)
				for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					draw_line(c + dv * r * 0.5, c + dv * r * 1.05, INK, 4.0)
			"defence":  # a shield
				_out(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.8, 0),
					c + Vector2(r * 0.4, r * 0.6), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.4, r * 0.6), c + Vector2(-r * 0.8, 0)]))
			"hero":  # a heart
				var hp := PackedVector2Array()
				for i in 32:
					var t := float(i) / 32.0 * TAU
					hp.append(c + Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * r * 0.058 + Vector2(0, -r * 0.05))
				_out(hp, Color.WHITE)
			"boss":  # a spiked burst
				var sp := PackedVector2Array()
				for i in 16:
					var a3 := float(i) / 16.0 * TAU - PI / 2.0
					sp.append(c + Vector2(cos(a3), sin(a3)) * r * (1.15 if i % 2 == 0 else 0.55))
				_out(sp)
			"luck":  # a die
				var sq := PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.8, r * 0.8), c + Vector2(-r * 0.8, r * 0.8)])
				_out(sq)
				for o in [Vector2(-0.4, -0.4), Vector2(0, 0), Vector2(0.4, 0.4)]:
					draw_circle(c + o * r * 1.0, r * 0.14, INK)
			_:  # a warning sign for minions
				_out(PackedVector2Array([c + Vector2(0, -r * 1.0), c + Vector2(r * 1.0, r * 0.8), c + Vector2(-r * 1.0, r * 0.8)]))
				draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.25), INK, 5.0)
				draw_circle(c + Vector2(0, r * 0.5), 3.5, INK)
