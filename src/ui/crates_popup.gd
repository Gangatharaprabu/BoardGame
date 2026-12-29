class_name CratesPopup
extends Control
## The corner mini game "pick a crate": six wooden crates, tap one to crack it open. The main screen drives it:
## it listens for `action` (a crate index, or -1 for DONE), asks the rules to open the crate, then tells this popup to show it.

signal action(index: int)
signal closed

const ICON_CAT := {"coin": "gold", "card": "card", "heart": "hero", "scroll": "scroll", "dust": "dust", "wrench": "wrench",
	"skull": "skull", "minion": "minion", "lock": "lock", "ice": "ice", "fire": "el_fire", "drip": "el_water"}
const WOOD := Color("c98a4b")
const PAPER := Color("f3ecd2")
const INK := Color("0e0e12")

var _crates: Array = []
var _sub: Label
var _result: PanelContainer
var _result_name: Label
var _result_text: Label
var _done: Button
var _again: Button
var _close: Button
var _taps_on := true


func setup(count: int, again_cost: int) -> CratesPopup:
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
	col.add_theme_constant_override("separation", 8)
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
	tl.text = "PICK A CRATE"
	UiKit.outline_label(tl, 46)
	title.add_child(tl)
	col.add_child(BoostPopup.tilted(title, -2.0, 74))
	_sub = PopupKit.label("Four hold goodies. Two are trouble.", 22, Color.WHITE)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_sub)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	var tilts := [-3.0, 2.0, -2.0, 2.5, -1.5, 3.0]
	for i in count:
		var cv := Crate.new()
		cv.build(i)
		cv.gui_input.connect(func(ev):
			var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
				or (ev is InputEventScreenTouch and ev.pressed)
			if tap and _taps_on and not cv.opened:
				_taps_on = false
				action.emit(i))
		_crates.append(cv)
		var cell := BoostPopup.tilted(cv, tilts[i % 6], 156, 3)
		cell.custom_minimum_size = Vector2(156, 156)
		grid.add_child(cell)

	_result = PanelContainer.new()
	_result.custom_minimum_size = Vector2(0, 92)
	_result.add_theme_stylebox_override("panel", PopupKit.box(PAPER, 16, 4, 4))
	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 0)
	_result.add_child(rv)
	_result_name = PopupKit.label("", 30)
	_result_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_result_name)
	_result_text = PopupKit.wrap(PopupKit.label("", 20, PopupKit.MUTED))
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_result_text)
	_result.modulate.a = 0.0
	col.add_child(_result)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	_done = PopupKit.button("DONE", "yel", 28, 70)
	_done.pressed.connect(func():
		_buttons(false, false)
		action.emit(-1))
	row.add_child(_done)
	_again = PopupKit.button("PICK AGAIN  %d scroll" % again_cost, "lime", 24, 70)
	_again.pressed.connect(func():
		_buttons(false, false)
		_sub.text = "Tap another crate. It costs %d scroll." % again_cost
		_taps_on = true)
	row.add_child(_again)
	_close = PopupKit.button("BACK TO THE BOARD", "lime", 30, 70)
	_close.pressed.connect(func(): closed.emit())
	row.add_child(_close)
	_buttons(false, false)
	_close.visible = false
	return self


func _buttons(done: bool, again: bool) -> void:
	_done.visible = done
	_again.visible = again
	_again.disabled = false


## Shake the crate, crack it, show what was inside.
func open_crate(index: int, item: Dictionary) -> void:
	var cv: Crate = _crates[index]
	var base := cv.rotation_degrees
	var tw := create_tween()
	for a in [9.0, -9.0, 6.0, -6.0, 3.0, 0.0]:
		tw.tween_property(cv, "rotation_degrees", base + a, 0.05)
	await tw.finished
	cv.show_item(item, false, true)
	cv.pivot_offset = cv.size / 2.0
	var pop := create_tween()
	pop.tween_property(cv, "scale", Vector2(1.12, 1.12), 0.1)
	pop.tween_property(cv, "scale", Vector2.ONE, 0.12)
	await pop.finished
	var bad: bool = str(item.kind) == "bad"
	_result.add_theme_stylebox_override("panel", PopupKit.box(Color("ffb1a8") if bad else PAPER, 16, 4, 4))
	_result_name.text = ("TROUBLE! " if bad else "") + str(item.name).to_upper()
	_result_text.text = str(item.text)
	_result.modulate.a = 1.0
	_sub.text = "Boom." if bad else "Nice."


func enable_taps() -> void:
	_taps_on = true


## After a good crate: DONE, or pay a scroll for another one (if there is one and a scroll to pay with).
func ask_again(can_again: bool) -> void:
	_buttons(true, true)
	_again.disabled = not can_again
	_taps_on = false
	_sub.text = "Keep going, or take your prize and go?"


## Every crate shows what it held; the ones you did not open are greyed.
func reveal_rest(items: Array) -> void:
	for i in _crates.size():
		var cv: Crate = _crates[i]
		if not cv.opened:
			cv.show_item(items[i], true, false)
	_buttons(false, false)
	_taps_on = false
	_sub.text = "Greyed crates are what you missed."
	_close.visible = true


## One crate: a wooden box with a painted "?", or the thing it held.
class Crate extends PanelContainer:
	var opened := false
	var _face: Control

	func build(i: int) -> void:
		custom_minimum_size = Vector2(0, 0)
		_closed_look()

	func _style(fill: Color, outline := false) -> StyleBoxFlat:
		var sb := PopupKit.box(fill, 14, 5, 4)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		if outline:
			sb.border_color = PopupKit.YEL
			sb.set_border_width_all(8)
		return sb

	func _closed_look() -> void:
		add_theme_stylebox_override("panel", _style(WOOD))
		_clear()
		var planks := Planks.new()
		add_child(planks)
		_face = planks
		var q := Label.new()
		q.text = "?"
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UiKit.outline_label(q, 76)
		q.set_anchors_preset(Control.PRESET_FULL_RECT)
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		planks.add_child(q)

	func _clear() -> void:
		for c in get_children():
			c.queue_free()

	func show_item(item: Dictionary, dim: bool, took: bool) -> void:
		opened = true
		var bad: bool = str(item.kind) == "bad"
		add_theme_stylebox_override("panel", _style(Color("ffb1a8") if bad else PAPER, took))
		_clear()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var stub := BoostPopup.Stub.new()
		stub.setup(str(ICON_CAT.get(str(item.icon), "minion")), Color("ff4a3d") if bad else Color("b6ff2e"), str(item.name).length() + 3, 60.0)
		stub.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(stub)
		var nm := PopupKit.label(str(item.name).to_upper(), 15)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		v.add_child(nm)
		if dim:
			modulate = Color(0.62, 0.62, 0.62, 1.0)


## Wooden planks drawn on a crate: three boards and a cross strap.
class Planks extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h := size.y
		for k in [h / 3.0, h * 2.0 / 3.0]:
			draw_line(Vector2(4, k), Vector2(size.x - 4, k), INK, 4.0)
		draw_line(Vector2(6, 6), Vector2(size.x - 6, size.y - 6), Color("8a5a2b"), 7.0)
		draw_line(Vector2(size.x - 6, 6), Vector2(6, size.y - 6), Color("8a5a2b"), 7.0)
