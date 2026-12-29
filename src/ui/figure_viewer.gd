extends Node3D
## A live viewer for the bosses and minions: each figure cycles through idle, charge, hurt, taunt and roar.
## Tap anywhere to pause or resume. Runs when the export carries the "figures" feature tag (see main.gd).

const BOSSES := [["Voltmaw", "shock", "d_meadow"], ["Frostbite", "water", "d_north"], ["Slagworm", "fire", "d_east"], ["Smog Wraith", "air", "d_south"], ["The Foreman", "shock", "d_west"]]
const MINIONS := [["Scrap Gremlin", "swarmer"], ["Rust Chomper", "biter"], ["Blocker", "blocker"], ["Pipe Bomber", "bomber"], ["Weld Medic", "healer"], ["Riot Shield Rig", "shielder"], ["Scrap Drone", "flyer"]]
const CYCLE := ["idle", "charge", "hurt", "taunt", "roar"]
const SPACING := 3.7
const HOLD := 1.5

var cam: Camera3D
var rigs: Array = []
var labels: Array = []
var step: Array = []
var paused := false
var timer := 0.0
var hint: Label


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -25, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15151a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1d6")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	add_child(we)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 44.0
	cam.far = 200.0
	add_child(cam)
	cam.position = Vector3(0, 19.5, 10.5)
	cam.look_at(Vector3(0, 0.0, 0.6), Vector3.UP)
	var floor_mesh := Models.add(self, Models.box(Vector3(SPACING * 3 + 1.4, 0.4, SPACING * 4 + 1.0), 0.1, 0.1), Models.mat(Color("3a3d45"), 0.0, 0.9), Vector3(0, -0.25, 0))
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var all: Array = []
	for b in BOSSES:
		all.append({"name": b[0], "node": Models.enemy(b[1], b[2], 1.0).node, "col": Models.ELEMENT_COLORS[b[1]]})
	for m in MINIONS:
		var mn: Node3D = Models.minion(m[1]).node
		mn.scale = Vector3.ONE * 1.5
		all.append({"name": m[0], "node": mn, "col": Color("ff2d95")})
	for i in all.size():
		var d: Dictionary = all[i]
		var holder := Node3D.new()
		holder.position = Vector3((i % 3 - 1.0) * SPACING, 0.0, (i / 3 - 1.5) * SPACING)
		add_child(holder)
		Models.add(holder, Models.cyl(1.4, 1.44, 0.1, 36), Models.mat(Color("0e0e12"), 0.0, 0.9), Vector3(0, 0.0, 0))
		Models.add(holder, Models.cyl(1.3, 1.34, 0.12, 36), Models.vivid(d.col, 0.35, 0.6), Vector3(0, 0.02, 0))
		var fig: Node3D = d.node
		holder.add_child(fig)
		var inner := fig.find_child("skin", true, false)
		var model: Node3D = inner.get_parent() if inner != null else fig
		rigs.append(Poses.rig(model))
		var l := Label3D.new()
		l.text = d.name
		l.font_size = 64
		l.pixel_size = 0.0042
		l.outline_size = 16
		l.outline_modulate = Color("0e0e12")
		l.position = Vector3(0, 0.05, 1.7)
		l.rotation_degrees = Vector3(-90, 0, 0)
		holder.add_child(l)
		var pl := Label3D.new()
		pl.font_size = 64
		pl.pixel_size = 0.0046
		pl.outline_size = 14
		pl.outline_modulate = Color("0e0e12")
		pl.modulate = Color("ffd400")
		pl.position = Vector3(0, 0.05, 2.15)
		pl.rotation_degrees = Vector3(-90, 0, 0)
		holder.add_child(pl)
		labels.append(pl)
		step.append(i % CYCLE.size())
	var layer := CanvasLayer.new()
	add_child(layer)
	hint = Label.new()
	hint.anchor_right = 1.0
	hint.offset_top = 14
	hint.offset_bottom = 120
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 28)
	hint.add_theme_color_override("font_outline_color", Color("0e0e12"))
	hint.add_theme_constant_override("outline_size", 10)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hint)
	_next_poses(0.01)


func _next_poses(seconds: float) -> void:
	for i in rigs.size():
		var pose: String = CYCLE[step[i] % CYCLE.size()]
		Poses.go(self, rigs[i], pose, seconds)
		labels[i].text = pose.to_upper()
		step[i] += 1
	hint.text = "BOSSES AND MINIONS\n" + ("paused: tap to play" if paused else "tap to pause")


func _process(delta: float) -> void:
	if paused:
		return
	timer += delta
	if timer >= HOLD:
		timer = 0.0
		_next_poses(0.4)


func _unhandled_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		paused = not paused
		hint.text = "BOSSES AND MINIONS\n" + ("paused: tap to play" if paused else "tap to pause")
