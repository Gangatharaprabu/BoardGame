class_name GiftIcon
extends Control
## The gift button on the board: a round sticker with a wrapped box and a red count. It wiggles when a gift arrives.

signal pressed

const INK := Color("0e0e12")
var count := 0
var _badge: Label


func _init() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_badge = Label.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.outline_label(_badge, 22)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.size = Vector2(34, 34)
	_badge.position = Vector2(48, -12)
	add_child(_badge)
	resized.connect(func(): pivot_offset = size / 2.0)
	gui_input.connect(func(ev):
		if GiftKit.is_tap(ev):
			pressed.emit())


func set_count(n: int) -> void:
	count = n
	_badge.visible = false
	modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.7)
	_badge.text = str(n)
	queue_redraw()


func wiggle() -> void:
	var tw := create_tween()
	for a in [-10.0, 10.0, -7.0, 7.0, 0.0]:
		tw.tween_property(self, "rotation_degrees", a, 0.08)


func _poly(pts: PackedVector2Array, fill: Color, width := 4.0) -> void:
	draw_colored_polygon(pts, fill)
	var l := pts.duplicate()
	l.append(pts[0])
	draw_polyline(l, INK, width, true)


func _loop(center: Vector2, rx: float, ry: float, deg: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := float(i) / 20.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(deg_to_rad(deg)))
	_poly(pts, fill)


## A lime sticker tile, tilted, with a hard shadow, and a wrapped parcel on it.
func _draw() -> void:
	var side := minf(size.x, size.y) - 14.0
	draw_set_transform(size / 2.0, deg_to_rad(-5.0), Vector2.ONE)
	draw_style_box(PopupKit.box(Color("b6ff2e"), 18, 5, 5), Rect2(Vector2(-side / 2.0, -side / 2.0), Vector2(side, side)))
	var u := side / 100.0 * 1.06
	var wood := Color("c98a4b")
	var lid_col := Color("e3a862")
	var pink := Color("ff2e93")
	# the box
	var body := Rect2(Vector2(-30, 4) * u, Vector2(60, 32) * u)
	draw_rect(body, wood)
	draw_rect(Rect2(Vector2(18, 4) * u, Vector2(12, 32) * u), Color("a8682e"))   # the shaded side
	for d in [Vector2(-21, 14), Vector2(-12, 27), Vector2(10, 16), Vector2(21, 28)]:
		draw_circle(d * u, 2.6 * u, Color("fff1c9"))
	draw_rect(body, INK, false, 4.0)
	# the lid hangs over the edge
	var lid := Rect2(Vector2(-36, -12) * u, Vector2(72, 18) * u)
	draw_rect(lid, lid_col)
	draw_line(Vector2(-31, -7) * u, Vector2(-14, -7) * u, Color("fff1c9"), 3.0)   # a shine
	draw_rect(lid, INK, false, 4.0)
	# the ribbon across both
	draw_rect(Rect2(Vector2(-7, -12) * u, Vector2(14, 48) * u), pink)
	draw_line(Vector2(-7, -12) * u, Vector2(-7, 36) * u, INK, 3.5)
	draw_line(Vector2(7, -12) * u, Vector2(7, 36) * u, INK, 3.5)
	# the bow: two tails, two loops, a knot
	_poly(PackedVector2Array([Vector2(-1, -14) * u, Vector2(-15, 6) * u, Vector2(-8, 8) * u, Vector2(1, -8) * u]), pink, 3.5)
	_poly(PackedVector2Array([Vector2(1, -14) * u, Vector2(15, 6) * u, Vector2(8, 8) * u, Vector2(-1, -8) * u]), pink, 3.5)
	_loop(Vector2(-13, -22) * u, 13 * u, 8 * u, -25.0, pink)
	_loop(Vector2(13, -22) * u, 13 * u, 8 * u, 25.0, pink)
	draw_circle(Vector2(0, -16) * u, 6.5 * u, pink)
	draw_arc(Vector2(0, -16) * u, 6.5 * u, 0.0, TAU, 16, INK, 3.5)
	# a little sparkle
	var sp := Vector2(-30, -32) * u
	_poly(PackedVector2Array([sp + Vector2(0, -11) * u, sp + Vector2(3, -3) * u, sp + Vector2(11, 0) * u, sp + Vector2(3, 3) * u,
		sp + Vector2(0, 11) * u, sp + Vector2(-3, 3) * u, sp + Vector2(-11, 0) * u, sp + Vector2(-3, -3) * u]), Color("ffd400"), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if count > 0:
		var bp := Vector2(size.x - 8.0, 10.0)
		draw_circle(bp, 17.0, Color("ff4a3d"))
		draw_arc(bp, 17.0, 0.0, TAU, 20, INK, 4.0)
		_badge.position = bp - Vector2(17, 17)
		_badge.size = Vector2(34, 34)
		_badge.visible = true
