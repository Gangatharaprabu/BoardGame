class_name CornerArt
extends Control
## The sticker printed on a mini game corner tile: a tilted coloured slab with a thick outline and a hard shadow, the
## picture on it and a name strip. Drawn once into a 256 px picture that lies flat on the tile.

const INK := Color("0e0e12")
const PINK := Color("ff2e93")
const WOOD := Color("c98a4b")
const LIGHT := Color("e3a862")
const CREAM := Color("f3ecd2")

var kind := "boost"


static func colour_of(k: String) -> Color:
	return {"boost": Color("ffd400"), "crate": Color("ff9a3c"), "gift": Color("ff2e93")}[k]


static func word_of(k: String) -> String:
	return {"boost": "PICK 1", "crate": "CRATE", "gift": "GIFT"}[k]


func _init(k := "boost") -> void:
	kind = k
	custom_minimum_size = Vector2(256, 256)
	size = Vector2(256, 256)


func _r(x: float, y: float, w: float, h: float, fill: Color, line := 2.4) -> void:
	draw_rect(Rect2(x, y, w, h), fill)
	if line > 0.0:
		draw_rect(Rect2(x, y, w, h), INK, false, line)


func _text(s: String, pos: Vector2, px: int, col: Color, outline := 0) -> void:
	var f := ThemeDB.fallback_font
	var at := pos - Vector2(100, 0)   # centred on pos.x inside a 200 wide box
	if outline > 0:
		draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, 200.0, px, outline, INK)
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, 200.0, px, col)


func _draw() -> void:
	var col := colour_of(kind)
	draw_set_transform(Vector2(128, 128), deg_to_rad(-4.0), Vector2.ONE)
	draw_style_box(PopupKit.box(col, 30, 9, 10), Rect2(-108, -100, 216, 200))
	draw_set_transform(Vector2(128, 128 - 16), deg_to_rad(-4.0), Vector2.ONE * 3.0)
	match kind:
		"crate":
			_crate()
		"gift":
			_gift()
		_:
			_cards()
	draw_set_transform(Vector2(128, 128), deg_to_rad(-4.0), Vector2.ONE)
	draw_rect(Rect2(-76, 54, 152, 34), INK)
	_text(word_of(kind), Vector2(0, 78), 34, col)


func _cards() -> void:
	for t in [[-9.0, -20.0, Color("19d3c5")], [9.0, 20.0, Color("ff2e93")], [0.0, 0.0, Color("ffd400")]]:
		draw_set_transform(Vector2(128 + t[0] * 3.0, 128 - 16 + 2.0 * 3.0), deg_to_rad(-4.0 + t[1]), Vector2.ONE * 3.0)
		_r(-8.5, -14, 17, 26, CREAM, 2.0)
		_r(-6, -11.5, 12, 21, t[2], 1.3)
		_text("?", Vector2(0, 5), 14, INK)


func _crate() -> void:
	_r(-15, -15, 30, 30, WOOD, 2.4)
	for y in [-5.0, 5.0]:
		draw_line(Vector2(-15, y), Vector2(15, y), Color("7a4a1c"), 1.6)
	_r(-15, -15, 30, 6, LIGHT, 2.0)
	for sx in [-1, 1]:
		draw_rect(Rect2(sx * 12 - 2.5, -15, 5, 30), INK)
	_text("?", Vector2(0, 9), 24, Color("fff6dc"), 6)


func _gift() -> void:
	_r(-14, -4, 28, 19, WOOD, 2.4)
	_r(-16, -10, 32, 8, LIGHT, 2.4)
	_r(-3.5, -10, 7, 25, PINK, 1.8)
	for sx in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 20:
			var a := float(i) / 20.0 * TAU
			pts.append(Vector2(sx * 6.5, -15) + Vector2(cos(a) * 6.5, sin(a) * 4.3).rotated(deg_to_rad(sx * 25.0)))
		draw_colored_polygon(pts, PINK)
		pts.append(pts[0])
		draw_polyline(pts, INK, 2.0)
	draw_circle(Vector2(0, -12), 3.2, PINK)
	draw_arc(Vector2(0, -12), 3.2, 0.0, TAU, 12, INK, 1.8)
