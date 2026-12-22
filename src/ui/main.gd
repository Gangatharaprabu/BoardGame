extends Node3D
## Grey-box playable board. All rules live in GameEngine; this file only draws state
## and plays back the events the engine returns. Art is placeholder shapes on purpose.

const TILE := 1.7
const ELEMENT_COLORS := {
	"water": Color("3399ff"), "air": Color("b9f0ff"),
	"shock": Color("ffd23f"), "fire": Color("ff5a2a"),
}
const SLOT_NAMES := {"helmet": "Helmet", "gloves": "Gloves", "shoes": "Shoes", "armor": "Armor"}

var anim_speed := 1.0  # tests set this high to skip waiting

var engine: GameEngine
var data: Dictionary
var carry := {}
var level_index := 0
var busy := false

var tiles_root: Node3D
var pads := {}          # tile -> {"mesh": MeshInstance3D, "label": Label3D}
var hazard_nodes := {}  # tile -> Node3D
var enemy_nodes := []   # [{"node": Node3D, "label": Label3D}]
var hero: MeshInstance3D

var level_label: Label
var gold_label: Label
var life_bar: ProgressBar
var life_label: Label
var rolls_label: Label
var log_label: Label
var banner: Label
var roll_button: Button
var gear_buttons := {}
var end_panel: PanelContainer
var end_label: Label
var end_button: Button
var tip_label: Label


func _ready() -> void:
	data = GameEngine.load_data()
	_build_world()
	_build_ui()
	_start_level(0, {})


# ------------------------------------------------------------------ layout helpers

func grid_of(i: int) -> Vector2:
	if i <= 5:
		return Vector2(0, 5 - i)
	if i <= 10:
		return Vector2(i - 5, 0)
	if i <= 15:
		return Vector2(5, i - 10)
	return Vector2(5 - (i - 15), 5)


func tile_pos(i: int) -> Vector3:
	var g := grid_of(i)
	return Vector3((g.x - 2.5) * TILE, 0.0, (g.y - 2.5) * TILE)


func outward(i: int) -> Vector3:
	if i >= 1 and i <= 4:
		return Vector3(-1, 0, 0)
	if i >= 6 and i <= 9:
		return Vector3(0, 0, -1)
	if i >= 11 and i <= 14:
		return Vector3(1, 0, 0)
	return Vector3(0, 0, 1)


func _material(c: Color, emissive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.6
	return m


func _label3d(text: String, size := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 12
	return l


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 62
	cam.position = Vector3(0, 13.5, 6.2)
	add_child(cam)
	cam.look_at(Vector3(0, 0, 1.0), Vector3.UP)
	cam.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("2b1f4a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8a8d8")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	# the arena in the middle
	var arena := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = TILE * 1.9
	cyl.bottom_radius = TILE * 1.9
	cyl.height = 0.1
	arena.mesh = cyl
	arena.material_override = _material(Color("8a7a5a"))
	arena.position = Vector3(0, -0.12, 0)
	add_child(arena)

	tiles_root = Node3D.new()
	add_child(tiles_root)
	for i in GameEngine.RING:
		var kind := GameEngine.tile_kind(i)
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(TILE * 0.92, 0.3, TILE * 0.92)
		m.mesh = box
		var col := Color("7a5230")
		if kind == "start":
			col = Color("3ecf6a")
		elif kind == "mini_game":
			col = Color("a45be8")
		m.material_override = _material(col)
		m.position = tile_pos(i) + Vector3(0, -0.15, 0)
		tiles_root.add_child(m)
		var txt := "START" if kind == "start" else ("MINI\nGAME" if kind == "mini_game" else str(i))
		var l := _label3d(txt, 36)
		l.position = tile_pos(i) + Vector3(0, 0.25, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.no_depth_test = false
		tiles_root.add_child(l)

	hero = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.1
	hero.mesh = cap
	hero.material_override = _material(Color("ffb347"), true)
	add_child(hero)


func _build_pads() -> void:
	for p in pads.values():
		p.area.queue_free()
	pads.clear()
	for t in GameEngine.step_tiles():
		var area := Area3D.new()
		area.position = tile_pos(t) + outward(t) * TILE * 1.15
		var shape := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.7
		cs.height = 0.6
		shape.shape = cs
		area.add_child(shape)
		var mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.62
		cyl.bottom_radius = 0.68
		cyl.height = 0.25
		mesh.mesh = cyl
		area.add_child(mesh)
		var label := _label3d("", 40)
		label.position = Vector3(0, 0.9, 0)
		area.add_child(label)
		area.input_event.connect(_on_pad_input.bind(t))
		add_child(area)
		pads[t] = {"area": area, "mesh": mesh, "label": label}


func _build_enemies() -> void:
	for en in enemy_nodes:
		en.node.queue_free()
	enemy_nodes.clear()
	var n: int = engine.state.enemies.size()
	for i in n:
		var e: Dictionary = engine.state.enemies[i]
		var node := Node3D.new()
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.8
		s.height = 1.6
		m.mesh = s
		m.material_override = _material(ELEMENT_COLORS[e.element], true)
		m.position.y = 0.8
		node.add_child(m)
		var label := _label3d("", 30)
		label.position = Vector3(0, 2.1, 0)
		node.add_child(label)
		var x := (float(i) - float(n - 1) / 2.0) * 2.2
		node.position = Vector3(x, 0, 0)
		add_child(node)
		enemy_nodes.append({"node": node, "label": label, "mesh": m})


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# top bar
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 10
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 26)
	top.add_child(level_label)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	gold_label = Label.new()
	gold_label.add_theme_font_size_override("font_size", 24)
	gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gold_label)
	rolls_label = Label.new()
	rolls_label.add_theme_font_size_override("font_size", 24)
	row.add_child(rolls_label)
	life_bar = ProgressBar.new()
	life_bar.show_percentage = false
	life_bar.custom_minimum_size = Vector2(0, 26)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("46d160")
	var back := StyleBoxFlat.new()
	back.bg_color = Color("3a1f2a")
	life_bar.add_theme_stylebox_override("fill", fill)
	life_bar.add_theme_stylebox_override("background", back)
	top.add_child(life_bar)
	life_label = Label.new()
	life_label.add_theme_font_size_override("font_size", 20)
	top.add_child(life_label)

	# the big roll banner in the middle of the screen
	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.add_theme_font_size_override("font_size", 56)
	banner.add_theme_constant_override("outline_size", 12)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)

	# bottom panel
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = 12
	bottom.offset_right = -12
	bottom.offset_bottom = -12
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	tip_label = Label.new()
	tip_label.add_theme_font_size_override("font_size", 18)
	tip_label.text = "Tap a pad beside the board to unlock it, tap again to upgrade."
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(tip_label)
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 18)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size = Vector2(0, 72)
	bottom.add_child(log_label)
	var gear_row := GridContainer.new()
	gear_row.columns = 4
	bottom.add_child(gear_row)
	for slot in ["helmet", "gloves", "shoes", "armor"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_gear_pressed.bind(slot))
		gear_row.add_child(b)
		gear_buttons[slot] = b
	roll_button = Button.new()
	roll_button.text = "ROLL"
	roll_button.custom_minimum_size = Vector2(0, 84)
	roll_button.add_theme_font_size_override("font_size", 40)
	roll_button.pressed.connect(_on_roll_pressed)
	bottom.add_child(roll_button)

	# win / lose panel
	end_panel = PanelContainer.new()
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	end_panel.custom_minimum_size = Vector2(400, 0)
	end_panel.visible = false
	root.add_child(end_panel)
	var box := VBoxContainer.new()
	end_panel.add_child(box)
	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 30)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_label)
	end_button = Button.new()
	end_button.custom_minimum_size = Vector2(0, 70)
	end_button.add_theme_font_size_override("font_size", 28)
	end_button.pressed.connect(_on_end_pressed)
	box.add_child(end_button)


# ------------------------------------------------------------------ flow

func _start_level(index: int, carry_in: Dictionary) -> void:
	level_index = index
	engine = GameEngine.new(data)
	var lid: String = engine.level_ids()[index]
	engine.new_game(lid, randi(), carry_in)
	end_panel.visible = false
	banner.text = ""
	log_label.text = "A new challenge begins."
	for n in hazard_nodes.values():
		n.queue_free()
	hazard_nodes.clear()
	_build_pads()
	_build_enemies()
	hero.position = tile_pos(0) + Vector3(0, 0.7, 0)
	refresh()


func refresh() -> void:
	var s := engine.state
	level_label.text = "Level %d: %s" % [level_index + 1, engine.level_def(s.level).name]
	gold_label.text = "Gold  %d" % s.gold
	rolls_label.text = "Roll %d / %d" % [s.rolls_used, s.round_limit]
	life_bar.max_value = engine.max_life()
	life_bar.value = s.hero.life
	var slow_txt := "   (slowed -%d)" % s.hero.slow if s.hero.slow > 0 else ""
	life_label.text = "Life %d / %d%s" % [s.hero.life, engine.max_life(), slow_txt]

	for t in pads:
		var pad: Dictionary = s.pads[t]
		var w := engine.weapon_def(pad.weapon)
		var col: Color = ELEMENT_COLORS[w.element]
		var mesh: MeshInstance3D = pads[t].mesh
		var label: Label3D = pads[t].label
		if pad.unlocked:
			mesh.material_override = _material(col, true)
			if pad.level >= engine.pad_max_level(t):
				label.text = "Lv%d MAX" % pad.level
			else:
				label.text = "Lv%d\n+%dg" % [pad.level, engine.pad_upgrade_cost(t)]
		else:
			mesh.material_override = _material(col.darkened(0.65))
			label.text = "%dg" % engine.pad_unlock_cost(t)

	for slot in gear_buttons:
		var piece: Dictionary = s.hero.gear[slot]
		var g := engine.gear_def(piece.id)
		var b: Button = gear_buttons[slot]
		if piece.level >= engine.gear_max_level(slot):
			b.text = "%s\n%s Lv%d MAX" % [SLOT_NAMES[slot], g.element, piece.level]
		else:
			b.text = "%s\n%s Lv%d  %dg" % [SLOT_NAMES[slot], g.element, piece.level, engine.gear_upgrade_cost(slot)]

	for i in enemy_nodes.size():
		var e: Dictionary = s.enemies[i]
		var en: Dictionary = enemy_nodes[i]
		en.node.visible = e.life > 0
		en.label.text = "%s\nHP %d/%d%s" % [e.name, e.life, e.max_life, "  (stunned)" if e.stun > 0 else ""]

	for t in hazard_nodes.keys():
		if not s.hazards.has(t):
			hazard_nodes[t].queue_free()
			hazard_nodes.erase(t)
	for t in s.hazards:
		if not hazard_nodes.has(t):
			_add_hazard_node(t, s.hazards[t].element, s.hazards[t].kind)

	roll_button.disabled = busy or s.status != "playing"
	for b in gear_buttons.values():
		b.disabled = busy


func _add_hazard_node(tile: int, element: String, kind: String) -> void:
	if hazard_nodes.has(tile):
		hazard_nodes[tile].queue_free()
	var node := Node3D.new()
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.55
	c.bottom_radius = 0.55
	c.height = 0.12
	m.mesh = c
	m.material_override = _material(ELEMENT_COLORS[element], true)
	node.add_child(m)
	var l := _label3d("SLOW" if kind == "slow" else "DMG", 30)
	l.position = Vector3(0, 0.5, 0)
	node.add_child(l)
	node.position = tile_pos(tile) + Vector3(0, 0.1, 0)
	add_child(node)
	hazard_nodes[tile] = node


func _wait(t: float) -> void:
	await get_tree().create_timer(t / anim_speed).timeout


func _say(text: String) -> void:
	log_label.text = text


func _flash_banner(text: String, color := Color.WHITE) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)


# ------------------------------------------------------------------ input

func _on_pad_input(_cam: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _idx: int, tile: int) -> void:
	if busy or engine.state.status != "playing":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press_pad(tile)


func press_pad(tile: int) -> void:
	var ev: Array = engine.upgrade_pad(tile) if engine.state.pads[tile].unlocked else engine.unlock_pad(tile)
	_report_prepare(ev)


func _on_gear_pressed(slot: String) -> void:
	press_gear(slot)


func press_gear(slot: String) -> void:
	_report_prepare(engine.upgrade_gear(slot))


func _report_prepare(ev: Array) -> void:
	for e in ev:
		match e.type:
			"error":
				_say(e.message)
			"pad_unlocked":
				var wd := engine.weapon_def(e.weapon)
				_say("Unlocked %s (%s) for %d gold." % [wd.name, wd.element, e.cost])
			"pad_upgraded":
				_say("Weapon upgraded to level %d." % e.level)
			"gear_upgraded":
				_say("%s upgraded to level %d." % [SLOT_NAMES[e.slot], e.level])
	refresh()


func _on_roll_pressed() -> void:
	if busy:
		return
	do_roll()


func do_roll(forced := 0) -> void:
	busy = true
	banner.text = ""
	refresh()
	await _play(engine.roll(forced))
	busy = false
	banner.text = ""
	refresh()
	_check_end()


# ------------------------------------------------------------------ playback

func _play(events: Array) -> void:
	for e in events:
		match e.type:
			"roll":
				var extra := "  (slowed -%d)" % e.slow if e.slow > 0 else ""
				_flash_banner("Rolled %d%s" % [e.value, extra])
				_say("Rolled %d, moving %d." % [e.value, e.move])
				await _wait(0.5)
				banner.text = ""
			"step":
				var target := tile_pos(e.tile) + Vector3(0, 0.7, 0)
				var tw := create_tween()
				tw.tween_property(hero, "position", target + Vector3(0, 0.5, 0), 0.08 / anim_speed)
				tw.tween_property(hero, "position", target, 0.08 / anim_speed)
				await tw.finished
			"gold":
				gold_label.text = "Gold  %d" % engine.state.gold
			"mini_game":
				_say("Mini-game corner (placeholder): +%d gold." % e.reward)
				await _wait(0.4)
			"hazard_hit":
				if hazard_nodes.has(e.tile):
					hazard_nodes[e.tile].queue_free()
					hazard_nodes.erase(e.tile)
				if e.kind == "damage":
					_say("Hit by %s! -%d life." % [e.element, e.amount])
				else:
					_say("%s slows you down!" % e.element.capitalize())
				_flash_banner("-%d" % e.amount if e.kind == "damage" else "SLOWED", ELEMENT_COLORS[e.element])
				await _wait(0.35)
				banner.text = ""
			"weapon_fire":
				await _play_fire(e)
			"enemy_hit":
				var en: Dictionary = enemy_nodes[e.enemy]
				_say("Hit for %d!" % e.damage)
				en.label.text = "%s\nHP %d/%d" % [engine.state.enemies[e.enemy].name, e.life, engine.state.enemies[e.enemy].max_life]
				await _shake(en.node)
			"enemy_defeated":
				enemy_nodes[e.enemy].node.visible = false
				_flash_banner("DEFEATED!", Color("7dff7d"))
				await _wait(0.5)
				banner.text = ""
			"enemy_stunned":
				_say("%s is stunned and skips its attack." % engine.state.enemies[e.enemy].name)
			"enemy_attack":
				for h in e.hazards:
					_add_hazard_node(h.tile, h.element, h.kind)
				if not e.hazards.is_empty():
					_say("%s attacks the board!" % engine.state.enemies[e.enemy].name)
					await _wait(0.35)
			"hazard_expired":
				if hazard_nodes.has(e.tile):
					hazard_nodes[e.tile].queue_free()
					hazard_nodes.erase(e.tile)
			"game_won", "game_lost":
				pass


func _play_fire(e: Dictionary) -> void:
	var pad_node: Area3D = pads[e.tile].area
	var color: Color = ELEMENT_COLORS[e.element]
	if e.double:
		_flash_banner("DOUBLE!\n" + e.combo, color)
		_say("Double activation: %s!" % e.combo)
		await _wait(0.45)
	for ti in e.targets:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.28 if not e.double else 0.5
		s.height = s.radius * 2.0
		ball.mesh = s
		ball.material_override = _material(color, true)
		ball.position = pad_node.position + Vector3(0, 0.6, 0)
		add_child(ball)
		var tw := create_tween()
		tw.tween_property(ball, "position", enemy_nodes[ti].node.position + Vector3(0, 0.9, 0), 0.3 / anim_speed)
		await tw.finished
		ball.queue_free()
	banner.text = ""


func _shake(node: Node3D) -> void:
	var origin := node.position
	var tw := create_tween()
	for i in 3:
		tw.tween_property(node, "position", origin + Vector3(0.15, 0, 0), 0.03 / anim_speed)
		tw.tween_property(node, "position", origin - Vector3(0.15, 0, 0), 0.03 / anim_speed)
	tw.tween_property(node, "position", origin, 0.03 / anim_speed)
	await tw.finished


# ------------------------------------------------------------------ end of level

func _check_end() -> void:
	var s := engine.state
	if s.status == "playing":
		return
	var last := level_index >= engine.level_ids().size() - 1
	end_panel.visible = true
	if s.status == "won":
		end_label.text = "VICTORY!\nYou won in %d rolls." % s.rolls_used if not last else "ALL LEVELS CLEARED!\nYou won in %d rolls." % s.rolls_used
		end_button.text = "Next level" if not last else "Play again"
	else:
		end_label.text = "DEFEATED\nTry again."
		end_button.text = "Retry level"


func _on_end_pressed() -> void:
	var s := engine.state
	if s.status == "won":
		var last := level_index >= engine.level_ids().size() - 1
		if last:
			_start_level(0, {})
		else:
			_start_level(level_index + 1, engine.carry_over())
	else:
		_start_level(level_index, {})
