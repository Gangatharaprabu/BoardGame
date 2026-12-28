class_name ProfileScreen
extends Control
## The Player screen (opened by tapping the profile picture or level bar): name (tap the pencil to change it),
## level and XP, the hero bonus the level gives, and the level path: a tree with the gift and bonus of every level.

const MAX_SHOWN := 12
const FIRST_SHOWN := 2

## The road: one row of the level path. Draws the yellow dashed road down the middle and the level sticker on it.
class RoadBg extends Control:
	var state := "next"   # col (collected), claim (gift waiting), next (locked)
	var cur := false
	var number := 2
	var first := false
	var last := false
	var pulse := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if state == "claim":
			pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
			queue_redraw()

	func _draw() -> void:
		var x := size.x * 0.5
		var top := 40.0 if first else 0.0
		var bot := 52.0 if last else size.y
		draw_rect(Rect2(x - 9, top, 18, bot - top), Color.BLACK)
		var y := top + 3.0
		while y < bot - 3.0:
			draw_rect(Rect2(x - 5, y, 10, minf(18.0, bot - 3.0 - y)), Color("ffd400"))
			y += 26.0
		var c := Vector2(x, 52.0)
		var fill := Color("6b6f78")
		match state:
			"col":
				fill = PopupKit.LIME
			"claim":
				fill = Color("ffd400").lerp(Color("fff08a"), pulse)
		if cur:
			fill = PopupKit.PINK
			draw_circle(c, 52.0, Color(PopupKit.PINK, 0.35))
		draw_set_transform(c, -0.09, Vector2.ONE)
		var sb := PopupKit.box(fill, 18, 5, 0)
		draw_style_box(sb, Rect2(Vector2(-40, -40), Vector2(80, 80)))
		if state == "col" and not cur:
			draw_polyline(PackedVector2Array([Vector2(-14, 0), Vector2(-4, 11), Vector2(15, -12)]), Color.BLACK, 8.0, true)
		else:
			var f := ThemeDB.fallback_font
			var t := str(number)
			var fs := 44
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			f.draw_string_outline(self, Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color.BLACK)
			draw_string(f, Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

var main: Node
var profile: PlayerProfile
var scroll: ScrollContainer
var page: VBoxContainer
var cur_card: Control
var tree: VBoxContainer
var bar: TopBar
var _busy := false
var _popup: PopupKit.Sticker


func setup(m: Node) -> void:
	main = m
	profile = m.profile
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -108
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = PopupKit.font_theme()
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
	bar = TopBar.new()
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
	page.add_theme_constant_override("separation", 18)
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
	_id_card()
	_ribbon("LEVEL PATH", Color("2f5fb8"), 25)
	var sub := PopupKit.label("Each level: a gift to collect and +%d%% attack and life" % int(round(float(profile.rules.bonusPerLevel) * 100.0)), 18, Color("e8e2c8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(sub)
	tree = VBoxContainer.new()
	tree.add_theme_constant_override("separation", 0)
	page.add_child(tree)
	for lv in range(FIRST_SHOWN, MAX_SHOWN + 1):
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
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", sb)
	page.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	return v


## The Player ID card: name, level, XP, the two hero bonuses and the next reward, in one sticker card.
func _id_card() -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cs := PopupKit.box(Color("1d1e26"), 22, 5, 6)
	cs.content_margin_left = 0
	cs.content_margin_right = 0
	cs.content_margin_top = 0
	cs.content_margin_bottom = 0
	card.add_theme_stylebox_override("panel", cs)
	page.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	# the pink title strip
	var strip := PanelContainer.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = PopupKit.PINK
	ss.corner_radius_top_left = 17
	ss.corner_radius_top_right = 17
	ss.border_width_bottom = 5
	ss.border_color = PopupKit.INK
	ss.content_margin_left = 16
	ss.content_margin_right = 16
	ss.content_margin_top = 6
	ss.content_margin_bottom = 6
	strip.add_theme_stylebox_override("panel", ss)
	col.add_child(strip)
	var sh := HBoxContainer.new()
	strip.add_child(sh)
	var st := Label.new()
	st.text = "PLAYER ID"
	UiKit.outline_label(st, 26)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(st)
	var brand := PopupKit.label("RIOT DICE", 15, PopupKit.INK)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(brand)
	var pad := MarginContainer.new()
	for m in ["margin_left", "margin_right"]:
		pad.add_theme_constant_override(m, 18)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 20)
	col.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pad.add_child(v)
	# portrait sticker and name
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 16)
	v.add_child(r1)
	var av := PanelContainer.new()
	var asb := PopupKit.box(PopupKit.YEL, 20, 5, 4)
	asb.content_margin_left = 0
	asb.content_margin_right = 0
	asb.content_margin_top = 0
	asb.content_margin_bottom = 0
	av.add_theme_stylebox_override("panel", asb)
	av.custom_minimum_size = Vector2(116, 116)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.clip_contents = true
	av.pivot_offset = Vector2(58, 58)
	av.rotation_degrees = -4.0
	var tr := TextureRect.new()
	tr.texture = load("res://assets/ui/avatar_hero.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av.add_child(tr)
	r1.add_child(av)
	var rn := VBoxContainer.new()
	rn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rn.add_theme_constant_override("separation", 6)
	r1.add_child(rn)
	rn.add_child(PopupKit.label("YOUR NAME", 15, Color("c9ccd8")))
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 10)
	rn.add_child(nh)
	var nb := PanelContainer.new()
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nsb := PopupKit.box(Color("f1ebd9"), 12, 4, 0)
	nsb.content_margin_left = 12
	nsb.content_margin_right = 8
	nb.add_theme_stylebox_override("panel", nsb)
	var nm := PopupKit.label(profile.player_name, 30)
	nm.clip_text = true
	nb.add_child(nm)
	nh.add_child(nb)
	var pen := Button.new()
	pen.text = "EDIT"
	pen.custom_minimum_size = Vector2(84, 52)
	PopupKit.style_button(pen, "yel", 20)
	pen.pressed.connect(edit_name)
	nh.add_child(pen)
	# level splat and the XP bar
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 16)
	v.add_child(r2)
	var sp := LevelSplat.new()
	sp.level = profile.level
	sp.custom_minimum_size = Vector2(118, 118)
	r2.add_child(sp)
	var xv := VBoxContainer.new()
	xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xv.add_theme_constant_override("separation", 8)
	r2.add_child(xv)
	xv.add_child(_xp_bar(42, 19))
	var laps := int(ceil(float(profile.xp_needed() - profile.xp) / float(main.world.rules.xpPerStart)))
	var hint := PopupKit.label("Pass Start to earn %d XP · %d lap%s to go" % [int(main.world.rules.xpPerStart), laps, "" if laps == 1 else "s"], 16, Color("e9ecf2"))
	PopupKit.wrap(hint)
	xv.add_child(hint)
	# the two hero bonuses as tilted tags
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 16)
	v.add_child(r3)
	var pct := int(round(profile.bonus() * 100.0))
	var tilts := [-1.5, 1.5]
	var i := 0
	for x in [["i_attack", "ATTACK", PopupKit.YEL], ["i_life", "LIFE", Color("ff7ab8")]]:
		var tag := PanelContainer.new()
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tsb := PopupKit.box(x[2], 16, 5, 4)
		tsb.content_margin_left = 12
		tsb.content_margin_right = 10
		tsb.content_margin_top = 6
		tsb.content_margin_bottom = 8
		tag.add_theme_stylebox_override("panel", tsb)
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 10)
		tag.add_child(th)
		th.add_child(PopupKit.icon_rect(HeroScreen.tex(x[0]), 46))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		th.add_child(tv)
		tv.add_child(PopupKit.label(x[1], 14, PopupKit.INK))
		var tn := Label.new()
		tn.text = "+%d%%" % pct
		UiKit.outline_label(tn, 32)
		tv.add_child(tn)
		tag.resized.connect(func(): tag.pivot_offset = tag.size * 0.5)
		tag.rotation_degrees = tilts[i]
		r3.add_child(tag)
		i += 1
	# the next reward
	var nxt := profile.reward_for(profile.level + 1)
	var nr := PanelContainer.new()
	var nrs := PopupKit.box(Color(0.71, 0.95, 0.06, 0.12), 14, 4, 0)
	nrs.border_color = PopupKit.LIME
	nrs.content_margin_left = 12
	nrs.content_margin_right = 12
	nr.add_theme_stylebox_override("panel", nrs)
	v.add_child(nr)
	var nrh := HBoxContainer.new()
	nrh.add_theme_constant_override("separation", 10)
	nr.add_child(nrh)
	var nl := PopupKit.label(("AT LEVEL %d: +%d%% ATTACK AND LIFE%s" % [profile.level + 1, int(round(profile.bonus(profile.level + 1) * 100.0)), (" AND " + _gift_text(nxt)) if not nxt.is_empty() else ""]).to_upper(), 16, Color("e9ecf2"))
	PopupKit.wrap(nl)
	nrh.add_child(nl)
	if int(nxt.get("sundust", 0)) > 0:
		nrh.add_child(PopupKit.icon_rect(load("res://assets/ui/icon_sundust.png"), 34))


## A lime paint splat with the level number on it.
class LevelSplat extends Control:
	var level := 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 6
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var cap := PopupKit.label("LEVEL", 13, PopupKit.INK)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cap)
		var n := Label.new()
		n.text = str(level)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiKit.outline_label(n, 48)
		n.add_theme_constant_override("outline_size", 10)
		v.add_child(n)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var pts := PackedVector2Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for k in 20:
			var a := PI * k / 10.0
			var rr := r * (1.0 if k % 2 == 0 else rng.randf_range(0.66, 0.8))
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color("b4f20f"))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color("0e0e12"), 5.0, true)


## The sticker XP bar: thick outline, hard shadow, ten segments, the number inside.
func _xp_bar(h: int, fs: int) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(0, h)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := Panel.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = 4
	shade.offset_top = 4
	var shs := StyleBoxFlat.new()
	shs.bg_color = PopupKit.INK
	shs.set_corner_radius_all(13)
	shade.add_theme_stylebox_override("panel", shs)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var b := ProgressBar.new()
	b.show_percentage = false
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.offset_right = -4
	b.offset_bottom = -4
	b.max_value = profile.xp_needed()
	b.value = profile.xp
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := PopupKit.box(Color("26272f"), 13, 5, 0)
	var fl := StyleBoxFlat.new()
	fl.bg_color = Color("19e3ff")
	fl.set_corner_radius_all(8)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fl)
	root.add_child(b)
	var segs := UiKit.SegLines.new()
	segs.set_anchors_preset(Control.PRESET_FULL_RECT)
	segs.offset_left = 5
	segs.offset_top = 5
	segs.offset_right = -5
	segs.offset_bottom = -5
	b.add_child(segs)
	var t := Label.new()
	t.text = "%d / %d XP" % [profile.xp, profile.xp_needed()]
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.outline_label(t, fs)
	t.add_theme_constant_override("outline_size", 7)
	b.add_child(t)
	return root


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
	var state := "next"
	if lv <= profile.level:
		state = "col" if profile.claimed.has(lv) or profile.reward_for(lv).is_empty() else "claim"
	var is_cur := lv == profile.level
	var region := profile.region_at(lv)
	var left := lv % 2 == 0
	var row := MarginContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.add_child(row)
	var bg := RoadBg.new()
	bg.state = state
	bg.cur = is_cur
	bg.number = lv
	bg.first = lv == FIRST_SHOWN
	bg.last = lv == MAX_SHOWN
	row.add_child(bg)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 0)
	row.add_child(hb)
	var half_a := MarginContainer.new()
	var half_b := MarginContainer.new()
	for h in [half_a, half_b]:
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.size_flags_stretch_ratio = 1.0
	hb.add_child(half_a)
	hb.add_child(half_b)
	var side: MarginContainer = half_a if left else half_b
	side.add_theme_constant_override("margin_right" if left else "margin_left", 44)
	side.add_theme_constant_override("margin_top", 6)
	side.add_theme_constant_override("margin_bottom", 22)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := Color("e8f5d0") if state == "col" else (Color("fff6c8") if state == "claim" else Color("4a4d56"))
	var sb := PopupKit.box(fill, 16, 5, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	side.add_child(p)
	if is_cur:
		cur_card = row
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var dim := state == "next"
	var ink := Color("e6e6e6") if dim else PopupKit.INK
	if region != "":
		var tag := PanelContainer.new()
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tag.add_theme_stylebox_override("panel", PopupKit.box(PopupKit.YEL, 8, 3, 2))
		tag.add_child(PopupKit.label("OPENS " + region.to_upper(), 15))
		v.add_child(tag)
	if is_cur:
		var here := PanelContainer.new()
		here.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var hs := PopupKit.box(PopupKit.PINK, 8, 3, 0)
		hs.content_margin_top = 0
		hs.content_margin_bottom = 0
		here.add_theme_stylebox_override("panel", hs)
		here.add_child(PopupKit.label("YOU ARE HERE", 16, Color.WHITE))
		v.add_child(here)
	var l := PopupKit.label("LEVEL %d" % lv, 28, ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	if is_cur:
		v.add_child(_xp_bar(34, 18))
	# the gift: icon over a gold pill, as in the shop
	var gift: Dictionary = profile.reward_for(lv)
	var gf := HBoxContainer.new()
	gf.alignment = BoxContainer.ALIGNMENT_CENTER
	gf.add_theme_constant_override("separation", 10)
	v.add_child(gf)
	for k in [["gold", "coin"], ["sundust", "dust"], ["scrolls", "scroll"]]:
		if int(gift.get(k[0], 0)) > 0:
			gf.add_child(_gift_item(k[1], "+" + ShopScreen._n(int(gift[k[0]])), dim))
	var cards := 0
	for id in gift.get("cards", {}):
		cards += int(gift.cards[id])
	if cards > 0:
		gf.add_child(_gift_item("card", "+%d" % cards, dim))
	# the stat bonus
	var st := HBoxContainer.new()
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	st.add_theme_constant_override("separation", 6)
	v.add_child(st)
	var pct := int(round(profile.bonus(lv) * 100.0))
	for x in [["i_attack", Color("ff7a2b")], ["i_life", Color("ff3d6e")]]:
		var chip := PanelContainer.new()
		var cs := PopupKit.box(x[1].darkened(0.35) if dim else x[1], 10, 3, 0)
		cs.content_margin_left = 4
		cs.content_margin_right = 7
		cs.content_margin_top = 0
		cs.content_margin_bottom = 0
		chip.add_theme_stylebox_override("panel", cs)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 2)
		chip.add_child(ch)
		ch.add_child(PopupKit.icon_rect(HeroScreen.tex(x[0]), 24))
		var n := Label.new()
		n.text = "+%d%%" % pct
		UiKit.outline_label(n, 22)
		ch.add_child(n)
		st.add_child(chip)
	# the button
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 56)
	match state:
		"claim":
			b.text = "COLLECT"
			PopupKit.style_button(b, "lime", 26)
			b.pressed.connect(_collect.bind(lv, b))
			var tw := b.create_tween().bind_node(b).set_loops()
			tw.tween_property(b, "modulate", Color(1.12, 1.12, 1.12), 0.5)
			tw.tween_property(b, "modulate", Color.WHITE, 0.5)
		"col":
			b.text = "COLLECTED"
			PopupKit.style_button(b, "dis", 20)
			b.disabled = true
		_:
			b.text = "LOCKED"
			PopupKit.style_button(b, "dis", 20)
			b.disabled = true
	v.add_child(b)


func _gift_item(kind: String, text: String, dim: bool) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic: Control
	if kind == "card":
		ic = PopupKit.icon_rect(load("res://assets/ui/icon_card.png"), 52)
	else:
		ic = UiKit.Icon.new(kind, 52)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := PopupKit.box(Color("b89a3a") if dim else Color("ffd45a"), 10, 3, 2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(PopupKit.label(text, 22))
	v.add_child(pc)
	return v


# ------------------------------------------------------------------ collecting a gift

## Takes the gift of a level: the items burst out of the button, fly to where they belong in the top bar (tower cards
## to the Towers tab), and only then does the wallet change, so the number that rises is the real one.
func _collect(lv: int, from: Control) -> void:
	if _busy:
		return
	var gift := profile.claim(lv)
	if gift.is_empty():
		return
	_busy = true
	var origin := from.get_global_rect().get_center()
	rebuild()
	for tb in main.top_bars:
		tb._update()
	var items := []   # [texture, target]
	var tex := {"coin": "res://assets/ui/icon_coin.png", "dust": "res://assets/ui/icon_sundust.png", "scroll": "res://assets/ui/icon_scroll.png", "card": "res://assets/ui/icon_card.png"}
	for k in [["gold", "coin"], ["sundust", "dust"], ["scrolls", "scroll"]]:
		if int(gift.get(k[0], 0)) > 0:
			for i in 6:
				items.append([tex[k[1]], bar.target_center(k[1]), k[1]])
	if not gift.get("cards", {}).is_empty():
		var tgt: Vector2 = (main.towers_nav as Control).get_global_rect().get_center()
		for i in 6:
			items.append([tex["card"], tgt, "card"])
	var layer: Control = main.ui_root
	var landed := [0]
	var total := items.size()
	for i in total:
		var it: Array = items[i]
		var tr := TextureRect.new()
		tr.texture = load(it[0])
		tr.custom_minimum_size = Vector2(44, 44)
		tr.size = Vector2(44, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.pivot_offset = Vector2(22, 22)
		tr.position = origin - Vector2(22, 22)
		tr.scale = Vector2(0.3, 0.3)
		layer.add_child(tr)
		var ang := TAU * float(i) / float(total) + randf() * 0.5
		var burst := origin - Vector2(22, 22) + Vector2.from_angle(ang) * randf_range(50.0, 100.0)
		var tw := tr.create_tween().bind_node(tr)
		tw.tween_property(tr, "position", burst, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(tr, "scale", Vector2.ONE, 0.2)
		tw.tween_interval(0.05 * float(i))
		tw.tween_property(tr, "position", (it[1] as Vector2) - Vector2(22, 22), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(tr, "scale", Vector2(0.45, 0.45), 0.55)
		tw.finished.connect(func():
			tr.queue_free()
			landed[0] += 1
			if it[2] != "card":
				bar.bump(it[2])
			if landed[0] == total:
				_landed(gift))


func _landed(gift: Dictionary) -> void:
	var res := Shop.grant(main.engine, gift)
	main.shop_applied(res)
	for tb in main.top_bars:
		tb._update()
	for k in [["gold", "coin"], ["sundust", "dust"], ["scrolls", "scroll"]]:
		if int(gift.get(k[0], 0)) > 0:
			bar.bump(k[1])
			_float_text("+" + ShopScreen._n(int(gift[k[0]])), bar.target_center(k[1]) + Vector2(0, 30))
	if not gift.get("cards", {}).is_empty():
		_float_text("+%d tower cards" % _count_cards(gift), (main.towers_nav as Control).get_global_rect().get_center() + Vector2(0, -40))
	_busy = false


func _count_cards(gift: Dictionary) -> int:
	var n := 0
	for id in gift.get("cards", {}):
		n += int(gift.cards[id])
	return n


func _float_text(text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	UiKit.outline_label(l, 30)
	l.add_theme_color_override("font_color", Color("ffd400"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.ui_root.add_child(l)
	l.position = at - Vector2(40, 0)
	var tw := l.create_tween().bind_node(l)
	tw.tween_property(l, "position:y", at.y - 50.0, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tw.finished.connect(l.queue_free)


func _gift_chip(kind: String, text: String) -> Control:
	var pc := PanelContainer.new()
	var sb := PopupKit.box(Color("e4f6d0"), 10, 2, 0)
	sb.border_color = Color("2f8f4a")
	sb.content_margin_left = 8
	sb.content_margin_right = 12
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	pc.add_child(h)
	var ic: Control
	if kind == "card":
		ic = PopupKit.icon_rect(load("res://assets/ui/icon_card.png"), 40)
	else:
		ic = UiKit.Icon.new(kind, 40)
	h.add_child(ic)
	h.add_child(PopupKit.label(text, 26, PopupKit.GOOD))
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
	pop.body.add_child(PopupKit.label("Up to %d letters" % le.max_length, 19, Color("6b5f3a")))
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
