class_name GiftsGame
extends MiniGame
## Corner 5: pass the parcel. A parcel lands on you; keep the prize, or pass it to a friend who answers a few rolls later.
## Also owns the gift button under the hero portrait and the inbox it opens.

var icon: GiftIcon


func handles() -> Array:
	return ["gifts_offer", "gift_arrived", "gift_expired"]


func play(e: Dictionary) -> void:
	match str(e.type):
		"gift_arrived":
			icon.wiggle()
			main.vfx.float_text(main.hero.position + Vector3(0, 2.6, 0), "GIFT FROM " + str(e.from), Color("ff9acb"), 40)
		"gift_expired":
			main.vfx.float_text(main.hero.position + Vector3(0, 2.6, 0), "+%d GOLD" % int(e.gold), Color("ffd400"), 40)
		_:
			await _offer(e)


func _offer(e: Dictionary) -> void:
	var engine = main.engine
	if skip_popups():
		Gifts.keep(engine)
		main.refresh()
		return
	var offer := {"prize": int(e.prize), "ladder": e.ladder}
	var pop := ParcelPopup.new().setup(offer, GiftKit.friend_views(engine, int(e.prize)))
	main.ui_root.add_child(pop)
	var kept := 0
	var done := false
	while not done:
		var choice: String = await pop.decided
		if choice == "keep":
			var res := Gifts.keep(engine)
			kept = int(res[0].gold)
			pop.show_result("KEPT!", "It is yours.", "+%d gold" % kept, [])
			done = true
		else:
			var res2 := Gifts.pass_to(engine, choice)
			if res2[0].type == "error":
				continue
			var r: Dictionary = res2[0]
			pop.show_result("ON ITS WAY", "%s answers in a few rolls. If they keep it you earn a cut." % str(r.to), "?", ["YOU", str(r.to), "?"])
			done = true
	main.refresh()
	await pop.closed
	pop.queue_free()
	if kept > 0:
		main._reward_popup(main.hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % kept, Color("ffd400"), 0.8)
	await main._wait(0.3)


func _inbox_views() -> Array:
	return (main.engine.state.gifts.inbox as Array).map(func(it): return GiftKit.item_view(main.engine, it))


## The gift button: open the stack of everything friends sent. Only between rolls, on the board.
func open_inbox() -> void:
	var engine = main.engine
	if main._in_playback or main.panel != "board" or engine.state.status != "playing" or Gifts.active(engine):
		return
	var pop := InboxPopup.new().setup(_inbox_views(), func(prize): return GiftKit.friend_views(engine, int(prize)))
	main.ui_root.add_child(pop)
	pop.action.connect(func(kind: String, id: int, arg: String):
		var res: Array = []
		match kind:
			"collect":
				res = Gifts.collect(engine, id)
			"keep":
				res = Gifts.keep_item(engine, id)
			"pass":
				res = Gifts.pass_item(engine, id, arg)
		var msg := ""
		if not res.is_empty() and res[0].type == "gift_collected":
			msg = "+%d gold" % int(res[0].gold)
		elif not res.is_empty() and res[0].type == "parcel_sent":
			msg = "Sent to %s" % str(res[0].to)
		main.refresh()
		pop.rebuild(_inbox_views(), msg))
	await pop.closed
	pop.queue_free()
	main.refresh()


func build_hud(_top: Control, root: Control) -> void:
	icon = GiftIcon.new()
	icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	icon.offset_left = 13
	icon.offset_top = 180
	icon.offset_right = 109
	icon.offset_bottom = 276
	icon.pressed.connect(open_inbox)
	root.add_child(icon)


func refresh() -> void:
	if icon != null:
		icon.set_count(Gifts.inbox_count(main.engine))


func set_board_only(on_board: bool) -> void:
	if icon != null:
		icon.visible = on_board
