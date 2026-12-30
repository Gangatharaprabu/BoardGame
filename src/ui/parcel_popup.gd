class_name ParcelPopup
extends GiftPopup
## The third corner mini game: pass the parcel. A parcel with a prize lands on you; keep it, or pass it to a friend.
## Emits `decided` with "keep" or a friend's id; the main screen does the rules and then calls show_result.

signal decided(choice: String)
signal closed

var _offer: Dictionary
var _friends: Array


func setup(offer: Dictionary, friends: Array) -> ParcelPopup:
	_offer = offer
	_friends = friends
	_frame()
	_offer_view()
	return self


func _offer_view() -> void:
	_clear()
	_banner("PASS THE PARCEL", "You landed on the gift corner.")
	var prize := int(_offer.prize)
	_body.add_child(GiftKit.ParcelBox.new().setup("+%d gold" % prize))
	_body.add_child(GiftKit.ladder_row(_offer.ladder, 0))
	_note("Each pass is worth more. Up to 3 passes.")
	_spacer(6)
	_button("KEEP IT   +%d gold" % prize, "yel", func(): decided.emit("keep"))
	_button("PASS IT ON", "pink", _friend_view)


func _friend_view() -> void:
	show_friends("PASS TO WHO?", "They get more than you give up.", _friends,
		func(id): decided.emit(id), _offer_view)


## The last screen: what happened, and the way back to the board.
func show_result(title: String, sub: String, parcel_text: String, chain: Array) -> void:
	_clear()
	_banner(title, sub)
	_body.add_child(GiftKit.ParcelBox.new().setup(parcel_text))
	if not chain.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		for i in chain.size():
			if i > 0:
				row.add_child(PopupKit.label(">", 34, Color.WHITE))
			PopupKit.pill(row, str(chain[i]), PopupKit.YEL if i == 0 else PopupKit.LIME, GiftKit.INK)
		_body.add_child(row)
	_spacer(10)
	_button("BACK TO THE BOARD", "lime", func(): closed.emit())
