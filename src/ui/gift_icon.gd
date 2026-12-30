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


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 3.0
	draw_circle(c + Vector2(4, 4), r, INK)
	draw_circle(c, r, Color("f3ecd2"))
	draw_arc(c, r, 0.0, TAU, 32, INK, 5.0)
	var bx := Rect2(c + Vector2(-r * 0.52, -r * 0.05), Vector2(r * 1.04, r * 0.72))
	draw_rect(bx, Color("c98a4b"))
	draw_rect(Rect2(c.x - 5, bx.position.y, 10, bx.size.y), Color("ff2e93"))
	draw_rect(Rect2(bx.position.x, bx.position.y + bx.size.y / 2.0 - 5.0, bx.size.x, 10), Color("ff2e93"))
	draw_rect(bx, INK, false, 3.0)
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * 9.0, -r * 0.18), 9.0, Color("ff2e93"))
		draw_arc(c + Vector2(sx * 9.0, -r * 0.18), 9.0, 0.0, TAU, 12, INK, 2.5)
	if count > 0:
		var bp := Vector2(size.x - 2.0, 4.0)
		draw_circle(bp, 17.0, Color("ff4a3d"))
		draw_arc(bp, 17.0, 0.0, TAU, 20, INK, 4.0)
		_badge.position = bp - Vector2(17, 17)
		_badge.size = Vector2(34, 34)
		_badge.visible = true
