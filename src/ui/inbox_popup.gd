class_name InboxPopup
extends GiftPopup
## The gift inbox: a stack of tickets, oldest first. Tap one to mark it, tap again (or the button) to open it.
## A parcel opens into keep-or-pass-on; a cut or a thank-you is collected with one tap.
## It only reports what the player chose (`action`); the main screen does the rules and calls rebuild.

signal action(kind: String, id: int, arg: String)
signal closed

var _items: Array = []
var _friends_of: Callable   # prize -> friend views
var _selected := 0
var _message := ""


func setup(items: Array, friends_of: Callable) -> InboxPopup:
	_items = items
	_friends_of = friends_of
	_frame()
	_stack_view()
	return self


## Called after the rules ran: show the new stack (and a line about what just happened).
func rebuild(items: Array, message := "") -> void:
	_items = items
	_message = message
	_selected = clampi(_selected, 0, maxi(0, _items.size() - 1))
	_stack_view()


func _pill_color(kind: String) -> Color:
	return {"parcel": PopupKit.BROWN, "cut": PopupKit.LIME, "thanks": Color("ff9acb")}.get(kind, Color.WHITE)


func _stack_view() -> void:
	_clear()
	if _items.is_empty():
		_banner("ALL COLLECTED", _message)
		_spacer(30)
		var q := PopupKit.wrap(PopupKit.label("Nothing waiting. Gifts wait here for a while, then are collected for you. Land on the gift corner, or send a parcel, to keep your friends sending.", 22, Color("dddddd")))
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(q)
		_spacer(20)
		_button("CLOSE", "lime", func(): closed.emit())
		return
	_banner("GIFTS", _message if _message != "" else "%d waiting  ·  oldest first" % _items.size())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, mini(_items.size(), 4) * 152 + 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	var tickets: Array = []
	var label_for := func(it: Dictionary) -> String:
		return "OPEN PARCEL FROM %s" % it.from if it.kind == "parcel" else "COLLECT  +%d gold" % int(it.amount)
	var go: Button = PopupKit.button(label_for.call(_items[_selected]), "yel", 32, 70)
	go.pressed.connect(func(): _open(_selected))
	for i in _items.size():
		var it: Dictionary = _items[i]
		var kind := str(it.kind)
		var pills := [[("OPEN ME" if kind == "parcel" else "+%d GOLD" % int(it.amount)), _pill_color(kind), GiftKit.INK],
			["%d ROLLS LEFT" % int(it.left), GiftKit.INK, Color.WHITE]]
		var idx := i
		var t := GiftKit.ticket(Color(str(it.color)) if kind != "parcel" else PopupKit.BROWN, GiftKit.GLYPH_OF[kind], i + 3,
			str(it.title), str(it.text), pills, i == _selected, "", 140.0, func():
				if _selected == idx:
					_open(idx)
					return
				_selected = idx
				for k in tickets.size():
					(tickets[k] as PanelContainer).add_theme_stylebox_override("panel", GiftKit.ticket_style(k == idx))
				go.text = label_for.call(_items[idx]))
		tickets.append(t)
		list.add_child(BoostPopup.tilted(t, [-1.6, 1.3, -1.0, 1.5][i % 4], 152, 6))
	_body.add_child(go)
	_button("CLOSE", "lime", func(): closed.emit(), 28, 60)


func _open(idx: int) -> void:
	var it: Dictionary = _items[idx]
	_selected = idx
	if str(it.kind) != "parcel":
		action.emit("collect", int(it.id), "")
		return
	_parcel_view(it)


func _parcel_view(it: Dictionary) -> void:
	_clear()
	var chain: Array = it.chain
	_banner(str(it.title), "Passed along by: " + ", ".join(PackedStringArray(chain)))
	_body.add_child(GiftKit.ParcelBox.new().setup("+%d gold" % int(it.prize)))
	_body.add_child(GiftKit.ladder_row(it.ladder, 0))
	if bool(it.can_pass):
		var next := int(it.ladder[1])
		_note("Keep it, or pass it on for about %d." % next)
	else:
		_note("Last stop. It cannot be passed on, so it is yours.")
	_spacer(6)
	_button("KEEP IT   +%d gold" % int(it.prize), "yel", func(): action.emit("keep", int(it.id), ""))
	if bool(it.can_pass):
		_button("PASS IT ON", "pink", func(): _friend_view(it))
	_button("BACK", "white", _stack_view, 26, 56)


func _friend_view(it: Dictionary) -> void:
	show_friends("PASS TO WHO?", "It grows as it goes.", _friends_of.call(int(it.prize)),
		func(fid): action.emit("pass", int(it.id), str(fid)), func(): _parcel_view(it))
