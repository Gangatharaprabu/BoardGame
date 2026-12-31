class_name BoostGame
extends MiniGame
## Corner 10: pick 1 of 3 boosts. Also owns the strip of chips under the status pills that shows the boosts that are on.

var strip: HFlowContainer


func handles() -> Array:
	return ["boost_offer", "boost_expired"]


func play(e: Dictionary) -> void:
	if str(e.type) == "boost_expired":
		main._say("Boost ended: %s." % e.name)
		refresh()
		return
	var picked := 0
	if not skip_popups():
		var pop := BoostPopup.new().setup(e.cards)
		main.ui_root.add_child(pop)
		picked = await pop.chosen
		pop.queue_free()
	var res := Boosts.pick(main.engine, picked)
	if res[0].type == "error":
		return
	var info: Dictionary = res[0]
	var col := BoostPopup.color_of(str(info.category), str(info.get("element", "")))
	main.vfx.float_text(main.hero.position + Vector3(0, 2.4, 0), str(info.name).to_upper(), col, 52)
	main._say("Boost: %s. %s" % [info.name, info.text])
	if int(info.get("gold", 0)) > 0:
		main._gold_add(int(info.gold))
		main._reward_popup(main.hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % int(info.gold), Color("ffd400"), 0.8)
	for x in res.slice(1):
		if x.type == "hazard_expired":
			main._remove_hazard(x.tile)
		elif x.type == "scroll_spawned":
			main._sync_scroll(true)
	main.refresh()
	await main._wait(0.5)


## The chips start to the right of the gift button, which sits under the hero portrait (hence the 116 px gap).
func build_hud(top: Control, _root: Control) -> void:
	strip = HFlowContainer.new()
	strip.add_theme_constant_override("h_separation", 6)
	strip.add_theme_constant_override("v_separation", 4)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(116, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	row.add_child(strip)
	top.add_child(row)


## One chip per boost that is on, with the rolls or uses it has left.
func refresh() -> void:
	if strip == null:
		return
	for c in strip.get_children():
		c.queue_free()
	for a in Boosts.active(main.engine):
		var col := BoostPopup.color_of(str(a.category), str(a.get("element", "")))
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := PopupKit.box(col, 9, 3, 2)
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		chip.add_theme_stylebox_override("panel", sb)
		chip.add_child(PopupKit.label("%s  %s" % [str(a.name).to_upper(), Boosts.chip_text(a)], 17))
		strip.add_child(chip)
