class_name GiftKit
extends RefCounted
## Shared pieces of the gift screens: the tickets (same look as the boost tickets), the parcel, and the views the
## screens are built from.

const PAPER := Color("f3ecd2")
const INK := Color("0e0e12")
const GLYPH_OF := {"parcel": "gift", "cut": "gold", "thanks": "hero"}


## The friends as the screens show them, for a parcel that is worth `prize` now.
static func friend_views(e: GameEngine, prize: int) -> Array:
	var out := []
	for f in Gifts.g(e).friends:
		var held := Gifts.blocked(e, str(f.id))
		out.append({"id": f.id, "name": f.name, "color": f.color, "level": int(f.level), "blocked": held,
			"value": Gifts.passed_value(e, prize, f),
			"note": "Holds a parcel from you" if held else "Level %d pair" % int(f.level)})
	return out


## What one inbox item looks like on its ticket and on its own screen.
static func item_view(e: GameEngine, it: Dictionary) -> Dictionary:
	var c := Gifts.cfg(e)
	var kind := str(it.kind)
	var v := {"id": int(it.id), "kind": kind, "from": str(it.from), "color": str(it.color), "left": int(it.left)}
	match kind:
		"parcel":
			var prize := int(it.prize)
			var passes := int(it.passes)
			v["title"] = "PARCEL FROM " + str(it.from)
			v["text"] = "Tap to open"
			v["prize"] = prize
			v["passes"] = passes
			v["can_pass"] = passes < int(c.maxPasses)
			v["chain"] = it.chain
			var lad := [prize]
			var x := prize
			for i in int(c.maxPasses) - passes:
				x = int(round(float(x) * (1.0 + float(c.growth))))
				lad.append(x)
			v["ladder"] = lad
		"cut":
			v["title"] = "%s KEPT YOUR PARCEL" % str(it.from)
			v["text"] = "You passed it on. It finished at %d." % int(it.prize)
			v["amount"] = int(it.amount)
		_:
			v["title"] = "THANKS FROM " + str(it.from)
			v["text"] = "A thank-you for your parcel."
			v["amount"] = int(it.amount)
	return v


static func is_tap(ev: InputEvent) -> bool:
	return (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventScreenTouch and ev.pressed)


static func ticket_style(selected: bool) -> StyleBoxFlat:
	var sb := PopupKit.box(PAPER, 20, 4, 5)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	if selected:
		sb.border_color = PopupKit.YEL
		sb.set_border_width_all(8)
	return sb


## A gig ticket: a paint splat with a symbol (or a letter), a tear line, a name, a line of text and small pills.
## `pills` is a list of [text, fill colour, text colour].
static func ticket(col: Color, glyph: String, seed_: int, title: String, text: String, pills: Array, selected := false,
		letter := "", height := 140.0, on_tap := Callable()) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0, height)
	p.clip_contents = true
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", ticket_style(selected))
	if on_tap.is_valid():
		p.gui_input.connect(func(ev):
			if is_tap(ev):
				on_tap.call())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	var stub := BoostPopup.Stub.new()
	stub.setup("blob" if letter != "" else glyph, col, seed_, 130.0)
	h.add_child(stub)
	if letter != "":
		var l := Label.new()
		l.text = letter
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.outline_label(l, 56)
		stub.add_child(l)
	h.add_child(BoostPopup.Cut.new())
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	h.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(v)
	var nm := PopupKit.label(title, 28)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(nm)
	if text != "":
		v.add_child(PopupKit.wrap(PopupKit.label(text, 18, PopupKit.MUTED)))
	if not pills.is_empty():
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(row)
		for pl in pills:
			PopupKit.pill(row, str(pl[0]), pl[1], pl[2])
		for c in row.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## The row of prizes a parcel can grow through; `cur` is the one it is worth now.
static func ladder_row(values: Array, cur: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in values.size():
		var pc := PanelContainer.new()
		var fill := Color("3b3b44")
		var fc := Color("9a9aa4")
		if i < cur:
			fill = PopupKit.LIME
			fc = INK
		elif i == cur:
			fill = PopupKit.YEL
			fc = INK
		pc.add_theme_stylebox_override("panel", PopupKit.box(fill, 10, 4, 4 if i == cur else 0))
		pc.add_child(PopupKit.label(str(values[i]), 28 if i == cur else 24, fc))
		row.add_child(pc)
	return row


## The wrapped parcel with a prize label on it (or a "?" while it is sealed).
class ParcelBox extends Control:
	var _text := ""

	func setup(text: String) -> ParcelBox:
		_text = text
		custom_minimum_size = Vector2(0, 250)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip := PanelContainer.new()
		chip.set_anchors_preset(Control.PRESET_CENTER)
		chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
		chip.grow_vertical = Control.GROW_DIRECTION_BOTH
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", PopupKit.box(PAPER, 12, 5, 0))
		chip.add_child(PopupKit.label(text, 46))
		chip.rotation_degrees = -3.0
		chip.resized.connect(func(): chip.pivot_offset = chip.size / 2.0)
		add_child(chip)
		return self

	func _ell(c: Vector2, rx: float, ry: float, fill: Color) -> void:
		var pts := PackedVector2Array()
		for i in 24:
			var a := float(i) / 24.0 * TAU
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, INK, 5.0, true)

	func _draw() -> void:
		var c := size / 2.0
		draw_set_transform(c, deg_to_rad(-3.0), Vector2.ONE)
		var w := 260.0
		var h := 190.0
		var r := Rect2(-w / 2.0, -h / 2.0 + 14.0, w, h)
		draw_rect(Rect2(r.position + Vector2(8, 8), r.size), INK)
		draw_rect(r, PopupKit.BROWN)
		draw_rect(Rect2(-18, r.position.y, 36, h), PopupKit.PINK)
		draw_rect(Rect2(r.position.x, r.position.y + h / 2.0 - 18.0, w, 36), PopupKit.PINK)
		draw_line(Vector2(-18, r.position.y), Vector2(-18, r.end.y), INK, 5.0)
		draw_line(Vector2(18, r.position.y), Vector2(18, r.end.y), INK, 5.0)
		draw_line(Vector2(r.position.x, r.position.y + h / 2.0 - 18.0), Vector2(r.end.x, r.position.y + h / 2.0 - 18.0), INK, 5.0)
		draw_line(Vector2(r.position.x, r.position.y + h / 2.0 + 18.0), Vector2(r.end.x, r.position.y + h / 2.0 + 18.0), INK, 5.0)
		draw_rect(r, INK, false, 6.0)
		_ell(Vector2(-26, r.position.y - 16.0), 28, 20, PopupKit.PINK)
		_ell(Vector2(26, r.position.y - 16.0), 28, 20, PopupKit.PINK)
		_ell(Vector2(0, r.position.y - 6.0), 14, 12, PopupKit.PINK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
