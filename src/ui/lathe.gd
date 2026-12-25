class_name Lathe
extends RefCounted
## Smooth revolved meshes (pots, columns, torsos, heads, domes) with proper UVs and smooth normals.
## A profile is a list of Vector2(radius, height) from the bottom to the top. Radius 0 at the ends closes the shape.
## u runs round the shape, v runs up the profile.

static var _cache := {}


## `pleats` bends the radius with the angle (cloth folds, flutes): radius * (1 + depth * sin(count * angle)).
## `squash` stretches x and z separately so a round profile can become an oval body.
static func mesh(profile: Array, segments := 40, pleat_depth := 0.0, pleat_count := 0, squash := Vector2.ONE) -> ArrayMesh:
	# profiles run bottom to top; flip one written top to bottom so the surface faces outward
	if profile.size() > 1 and (profile[0] as Vector2).y > (profile[profile.size() - 1] as Vector2).y:
		profile = profile.duplicate()
		profile.reverse()
	var n := profile.size()
	var lens := PackedFloat32Array([0.0])
	for i in range(1, n):
		lens.append(lens[i - 1] + (profile[i] - profile[i - 1]).length())
	var total := maxf(lens[n - 1], 0.0001)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in segments + 1:
		var a := TAU * float(j) / float(segments)
		var ca := cos(a)
		var sa := sin(a)
		var mod := 1.0 + pleat_depth * sin(pleat_count * a) if pleat_count > 0 else 1.0
		for i in n:
			var p: Vector2 = profile[i]
			var r := p.x * mod
			verts.append(Vector3(ca * r * squash.x, p.y, sa * r * squash.y))
			uvs.append(Vector2(float(j) / float(segments), lens[i] / total))
			# the surface slope along the profile gives the normal in the (radius, height) plane
			var prev: Vector2 = profile[maxi(i - 1, 0)]
			var next: Vector2 = profile[mini(i + 1, n - 1)]
			var t := next - prev
			var nr := t.y
			var ny := -t.x
			var nl := sqrt(nr * nr + ny * ny)
			if nl < 0.00001:
				nr = 1.0
				ny = 0.0
			else:
				nr /= nl
				ny /= nl
			var nn := Vector3(ca * nr / maxf(squash.x, 0.01), ny, sa * nr / maxf(squash.y, 0.01)).normalized()
			norms.append(nn)
	for j in segments:
		for i in n - 1:
			var a0 := j * n + i
			var b0 := (j + 1) * n + i
			idx.append_array([a0, b0, a0 + 1, b0, b0 + 1, a0 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## Resample a handful of key points into a smooth curve (Catmull-Rom) so profiles can be written with few numbers.
static func smooth(keys: Array, per_span := 6) -> Array:
	var out: Array = []
	var n := keys.size()
	for i in n - 1:
		var p0: Vector2 = keys[maxi(i - 1, 0)]
		var p1: Vector2 = keys[i]
		var p2: Vector2 = keys[i + 1]
		var p3: Vector2 = keys[mini(i + 2, n - 1)]
		for k in per_span:
			var t := float(k) / float(per_span)
			var t2 := t * t
			var t3 := t2 * t
			var v := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			out.append(Vector2(maxf(v.x, 0.0), v.y))
	out.append(keys[n - 1])
	return out


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _cache.has(key):
		_cache[key] = build.call()
	return _cache[key]


## A rounded ball, optionally squashed (use scale on the node for a plain oval).
static func ball(r: float, segments := 28, rings := 16) -> ArrayMesh:
	return _cached("ball%s_%d_%d" % [r, segments, rings], func():
		var p: Array = []
		for i in rings + 1:
			var a := PI * float(i) / float(rings)
			p.append(Vector2(sin(a) * r, -cos(a) * r))
		return mesh(p, segments))


## A tapered, rounded cylinder (limb, post, torch handle). Both ends are softly capped.
static func limb(r_bottom: float, r_top: float, h: float, segments := 18) -> ArrayMesh:
	return _cached("limb%s_%s_%s_%d" % [r_bottom, r_top, h, segments], func():
		var cap := minf(minf(r_bottom, r_top) * 0.6, h * 0.3)
		var p: Array = [Vector2(0, 0), Vector2(r_bottom * 0.7, cap * 0.25), Vector2(r_bottom, cap), Vector2(lerpf(r_bottom, r_top, 0.5) * 1.04, h * 0.5), Vector2(r_top, h - cap), Vector2(r_top * 0.7, h - cap * 0.25), Vector2(0, h)]
		return mesh(smooth(p, 4), segments))


## A cone with a rounded tip (horn, tusk, thorn).
static func cone(r: float, h: float, segments := 14) -> ArrayMesh:
	return _cached("cone%s_%s_%d" % [r, h, segments], func():
		var p: Array = [Vector2(0, 0), Vector2(r, 0), Vector2(r * 0.8, h * 0.3), Vector2(r * 0.45, h * 0.7), Vector2(r * 0.14, h * 0.93), Vector2(0, h)]
		return mesh(smooth(p, 4), segments))


## A curved horn: a chain of tapered rings following a bend. Returns a Node3D of small meshes sharing a material.
static func horn(parent: Node3D, material: Material, length: float, base_r: float, bend_deg: float, pos: Vector3, rot := Vector3.ZERO, steps := 7) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = rot
	parent.add_child(root)
	var cur := Node3D.new()
	root.add_child(cur)
	var seg_len := length / float(steps)
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var r0 := base_r * (1.0 - t0 * 0.92)
		var r1 := base_r * (1.0 - t1 * 0.92)
		var mi := MeshInstance3D.new()
		mi.mesh = limb(r0, r1, seg_len * 1.05, 12)
		mi.material_override = material
		cur.add_child(mi)
		var nxt := Node3D.new()
		nxt.position = Vector3(0, seg_len, 0)
		nxt.rotation_degrees = Vector3(0, 0, -bend_deg / float(steps))
		cur.add_child(nxt)
		cur = nxt
	return root


## Column with a swelling shaft, a base and a lotus-style capital. Height is total.
static func column(r: float, h: float, segments := 28) -> ArrayMesh:
	return _cached("col%s_%s_%d" % [r, h, segments], func():
		var k := h / 10.0
		var p: Array = [Vector2(0, 0), Vector2(r * 1.5, 0), Vector2(r * 1.5, k * 0.5), Vector2(r * 1.2, k * 0.9), Vector2(r * 1.25, k * 1.4), Vector2(r * 0.95, k * 1.8),
			Vector2(r * 1.0, k * 4.0), Vector2(r * 0.92, k * 7.5), Vector2(r * 0.85, k * 8.0), Vector2(r * 1.25, k * 8.4), Vector2(r * 1.55, k * 9.0), Vector2(r * 1.65, k * 9.5), Vector2(r * 1.7, h), Vector2(0, h)]
		return mesh(p, segments))


## A pot: foot, round belly, narrow neck, flared lip. Height 1 at radius 1 (scale it).
static func pot(segments := 36) -> ArrayMesh:
	return _cached("pot%d" % segments, func():
		var keys: Array = [Vector2(0, 0), Vector2(0.38, 0), Vector2(0.4, 0.06), Vector2(0.62, 0.2), Vector2(0.9, 0.45), Vector2(1.0, 0.62), Vector2(0.88, 0.8), Vector2(0.5, 0.95), Vector2(0.42, 1.06), Vector2(0.5, 1.14), Vector2(0.62, 1.2), Vector2(0.58, 1.24), Vector2(0.46, 1.2), Vector2(0.36, 1.12)]
		return mesh(smooth(keys, 5), segments))


## A dome / bell shape, hollow underneath: height 1, radius 1.
static func dome(segments := 32) -> ArrayMesh:
	return _cached("dome%d" % segments, func():
		var p: Array = []
		for i in 13:
			var a := PI * 0.5 * float(i) / 12.0
			p.append(Vector2(cos(a), sin(a)))
		p.reverse()
		p.insert(0, Vector2(1.0, 0.0))
		p.reverse()
		var q: Array = [Vector2(0.0, 0.0)]
		for i in 13:
			var a := PI * 0.5 * float(i) / 12.0
			q.append(Vector2(cos(a), sin(a)))
		q.append(Vector2(0.0, 1.0))
		return mesh(q, segments))
