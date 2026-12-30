class_name PopupKit
extends RefCounted
## The one popup look for the whole game: a tan sticker panel floating in the middle of the screen, a tilted pink banner
## with the name, a round close sticker, white rows, and yellow / lime / white / brown buttons.
## Everything here is drawn from the same few colours so every popup matches the win popup.

const INK := Color("0e0e12")
const PINK := Color("ff2d95")
const RED := Color("ff4a3d")
const TAN := Color("d2ccb6")
const LIME := Color("b6ff2e")
const YEL := Color("ffd400")
const BROWN := Color("c98a4b")
const GREY := Color("9c9684")
const GREEN := Color("35d36a")
const BLUE := Color("2b9bff")
const NAVY := Color("1b2147")
const MUTED := Color("4a4636")
const BAD := Color("d02a20")
const GOOD := Color("1c9a4b")
const SCROLL_TEX := preload("res://assets/ui/icon_scroll.png")
const CARD_TEX := preload("res://assets/ui/icon_card.png")


## A flat sticker box: solid colour, black outline and a hard black shadow.
static func box(col: Color, radius := 12, width := 3, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = INK
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_color = Color("000000")
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(shadow, shadow)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## The game's popup font (Nunito, extra bold) as a theme, so a popup looks the same wherever it is added.
static var _font_theme: Theme


static func font_theme() -> Theme:
	if _font_theme == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Nunito.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 800}
		_font_theme = Theme.new()
		_font_theme.default_font = fv
	return _font_theme


static func label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A white row with a black edge; returns the HBox to fill.
static func row(parent: Control, fill := Color.WHITE) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, 12, 3, 0))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	return h


static func pill(parent: Control, text: String, bg: Color, fg := INK, icon: Texture2D = null) -> void:
	var p := PanelContainer.new()
	var sb := box(bg, 8, 2, 0)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	if icon != null:
		h.add_child(icon_rect(icon, 24))
	h.add_child(label(text, 19, fg))
	parent.add_child(p)


static func icon_rect(tex: Texture2D, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A small up or down triangle (up = good, down = bad), drawn so it does not depend on a font.
class Tri extends Control:
	var up := true
	var col := Color.WHITE

	func _init(u := true, c := Color.WHITE) -> void:
		up = u
		col = c
		custom_minimum_size = Vector2(14, 14)
		scale = Vector2(1.35, 1.35)
		pivot_offset = Vector2(7, 7)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(7, 1), Vector2(13, 12), Vector2(1, 12)]) if up else PackedVector2Array([Vector2(1, 2), Vector2(13, 2), Vector2(7, 13)])
		draw_colored_polygon(pts, col)
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, Color.BLACK, 2.0, true)


## A coloured meter with the next level's gain striped in green after the current fill. Fractions are 0..1.
class Meter extends Control:
	var frac := 0.0
	var gain := 0.0
	var color := Color("ff7a2b")

	func _init(f := 0.0, g := 0.0, c := Color("ff7a2b")) -> void:
		frac = clampf(f, 0.0, 1.0)
		gain = clampf(g, 0.0, 1.0 - frac)
		color = c
		custom_minimum_size = Vector2(0, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(0, 2, size.x, size.y - 4)
		draw_style_box(PopupKit.box(PopupKit.NAVY, 8, 3, 2), r)
		var inner := Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
		if frac > 0.0:
			var fs := StyleBoxFlat.new()
			fs.bg_color = color
			fs.set_corner_radius_all(5)
			draw_style_box(fs, Rect2(inner.position, Vector2(inner.size.x * frac, inner.size.y)))
		if gain > 0.0:
			var gx := inner.position.x + inner.size.x * frac
			var gw := inner.size.x * gain
			draw_rect(Rect2(gx, inner.position.y, gw, inner.size.y), Color("27a553"))
			var x := gx - inner.size.y
			while x < gx + gw:
				var a := Vector2(maxf(x, gx), inner.position.y + inner.size.y)
				var b := Vector2(minf(x + inner.size.y, gx + gw), inner.position.y + inner.size.y - (minf(x + inner.size.y, gx + gw) - maxf(x, gx)))
				draw_line(a, b, Color("35d36a"), 4.0)
				x += 10.0


## A square icon box in a fill colour (an element colour, or white for a plain stat).
static func icon_box(tex: Texture2D, fill: Color, size := 58.0) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", box(fill, 12, 3, 0))
	var c := CenterContainer.new()
	p.add_child(c)
	c.add_child(icon_rect(tex, size - 20.0))
	return p


## A labelled row: icon box, a small caps caption over a name and a short note, and the value on the right.
## `tri` = 1 for good (green up), -1 for bad (red down), 0 for none.
static func info_row(parent: Control, tex: Texture2D, fill: Color, caption: String, name: String, note: String, value: String, tri := 0, dim := false) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	if dim:
		h.modulate = Color(1, 1, 1, 0.6)
	parent.add_child(h)
	h.add_child(icon_box(tex, fill))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	v.add_child(label(caption, 15, MUTED))
	v.add_child(label(name, 24))
	if note != "":
		v.add_child(label(note, 16, MUTED))
	if tri != 0:
		h.add_child(Tri.new(tri > 0, GOOD.lightened(0.15) if tri > 0 else Color("ff5a4e")))
	if value != "":
		h.add_child(label(value, 30, GOOD if tri >= 0 else BAD))


## One stat as a picture: icon box, a caption over a meter, the number and the gain or change beside it.
static func meter_row(parent: Control, icon: Texture2D, value: String, frac: float, gain_frac: float, color: Color, note := "", note_color := GOOD, caption := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	parent.add_child(h)
	h.add_child(icon_box(icon, Color.WHITE))
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 0)
	h.add_child(mv)
	if caption != "":
		mv.add_child(label(caption, 15, MUTED))
	mv.add_child(Meter.new(frac, gain_frac, color))
	var v := label(value, 32)
	v.custom_minimum_size = Vector2(64, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	var n := label(note, 21, note_color)
	n.custom_minimum_size = Vector2(52, 0)
	h.add_child(n)


## A rounded chip: an icon, an optional up/down triangle, and a short value ("+50%").
static func chip(parent: Control, icon: Texture2D, text: String, fill := Color.WHITE, tri := 0) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := box(fill, 10, 3, 0)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 5)
	p.add_child(h)
	if icon != null:
		h.add_child(icon_rect(icon, 42))
	if tri != 0:
		h.add_child(Tri.new(tri > 0, GOOD.lightened(0.15) if tri > 0 else Color("ff5a4e")))
	h.add_child(label(text, 27))
	parent.add_child(p)
	return p


## A small white tile: a title, then a big value and an optional coloured note.
static func stat_tile(parent: Control, title: String, value: String, note := "", note_color := GOOD, coin := false) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", box(Color.WHITE, 10, 3, 0))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(label(title, 14, MUTED))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	if coin:
		h.add_child(UiKit.Icon.new("coin", 24))
	h.add_child(label(value, 24))
	if note != "":
		var n := label(note, 15, note_color)
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(n)


## kind: "yel" (spend), "lime" (main safe action), "white" (secondary), "brown" (undo), "dis" (blocked).
static func style_button(b: Button, kind: String, font := 24) -> void:
	var col := YEL
	match kind:
		"lime":
			col = LIME
		"white":
			col = Color.WHITE
		"brown":
			col = BROWN
		"dis":
			col = GREY
		"cyan":
			col = Color("7fe3ff")
		"pink":
			col = Color("ff9acb")
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", box(col, 12, 4, 4))
	b.add_theme_stylebox_override("hover", box(col.lightened(0.08), 12, 4, 4))
	b.add_theme_stylebox_override("pressed", box(col.darkened(0.12), 12, 4, 0))
	b.add_theme_stylebox_override("disabled", box(col, 12, 4, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fc := Color("555555") if kind == "dis" else INK
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, fc)
	b.add_theme_font_size_override("font_size", font)


static func button(text: String, kind: String, font := 30, height := 76) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_button(b, kind, font)
	return b


## A compact upgrade button: a small word on top and the gold price big underneath (a coin and the number, no word "gold").
## Returns the button; `price_box` metadata holds the coin row so a flight can start from it.
static func cost_button(title: String, gold: int, enabled: bool, afford_gold := true) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_button(b, "yel" if enabled else "dis")
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := label(title, 19, INK if enabled else Color("555555"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	var coin := UiKit.Icon.new("coin", 38)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(coin)
	h.add_child(label(str(gold), 38, INK if (afford_gold or not enabled) else BAD))
	b.set_meta("coin", coin)
	return b


## The card / scroll count: an icon on the left of a dark pill with "have/need" written inside it.
## It fills blue while short and turns green when there is enough. `maxed` shows a gold MAX pill with no icon.
class CountPill extends Control:
	var have := 0
	var need := 1
	var icon := "arrow"  # "arrow" for cards, "scroll" for scrolls
	var maxed := false

	func _init(h := 0, n := 1, i := "arrow", m := false) -> void:
		have = h
		need = maxi(1, n)
		icon = i
		maxed = m
		custom_minimum_size = Vector2(0, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func enough() -> bool:
		return have >= need

	func icon_center() -> Vector2:
		return global_position + Vector2(32, size.y * 0.5)

	func _draw() -> void:
		var full := enough() and not maxed
		var col := PopupKit.YEL if maxed else (PopupKit.GREEN if full else PopupKit.BLUE)
		var x0 := 0.0 if maxed else 40.0
		var rect := Rect2(x0, 8, size.x - x0, size.y - 16)
		var bg := PopupKit.box(PopupKit.NAVY, 10, 3, 2)
		draw_style_box(bg, rect)
		var frac := 1.0 if maxed else clampf(float(have) / float(need), 0.0, 1.0)
		if frac > 0.0:
			var inner := Rect2(rect.position + Vector2(3, 3), Vector2((rect.size.x - 6) * frac, rect.size.y - 6))
			var fs := StyleBoxFlat.new()
			fs.bg_color = col
			fs.set_corner_radius_all(7)
			draw_style_box(fs, inner)
		var font := get_theme_font("font", "Label")
		var text := "MAX" if maxed else "%d/%d" % [have, need]
		var fsz := 34
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var p := Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + rect.size.y * 0.5 + fsz * 0.34)
		font.draw_string_outline(get_canvas_item(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 6, Color(0, 0, 0))
		font.draw_string(get_canvas_item(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)
		if maxed:
			return
		if icon == "scroll":
			var sz := Vector2(84, 64)
			draw_texture_rect(PopupKit.SCROLL_TEX, Rect2(Vector2(-8, (size.y - sz.y) * 0.5), sz), false)
		else:
			draw_set_transform(Vector2(20, size.y * 0.5), 0.0, Vector2(1.4, 1.4))
			var c := Vector2.ZERO
			var pts := PackedVector2Array([c + Vector2(0, -19), c + Vector2(18, 0), c + Vector2(7, 0), c + Vector2(7, 17), c + Vector2(-7, 17), c + Vector2(-7, 0), c + Vector2(-18, 0)])
			var shadow := PackedVector2Array()
			for pt in pts:
				shadow.append(pt + Vector2(0, 2))
			draw_colored_polygon(shadow, Color.BLACK)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_colored_polygon(pts, PopupKit.GREEN if full else PopupKit.BLUE)
			draw_polyline(outline, Color.BLACK, 3.0, true)


## "LEVEL" over a big number on a pink sticker; gold when the item is at its top level.
class LevelSticker extends Control:
	var level := 1
	var maxed := false
	var unknown := false

	func _init(l := 1, m := false, u := false) -> void:
		level = l
		maxed = m
		unknown = u
		custom_minimum_size = Vector2(120, 88)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_level(l: int, m := false) -> void:
		level = l
		maxed = m
		queue_redraw()

	func _draw() -> void:
		var col := Color("777777") if unknown else (PopupKit.YEL if maxed else PopupKit.PINK)
		draw_style_box(PopupKit.box(col, 10, 3, 3), Rect2(Vector2.ZERO, size - Vector2(3, 3)))
		var font := get_theme_font("font", "Label")
		var k := size.y / 62.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		var w := (size.x - 3) / k
		var s1 := "LEVEL"
		var sz1 := 13
		var w1 := font.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1).x
		var p1 := Vector2((w - w1) * 0.5, 17)
		font.draw_string_outline(get_canvas_item(), p1, s1, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1, 4, Color.BLACK)
		font.draw_string(get_canvas_item(), p1, s1, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1, Color.WHITE)
		var s2 := "-" if unknown else str(level)
		var sz2 := 36
		var w2 := font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2).x
		var p2 := Vector2((w - w2) * 0.5, 52)
		font.draw_string_outline(get_canvas_item(), p2, s2, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2, 8, Color.BLACK)
		font.draw_string(get_canvas_item(), p2, s2, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2, Color.WHITE)


## The popup itself: a dim over the screen, a centred panel, the tilted banner and the close sticker.
class Sticker extends Control:
	signal closed

	var panel: PanelContainer
	var body: VBoxContainer
	var banner: PanelContainer
	var banner_label: Label
	var close_btn: Button
	var dim: ColorRect
	var _busy := false  # an animation is playing: ignore taps on the dim

	func _init(title: String, banner_color := PopupKit.PINK, closable := true, width := 520.0) -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		theme = PopupKit.font_theme()
		dim = ColorRect.new()
		dim.color = Color(0, 0, 0, 0.7)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.gui_input.connect(func(ev):
			if closable and not _busy and ev is InputEventMouseButton and ev.pressed:
				closed.emit())
		add_child(dim)
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)
		panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(width, 0)
		var sb := PopupKit.box(PopupKit.TAN, 18, 5, 6)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 46
		sb.content_margin_bottom = 14
		panel.add_theme_stylebox_override("panel", sb)
		cc.add_child(panel)
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 12)
		panel.add_child(body)
		banner = PanelContainer.new()
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := PopupKit.box(banner_color, 6, 4, 3)
		bs.content_margin_left = 16
		bs.content_margin_right = 16
		bs.content_margin_top = 2
		bs.content_margin_bottom = 4
		banner.add_theme_stylebox_override("panel", bs)
		banner_label = Label.new()
		banner_label.text = title.to_upper()
		UiKit.outline_label(banner_label, 38 if title.length() <= 12 else (32 if title.length() <= 16 else 27))
		banner.add_child(banner_label)
		add_child(banner)
		close_btn = Button.new()
		close_btn.text = "X"
		close_btn.focus_mode = Control.FOCUS_NONE
		close_btn.custom_minimum_size = Vector2(58, 58)
		close_btn.add_theme_font_size_override("font_size", 30)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			close_btn.add_theme_color_override(c, PopupKit.INK)
		close_btn.add_theme_stylebox_override("normal", PopupKit.box(Color.WHITE, 29, 4, 2))
		close_btn.add_theme_stylebox_override("hover", PopupKit.box(Color("f0f0f0"), 29, 4, 2))
		close_btn.add_theme_stylebox_override("pressed", PopupKit.box(Color("d8d8d8"), 29, 4, 0))
		close_btn.pressed.connect(func():
			if not _busy:
				closed.emit())
		close_btn.visible = closable
		add_child(close_btn)
		panel.resized.connect(_place)
		panel.item_rect_changed.connect(_place)
		_place.call_deferred()

	func _place() -> void:
		if not is_inside_tree() or panel == null:
			return
		var pr := panel.get_global_rect()
		var bsz := banner.get_combined_minimum_size()
		banner.size = bsz
		banner.pivot_offset = bsz * 0.5
		banner.rotation = deg_to_rad(-2.5)
		banner.global_position = Vector2(pr.position.x - 8, pr.position.y - bsz.y * 0.55)
		close_btn.size = close_btn.custom_minimum_size
		close_btn.global_position = Vector2(pr.end.x - 30, pr.position.y - 22)

	func set_busy(b: bool) -> void:
		_busy = b

	func center_of(c: Control) -> Vector2:
		return c.get_global_rect().get_center()

	## A short shake, for a button that cannot be used yet.
	func shake(c: Control) -> void:
		var x0 := c.position.x
		var tw := c.create_tween()
		for dx in [-7.0, 7.0, -4.0, 4.0, 0.0]:
			tw.tween_property(c, "position:x", x0 + dx, 0.045)

	## Flash a control's colour once (the card or scroll pill when it is the thing that is missing).
	func blink(c: Control, col := Color(1.6, 0.5, 0.5)) -> void:
		var tw := c.create_tween()
		tw.tween_property(c, "modulate", col, 0.12)
		tw.tween_property(c, "modulate", Color.WHITE, 0.12)
		tw.tween_property(c, "modulate", col, 0.12)
		tw.tween_property(c, "modulate", Color.WHITE, 0.2)

	## Small pictures that fly in an arc from one screen position to another and vanish on arrival.
	func fly(tex: Texture2D, from: Vector2, to: Vector2, size: float, count: int, delay: float, dur: float, spin := 40.0, on_arrive := Callable()) -> void:
		for i in count:
			var s := TextureRect.new()
			s.texture = tex
			s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			s.custom_minimum_size = Vector2(size, size)
			s.size = Vector2(size, size)
			s.pivot_offset = Vector2(size, size) * 0.5
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.modulate.a = 0.0
			add_child(s)
			var mid := (from + to) * 0.5 + Vector2(randf_range(-28.0, 28.0), -50.0 - absf(to.y - from.y) * 0.1)
			var tw := create_tween()
			tw.tween_interval(delay + i * dur * 0.14)
			tw.tween_callback(func(): s.modulate.a = 1.0)
			tw.tween_method(func(t: float):
				var a := from.lerp(mid, t)
				var b := mid.lerp(to, t)
				s.global_position = a.lerp(b, t) - s.pivot_offset
				s.scale = Vector2.ONE * (0.6 + 0.55 * sin(PI * minf(t * 1.4, 1.0)) - 0.15 * t)
				s.rotation = deg_to_rad(spin * t), 0.0, 1.0, dur)
			tw.tween_callback(func():
				if on_arrive.is_valid():
					on_arrive.call()
				s.queue_free())

	## Big outlined text that pops, floats up and fades.
	func float_text(text: String, at: Vector2, color := Color.WHITE, delay := 0.0, size := 26) -> void:
		var l := Label.new()
		l.text = text
		UiKit.outline_label(l, size, color)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.modulate.a = 0.0
		add_child(l)
		l.size = l.get_combined_minimum_size()
		l.pivot_offset = l.size * 0.5
		l.global_position = at - l.size * 0.5
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(l, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(l, "scale", Vector2(1.25, 1.25), 0.12)
		tw.tween_property(l, "scale", Vector2.ONE, 0.1)
		tw.tween_property(l, "global_position:y", l.global_position.y - 46.0, 0.6)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.3)
		tw.tween_callback(l.queue_free)

	## Paint blobs that burst out of a point.
	func burst(at: Vector2, delay := 0.0, n := 14) -> void:
		var cols := [PopupKit.PINK, PopupKit.YEL, Color("19d3ff"), PopupKit.LIME]
		for i in n:
			var d := randf_range(7.0, 16.0)
			var b := Panel.new()
			var sb := PopupKit.box(cols[i % 4], int(d / 2.0), 2, 0)
			sb.set_content_margin_all(0)
			b.add_theme_stylebox_override("panel", sb)
			b.size = Vector2(d, d)
			b.pivot_offset = Vector2(d, d) * 0.5
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.modulate.a = 0.0
			add_child(b)
			b.global_position = at - Vector2(d, d) * 0.5
			var ang := float(i) / float(n) * TAU + randf() * 0.4
			var dist := randf_range(54.0, 96.0)
			var end := at - Vector2(d, d) * 0.5 + Vector2(cos(ang), sin(ang)) * dist
			var tw := create_tween()
			tw.tween_interval(delay)
			tw.tween_callback(func(): b.modulate.a = 1.0)
			tw.tween_property(b, "global_position", end, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(b, "scale", Vector2(1.2, 1.2), 0.3)
			tw.tween_property(b, "global_position:y", end.y + 14.0, 0.25)
			tw.parallel().tween_property(b, "modulate:a", 0.0, 0.25)
			tw.tween_callback(b.queue_free)

	## A strong punch on a control: it swells and settles.
	func punch(c: Control, scale_to := 1.5, secs := 0.45) -> void:
		c.pivot_offset = c.size * 0.5
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector2.ONE * scale_to, secs * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, secs * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
