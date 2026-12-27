class_name ShopScreen
extends Control
## The Shop screen: one continuous scroll with three sections. PACKS (real money, a test purchase for now),
## EXCHANGE (spray for gold and scrolls, tower cards for gold or spray, keys) and BAGS (fixed cards of one element
## for gold or spray). The strip at the top is navigation: it jumps to a section and follows the scroll.

const EL := ["shock", "water", "fire", "air"]


## A fat right-pointing arrow between "what you pay" and "what you get".
class Arrow extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(40, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array([c + Vector2(-14, -6), c + Vector2(2, -6), c + Vector2(2, -13), c + Vector2(16, 0), c + Vector2(2, 13), c + Vector2(2, 6), c + Vector2(-14, 6)])
		draw_colored_polygon(pts, PopupKit.BLUE)
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, Color.BLACK, 3.0, true)

var main: Node
var shop: Shop
var tab := "packs"
var tab_buttons := {}
var sections := {}
var anchors := {}  # sub-section ribbons by name, for the + buttons in the top bar
var content: VBoxContainer
var page: VBoxContainer
var scroll: ScrollContainer
var gold_label: Label
var scroll_label: Label
var dust_label: Label
var _popup: PopupKit.Sticker
var _jump: Tween


func setup(m: Node) -> void:
	main = m
	shop = m.shop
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
	var glow := ColorRect.new()
	glow.color = Color("ffd400", 0.07)
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 330
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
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
	gold_label = bar.gold_label
	scroll_label = bar.scroll_label
	dust_label = bar.dust_label
	# navigation strip: jumps to a section and follows the scroll
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for k in ["packs", "exchange", "bags"]:
		var b := Button.new()
		b.text = k.to_upper()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(jump.bind(k))
		tabs.add_child(b)
		tab_buttons[k] = b
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	col.add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 30)
	scroll.add_child(page)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _follow())
	visible = false


## Builds all three sections one after the other, keeping where you were scrolled to.
func rebuild() -> void:
	if main == null or main.engine == null:
		return
	var keep := scroll.scroll_vertical
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	sections.clear()
	anchors.clear()
	var titles := {"packs": ["PACKS", "Real money (a free test for now)"], "exchange": ["EXCHANGE", "Spend spray and gold"], "bags": ["BAGS", "Gold or spray, never real money"]}
	for k in ["packs", "exchange", "bags"]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 12)
		page.add_child(v)
		sections[k] = v
		content = v
		_ribbon(v, titles[k][0], titles[k][1], false)
		match k:
			"packs":
				_packs()
			"exchange":
				_exchange()
			"bags":
				_bags()
	_style_tabs()
	_pass_through(page)
	await get_tree().process_frame
	await get_tree().process_frame
	scroll.scroll_vertical = keep


## Cards and buttons let touches fall through to the scroll area, so a swipe that starts on one still scrolls.
func _pass_through(n: Node) -> void:
	for c in n.get_children():
		if c is Control and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_through(c)


func _style_tabs() -> void:
	for k in tab_buttons:
		PopupKit.style_button(tab_buttons[k], "yel" if k == tab else "white", 22)


## Scrolls to the start of a section.
func jump(k: String) -> void:
	if not sections.has(k):
		return
	tab = k
	_style_tabs()
	var y := int(sections[k].position.y) - 4
	if _jump != null:
		_jump.kill()
	_jump = create_tween()
	_jump.tween_property(scroll, "scroll_vertical", y, 0.25)


## From a + button in the top bar: scrolls to where that currency is bought. "coin" -> GOLD, "scroll" -> SCROLLS
## (both in Exchange), "dust" -> SPRAY (in Packs).
func show_for(kind: String) -> void:
	var name := {"coin": "GOLD", "scroll": "SCROLLS", "dust": "SPRAY"}.get(kind, "PACKS") as String
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if not anchors.has(name):
		return
	var ban: Control = anchors[name]
	var y := int(ban.get_global_rect().position.y - page.get_global_rect().position.y) - 4
	if _jump != null:
		_jump.kill()
	_jump = create_tween()
	_jump.tween_property(scroll, "scroll_vertical", y, 0.3)


## Lights the tab of the section that is at the top of the view.
func _follow() -> void:
	if sections.is_empty():
		return
	var y := scroll.scroll_vertical + 60
	var bar := scroll.get_v_scroll_bar()
	var at_end: bool = scroll.scroll_vertical >= bar.max_value - bar.page - 4
	var cur := "packs"
	for k in ["packs", "exchange", "bags"]:
		if sections[k].position.y <= y:
			cur = k
	if at_end:
		cur = "bags"
	if cur != tab:
		tab = cur
		_style_tabs()


# ------------------------------------------------------------------ small pieces

## A full-width ribbon with a darker strip under it. Pink for the three main sections, blue for the sub-sections.
func _ribbon(parent: Control, title: String, sub: String, blue: bool) -> void:
	var ban := PanelContainer.new()
	ban.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bs := PopupKit.box(Color("2f5fb8") if blue else PopupKit.PINK, 6, 4, 4)
	bs.content_margin_top = 1
	bs.content_margin_bottom = 3
	ban.add_theme_stylebox_override("panel", bs)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.outline_label(t, 27)
	ban.add_child(t)
	parent.add_child(ban)
	anchors[title] = ban
	if sub != "":
		var strip := PanelContainer.new()
		strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ss := PopupKit.box(Color(0, 0, 0, 0.4), 10, 0, 0)
		ss.content_margin_left = 20
		ss.content_margin_right = 20
		ss.content_margin_top = 2
		ss.content_margin_bottom = 3
		strip.add_theme_stylebox_override("panel", ss)
		var l := PopupKit.label(sub, 15, Color("e8e2c8"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		strip.add_child(l)
		parent.add_child(strip)


func _gap(parent: Control, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


## A small gold (or white) pill that sits under an icon and holds its amount.
func _pill(text: String, white := false, fs := 17) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := PopupKit.box(Color.WHITE if white else Color("ffd45a"), 10, 3, 2)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	var l := PopupKit.label(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _icon_pill(kind: String, text: String, px: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := _icon(kind, px)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(_pill(text))
	return v


## A wide offer banner: the name, what you get (icon over amount), the tower cards (tower over xN) and, in a dark
## strip underneath, the price buttons. Returns the strip so the caller can fill it.
func _banner(parent: Control, col: Color, title: String, gives: Array, towers: Array, tower_px: int) -> HBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 0)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(wrap)
	var pc := PanelContainer.new()
	var sb := PopupKit.box(col.lerp(Color.WHITE, 0.4), 14, 5, 0)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	wrap.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var nm := Label.new()
	nm.text = title
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.outline_label(nm, 28)
	v.add_child(nm)
	if not gives.is_empty():
		v.add_child(_cap("YOU GET"))
		var g := HBoxContainer.new()
		g.alignment = BoxContainer.ALIGNMENT_CENTER
		g.add_theme_constant_override("separation", 16)
		for x in gives:
			g.add_child(_icon_pill(x[0], x[1], 56))
		v.add_child(g)
	v.add_child(_cap("TOWER CARDS"))
	_gap(v, 12)
	var tr := HBoxContainer.new()
	tr.alignment = BoxContainer.ALIGNMENT_CENTER
	tr.add_theme_constant_override("separation", 8)
	for x in towers:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", -8)
		c.add_child(_tower(x[0], tower_px))
		c.add_child(_pill("x%d cards" % int(x[1]), true, 17))
		tr.add_child(c)
	v.add_child(tr)
	var strip := PanelContainer.new()
	var ss := PopupKit.box(Color("1b1f2a"), 14, 0, 0)
	ss.corner_radius_top_left = 0
	ss.corner_radius_top_right = 0
	ss.content_margin_left = 12
	ss.content_margin_right = 12
	ss.content_margin_top = 6
	ss.content_margin_bottom = 8
	strip.add_theme_stylebox_override("panel", ss)
	wrap.add_child(strip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	strip.add_child(h)
	return h


func _cap(text: String) -> Label:
	var l := PopupKit.label(text, 13, Color("3b3322"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _icon(kind: String, px := 30) -> Control:
	if kind == "card":
		return PopupKit.icon_rect(load("res://assets/ui/icon_card.png"), px)
	return UiKit.Icon.new(kind, px)


func _amount(kind: String, text: String, px := 28, fs := 22) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_icon(kind, px))
	h.add_child(PopupKit.label(text, fs))
	return h


func _chip(kind: String, text: String) -> Control:
	var p := PanelContainer.new()
	var sb := PopupKit.box(Color.WHITE, 8, 2, 0)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_amount(kind, text, 22, 17))
	return p


func _tower(id: String, px: float) -> Control:
	var d: Dictionary = main.engine.weapon_def(id)
	var c := TowerScreen.TowerCard.new(Vector2(px, px))
	c.plain = true
	c.tint = TowerScreen.EL_COLOR[d.element].darkened(0.1)
	c.info = {"id": id, "element": d.element, "tier": int(d.get("tier", 1)), "level": 1, "max": 5, "cards": 0, "need": 1,
		"can_up": false, "placed": false, "blue": false}
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A price button. kind: "money" (text price), "coin" (gold), "dust" (spray). `ok` false greys it.
func _price(kind: String, value: String, ok := true, afford := true, width := 0.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(width, 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0.0 else Control.SIZE_SHRINK_END
	PopupKit.style_button(b, "dis" if not ok else ("lime" if kind == "money" else ("cyan" if kind == "dust" else "yel")), 24)
	if kind == "money":
		b.text = value
		return b
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(_icon(kind, 30))
	h.add_child(PopupKit.label(value, 24, PopupKit.INK if (afford or not ok) else PopupKit.BAD))
	return b


func _card(parent: Control, top: Color = Color.WHITE) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := PopupKit.box(Color.WHITE, 12, 3, 0)
	sb.border_width_top = 9
	sb.border_color = Color.BLACK if top == Color.WHITE else top
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	parent.add_child(p)
	return v


func _centered(parent: Control, c: Control) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.add_child(c)
	parent.add_child(h)


## What a pack gives, as gifts rather than prices: a small "YOU GET" label, then each item as an icon over "+amount".
func _chips_row(parent: Control, p: Dictionary) -> void:
	var cap := PopupKit.label("YOU GET", 14, PopupKit.GOOD)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(cap)
	var f := HFlowContainer.new()
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	if int(p.get("gold", 0)) > 0:
		f.add_child(_gift("coin", _n(int(p.gold))))
	if int(p.get("sundust", 0)) > 0:
		f.add_child(_gift("dust", _n(int(p.sundust))))
	if int(p.get("scrolls", 0)) > 0:
		f.add_child(_gift("scroll", str(int(p.scrolls))))
	var cards := 0
	for id in p.get("cards", {}):
		cards += int(p.cards[id])
	if cards > 0:
		f.add_child(_gift("card", str(cards)))
	parent.add_child(f)


func _gift(kind: String, text: String) -> Control:
	var pc := PanelContainer.new()
	var sb := PopupKit.box(Color("e4f6d0"), 10, 2, 0)
	sb.border_color = Color("2f8f4a")
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	pc.add_child(v)
	var ic := _icon(kind, 34)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := PopupKit.label("+" + text, 19, PopupKit.GOOD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return pc


static func _n(v: int) -> String:
	var s := str(v)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


# ------------------------------------------------------------------ PACKS

func _packs() -> void:
	if not shop.starter_bought:
		var p: Dictionary = shop.pack("starter")
		var strip := _banner(content, Color("ffd400"), "STARTER DEAL", _gives(p), _towers(p), 84)
		var ot := PopupKit.label("ONE TIME\nONLY", 14, Color.WHITE)
		ot.custom_minimum_size = Vector2(80, 0)
		strip.add_child(ot)
		var b := _price("money", p.price)
		b.pressed.connect(_buy_pack.bind(p.id))
		strip.add_child(b)
	_gap(content, 8)
	_ribbon(content, "ELEMENT PACKS", "Gold, spray and cards of one element", true)
	for el in EL:
		var p2: Dictionary = shop.pack("pack_" + el)
		var strip2 := _banner(content, TowerScreen.EL_COLOR[el], String(p2.name).to_upper(), _gives(p2), _towers(p2), 104)
		var b2 := _price("money", p2.price)
		b2.pressed.connect(_buy_pack.bind(p2.id))
		strip2.add_child(b2)
		_gap(content, 12)
	_ribbon(content, "SPRAY", "Only here, or from play", true)
	_sizes("sundust", "dust", shop.cfg.spraySizes)
	_gap(content, 8)
	_ribbon(content, "SCROLLS", "For gear upgrades", true)
	_sizes("scrolls", "scroll", shop.cfg.scrollSizes)


func _gives(p: Dictionary) -> Array:
	var out := []
	if int(p.get("gold", 0)) > 0:
		out.append(["coin", _n(int(p.gold))])
	if int(p.get("sundust", 0)) > 0:
		out.append(["dust", _n(int(p.sundust))])
	if int(p.get("scrolls", 0)) > 0:
		out.append(["scroll", str(int(p.scrolls))])
	return out


func _towers(p: Dictionary) -> Array:
	var out := []
	for id in p.get("cards", {}):
		out.append([id, int(p.cards[id])])
	return out


## Three cards a row: a big picture, the amount, the price. `big` scales the picture with the size of the bundle.
func _sizes(kind: String, icon: String, sizes: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for i in sizes.size():
		var s: Dictionary = sizes[i]
		var v := _card(row)
		var art := _art_tile(icon, 56 + 12 * i)
		v.add_child(art)
		var c := PopupKit.label(_n(int(s.amount)), 28)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
		if String(s.bonus) != "":
			var bn := PopupKit.label(String(s.bonus), 15, PopupKit.GOOD)
			bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(bn)
		else:
			_gap(v, 19)
		var b := _price("money", s.price)
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(func():
			_apply(shop.buy_currency_pack(main.engine, kind, s.id), false))
		v.add_child(b)


## A cream tile with a big icon on it, for the three-a-row cards.
func _art_tile(kind: String, px: int, col := Color("efe6c8")) -> Control:
	var pc := PanelContainer.new()
	var sb := PopupKit.box(col, 10, 3, 0)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(0, 100)
	var cc := CenterContainer.new()
	cc.add_child(_icon(kind, px))
	pc.add_child(cc)
	return pc


func _buy_pack(id: String) -> void:
	_apply(shop.buy_pack(main.engine, id), true)


# ------------------------------------------------------------------ EXCHANGE

func _exchange() -> void:
	var e: GameEngine = main.engine
	_ribbon(content, "GOLD", "Spend spray, get gold", true)
	var g1 := _grid(3)
	for i in shop.cfg.goldForSpray.size():
		var x: Dictionary = shop.cfg.goldForSpray[i]
		_swap_card(g1, "coin", 56 + 14 * i, "+" + _n(int(x.gold)), int(x.spray), e.state.sundust >= int(x.spray),
			func(): _apply(shop.exchange_gold(e, x.id), false))
	_ribbon(content, "SCROLLS", "Spend spray, get scrolls", true)
	var g2 := _grid(3)
	for i in shop.cfg.scrollsForSpray.size():
		var x2: Dictionary = shop.cfg.scrollsForSpray[i]
		_swap_card(g2, "scroll", 56 + 14 * i, "+" + str(int(x2.scrolls)), int(x2.spray), e.state.sundust >= int(x2.spray),
			func(): _apply(shop.exchange_scrolls(e, x2.id), false))
	_ribbon(content, "TOWER CARDS", "Pay gold or spray, new offers every day", true)
	var day: int = main.shop_day()
	var g3 := _grid(2)
	for o in shop.card_offers(day):
		var v := _card(g3, TowerScreen.EL_COLOR[e.weapon_def(o.id).element])
		var t := _tower(o.id, 110)
		t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(t)
		var nm := PopupKit.label(String(e.weapon_def(o.id).name), 17)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nm)
		var cn := PopupKit.label("x%d cards" % int(o.amount), 24)
		cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cn)
		var gb := _price("coin", _n(int(o.gold)), not o.bought and e.state.gold >= int(o.gold))
		gb.custom_minimum_size = Vector2(0, 52)
		gb.pressed.connect(func(): _apply(shop.buy_offer(e, day, o.id, false), true))
		var sb := _price("dust", _n(int(o.spray)), not o.bought and e.state.sundust >= int(o.spray))
		sb.custom_minimum_size = Vector2(0, 52)
		sb.pressed.connect(func(): _apply(shop.buy_offer(e, day, o.id, true), true))
		if o.bought:
			gb.text = "SOLD"
			sb.visible = false
			for c in gb.get_children():
				c.queue_free()
		v.add_child(gb)
		v.add_child(sb)
	_ribbon(content, "KEYS", "Open map regions", true)
	var prof: PlayerProfile = main.profile
	content.add_child(PopupKit.label("Your keys: %d" % prof.keys, 20, Color.WHITE))
	for i in prof.offers().size():
		var o2: Dictionary = prof.offers()[i]
		var why := prof.offer_problem(i, e.state.gold)
		var h2 := PopupKit.row(content)
		var v2 := VBoxContainer.new()
		v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v2.add_theme_constant_override("separation", 0)
		h2.add_child(v2)
		v2.add_child(PopupKit.label("%d key%s" % [o2.keys, "" if int(o2.keys) == 1 else "s"], 22))
		v2.add_child(PopupKit.label("Ready to buy" if why == "" else why, 14, PopupKit.MUTED if why == "" else PopupKit.BAD))
		var kb := _price("coin", _n(int(o2.gold)), why == "", true, 130.0)
		kb.pressed.connect(func():
			main._buy_keys(i)
			rebuild())
		h2.add_child(kb)


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(g)
	return g


## A three-a-row exchange card: a big picture of what you get, the amount, and one spray price.
func _swap_card(parent: Control, kind: String, px: int, amount: String, spray: int, ok: bool, act: Callable) -> void:
	var v := _card(parent)
	v.add_child(_art_tile(kind, px))
	var c := PopupKit.label(amount, 26)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	var b := _price("dust", _n(spray), ok)
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(act)
	v.add_child(b)


# ------------------------------------------------------------------ BAGS

func _bags() -> void:
	var e: GameEngine = main.engine
	var cfg: Dictionary = shop.cfg.bag
	for el in EL:
		var cards := []
		var cd: Dictionary = shop.bag_cards(el)
		for id in cd:
			cards.append([id, int(cd[id])])
		var strip := _banner(content, TowerScreen.EL_COLOR[el], "%s BAG" % el.to_upper(), [], cards, 104)
		var gb := _price("coin", _n(int(cfg.gold)), e.state.gold >= int(cfg.gold))
		gb.pressed.connect(func(): _bag(el, false))
		strip.add_child(gb)
		var sb := _price("dust", _n(int(cfg.spray)), e.state.sundust >= int(cfg.spray))
		sb.pressed.connect(func(): _bag(el, true))
		strip.add_child(sb)
		_gap(content, 12)


func _bag(el: String, spray: bool) -> void:
	_apply(shop.open_bag(main.engine, el, spray), true, el.to_upper() + " BAG")


# ------------------------------------------------------------------ result

## Keeps saved carries in step with the wallet, refreshes every screen and shows what was bought.
func _apply(res: Dictionary, popup: bool, title := "YOU GOT") -> void:
	if not res.ok:
		main.toast(String(res.error))
		return
	main.shop_applied(res)
	rebuild()
	if popup:
		_show_result(res, title)
	else:
		var g: Dictionary = res.gain
		var parts := []
		for k in ["gold", "scrolls", "sundust"]:
			if int(g.get(k, 0)) > 0:
				parts.append("+%s %s" % [_n(int(g[k])), {"gold": "gold", "scrolls": "scrolls", "sundust": "spray"}[k]])
		main.toast("Got " + ", ".join(parts))


func _show_result(res: Dictionary, title: String) -> void:
	if _popup != null and is_instance_valid(_popup):
		_popup.queue_free()
	var pop := PopupKit.Sticker.new(title)
	_popup = pop
	main.ui_root.add_child(pop)
	pop.closed.connect(pop.queue_free)
	var g: Dictionary = res.gain
	var f := HFlowContainer.new()
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	f.add_theme_constant_override("h_separation", 10)
	for k in [["gold", "coin"], ["sundust", "dust"], ["scrolls", "scroll"]]:
		if int(g.get(k[0], 0)) > 0:
			var c := _amount(k[1], "+" + _n(int(g[k[0]])), 40, 30)
			f.add_child(c)
	if f.get_child_count() > 0:
		pop.body.add_child(f)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	pop.body.add_child(grid)
	for c in g.get("cards", []):
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", PopupKit.box(Color.WHITE, 12, 3, 0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(_tower(c.id, 96))
		var n := PopupKit.label("x%d" % int(c.n), 30)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		if bool(c.found):
			var nw := PopupKit.label("NEW!", 18, PopupKit.PINK)
			nw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(nw)
		cell.add_child(v)
		grid.add_child(cell)
	var ok := PopupKit.button("COLLECT", "lime", 32, 76)
	ok.pressed.connect(pop.queue_free)
	pop.body.add_child(ok)
