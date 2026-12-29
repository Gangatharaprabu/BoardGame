class_name Poses
extends RefCounted
## Poses for the static figure models. A model is cut into a few big meshes, so the pose code splits the arms into a left
## and a right arm (by position), hangs each on a shoulder pivot, hangs the head on a neck pivot, and swings those plus the
## whole body. It cannot bend an elbow or move the legs.

const HEAD_PARTS := ["helmet", "visor", "flame_eyes", "brows", "jaw", "horn", "guard", "crown"]
const HELD_PARTS := ["megaphone", "baton", "baton_tip"]

## degrees; forward is positive. arms_l / arms_r are the left and right arm.
const SET := {
	"idle": {"arms_l": 0.0, "arms_r": 0.0, "nod": 0.0, "tilt": 0.0, "lean": 0.0, "roll": 0.0, "lift": 0.0, "squash": 1.0},
	"charge": {"arms_l": 40.0, "arms_r": 100.0, "nod": 16.0, "tilt": 0.0, "lean": 20.0, "roll": 0.0, "lift": 0.0, "squash": 1.0},
	"hurt": {"arms_l": -30.0, "arms_r": -26.0, "nod": 10.0, "tilt": 20.0, "lean": -16.0, "roll": 6.0, "lift": 0.0, "squash": 0.92},
	"taunt": {"arms_l": 25.0, "arms_r": 165.0, "nod": -6.0, "tilt": -14.0, "lean": -4.0, "roll": -6.0, "lift": 0.0, "squash": 1.0},
	"roar": {"arms_l": 150.0, "arms_r": 150.0, "nod": -18.0, "tilt": 0.0, "lean": -8.0, "roll": 0.0, "lift": 0.1, "squash": 1.0},
}


## Finds the figure's model (the glb root that holds skin, arms, helmet...) inside a node from Models.enemy / Models.minion.
static func rig_for(root: Node3D) -> Dictionary:
	var skin := root.find_child("skin", true, false)
	var model: Node3D = skin.get_parent() if skin != null else null
	if model == null:
		var all := root.find_children("*", "MeshInstance3D", true, false)
		if all.is_empty():
			return {}
		model = (all[0] as Node).get_parent() as Node3D
	return rig(model)


## Cuts a figure into arm and head pivots once. arm_l, arm_r and head are null for pieces the figure does not have.
static func rig(model: Node3D) -> Dictionary:
	var out := {"model": model, "arm_l": null, "arm_r": null, "head": null, "y": model.position.y, "sy": model.scale.y, "tw": null}
	var arms := _find(model, "arms")
	var helmet := _find(model, "helmet")
	var body := _find(model, "skin")
	if arms == null or body == null:
		return out
	var top := arms.get_aabb().end.y
	var shoulder := Vector3(0, top - 0.12 * (top - body.get_aabb().position.y), 0)
	var parent := arms.get_parent()
	var pl := Node3D.new()
	var pr := Node3D.new()
	parent.add_child(pl)
	parent.add_child(pr)
	pl.position = shoulder
	pr.position = shoulder
	for n in ["arms", "hands"]:
		var mi := _find(model, n)
		if mi == null:
			continue
		var halves := _split_halves(mi.mesh)
		if halves.size() == 2:
			var other: MeshInstance3D = mi.duplicate()
			other.mesh = halves[1]
			mi.mesh = halves[0]
			mi.reparent(pl, false)
			mi.position -= shoulder
			pr.add_child(other)
			other.position = -shoulder
		else:
			mi.reparent(pr, false)
			mi.position -= shoulder
	for n in HELD_PARTS:
		var held := _find(model, n)
		if held != null:
			held.reparent(pr, false)
			held.position -= shoulder
	out.arm_l = pl
	out.arm_r = pr
	var neck := Vector3(0, helmet.get_aabb().position.y if helmet != null else top, 0)
	var ph := Node3D.new()
	parent.add_child(ph)
	ph.position = neck
	for n in HEAD_PARTS:
		var part := _find(model, n)
		if part != null:
			part.reparent(ph, false)
			part.position -= neck
	out.head = ph
	return out


## Moves a rigged figure into a pose over `seconds` (0 is at once). Returns the tween, or null.
static func go(host: Node, r: Dictionary, pose: String, seconds: float) -> Tween:
	if r.is_empty() or not is_instance_valid(r.model):
		return null
	var p: Dictionary = SET.get(pose, SET.idle)
	var m: Node3D = r.model
	if r.tw != null and (r.tw as Tween).is_valid():
		(r.tw as Tween).kill()
	if seconds <= 0.0:
		if r.arm_l != null:
			r.arm_l.rotation_degrees = Vector3(-float(p.arms_l), 0, 0)
			r.arm_r.rotation_degrees = Vector3(-float(p.arms_r), 0, 0)
			r.head.rotation_degrees = Vector3(float(p.nod), 0, float(p.tilt))
		m.rotation_degrees = Vector3(float(p.lean), m.rotation_degrees.y, float(p.roll))
		m.position.y = float(r.y) + float(p.lift)
		m.scale.y = float(r.sy) * float(p.squash)
		return null
	var tw := host.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if r.arm_l != null:
		tw.tween_property(r.arm_l, "rotation_degrees", Vector3(-float(p.arms_l), 0, 0), seconds)
		tw.tween_property(r.arm_r, "rotation_degrees", Vector3(-float(p.arms_r), 0, 0), seconds)
		tw.tween_property(r.head, "rotation_degrees", Vector3(float(p.nod), 0, float(p.tilt)), seconds)
	tw.tween_property(m, "rotation_degrees", Vector3(float(p.lean), m.rotation_degrees.y, float(p.roll)), seconds)
	tw.tween_property(m, "position:y", float(r.y) + float(p.lift), seconds)
	tw.tween_property(m, "scale:y", float(r.sy) * float(p.squash), seconds)
	r.tw = tw
	return tw


## Pose straight away (used by the screenshot hooks).
static func apply(model: Node3D, pose: String) -> void:
	go(null, rig(model), pose, 0.0)


static func _find(model: Node3D, part: String) -> MeshInstance3D:
	return model.find_child(part, true, false) as MeshInstance3D


## Splits a mesh into its left and right halves by triangle position, keeping the colours. Returns [] if it cannot.
static func _split_halves(mesh: Mesh) -> Array:
	if not (mesh is ArrayMesh) or mesh.get_surface_count() == 0:
		return []
	var cx: float = mesh.get_aabb().get_center().x
	var halves := [ArrayMesh.new(), ArrayMesh.new()]
	for sidx in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(sidx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size()))
		var side := [PackedInt32Array(), PackedInt32Array()]
		for t in range(0, idx.size() - 2, 3):
			var c := (verts[idx[t]].x + verts[idx[t + 1]].x + verts[idx[t + 2]].x) / 3.0
			var k := 0 if c < cx else 1
			side[k].append(idx[t])
			side[k].append(idx[t + 1])
			side[k].append(idx[t + 2])
		for k in 2:
			if side[k].is_empty():
				continue
			var a := arrays.duplicate()
			a[Mesh.ARRAY_INDEX] = side[k]
			(halves[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var mt: Material = mesh.surface_get_material(sidx)
			if mt != null:
				(halves[k] as ArrayMesh).surface_set_material((halves[k] as ArrayMesh).get_surface_count() - 1, mt)
	if (halves[0] as ArrayMesh).get_surface_count() == 0 or (halves[1] as ArrayMesh).get_surface_count() == 0:
		return []
	return halves
