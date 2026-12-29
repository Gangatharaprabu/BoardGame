class_name MapScreen
extends Control
## The world map. Five regions drawn from data/world.json: you start in the middle one and open the others through
## gates (a key and a minimum player level each). Pan with one finger, pinch or use the slider to zoom without steps,
## and the labels stay the same size on screen while the land scales. Past the coast are greyed-out islands for future regions.
## Rules live in PlayerProfile; the three real levels are the first three lairs of the starting region.

signal play_level(level_id: String)
signal open_shop
signal region_opened(id: String)

const ZOOM_MAX := 1.4
const TOP_PAD := 84.0  # the top bar covers this much of the map
const BOTTOM_PAD := 8.0

const SEA := Color("20262a")
const LAND := {"meadow": Color("49583c"), "forest": Color("3b5648"), "desert": Color("6a5b38"), "rock": Color("595c68"), "snow": Color("56666e")}
const PLATEAU := {"meadow": Color("56694a"), "forest": Color("476452"), "desert": Color("7a6a43"), "rock": Color("686b78"), "snow": Color("66777f")}
const PALE := Color("e9e4d2")
const DARK := Color("0e0e12")
const FOG := Color("14171a")

var main: Node
var data: Dictionary
var world: Dictionary
var profile: PlayerProfile
var zoom := 0.3
var zoom_min := 0.3
var center := Vector2(1180, 1540)
var regions: Array = []  # world regions with Godot-typed geometry
var region_by_id := {}
var fog_alpha := {}  # region id -> 0..1 (how much fog is left over it)
var art: Node2D
var overlay: Control
var topbar: TopBar
var slider: ZoomSlider
var sheet: Control
var hits: Array = []  # tappable things found while drawing: {kind, pos, radius, id}
var _t := 0.0
var _state_key := ""
var _seen := {}   # nodes the player has already seen as playable
var _fresh := {}  # nodes that became playable since the map was last shown
var _seen_init := false
var _drag_from := Vector2.ZERO
var _drag_moved := 0.0
var _dragging := false
var _touches := {}
var _pinch_dist := 0.0
var _font: Font
var _tween: Tween


func setup(main_node: Node) -> void:
	main = main_node
	data = main.data
	profile = main.profile
	world = main.world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -108
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/Nunito.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 800}
	var th := Theme.new()
	th.default_font = fv
	theme = th
	_font = fv
	_load_geometry()
	var sea := ColorRect.new()
	sea.color = SEA
	sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sea)
	art = WorldArt.new()
	art.map = self
	add_child(art)
	overlay = MapOverlay.new()
	overlay.map = self
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	# the top bar (profile and currencies), same as the other screens
	topbar = TopBar.new()
	topbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topbar.offset_left = 12
	topbar.offset_right = -12
	topbar.offset_top = 12
	topbar.offset_bottom = 12 + TopBar.HEIGHT
	add_child(topbar)
	main.top_bars.append(topbar)
	topbar.set_profile(profile)
	# zoom slider on the right and a "find me" button under it
	slider = ZoomSlider.new()
	slider.map = self
	slider.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	slider.offset_left = -62
	slider.offset_right = -12
	slider.offset_top = -170
	slider.offset_bottom = 70
	add_child(slider)
	var loc := LocateButton.new()
	loc.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	loc.offset_left = -62
	loc.offset_right = -12
	loc.offset_top = 84
	loc.offset_bottom = 134
	loc.pressed.connect(locate_hero)
	add_child(loc)
	sheet = Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	add_child(sheet)
	for r in regions:
		fog_alpha[r.id] = 0.0 if profile.is_open(r.id) else 1.0
	resized.connect(_on_resized)
	_on_resized()
	visible = false


func _load_geometry() -> void:
	for r in world.regions:
		var g: Dictionary = r.duplicate()
		g.poly = _pv(r.poly)
		g.center = Vector2(r.center[0], r.center[1])
		g.town = Vector2(r.town[0], r.town[1])
		g.lairs = _pv(r.lairs)
		g.chest = Vector2(r.chest[0], r.chest[1])
		g.mini = Vector2(r.mini[0], r.mini[1])
		g.route = r.route.map(func(l): return _pv(l))
		g.sides = r.sides.map(func(l): return _pv(l))
		# decoration is cut to the region so nothing spills over the coast or into a neighbour
		g.plateaus = []
		g.rings = []
		for p in r.plateaus:
			for piece in Geometry2D.intersect_polygons(_pv(p.poly), g.poly):
				g.plateaus.append(piece)
			for ring in p.rings:
				for piece in Geometry2D.clip_polyline_with_polygon(_closed(_pv(ring)), g.poly):
					g.rings.append(piece)
		g.lake_polys = []
		for l in r.lakes:
			for piece in Geometry2D.intersect_polygons(_pv(l), g.poly):
				g.lake_polys.append(piece)
		g.speckles = r.speckles
		var top := 99999.0
		for p in g.poly:
			top = minf(top, p.y)
		g.top = top
		regions.append(g)
		region_by_id[g.id] = g
	for gate in world.gates:
		gate.p = Vector2(gate.pos[0], gate.pos[1])
		gate.road_pts = _pv(gate.road)
	for gh in world.ghosts:
		gh.p = Vector2(gh.pos[0], gh.pos[1])
		gh.poly_pts = _pv(gh.poly)


static func _pv(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in a:
		out.append(Vector2(p[0], p[1]))
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


# ------------------------------------------------------------------ camera

func _on_resized() -> void:
	var free_h := size.y - TOP_PAD - BOTTOM_PAD
	zoom_min = minf(size.x / 1700.0, free_h / 2480.0)
	zoom = clampf(zoom, zoom_min, ZOOM_MAX)
	_apply_camera()


func _screen_center() -> Vector2:
	return Vector2(size.x * 0.5, TOP_PAD + (size.y - TOP_PAD - BOTTOM_PAD) * 0.5)


func w2s(p: Vector2) -> Vector2:
	return (p - center) * zoom + _screen_center()


func s2w(p: Vector2) -> Vector2:
	return (p - _screen_center()) / zoom + center


func _apply_camera() -> void:
	var half := Vector2(size.x, size.y - TOP_PAD - BOTTOM_PAD) * 0.5 / zoom
	var wsize := Vector2(world.size[0], world.size[1])
	for ax in 2:
		if half[ax] * 2.0 >= wsize[ax]:
			center[ax] = wsize[ax] * 0.5
		else:
			center[ax] = clampf(center[ax], half[ax], wsize[ax] - half[ax])
	if art:
		art.position = _screen_center() - center * zoom
		art.scale = Vector2(zoom, zoom)
	if slider:
		slider.queue_redraw()
	if overlay:
		overlay.queue_redraw()


func zoom_t() -> float:
	return inverse_lerp(log(zoom_min), log(ZOOM_MAX), log(zoom))


func set_zoom_t(t: float, around := Vector2(-1, -1)) -> void:
	set_zoom(exp(lerpf(log(zoom_min), log(ZOOM_MAX), clampf(t, 0.0, 1.0))), around)


func set_zoom(z: float, around := Vector2(-1, -1)) -> void:
	var focus := around if around.x >= 0.0 else _screen_center()
	var before := s2w(focus)
	zoom = clampf(z, zoom_min, ZOOM_MAX)
	center += before - s2w(focus)
	_apply_camera()


func animate_to(target_center: Vector2, target_zoom: float, secs := 0.6) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(func(v): center = v; _apply_camera(), center, target_center, secs)
	_tween.tween_method(func(v): zoom = v; _apply_camera(), zoom, clampf(target_zoom, zoom_min, ZOOM_MAX), secs)


## Where the hero is on the map: the lair of the level you are on, or the start town.
func hero_spot() -> Vector2:
	var l: Dictionary = main.level_info(focus_level())
	if not l.is_empty() and region_by_id.has(l.region) and profile.is_open(l.region):
		var r: Dictionary = region_by_id[l.region]
		if int(l.index) < r.lairs.size():
			return r.lairs[int(l.index)]
	return region_by_id[world.rules.startRegion].town


## The node the hero stands on. Once the level you played is cleared, the hero moves on to the next one to play.
func focus_level() -> String:
	var cur: String = main.level_id
	if not main.cleared.has(cur):
		return cur
	var l: Dictionary = main.level_info(cur)
	if not l.is_empty():
		var ls: Array = main.region_levels(l.region)
		var i := int(l.index) + 1
		if i < ls.size() and main.node_open(ls[i].id) and not main.cleared.has(ls[i].id):
			return ls[i].id
	for r in regions:
		if profile.is_open(r.id):
			for lv in main.region_levels(r.id):
				if main.node_open(lv.id) and not main.cleared.has(lv.id):
					return lv.id
	return cur


## Every node that can be played right now.
func playable_ids() -> Array:
	var out := []
	for r in regions:
		if not profile.is_open(r.id):
			continue
		for i in r.lairs.size():
			var st := lair_state(r.id, i)
			if st == "cur" or st == "todo":
				out.append(level_at(r.id, i).id)
	return out


func locate_hero() -> void:
	close_sheet()
	animate_to(hero_spot(), maxf(zoom, 0.7))


func on_show() -> void:
	close_sheet()
	_on_resized()
	refresh(true)
	topbar.set_profile(profile)
	# nodes that opened since the last visit blink harder, and the map swings to the hero's new spot
	_fresh.clear()
	var ids := playable_ids()
	for id in ids:
		if _seen_init and not _seen.has(id):
			_fresh[id] = true
		_seen[id] = true
	_seen_init = true
	if not _fresh.is_empty():
		await get_tree().create_timer(0.5).timeout
		if is_visible_in_tree():
			animate_to(hero_spot(), maxf(zoom, 0.7))


# ------------------------------------------------------------------ state

func refresh(force := false) -> void:
	var key := "%s|%s|%s" % [str(profile.unlocked), str(main.cleared), main.level_id]
	if key == _state_key and not force:
		return
	_state_key = key
	if art:
		art.queue_redraw()
	if overlay:
		overlay.queue_redraw()


func region_state(id: String) -> String:
	if profile.is_open(id):
		return "open"
	for n in region_by_id[id].neighbours:
		if profile.is_open(n):
			return "next"
	return "locked"


func level_at(rid: String, i: int) -> Dictionary:
	var ls: Array = main.region_levels(rid)
	return ls[i] if i < ls.size() else {}


func lair_state(rid: String, i: int) -> String:
	var l := level_at(rid, i)
	if l.is_empty():
		return "soon"
	if main.cleared.has(l.id):
		return "done"
	if not main.node_open(l.id):
		return "soon"
	if l.id == focus_level():
		return "cur"
	return "todo"


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	overlay.queue_redraw()


# ------------------------------------------------------------------ input

func _gui_input(ev: InputEvent) -> void:
	if main.busy and false:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		_pinch_dist = 0.0
		if _touches.size() >= 2:
			_dragging = false
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() >= 2:
			var ks := _touches.keys()
			var a: Vector2 = _touches[ks[0]]
			var b: Vector2 = _touches[ks[1]]
			var d := a.distance_to(b)
			if _pinch_dist > 0.0 and d > 1.0:
				set_zoom(zoom * d / _pinch_dist, (a + b) * 0.5)
			_pinch_dist = d
			_drag_moved = 999.0
	elif ev is InputEventMagnifyGesture:
		set_zoom(zoom * ev.factor, ev.position)
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			set_zoom(zoom * 1.12, ev.position)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			set_zoom(zoom / 1.12, ev.position)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if _tween:
					_tween.kill()
				_dragging = _touches.size() < 2
				_drag_from = ev.position
				_drag_moved = 0.0
			else:
				if _dragging and _drag_moved < 14.0:
					_tap(ev.position)
				_dragging = false
	elif ev is InputEventMouseMotion and _dragging and _touches.size() < 2:
		center -= ev.relative / zoom
		_drag_moved += ev.relative.length()
		_apply_camera()


func _tap(p: Vector2) -> void:
	if sheet.visible:
		return
	var best: Dictionary = {}
	var best_d := 1e9
	for h in hits:
		var d: float = p.distance_to(h.pos)
		if d <= h.radius and d < best_d:
			best = h
			best_d = d
	if best.is_empty():
		return
	match best.kind:
		"lock", "gate":
			show_region_sheet(best.id)
		"lair":
			show_lair_sheet(best.id, best.index)
		"ghost":
			main.toast("A new region is coming in a future update.")
		"town":
			main.toast("The town: shops and quests will live here later.")
		"chest":
			main.toast("A treasure chest. Chests will hold rewards in a later update.")
		"mini":
			main.toast("A mini-game spot. Mini-games are coming later.")


# ------------------------------------------------------------------ sheets

func close_sheet() -> void:
	sheet.visible = false
	for c in sheet.get_children():
		c.queue_free()


func _sheet_frame(title: String, banner := PopupKit.PINK) -> VBoxContainer:
	close_sheet()
	sheet.visible = true
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pop := PopupKit.Sticker.new(title.to_upper(), banner)
	pop.closed.connect(close_sheet)
	sheet.add_child(pop)
	return pop.body


func _sheet_sub(box: VBoxContainer, text: String) -> void:
	var s := PopupKit.wrap(PopupKit.label(text, 21, PopupKit.MUTED))
	box.add_child(s)


func show_region_sheet(id: String) -> void:
	var r: Dictionary = region_by_id[id]
	var box := _sheet_frame(r.name)
	_sheet_sub(box, "%s  ·  4 levels  ·  1 town  ·  chests and mini-games" % r.blurb)
	var thumb := RegionThumb.new()
	thumb.map = self
	thumb.region = r
	thumb.custom_minimum_size = Vector2(0, 130)
	box.add_child(thumb)
	if profile.is_open(id):
		box.add_child(PopupKit.label("This region is open.", 26))
		return
	box.add_child(PopupKit.label("TO OPEN THIS REGION", 18, PopupKit.MUTED))
	var need_keys := int(world.rules.keyCost)
	var need_lv := int(r.gateLevel)
	var ok_k := profile.keys >= need_keys
	var ok_l := profile.level >= need_lv
	box.add_child(_req_row("key", "%d key" % need_keys if need_keys == 1 else "%d keys" % need_keys, "Keys are sold in the Shop", profile.keys, need_keys, ok_k, "" if ok_k else "Get keys in Shop"))
	box.add_child(_req_row("level", "Player level %d" % need_lv, "Earn XP by passing Start", profile.level, need_lv, ok_l, ""))
	var problem := profile.open_problem(id)
	var can := problem == ""
	var go := PopupKit.button("UNLOCK", "lime" if can else "dis", 32, 78)
	go.disabled = not can
	go.pressed.connect(_do_open.bind(id))
	box.add_child(go)
	if not can:
		var why := PopupKit.wrap(PopupKit.label(problem, 20, PopupKit.BAD))
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(why)


func _req_row(icon: String, title: String, sub: String, have: int, need: int, ok: bool, link: String) -> Control:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	var h := PopupKit.row(holder)
	var ic := ReqIcon.new()
	ic.kind = icon
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(PopupKit.label(title, 26))
	v.add_child(PopupKit.label(sub, 17, PopupKit.MUTED))
	var n := PopupKit.label("%d/%d" % [have, need], 29, PopupKit.GOOD if ok else PopupKit.BAD)
	h.add_child(n)
	var mark := ReqIcon.new()
	mark.kind = "ok" if ok else "no"
	h.add_child(mark)
	if link != "":
		var b := Button.new()
		b.text = link
		b.flat = true
		b.add_theme_font_size_override("font_size", 19)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("8a5f12"))
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func():
			close_sheet()
			open_shop.emit())
		holder.add_child(b)
	return holder


func _do_open(id: String) -> void:
	if not profile.open_region(id):
		return
	close_sheet()
	main.refresh()
	region_opened.emit(id)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(func(v): fog_alpha[id] = v; art.queue_redraw(), 1.0, 0.0, 0.9)
	var r: Dictionary = region_by_id[id]
	_tween.tween_method(func(v): center = v; _apply_camera(), center, r.center, 0.9)
	_tween.tween_method(func(v): zoom = v; _apply_camera(), zoom, clampf(maxf(zoom, 0.5), zoom_min, ZOOM_MAX), 0.9)
	main.toast("%s is open!" % r.name)
	refresh(true)


func show_lair_sheet(rid: String, i: int) -> void:
	var r: Dictionary = region_by_id[rid]
	var lv: Dictionary = level_at(rid, i)
	if lv.is_empty():
		var cb := _sheet_frame("Lair %d" % (i + 1))
		_sheet_sub(cb, "%s  ·  coming soon" % r.name)
		cb.add_child(PopupKit.wrap(PopupKit.label("This level isn't ready yet. More levels are on the way.", 23)))
		return
	var box := _sheet_frame(lv.node)
	_sheet_sub(box, "%s  ·  node %d of 4" % [r.name, i + 1])
	_lair_cast(box, lv, i)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	box.add_child(btns)
	var tb := PopupKit.button("TOWERS", "white", 28, 78)
	tb.pressed.connect(func():
		close_sheet()
		main._show_panel("towers"))
	btns.add_child(tb)
	var open: bool = main.node_open(lv.id)
	var go := PopupKit.button(("PLAY AGAIN" if main.cleared.has(lv.id) else "PLAY") if open else "LOCKED", "yel" if open else "dis", 32, 78)
	go.size_flags_stretch_ratio = 1.3
	go.disabled = not open
	go.pressed.connect(func():
		close_sheet()
		play_level.emit(lv.id))
	btns.add_child(go)
	if not open:
		var why := PopupKit.wrap(PopupKit.label("Clear the earlier node first.", 20, PopupKit.BAD))
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(why)


const EL_PAINT := {"fire": Color("ff7a1a"), "water": Color("2b9bff"), "air": Color("19d3c5"), "shock": Color("ffd400")}
const MINION_PAINT := [Color("ff2d95"), Color("ff7a1a"), Color("19d3c5"), Color("b6ff2e")]
const MINION_NOTE := {"swarmer": "swarms", "biter": "bites towers", "blocker": "guards the path", "bomber": "blows up towers", "healer": "heals the boss", "shielder": "guards the boss", "flyer": "dives at towers"}
## yaw in degrees and the poses a figure cycles through: each one has its own
const STANCES := [[-25.0, ["idle", "taunt", "idle", "roar"]], [20.0, ["idle", "charge", "idle", "hurt"]], [-12.0, ["roar", "idle", "taunt", "idle"]], [25.0, ["idle", "hurt", "idle", "charge"]]]


func _tag(text: String) -> Control:
	var h := HBoxContainer.new()
	var p := PanelContainer.new()
	var sb := PopupKit.box(PopupKit.INK, 4, 0, 0)
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.rotation = deg_to_rad(-2.0)
	p.add_child(PopupKit.label(text, 17, Color.WHITE))
	h.add_child(p)
	return h


func _white_box(parent: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := PopupKit.box(Color.WHITE, 14, 3, 3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	return v


func _centered(text: String, size: int, col := PopupKit.INK) -> Label:
	var l := PopupKit.label(text, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Who you will meet at this node (boss and minions, seen from the front) and the towers you are bringing.
func _lair_cast(box: VBoxContainer, lv: Dictionary, i: int) -> void:
	var boss: Dictionary = {}
	for eid in lv.enemies:
		for e in data.enemies.enemies:
			if e.id == eid:
				boss = e
	var dm: Dictionary = lv.get("demon", {})
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	box.add_child(cols)
	# the boss
	var lc := VBoxContainer.new()
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.size_flags_stretch_ratio = 0.9
	lc.add_theme_constant_override("separation", 2)
	cols.add_child(lc)
	lc.add_child(_tag("BOSS"))
	var bb := _white_box(lc)
	var el := String(boss.get("element", "water"))
	var bm: Dictionary = Models.enemy(el, str(boss.get("id", "")), float(dm.get("scale", 1.0)))
	bb.add_child(Portrait.new().setup(bm.node, EL_PAINT.get(el, Color("ffd400")), 2 + i, 150.0, -22.0, ["idle", "taunt", "idle", "roar"]))
	var nm := String(boss.get("name", "Boss"))
	if not dm.is_empty():
		nm = "%s, the %s" % [nm, dm.title]
	bb.add_child(_centered(nm, 21))
	var chip_row := HBoxContainer.new()
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bb.add_child(chip_row)
	PopupKit.pill(chip_row, el.to_upper(), EL_PAINT.get(el, Color("ffd400")), PopupKit.INK, HeroScreen.tex("el_" + el))
	# the minions
	var rc := VBoxContainer.new()
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rc.size_flags_stretch_ratio = 1.1
	rc.add_theme_constant_override("separation", 2)
	cols.add_child(rc)
	rc.add_child(_tag("MINIONS"))
	var mb := _white_box(rc)
	mb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var kinds: Array = []
	for m in lv.get("minions", []):
		for k in m.get("pool", [m.get("kind", "swarmer")]):
			if not kinds.has(k):
				kinds.append(k)
	# always four slots; the ones this node does not use are greyed out
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	mb.add_child(grid)
	for k in 4:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		if k < kinds.size():
			var kind := str(kinds[k])
			var st: Array = STANCES[k % STANCES.size()]
			cell.add_child(Portrait.new().setup(Models.minion(kind).node, MINION_PAINT[k % MINION_PAINT.size()], 4 + k * 2, 70.0, float(st[0]), st[1]))
			var mname := kind.capitalize()
			if data.enemies.minions.has(kind):
				mname = str(data.enemies.minions[kind].name)
			cell.add_child(_centered(mname, 15))
			cell.add_child(_centered(str(MINION_NOTE.get(kind, "")), 13, PopupKit.MUTED))
		else:
			cell.add_child(Portrait.new().setup(null, Color("c8c4b4"), 4 + k * 2, 70.0))
			cell.add_child(_centered("empty", 15, Color("a39e8c")))
			cell.add_child(_centered(" ", 13, PopupKit.MUTED))
	# the one or two lines that matter most
	var before: Array = []
	if i > 0:
		before = level_at(lv.region, i - 1).get("threats", [])
	var lines: Array = []
	for line in Threats.briefing(data, lv, main.engine.state.loadout):
		if not line.ok:
			lines.append(["no", str(line.text)])
	var fresh: Array = (lv.get("threats", []) as Array).filter(func(t): return not before.has(t))
	for t in fresh:
		lines.append(["info", str(data.enemies.threatInfo.get(t, t))])
	for k in mini(lines.size(), 2):
		box.add_child(_hint_row(lines[k][0], lines[k][1]))
	# the towers on the board (to change them, use the TOWERS button)
	box.add_child(_tag("YOUR TOWERS"))
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 8)
	box.add_child(tr)
	for k in main.engine.state.loadout.size():
		var wid := str(main.engine.state.loadout[k])
		var w: Dictionary = {}
		for x in data.weapons.weapons:
			if x.id == wid:
				w = x
		if w.is_empty():
			continue
		var lvl := int(main.engine.state.towers.get(wid, {}).get("level", 1))
		var card := _white_box(tr)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tm := TowerModels.build(str(w.element), Threats.role_of(main.engine, wid), Threats.anti_air(main.engine, wid), int(w.get("tier", 1)), lvl)
		card.add_child(Portrait.new().setup(tm, EL_PAINT.get(str(w.element), Color.WHITE), 8 + k * 3, 84.0, 30.0))
		card.add_child(_centered(str(w.name), 14))
		var rr := HBoxContainer.new()
		rr.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(rr)
		PopupKit.pill(rr, str(Threats.role_of(main.engine, wid)).to_upper(), EL_PAINT.get(str(w.element), Color.WHITE))
		card.add_child(_centered("LV %d%s" % [lvl, "  ·  AIR" if Threats.anti_air(main.engine, wid) else ""], 15, PopupKit.MUTED))


func _hint_row(kind: String, text: String) -> Control:
	var holder := VBoxContainer.new()
	var h := PopupKit.row(holder)
	var m := ReqIcon.new()
	m.kind = kind
	h.add_child(m)
	h.add_child(PopupKit.wrap(PopupKit.label(text, 20)))
	return holder


# ------------------------------------------------------------------ the land (drawn once, then moved and scaled as a whole)

class WorldArt extends Node2D:
	var map: MapScreen

	func _draw() -> void:
		var m := map
		if m == null:
			return
		# greyed-out islands for regions that may come later
		for gh in m.world.ghosts:
			draw_colored_polygon(gh.poly_pts, Color("22384a"))
			_dashed(gh.poly_pts, Color("4d7186"), 5.0, 18.0, true)
		# glowing coast
		for r in m.regions:
			var p := MapScreen._closed(r.poly)
			draw_polyline(p, Color("3f8fa8", 0.85), 40.0, true)
		for r in m.regions:
			draw_polyline(MapScreen._closed(r.poly), Color("9fe0ee", 0.55), 20.0, true)
		# land
		for r in m.regions:
			draw_colored_polygon(r.poly, MapScreen.LAND[r.biome])
			for pl in r.plateaus:
				draw_colored_polygon(pl, MapScreen.PLATEAU[r.biome])
				draw_polyline(MapScreen._closed(pl), Color("4a3a12", 0.9), 3.0, true)
			for ring in r.rings:
				draw_polyline(ring, Color("3b2f12", 0.38), 1.8, true)
			for lk in r.lake_polys:
				draw_colored_polygon(lk, Color("4c7288"))
				draw_polyline(MapScreen._closed(lk), Color("8fb0c0"), 3.0, true)
			var sc := Color("3a4a1a", 0.45 if r.biome == "forest" else 0.28)
			for s in r.speckles:
				draw_circle(Vector2(s[0], s[1]), s[2], sc)
		# borders between regions
		for r in m.regions:
			_dashed(r.poly, Color(MapScreen.PALE, 0.45), 3.0, 14.0, true)
		# routes: solid = cleared, dashed = still to do, faint = not open yet
		for r in m.regions:
			var st := m.region_state(r.id)
			for k in r.route.size():
				var seg: PackedVector2Array = r.route[k]
				var ls := m.lair_state(r.id, k)
				if st != "open":
					_dashed(seg, Color("efdca0", 0.5), 7.0, 14.0, false)
				elif ls == "done":
					draw_polyline(seg, Color("4a3a12", 0.45), 16.0, true)
					draw_polyline(seg, Color("fff3c4"), 10.0, true)
				else:
					draw_polyline(seg, Color("4a3a12", 0.35), 14.0, true)
					_dashed(seg, Color("efdca0"), 8.0, 22.0, false)
			for sd in r.sides:
				_dashed(sd, Color("efdca0", 0.9), 5.0, 10.0, false, 6.0)
		for g in m.world.gates:
			_dashed(g.road_pts, Color("efdca0", 0.55), 7.0, 14.0, false)
		# fog over regions you have not opened
		for r in m.regions:
			var a: float = m.fog_alpha.get(r.id, 1.0)
			if a <= 0.01:
				continue
			var base := 0.28 if m.region_state(r.id) == "next" else 0.62
			if m.fog_alpha.get(r.id, 1.0) < 1.0:
				base = 0.62 * a
			draw_colored_polygon(r.poly, Color(MapScreen.FOG, base))

	func _dashed(pts: PackedVector2Array, col: Color, width: float, dash: float, closed: bool, gap := -1.0) -> void:
		var n := pts.size()
		var count := n if closed else n - 1
		var gp := gap if gap > 0.0 else dash * 0.7
		var carry := 0.0
		var on := true
		for i in count:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			var seg_len := a.distance_to(b)
			if seg_len < 0.01:
				continue
			var dir := (b - a) / seg_len
			var pos := 0.0
			while pos < seg_len:
				var run := (dash if on else gp) - carry
				var end := minf(pos + run, seg_len)
				if on:
					draw_line(a + dir * pos, a + dir * end, col, width, true)
				if pos + run <= seg_len:
					on = not on
					carry = 0.0
				else:
					carry += end - pos
				pos = end


# ------------------------------------------------------------------ labels and icons (screen space, constant size)

class MapOverlay extends Control:
	var map: MapScreen

	func _draw() -> void:
		var m := map
		if m == null or m.world.is_empty():
			return
		m.hits.clear()
		var f: Font = m._font
		var t := m._t
		var k := inverse_lerp(m.zoom_min, MapScreen.ZOOM_MAX, m.zoom)
		var s := lerpf(1.05, 1.5, k)
		var vis := Rect2(Vector2(-60, -60), size + Vector2(120, 120))
		# ghost islands
		for gh in m.world.ghosts:
			var p: Vector2 = m.w2s(gh.p)
			if not vis.has_point(p):
				continue
			draw_circle(p, 22.0 * s, Color("3d5b6e"))
			_text(f, "?", p + Vector2(0, 9 * s), 28.0 * s, Color("d6e4ec"), Color("4d6b7a"))
			_text(f, "Coming soon", p + Vector2(0, 46 * s), 16.0 * s, Color("d6e4ec"), Color("4d6b7a"))
			m.hits.append({"kind": "ghost", "pos": p, "radius": 44.0 * s})
		# POIs
		for r in m.regions:
			var st := m.region_state(r.id)
			if st == "locked":
				continue
			var open := st == "open"
			# the route nodes: town, then the lairs in play order
			var tp: Vector2 = m.w2s(r.town)
			if vis.has_point(tp):
				if open:
					_house(tp, s)
					m.hits.append({"kind": "town", "pos": tp, "radius": 26.0 * s})
					if k > 0.35:
						_text(f, "Town", tp + Vector2(0, 40 * s), 15.0 * s, MapScreen.PALE, MapScreen.DARK)
				else:
					_skull(tp, s * 0.9, Color("b8ad86"))
			for i in r.lairs.size():
				var lp: Vector2 = m.w2s(r.lairs[i])
				if not vis.has_point(lp):
					continue
				var ls := m.lair_state(r.id, i) if open else "soft"
				if not open:
					_skull(lp, s * 0.9, Color("b8ad86"))
					continue
				match ls:
					"done":
						_done(lp, s)
					"cur":
						_skull(lp, s * (1.15 + 0.05 * sin(t * TAU / 0.9)), Color("ffe066"))
						_bracket(lp, s, t)
						if m._fresh.has(m.level_at(r.id, i).id):
							_bracket(lp, s * 1.35, t + 0.4)
					"todo":
						# a playable node: it blinks and a PLAY tag bounces over it
						_skull(lp, s * (1.0 + 0.06 * sin(t * TAU / 0.9 + float(i))), Color("ffe066"))
						_bracket(lp, s * 0.85, t + float(i) * 0.3)
						var fresh: bool = m._fresh.has(m.level_at(r.id, i).id)
						_play_tag(lp, s, t + float(i) * 0.25, "NEW!" if fresh else "PLAY", Color("b6ff2e") if fresh else Color("ff2d95"))
					_:
						_skull(lp, s * 0.9, Color("b8ad86"))
				m.hits.append({"kind": "lair", "id": r.id, "index": i, "pos": lp, "radius": 30.0 * s})
				if k > 0.5:
					var nm := "Coming soon"
					var nl: Dictionary = m.level_at(r.id, i)
					if not nl.is_empty():
						nm = "%d · %s" % [i + 1, nl.node]
					_text(f, nm, lp + Vector2(0, 50 * s), 14.0 * s, MapScreen.PALE, MapScreen.DARK)
			if open:
				var cp: Vector2 = m.w2s(r.chest)
				if vis.has_point(cp):
					_chest(cp, s)
					m.hits.append({"kind": "chest", "pos": cp, "radius": 24.0 * s})
				var fp: Vector2 = m.w2s(r.mini)
				if vis.has_point(fp) and k > 0.12:
					_flag(fp, s)
					m.hits.append({"kind": "mini", "pos": fp, "radius": 24.0 * s})
		# the hero
		var hp: Vector2 = m.w2s(m.hero_spot())
		if vis.has_point(hp):
			_hero_pin(hp, s, t)
		# gates
		for g in m.world.gates:
			var gp: Vector2 = m.w2s(g.p)
			if not vis.has_point(gp):
				continue
			var locked: bool = not m.profile.is_open(g.region)
			_gate(gp, s, t, locked)
			if locked:
				m.hits.append({"kind": "gate", "id": g.region, "pos": gp, "radius": 34.0 * s})
		# region names and locks
		var fs := lerpf(17.0, 26.0, k)
		for r in m.regions:
			var np: Vector2 = m.w2s(r.center) + Vector2(0, -(56.0 if not m.profile.is_open(r.id) else 48.0) * s)
			if vis.has_point(np):
				var nm: String = r.name
				if k < 0.12 and nm.contains(" "):
					var parts := nm.split(" ")
					_text(f, parts[0], np + Vector2(0, -fs * 0.55), fs, MapScreen.PALE, MapScreen.DARK)
					_text(f, parts[1], np + Vector2(0, fs * 0.55), fs, MapScreen.PALE, MapScreen.DARK)
				else:
					_text(f, nm, np, fs, MapScreen.PALE, MapScreen.DARK)
			if not m.profile.is_open(r.id):
				var cp: Vector2 = m.w2s(r.center)
				if vis.has_point(cp):
					_lock(cp, s * 1.05)
					m.hits.append({"kind": "lock", "id": r.id, "pos": cp, "radius": 30.0 * s})

	func _text(f: Font, txt: String, pos: Vector2, fsz: float, col: Color, outline: Color) -> void:
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fsz)).x
		var p := pos - Vector2(w * 0.5, 0)
		draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fsz), int(maxf(4.0, fsz * 0.3)), outline)
		draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fsz), col)

	func _glow(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r, Color(col, 0.16))
		draw_circle(c, r * 0.72, Color(col, 0.2))

	func _skull(c: Vector2, s: float, col: Color) -> void:
		_glow(c, 24.0 * s, col)
		draw_circle(c + Vector2(0, -2 * s), 11.0 * s, MapScreen.DARK)
		draw_circle(c + Vector2(0, -2 * s), 9.0 * s, col)
		draw_rect(Rect2(c + Vector2(-6 * s, 3 * s), Vector2(12 * s, 8 * s)), MapScreen.DARK)
		draw_rect(Rect2(c + Vector2(-5 * s, 3 * s), Vector2(10 * s, 7 * s)), col)
		draw_circle(c + Vector2(-3.6 * s, -2 * s), 2.4 * s, MapScreen.DARK)
		draw_circle(c + Vector2(3.6 * s, -2 * s), 2.4 * s, MapScreen.DARK)

	func _done(c: Vector2, s: float) -> void:
		_glow(c, 26.0 * s, Color("5fe3c0"))
		draw_circle(c, 17.0 * s, Color("5fe3c0"))
		draw_circle(c, 14.0 * s, Color("2c6b5c"))
		draw_polyline(PackedVector2Array([c + Vector2(-6, 0) * s, c + Vector2(-2, 5) * s, c + Vector2(7, -6) * s]), Color("d9fff3"), 3.6 * s, true)

	## A sticker label that bounces over a playable node.
	func _play_tag(c: Vector2, s: float, t: float, txt: String, col: Color) -> void:
		var bob := -absf(sin(t * TAU / 1.1)) * 8.0 * s
		var w := 62.0 * s
		var h := 28.0 * s
		var top := c + Vector2(-w * 0.5, -(58.0 * s) - h + bob)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_color = MapScreen.DARK
		sb.set_border_width_all(int(roundf(3.0 * s)))
		sb.set_corner_radius_all(int(roundf(9.0 * s)))
		sb.shadow_color = MapScreen.DARK
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(3, 3) * s
		sb.draw(get_canvas_item(), Rect2(top, Vector2(w, h)))
		var tip := c + Vector2(0, -(58.0 * s) + bob + 7.0 * s)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -8) * s, tip + Vector2(7, -8) * s, tip]), col)
		draw_polyline(PackedVector2Array([tip + Vector2(-7, -8) * s, tip, tip + Vector2(7, -8) * s]), MapScreen.DARK, 3.0 * s, true)
		var f: Font = map._font
		var fsz := int(15.0 * s)
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var tp := top + Vector2((w - tw) * 0.5, h * 0.5 + fsz * 0.36)
		draw_string_outline(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 5, MapScreen.DARK)
		draw_string(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)

	func _bracket(c: Vector2, s: float, t: float) -> void:
		# the pulse: two rings spreading out and fading, and the corners blinking
		for ph in [0.0, 0.5]:
			var u := fmod(t / 1.6 + ph, 1.0)
			draw_arc(c, lerpf(20.0, 66.0, u) * s, 0.0, TAU, 48, Color("7fe0ff" if ph == 0.0 else "ffe066", (1.0 - u) * 0.9), 4.0 * s, true)
		var a := 0.35 + 0.65 * (0.5 + 0.5 * cos(t * TAU / 1.2))
		var col := Color("7fe0ff", a)
		var d := 31.0 * s
		var l := 16.0 * s
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				var corner := c + Vector2(sx * d, sy * d)
				draw_line(corner, corner + Vector2(-sx * l, 0), col, 4.0 * s, true)
				draw_line(corner, corner + Vector2(0, -sy * l), col, 4.0 * s, true)

	func _house(c: Vector2, s: float) -> void:
		draw_rect(Rect2(c + Vector2(-19, -19) * s, Vector2(38, 38) * s), MapScreen.DARK)
		draw_rect(Rect2(c + Vector2(-17, -17) * s, Vector2(34, 34) * s), MapScreen.PALE)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 3) * s, c + Vector2(0, -10) * s, c + Vector2(11, 3) * s, c + Vector2(11, 11) * s, c + Vector2(-11, 11) * s]), Color("8a5a2a"))
		draw_rect(Rect2(c + Vector2(-3, 3) * s, Vector2(6, 8) * s), MapScreen.PALE)

	func _chest(c: Vector2, s: float) -> void:
		_glow(c, 24.0 * s, Color("ffd45a"))
		draw_rect(Rect2(c + Vector2(-13, -10) * s, Vector2(26, 20) * s), MapScreen.DARK)
		draw_rect(Rect2(c + Vector2(-11, -8) * s, Vector2(22, 16) * s), Color("c88a3a"))
		draw_line(c + Vector2(-11, 0) * s, c + Vector2(11, 0) * s, MapScreen.DARK, 2.0 * s)

	func _flag(c: Vector2, s: float) -> void:
		_glow(c, 22.0 * s, Color("7fe0ff"))
		draw_line(c + Vector2(-3, 14) * s, c + Vector2(-3, -14) * s, MapScreen.PALE, 3.0 * s, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -14) * s, c + Vector2(16, -8) * s, c + Vector2(-2, -2) * s]), Color("7fe0ff"))

	func _hero_pin(c: Vector2, s: float, t: float) -> void:
		# the hero's own portrait in a round badge on a pointer, bobbing above the spot you are on
		var bob := -absf(sin(t * TAU / 1.2)) * 7.0 * s
		var tip := c + Vector2(0, -20 * s + bob)
		var ctr := tip + Vector2(0, -38 * s)
		var r := 27.0 * s
		draw_circle(ctr, r + 14.0 * s, Color("7fe0ff", 0.18 + 0.12 * sin(t * TAU / 1.2)))
		draw_colored_polygon(PackedVector2Array([tip, ctr + Vector2(-14, 10) * s, ctr + Vector2(14, 10) * s]), Color("ff2d95"))
		draw_circle(ctr, r + 4.0 * s, MapScreen.DARK)
		draw_circle(ctr, r + 2.0 * s, Color("ff2d95"))
		draw_circle(ctr, r - 1.0 * s, Color("e9e4d2"))
		draw_texture_rect(TopBar._circle_texture(), Rect2(ctr - Vector2(r, r) + Vector2(2, 2) * s, Vector2(r, r) * 2.0 - Vector2(4, 4) * s), false)

	func _lock(c: Vector2, s: float) -> void:
		draw_circle(c, 24.0 * s, Color("1c2a35", 0.95))
		draw_arc(c, 24.0 * s, 0.0, TAU, 40, MapScreen.PALE, 3.0 * s, true)
		draw_arc(c + Vector2(0, -3 * s), 7.0 * s, PI, TAU, 14, MapScreen.PALE, 4.0 * s, true)
		draw_rect(Rect2(c + Vector2(-10, -3) * s, Vector2(20, 15) * s), MapScreen.DARK)
		draw_rect(Rect2(c + Vector2(-9, -2) * s, Vector2(18, 13) * s), MapScreen.PALE)

	func _gate(c: Vector2, s: float, t: float, locked: bool) -> void:
		if locked:
			var u := fmod(t / 1.6, 1.0)
			draw_arc(c, lerpf(26.0, 40.0, u) * s, 0.0, TAU, 40, Color("ffe066", (1.0 - u) * 0.9), 3.0 * s, true)
		draw_circle(c, 26.0 * s, Color("1c2a35"))
		draw_arc(c, 26.0 * s, 0.0, TAU, 40, MapScreen.PALE, 3.0 * s, true)
		for sx in [-1, 1]:
			var x: float = c.x + sx * 13.5 * s
			draw_rect(Rect2(x - 6 * s, c.y - 15 * s, 12 * s, 28 * s), MapScreen.DARK)
			draw_rect(Rect2(x - 5 * s, c.y - 14 * s, 10 * s, 26 * s), MapScreen.PALE)
		draw_rect(Rect2(c + Vector2(-9, -5) * s, Vector2(18, 18) * s), MapScreen.PALE)
		draw_rect(Rect2(c + Vector2(-5, 3) * s, Vector2(10, 10) * s), MapScreen.DARK)
		if locked:
			var b := c + Vector2(16, 15) * s
			draw_circle(b, 10.0 * s, MapScreen.DARK)
			draw_circle(b, 8.5 * s, Color("ff2d95"))
			draw_rect(Rect2(b + Vector2(-4, -1) * s, Vector2(8, 6) * s), MapScreen.DARK)
			draw_arc(b + Vector2(0, -1 * s), 2.6 * s, PI, TAU, 8, MapScreen.DARK, 1.8 * s)


# ------------------------------------------------------------------ small controls

class ZoomSlider extends Control:
	var map: MapScreen
	var _drag := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := UiKit.style(Color("e9e4d2"), Color("0e0e12"), 25, 3, 3)
		draw_style_box(sb, r)
		var f := get_theme_default_font()
		draw_string(f, Vector2(0, 32), "+", HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, HeroScreen.INK)
		draw_string(f, Vector2(0, size.y - 10), "–", HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, HeroScreen.INK)
		var top := 46.0
		var bot := size.y - 46.0
		draw_rect(Rect2(size.x * 0.5 - 4, top, 8, bot - top), Color("0e0e12"))
		var t := map.zoom_t() if map else 0.0
		var y := lerpf(bot, top, t)
		draw_circle(Vector2(size.x * 0.5, y), 13.0, Color("4a2f1a"))
		draw_circle(Vector2(size.x * 0.5, y), 10.0, Color("f2c96b"))

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_drag = ev.pressed
			if ev.pressed:
				_set_y(ev.position.y)
		elif ev is InputEventMouseMotion and _drag:
			_set_y(ev.position.y)

	func _set_y(y: float) -> void:
		var top := 46.0
		var bot := size.y - 46.0
		map.set_zoom_t(inverse_lerp(bot, top, y))


class LocateButton extends Control:
	signal pressed

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		draw_style_box(UiKit.style(Color("e9e4d2"), Color("0e0e12"), 14, 3, 3), Rect2(Vector2.ZERO, size))
		var c := size * 0.5
		draw_arc(c, 9.0, 0.0, TAU, 24, HeroScreen.INK, 2.6, true)
		draw_circle(c, 3.0, Color("e5533a"))
		for d in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
			draw_line(c + d * 12.0, c + d * 17.0, HeroScreen.INK, 2.6, true)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			pressed.emit()


class GateBadge extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(62, 62)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 29.0, Color("1c2a35"))
		draw_arc(c, 29.0, 0.0, TAU, 40, MapScreen.PALE, 3.5, true)
		for sx in [-1, 1]:
			var x: float = c.x + sx * 12.0
			draw_rect(Rect2(x - 6, c.y - 15, 12, 28), MapScreen.DARK)
			draw_rect(Rect2(x - 4.8, c.y - 13.8, 9.6, 25.6), MapScreen.PALE)
		draw_rect(Rect2(c + Vector2(-8, -4), Vector2(16, 17)), MapScreen.PALE)
		draw_rect(Rect2(c + Vector2(-4.5, 3), Vector2(9, 10)), MapScreen.DARK)


class LairBadge extends Control:
	var state := "todo"

	func _init() -> void:
		custom_minimum_size = Vector2(62, 62)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 29.0, Color("1c2a35"))
		draw_arc(c, 29.0, 0.0, TAU, 40, MapScreen.PALE, 3.5, true)
		var col := Color("ffe066") if state != "soon" else Color("b8ad86")
		if state == "done":
			col = Color("5fe3c0")
		draw_circle(c + Vector2(0, -2), 13.0, col)
		draw_rect(Rect2(c + Vector2(-7, 5), Vector2(14, 10)), col)
		draw_circle(c + Vector2(-4.5, -2), 3.0, MapScreen.DARK)
		draw_circle(c + Vector2(4.5, -2), 3.0, MapScreen.DARK)


class ReqIcon extends Control:
	var kind := "key"

	func _init() -> void:
		custom_minimum_size = Vector2(36, 36)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"key":
				draw_circle(c + Vector2(-6, -6), 8.0, Color("8a5f12"))
				draw_circle(c + Vector2(-6, -6), 6.0, Color("ffd45a"))
				draw_circle(c + Vector2(-6, -6), 2.4, Color("8a5f12"))
				draw_line(c + Vector2(-1, -1), c + Vector2(12, 12), Color("8a5f12"), 6.0, true)
				draw_line(c + Vector2(-1, -1), c + Vector2(12, 12), Color("ffd45a"), 3.0, true)
				draw_line(c + Vector2(7, 7), c + Vector2(11, 3), Color("ffd45a"), 3.0, true)
			"level":
				var pts := PackedVector2Array()
				for i in 10:
					var a := -PI / 2 + i * PI / 5
					var rr := 13.0 if i % 2 == 0 else 5.5
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(pts, Color("7fe0ff"))
				draw_polyline(_closed_pts(pts), Color("2a6f90"), 2.0, true)
			"ok":
				draw_circle(c, 11.0, Color("2f8f4a"))
				draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4)]), Color.WHITE, 3.0, true)
			"info":
				draw_circle(c, 11.0, Color("2b7bff"))
				draw_circle(c + Vector2(0, -5), 1.8, Color.WHITE)
				draw_line(c + Vector2(0, -1), c + Vector2(0, 6), Color.WHITE, 3.0, true)
			"no":
				draw_circle(c, 11.0, Color("c84a3a"))
				draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), Color.WHITE, 3.0, true)
				draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), Color.WHITE, 3.0, true)

	func _closed_pts(p: PackedVector2Array) -> PackedVector2Array:
		var q := p.duplicate()
		q.append(p[0])
		return q


## A little picture of the region for the sheet: its land shape, route stops and town.
class RegionThumb extends Control:
	var map: MapScreen
	var region: Dictionary

	func _draw() -> void:
		draw_style_box(UiKit.style(Color("20262a"), Color("0e0e12"), 14, 3), Rect2(Vector2.ZERO, size))
		var pts: PackedVector2Array = region.poly
		var bb := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			bb = bb.expand(p)
		var pad := 10.0
		var sc := minf((size.x - pad * 2) / bb.size.x, (size.y - pad * 2) / bb.size.y)
		var off := size * 0.5 - bb.get_center() * sc
		var tp := PackedVector2Array()
		for p in pts:
			tp.append(p * sc + off)
		draw_colored_polygon(tp, MapScreen.LAND[region.biome])
		draw_polyline(MapScreen._closed(tp), Color("9fe0ee", 0.7), 3.0, true)
		for l in region.lairs:
			draw_circle(l * sc + off, 4.0, Color("2a2008"))
			draw_circle(l * sc + off, 2.6, Color("ffe066"))
		draw_rect(Rect2(region.town * sc + off - Vector2(4, 4), Vector2(8, 8)), Color("ecd9a0"))
