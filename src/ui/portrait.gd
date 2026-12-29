class_name Portrait
extends Control
## A live 3D figure on a splash of paint, for popups: the boss, a minion or a tower, seen from the front.
## It owns a tiny transparent 3D world, so it can sit anywhere in the UI.

const INK := Color("0e0e12")

var _model: Node3D
var _paint: Color
var _seed: int
var _yaw: float
var _poses: Array = []
var _pose_i := 0
var _pose_t := 0.0
var _rig: Dictionary = {}
var _vp: SubViewport
var _cam: Camera3D
var _blob: PackedVector2Array = PackedVector2Array()
var _drops: Array = []


## model: the figure. paint: splash colour. yaw (degrees) turns it; poses is a list it cycles through slowly.
func setup(model: Node3D, paint: Color, seed_: int, min_h: float, yaw := 0.0, poses: Array = []) -> Portrait:
	_model = model
	_paint = paint
	_seed = seed_
	_yaw = yaw
	_poses = poses
	_pose_i = seed_ % maxi(1, poses.size())
	custom_minimum_size = Vector2(0, min_h)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var n := 14
	var radii := []
	for i in n:
		radii.append(0.34 + 0.14 * rng.randf() + (0.14 if i % 3 == 0 else 0.0))
	_blob_radii = radii
	for k in 4:
		_drops.append([rng.randf() * TAU, 0.46 + rng.randf() * 0.06, 2.5 + rng.randf() * 3.5])
	if _model == null:
		return  # an empty slot: just the paint
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffffff")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.0
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)
	_vp.add_child(_model)
	_model.rotation_degrees = Vector3(0, _yaw, 0)
	if not _poses.is_empty():
		_rig = Poses.rig_for(_model)
		Poses.go(self, _rig, _poses[_pose_i], 0.0)
		_pose_t = 0.0
	_vp.size_changed.connect(_frame)
	resized.connect(queue_redraw)
	_frame.call_deferred()


var _blob_radii: Array = []


## Point the camera at the figure from the front and a little above, and zoom so all of it fits.
func _process(delta: float) -> void:
	if _poses.size() < 2 or _rig.is_empty() or not is_visible_in_tree():
		return
	_pose_t += delta
	if _pose_t >= 1.7:
		_pose_t = 0.0
		_pose_i = (_pose_i + 1) % _poses.size()
		Poses.go(self, _rig, _poses[_pose_i], 0.4)


func _frame() -> void:
	if _model == null or _cam == null or not is_inside_tree():
		return
	var dir := Vector3(0, 0.3, 1.0).normalized()
	_cam.global_position = dir * 20.0
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var inv := _cam.global_transform.affine_inverse()
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.material_override != null and m.mesh is PlaneMesh:
			continue
		var bb := m.get_aabb()
		for c in 8:
			var corner := bb.position + bb.size * Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1)
			var p := inv * (m.global_transform * corner)
			lo = lo.min(Vector2(p.x, p.y))
			hi = hi.max(Vector2(p.x, p.y))
	if hi.x < lo.x:
		return
	var aspect := maxf(0.2, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))
	var ext := maxf((hi.y - lo.y), (hi.x - lo.x) / aspect) * 1.02
	_cam.size = maxf(ext, 0.2)
	var mid := (lo + hi) * 0.5
	_cam.global_position += _cam.global_transform.basis.x * mid.x + _cam.global_transform.basis.y * mid.y


func _draw() -> void:
	if _blob_radii.is_empty():
		return
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var pts := PackedVector2Array()
	var n := _blob_radii.size()
	var steps := 6
	for i in n * steps:
		var f := float(i) / steps
		var i0 := int(f) % n
		var t := f - floorf(f)
		t = (1.0 - cos(t * PI)) * 0.5
		var rad: float = lerpf(_blob_radii[i0], _blob_radii[(i0 + 1) % n], t)
		var a := float(i) / (n * steps) * TAU
		var r: float = rad * s * 0.98
		pts.append(c + Vector2(cos(a) * r * (size.x / s) * 0.92, sin(a) * r * (size.y / s) * 0.92))
	draw_colored_polygon(pts, _paint)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, INK, 3.0, true)
	for d in _drops:
		var p := c + Vector2(cos(d[0]) * d[1] * s * (size.x / s), sin(d[0]) * d[1] * s * (size.y / s))
		draw_circle(p, d[2] + 1.5, INK)
		draw_circle(p, d[2], _paint)
