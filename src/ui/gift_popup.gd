class_name GiftPopup
extends Control
## The frame the gift screens share: a dim backdrop, a pink tilted banner, a column of content, and the friend picker.

var _body: VBoxContainer


func _frame() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = PopupKit.font_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(500, 0)
	_body.add_theme_constant_override("separation", 8)
	cc.add_child(_body)


func _clear() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _banner(text: String, sub := "") -> void:
	var title := PanelContainer.new()
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := PopupKit.box(PopupKit.PINK, 6, 4, 4)
	tb.content_margin_left = 22
	tb.content_margin_right = 22
	tb.content_margin_top = 0
	tb.content_margin_bottom = 4
	title.add_theme_stylebox_override("panel", tb)
	var tl := Label.new()
	tl.text = text
	UiKit.outline_label(tl, 42)
	title.add_child(tl)
	_body.add_child(BoostPopup.tilted(title, -2.0, 70))
	if sub != "":
		var s := PopupKit.wrap(PopupKit.label(sub, 22, Color.WHITE))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(s)


func _note(text: String) -> void:
	var n := PopupKit.wrap(PopupKit.label(text, 20, Color.WHITE))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(n)


func _spacer(h: float) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(s)


func _button(text: String, kind: String, cb: Callable, font := 32, height := 70) -> Button:
	var b := PopupKit.button(text, kind, font, height)
	b.pressed.connect(cb)
	_body.add_child(b)
	return b


## Pick a friend: a first tap marks, the big button (or a second tap) sends.
func show_friends(banner: String, sub: String, friends: Array, on_send: Callable, on_back: Callable) -> void:
	_clear()
	_banner(banner, sub)
	var tickets: Array = []
	var chosen := [-1]
	var send: Button = PopupKit.button("PICK A FRIEND", "dis", 32, 70)
	send.disabled = true
	send.pressed.connect(func():
		if chosen[0] >= 0:
			on_send.call(str(friends[chosen[0]].id)))
	var tilts := [-1.6, 1.4, -1.0, 1.2]
	for i in friends.size():
		var f: Dictionary = friends[i]
		var pills := [[str(f.note).to_upper(), PopupKit.LIME if not bool(f.blocked) else PopupKit.GREY, GiftKit.INK]]
		if not bool(f.blocked):
			pills.append(["GETS %d" % int(f.value), GiftKit.INK, Color.WHITE])
		var t := GiftKit.ticket(Color(str(f.color)), "blob", i + 1, str(f.name), "", pills, false, str(f.name).substr(0, 1), 128.0)
		if bool(f.blocked):
			t.modulate = Color(1, 1, 1, 0.5)
		else:
			var idx := i
			t.gui_input.connect(func(ev):
				if not GiftKit.is_tap(ev):
					return
				if chosen[0] == idx:
					on_send.call(str(friends[idx].id))
					return
				chosen[0] = idx
				for k in tickets.size():
					(tickets[k] as PanelContainer).add_theme_stylebox_override("panel", GiftKit.ticket_style(k == idx))
				send.disabled = false
				send.text = "SEND TO " + str(friends[idx].name)
				PopupKit.style_button(send, "yel", 32))
		tickets.append(t)
		_body.add_child(BoostPopup.tilted(t, tilts[i % 4], 150, 5))
	_body.add_child(send)
	_button("BACK", "white", on_back, 26, 56)
