class_name ShopScreen
extends Control
## The Shop screen: one continuous scroll with three sections. PACKS (real money, a test purchase for now),
## EXCHANGE (spray for gold and scrolls, tower cards for gold or spray, keys) and BAGS (random cards of one element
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
	col.offset_left = 12
	col.offset_right = -12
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
	page.add_theme_constant_override("separation", 14)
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
	for k in ["packs", "exchange", "bags"]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := PopupKit.box(PopupKit.TAN, 18, 5, 6)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		p.add_theme_stylebox_override("panel", sb)
		page.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		p.add_child(v)
		sections[k] = p
		var ban := PanelContainer.new()
		ban.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var bs := PopupKit.box(PopupKit.PINK, 6, 4, 3)
		bs.content_margin_left = 22
		bs.content_margin_right = 22
		bs.content_margin_top = 2
		bs.content_margin_bottom = 4
		ban.add_theme_stylebox_override("panel", bs)
		var t := Label.new()
		t.text = k.to_upper()
		UiKit.outline_label(t, 30)
		ban.add_child(t)
		v.add_child(ban)
		content = v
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

func _hd(text: String, sub := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(PopupKit.label(text, 20, Color("3b3322")))
	if sub != "":
		h.add_child(PopupKit.label(sub, 14, PopupKit.MUTED))
	content.add_child(h)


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
	content.add_child(PopupKit.wrap(PopupKit.label("Test mode: packs are free for now. Real payments come later.", 15, PopupKit.MUTED)))
	if not shop.starter_bought:
		_hd("STARTER DEAL", "one time only")
		var p: Dictionary = shop.pack("starter")
		var v := _card(content, Color("ffd400"))
		var tw := HBoxContainer.new()
		tw.alignment = BoxContainer.ALIGNMENT_CENTER
		tw.add_theme_constant_override("separation", 6)
		for id in p.cards:
			tw.add_child(_tower(id, 76))
		v.add_child(tw)
		_chips_row(v, p)
		var b := _price("money", p.price)
		b.pressed.connect(_buy_pack.bind(p.id))
		v.add_child(b)
	_hd("ELEMENT PACKS", "gold, spray and cards of one element")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	content.add_child(g)
	for el in EL:
		var p2: Dictionary = shop.pack("pack_" + el)
		var v2 := _card(g, TowerScreen.EL_COLOR[el])
		var th := HBoxContainer.new()
		th.alignment = BoxContainer.ALIGNMENT_CENTER
		th.add_theme_constant_override("separation", 6)
		th.add_child(PopupKit.icon_rect(HeroScreen.tex("el_" + el), 28))
		th.add_child(PopupKit.label(String(p2.name).to_upper(), 19))
		v2.add_child(th)
		var tr := HBoxContainer.new()
		tr.alignment = BoxContainer.ALIGNMENT_CENTER
		tr.add_theme_constant_override("separation", 4)
		for id in p2.cards:
			tr.add_child(_tower(id, 54))
		v2.add_child(tr)
		_chips_row(v2, p2)
		var b2 := _price("money", p2.price)
		b2.pressed.connect(_buy_pack.bind(p2.id))
		v2.add_child(b2)
	_hd("SPRAY", "only here, or from play")
	_sizes("sundust", "dust", shop.cfg.spraySizes)
	_hd("SCROLLS", "for gear upgrades")
	_sizes("scrolls", "scroll", shop.cfg.scrollSizes)


func _sizes(kind: String, icon: String, sizes: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for s in sizes:
		var v := _card(row)
		var c := CenterContainer.new()
		c.add_child(_amount(icon, _n(int(s.amount)), 34, 24))
		v.add_child(c)
		if String(s.bonus) != "":
			var bn := PopupKit.label(String(s.bonus) + " bonus", 14, PopupKit.GOOD)
			bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(bn)
		else:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(0, 19)
			v.add_child(sp)
		var b := _price("money", s.price)
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(func():
			_apply(shop.buy_currency_pack(main.engine, kind, s.id), false))
		v.add_child(b)


func _buy_pack(id: String) -> void:
	_apply(shop.buy_pack(main.engine, id), true)


# ------------------------------------------------------------------ EXCHANGE

func _exchange() -> void:
	var e: GameEngine = main.engine
	_hd("GOLD", "spend spray, get gold")
	for x in shop.cfg.goldForSpray:
		_swap("dust", _n(int(x.spray)), "coin", _n(int(x.gold)), e.state.sundust >= int(x.spray),
			func(): _apply(shop.exchange_gold(e, x.id), false))
	_hd("SCROLLS", "spend spray, get scrolls")
	for x in shop.cfg.scrollsForSpray:
		_swap("dust", _n(int(x.spray)), "scroll", str(int(x.scrolls)), e.state.sundust >= int(x.spray),
			func(): _apply(shop.exchange_scrolls(e, x.id), false))
	_hd("TOWER CARDS", "pay gold or spray, new offers every day")
	var day: int = main.shop_day()
	for o in shop.card_offers(day):
		var h := PopupKit.row(content)
		h.add_child(_tower(o.id, 64))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		v.add_child(PopupKit.label("x%d cards" % int(o.amount), 22))
		v.add_child(PopupKit.label(String(e.weapon_def(o.id).name), 15, PopupKit.MUTED))
		var gb := _price("coin", _n(int(o.gold)), not o.bought and e.state.gold >= int(o.gold), true, 118.0)
		gb.custom_minimum_size = Vector2(118, 56)
		gb.pressed.connect(func(): _apply(shop.buy_offer(e, day, o.id, false), true))
		var sb := _price("dust", _n(int(o.spray)), not o.bought and e.state.sundust >= int(o.spray), true, 92.0)
		sb.custom_minimum_size = Vector2(92, 56)
		sb.pressed.connect(func(): _apply(shop.buy_offer(e, day, o.id, true), true))
		if o.bought:
			gb.text = "SOLD"
			sb.visible = false
			for c in gb.get_children():
				c.queue_free()
		h.add_child(gb)
		h.add_child(sb)
	_hd("KEYS", "open map regions")
	var prof: PlayerProfile = main.profile
	content.add_child(PopupKit.label("Your keys: %d" % prof.keys, 20))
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


func _swap(from_kind: String, from_text: String, to_kind: String, to_text: String, ok: bool, act: Callable) -> void:
	var h := PopupKit.row(content)
	var l := _amount(from_kind, from_text, 32, 24)
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	var ar := Arrow.new()
	ar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ar)
	var r := _amount(to_kind, to_text, 32, 24)
	h.add_child(r)
	var b := Button.new()
	b.text = "BUY"
	b.custom_minimum_size = Vector2(96, 52)
	PopupKit.style_button(b, "yel" if ok else "dis", 22)
	b.pressed.connect(act)
	h.add_child(b)


# ------------------------------------------------------------------ BAGS

func _bags() -> void:
	var e: GameEngine = main.engine
	_hd("ELEMENT BAGS", "random cards, every tower of the element")
	var cfg: Dictionary = shop.cfg.bag
	for el in EL:
		var v := _card(content, TowerScreen.EL_COLOR[el])
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		th.add_child(PopupKit.icon_rect(HeroScreen.tex("el_" + el), 30))
		th.add_child(PopupKit.label("%s BAG" % el.to_upper(), 22))
		v.add_child(th)
		var mid := HBoxContainer.new()
		mid.add_theme_constant_override("separation", 6)
		v.add_child(mid)
		for id in shop.bag_weights(el):
			mid.add_child(_tower(id, 64))
		var tx := VBoxContainer.new()
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tx.add_theme_constant_override("separation", 0)
		mid.add_child(tx)
		tx.add_child(_amount("card", "%d to %d cards" % [int(cfg.min), int(cfg.max)], 28, 21))
		tx.add_child(PopupKit.label("rarer towers get fewer", 14, PopupKit.MUTED))
		var bt := HBoxContainer.new()
		bt.add_theme_constant_override("separation", 8)
		v.add_child(bt)
		var gb := _price("coin", _n(int(cfg.gold)), e.state.gold >= int(cfg.gold))
		gb.pressed.connect(func(): _bag(el, false))
		bt.add_child(gb)
		var sb := _price("dust", _n(int(cfg.spray)), e.state.sundust >= int(cfg.spray))
		sb.pressed.connect(func(): _bag(el, true))
		bt.add_child(sb)


func _bag(el: String, spray: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_apply(shop.open_bag(main.engine, el, spray, rng), true, el.to_upper() + " BAG")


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
