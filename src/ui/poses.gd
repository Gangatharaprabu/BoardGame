class_name Poses
extends RefCounted
## Poses for the static figure models. The models are cut into a few big pieces (arms, head, body), so a pose moves
## those pieces and the whole body: it cannot bend a single elbow.

const HEAD_PARTS := ["helmet", "visor", "flame_eyes", "brows", "jaw", "horn", "guard", "crown", "megaphone_head"]
const ARM_PARTS := ["arms", "hands", "megaphone", "pads", "baton", "baton_tip"]

## name -> {arms: degrees (forward is positive), head_nod, head_tilt, lean (x), roll (z), lift, squash}
const SET := {
	"idle": {"arms": 0.0, "nod": 0.0, "tilt": 0.0, "lean": 0.0, "roll": 0.0, "lift": 0.0, "squash": 1.0},
	"roar": {"arms": 150.0, "nod": -18.0, "tilt": 0.0, "lean": -8.0, "roll": 0.0, "lift": 0.1, "squash": 1.0},
	"charge": {"arms": 75.0, "nod": 16.0, "tilt": 0.0, "lean": 20.0, "roll": 0.0, "lift": 0.0, "squash": 1.0},
	"hurt": {"arms": -28.0, "nod": 10.0, "tilt": 20.0, "lean": -16.0, "roll": 6.0, "lift": 0.0, "squash": 0.9},
	"taunt": {"arms": 38.0, "nod": -6.0, "tilt": -16.0, "lean": -4.0, "roll": -8.0, "lift": 0.0, "squash": 1.0},
}


static func apply(model: Node3D, pose: String) -> void:
	var p: Dictionary = SET.get(pose, SET.idle)
	var body := _find(model, "skin")
	var arms := _find(model, "arms")
	var helmet := _find(model, "helmet")
	if body == null or arms == null:
		return
	var top := _top(arms)
	var neck := _bottom(helmet) if helmet != null else top
	# the arms swing about the shoulder, the head about the neck
	_pivot(model, ARM_PARTS, Vector3(0, top - 0.12 * (top - _bottom(body)), 0), Vector3(-float(p.arms), 0, 0))
	_pivot(model, HEAD_PARTS, Vector3(0, neck, 0), Vector3(float(p.nod), 0, float(p.tilt)))
	model.rotation_degrees.x += float(p.lean)
	model.rotation_degrees.z += float(p.roll)
	model.position.y += float(p.lift)
	model.scale.y *= float(p.squash)


static func _find(model: Node3D, part: String) -> MeshInstance3D:
	return model.find_child(part, true, false) as MeshInstance3D


static func _top(mi: MeshInstance3D) -> float:
	return mi.get_aabb().end.y


static func _bottom(mi: MeshInstance3D) -> float:
	return mi.get_aabb().position.y


static func _pivot(model: Node3D, names: Array, at: Vector3, rot_deg: Vector3) -> void:
	var piv := Node3D.new()
	var first: Node = null
	for n in names:
		var part := model.find_child(n, true, false)
		if part != null and part.get_parent() != null:
			first = part.get_parent() if first == null else first
	if first == null:
		return
	first.add_child(piv)
	piv.position = at
	for n in names:
		var part := model.find_child(n, true, false) as Node3D
		if part != null and part != piv:
			part.reparent(piv, false)
			part.position -= at
	piv.rotation_degrees = rot_deg


## Cuts a figure into arm and head pivots once, so it can be posed and animated afterwards.
## Returns {model, arm, head, y, sy}; arm and head are null for figures without those pieces (a barricade, a drone).
static func rig(model: Node3D) -> Dictionary:
	var arms := _find(model, "arms")
	var helmet := _find(model, "helmet")
	var body := _find(model, "skin")
	var out := {"model": model, "arm": null, "head": null, "y": model.position.y, "sy": model.scale.y}
	if arms != null and body != null:
		var top := _top(arms)
		out.arm = _pivot_node(model, ARM_PARTS, Vector3(0, top - 0.12 * (top - _bottom(body)), 0))
		out.head = _pivot_node(model, HEAD_PARTS, Vector3(0, _bottom(helmet) if helmet != null else top, 0))
	return out


static func _pivot_node(model: Node3D, names: Array, at: Vector3) -> Node3D:
	var first: Node = null
	for n in names:
		var part := model.find_child(n, true, false)
		if part != null:
			first = part.get_parent()
			break
	if first == null:
		return null
	var piv := Node3D.new()
	first.add_child(piv)
	piv.position = at
	for n in names:
		var part := model.find_child(n, true, false) as Node3D
		if part != null and part != piv:
			part.reparent(piv, false)
			part.position -= at
	return piv


## Moves a rigged figure into a pose over `seconds`.
static func go(host: Node, r: Dictionary, pose: String, seconds: float) -> void:
	var p: Dictionary = SET.get(pose, SET.idle)
	var m: Node3D = r.model
	var tw := host.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if r.arm != null:
		tw.tween_property(r.arm, "rotation_degrees", Vector3(-float(p.arms), 0, 0), seconds)
	if r.head != null:
		tw.tween_property(r.head, "rotation_degrees", Vector3(float(p.nod), 0, float(p.tilt)), seconds)
	tw.tween_property(m, "rotation_degrees", Vector3(float(p.lean), m.rotation_degrees.y, float(p.roll)), seconds)
	tw.tween_property(m, "position:y", float(r.y) + float(p.lift), seconds)
	tw.tween_property(m, "scale:y", float(r.sy) * float(p.squash), seconds)
