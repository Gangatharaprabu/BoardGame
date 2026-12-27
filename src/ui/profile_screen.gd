class_name ProfileScreen
extends Control
## The Player screen (opened by tapping the profile picture or level bar): name (tap the pencil to change it),
## level and XP, the hero bonus the level gives, and the level path: a tree with the gift and bonus of every level.

const MAX_SHOWN := 12

## One level's spot on the path: the line running down the screen and a dot (a diamond when a region opens).
class Rail extends Control:
	var state := "next"   # done, cur, next
	var diamond := false
	var number := 1
	var first := false
	var last := false

	func _init() -> void:
		custom_minimum_size = Vector2(62, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x := 31.0
		var top := 0.0 if not first else 34.0
		var bot := size.y if not last else 34.0
		var done_col := PopupKit.LIME
		var col := done_col if state == "done" else Color("555555")
		draw_line(Vector2(x, top), Vector2(x, bot), col, 6.0)
		if state == "cur":
			draw_line(Vector2(x, top), Vector2(x, 34.0), done_col, 6.0)
		var c := Vector2(x, 34.0)
		var r := 26.0 if state == "cur" else 20.0
		var fill := PopupKit.LIME if state == "done" else (PopupKit.PINK if state == "cur" else Color("555555"))
		if state == "cur":
			draw_circle(c, r + 6.0, Color(PopupKit.PINK, 0.4))
		if diamond:
			var rr := r * 1.15
			var pts := PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr, 0), c + Vector2(0, rr), c + Vector2(-rr, 0)])
			draw_colored_polygon(pts, fill)
			var o := pts.duplicate()
			o.append(pts[0])
			draw_polyline(o, Color.BLACK, 4.0, true)
		else:
			draw_circle(c, r + 3.0, Color.BLACK)
			draw_circle(c, r, fill)
		if state == "done":
			draw_polyline(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-2, 8), c + Vector2(10, -8)]), Color.BLACK, 5.0, true)
		else:
			var f := ThemeDB.fallback_font
			var t := str(number)
			var fs := 26 if state == "cur" else 20
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if state == "cur" else Color("dddddd"))

var main: Node
var profile: PlayerProfile
var scroll: ScrollContainer
var page: VBoxContainer
var cur_card: Control
var tree: VBoxContainer
var _popup: PopupKit.Sticker


func setup(m: Node) -> void:
	main = m
	profile = m.profile
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -108
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/Nunito.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 800}
	var th := Theme.new()
	th.default_font = fv
	theme = th
	var sky := ColorRect.new()
	sky.color = Color("2e3331")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 13
	col.offset_right = -13
	col.offset_top = 12
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var bar := TopBar.new()
	col.add_child(bar)
	main.top_bars.append(bar)
	bar.set_profile(main.profile)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	col.add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	scroll.add_child(page)
	visible = false


## Builds the whole screen again from the profile (after a name change, XP, a level up).
func rebuild(focus_current := false) -> void:
	if main == null:
		return
	var keep := scroll.scroll_vertical
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	_ribbon("PLAYER", Color("ff2d95"), 27)
	_header()
	_level_card()
	_bonus_card()
	_ribbon("LEVEL PATH", Color("2f5fb8"), 25)
	var sub := PopupKit.label("Each level: a gift and +%d%% attack and life" % int(round(float(profile.rules.bonusPerLevel) * 100.0)), 15, Color("e8e2c8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(sub)
	tree = VBoxContainer.new()
	tree.add_theme_constant_override("separation", 0)
	page.add_child(tree)
	for lv in range(1, MAX_SHOWN + 1):
		_node(lv)
	_pass_through(page)
	await get_tree().process_frame
	await get_tree().process_frame
	if focus_current and cur_card != null and is_instance_valid(cur_card):
		scroll.scroll_vertical = maxi(0, int(cur_card.get_global_rect().position.y - page.get_global_rect().position.y) - 160)
	else:
		scroll.scroll_vertical = keep


func _pass_through(n: Node) -> void:
	for c in n.get_children():
		if c is Control and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not (c is Button):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_through(c)


func _ribbon(text: String, col: Color, fs: int) -> void:
	var ban := PanelContainer.new()
	ban.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bs := PopupKit.box(col, 6, 4, 4)
	bs.content_margin_top = 1
	bs.content_margin_bottom = 3
	ban.add_theme_stylebox_override("panel", bs)
	var t := Label.new()
	t.text = text
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.outline_label(t, fs)
	ban.add_child(t)
	page.add_child(ban)


func _panel(fill: Color, border := Color.BLACK) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := PopupKit.box(fill, 16, 4, 4)
	sb.border_color = border
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	page.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func _header() -> void:
	var v := _panel(Color("e8dfc3"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var av := PanelContainer.new()
	var asb := PopupKit.box(PopupKit.YEL, 18, 4, 0)
	asb.content_margin_left = 4
	asb.content_margin_right = 4
	asb.content_margin_top = 4
	asb.content_margin_bottom = 4
	av.add_theme_stylebox_override("panel", asb)
	var tr := TextureRect.new()
	tr.texture = load("res://assets/ui/avatar_hero.png")
	tr.custom_minimum_size = Vector2(92, 92)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av.add_child(tr)
	h.add_child(av)
	var r := VBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_theme_constant_override("separation", 2)
	h.add_child(r)
	r.add_child(PopupKit.label("YOUR NAME", 13, Color("6b5f3a")))
	var nb := PanelContainer.new()
	var nsb := PopupKit.box(Color.WHITE, 12, 4, 0)
	nsb.content_margin_left = 12
	nsb.content_margin_right = 6
	nb.add_theme_stylebox_override("panel", nsb)
	r.add_child(nb)
	var nh := HBoxContainer.new()
	nb.add_child(nh)
	var nm := PopupKit.label(profile.player_name, 28)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nh.add_child(nm)
	var pen := Button.new()
	pen.text = "EDIT"
	pen.custom_minimum_size = Vector2(76, 44)
	PopupKit.style_button(pen, "yel", 19)
	pen.pressed.connect(edit_name)
	nh.add_child(pen)


func _level_card() -> void:
	var v := _panel(Color.WHITE)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := PopupKit.label("LEVEL %d" % profile.level, 32)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(PopupKit.label("Next: level %d" % (profile.level + 1), 16, Color("6b5f3a")))
	v.add_child(_xp_bar(40, 22))
	var laps := int(ceil(float(profile.xp_needed() - profile.xp) / float(main.world.rules.xpPerStart)))
	var hint := PopupKit.label("Pass Start to earn %d XP  -  %d lap%s to go" % [int(main.world.rules.xpPerStart), laps, "" if laps == 1 else "s"], 15, Color("6b5f3a"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)


func _xp_bar(h: int, fs: int) -> Control:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.max_value = profile.xp_needed()
	b.value = profile.xp
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := PopupKit.box(Color("2a2118"), 10, 3, 0)
	var fl := PopupKit.box(Color("19b4e8"), 8, 0, 0)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fl)
	var t := Label.new()
	t.text = "%d / %d XP" % [profile.xp, profile.xp_needed()]
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.outline_label(t, fs)
	b.add_child(t)
	return b


func _bonus_card() -> void:
	var v := _panel(Color("e4f6d0"), Color("2f8f4a"))
	var cap := PopupKit.label("YOUR HERO BONUS", 15, Color("1c7a3a"))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var pct := int(round(profile.bonus() * 100.0))
	for x in [["i_attack", "ATTACK"], ["i_life", "LIFE"]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", PopupKit.box(Color.WHITE, 12, 3, 0))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tile.add_child(tv)
		var ic := PopupKit.icon_rect(HeroScreen.tex(x[0]), 54)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tv.add_child(ic)
		var n := PopupKit.label("+%d%%" % pct, 34, PopupKit.GOOD)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(n)
		var c := PopupKit.label(x[1], 14, Color("555555"))
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(c)
		row.add_child(tile)
	var nxt := profile.reward_for(profile.level + 1)
	var nl := PopupKit.label("At level %d: +%d%% attack and life%s" % [profile.level + 1, int(round(profile.bonus(profile.level + 1) * 100.0)), (" and " + _gift_text(nxt)) if not nxt.is_empty() else ""], 15, Color("2d4a35"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nl)


func _gift_text(g: Dictionary) -> String:
	var parts := []
	if int(g.get("gold", 0)) > 0:
		parts.append("%s gold" % ShopScreen._n(int(g.gold)))
	if int(g.get("sundust", 0)) > 0:
		parts.append("%d spray" % int(g.sundust))
	if int(g.get("scrolls", 0)) > 0:
		parts.append("%d scrolls" % int(g.scrolls))
	var cards := 0
	for id in g.get("cards", {}):
		cards += int(g.cards[id])
	if cards > 0:
		parts.append("%d tower cards" % cards)
	return ", ".join(parts)


func _node(lv: int) -> void:
	var state := "done" if lv < profile.level else ("cur" if lv == profile.level else "next")
	var region := profile.region_at(lv)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.add_child(h)
	var rail := Rail.new()
	rail.state = state
	rail.diamond = region != ""
	rail.number = lv
	rail.first = lv == 1
	rail.last = lv == MAX_SHOWN
	h.add_child(rail)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := Color("d8e8c4") if state == "done" else (Color.WHITE if state == "cur" else Color("9a9684"))
	var sb := PopupKit.box(fill, 14, 4, 0)
	if state == "cur":
		sb.border_color = Color("ff2d95")
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var mg := MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mg.add_theme_constant_override("margin_top", 6)
	mg.add_theme_constant_override("margin_bottom", 6)
	mg.add_child(p)
	h.add_child(mg)
	if state == "cur":
		cur_card = h
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var l := PopupKit.label("LEVEL %d" % lv, 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	if region != "":
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", PopupKit.box(PopupKit.YEL, 8, 3, 0))
		tag.add_child(PopupKit.label("OPENS " + region.to_upper(), 13))
		top.add_child(tag)
	if state == "cur":
		var here := PanelContainer.new()
		here.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var hs := PopupKit.box(PopupKit.PINK, 6, 2, 0)
		hs.content_margin_top = 0
		hs.content_margin_bottom = 0
		here.add_theme_stylebox_override("panel", hs)
		here.add_child(PopupKit.label("YOU ARE HERE", 13, Color.WHITE))
		v.add_child(here)
		v.add_child(_xp_bar(28, 17))
	# the gift
	var gift: Dictionary = profile.reward_for(lv)
	if lv == 1:
		v.add_child(PopupKit.label("Where you start", 15, Color("6b5f3a")))
	elif not gift.is_empty():
		var gf := HFlowContainer.new()
		gf.add_theme_constant_override("h_separation", 8)
		v.add_child(gf)
		for k in [["gold", "coin"], ["sundust", "dust"], ["scrolls", "scroll"]]:
			if int(gift.get(k[0], 0)) > 0:
				gf.add_child(_gift_chip(k[1], "+" + ShopScreen._n(int(gift[k[0]]))))
		var cards := 0
		for id in gift.get("cards", {}):
			cards += int(gift.cards[id])
		if cards > 0:
			gf.add_child(_gift_chip("card", "+%d" % cards))
	# the stat bonus
	var st := HBoxContainer.new()
	st.add_theme_constant_override("separation", 8)
	v.add_child(st)
	var pct := int(round(profile.bonus(lv) * 100.0))
	for x in ["i_attack", "i_life"]:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", PopupKit.box(Color.WHITE if state != "next" else Color("c8c4b2"), 8, 2, 0))
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 3)
		chip.add_child(ch)
		ch.add_child(PopupKit.icon_rect(HeroScreen.tex(x), 24))
		ch.add_child(PopupKit.label("+%d%%" % pct, 17))
		st.add_child(chip)
	if lv > 1:
		var need := profile.xp_needed(lv - 1)
		var laps := int(ceil(float(need) / float(main.world.rules.xpPerStart)))
		v.add_child(PopupKit.label("%d XP from level %d  -  about %d laps" % [need, lv - 1, laps], 13, Color("6b5f3a")))


func _gift_chip(kind: String, text: String) -> Control:
	var pc := PanelContainer.new()
	var sb := PopupKit.box(Color("e4f6d0"), 10, 2, 0)
	sb.border_color = Color("2f8f4a")
	sb.content_margin_left = 6
	sb.content_margin_right = 10
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	pc.add_child(h)
	var ic: Control
	if kind == "card":
		ic = PopupKit.icon_rect(load("res://assets/ui/icon_card.png"), 34)
	else:
		ic = UiKit.Icon.new(kind, 34)
	h.add_child(ic)
	h.add_child(PopupKit.label(text, 21, PopupKit.GOOD))
	return pc


## The name box: type a new name and save.
func edit_name() -> void:
	if _popup != null and is_instance_valid(_popup):
		_popup.queue_free()
	var pop := PopupKit.Sticker.new("YOUR NAME")
	_popup = pop
	main.ui_root.add_child(pop)
	pop.closed.connect(pop.queue_free)
	var le := LineEdit.new()
	le.text = profile.player_name
	le.max_length = int(profile.rules.get("maxNameLength", 14))
	le.custom_minimum_size = Vector2(0, 64)
	le.add_theme_font_size_override("font_size", 30)
	le.add_theme_color_override("font_color", PopupKit.INK)
	le.add_theme_stylebox_override("normal", PopupKit.box(Color.WHITE, 12, 4, 0))
	le.add_theme_stylebox_override("focus", PopupKit.box(Color.WHITE, 12, 4, 0))
	pop.body.add_child(le)
	pop.body.add_child(PopupKit.label("Up to %d letters" % le.max_length, 15, Color("6b5f3a")))
	var save := PopupKit.button("SAVE", "lime", 30, 72)
	var do_save := func():
		if profile.set_name(le.text):
			pop.queue_free()
			rebuild()
		else:
			main.toast("Type a name first")
	save.pressed.connect(do_save)
	le.text_submitted.connect(func(_t): do_save.call())
	pop.body.add_child(save)
	var cancel := PopupKit.button("CANCEL", "white", 24, 60)
	cancel.pressed.connect(pop.queue_free)
	pop.body.add_child(cancel)
	le.grab_focus()
	le.select_all()
