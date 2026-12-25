class_name Paint
extends RefCounted
## Materials that use the baked textures in assets/tex (see tools/gen_textures.gd), plus a dark outline and a soft rim light.
## Meshes with real UVs (Lathe shapes) use them directly; everything else is wrapped with triplanar mapping so any shape works.

static var _tex := {}


static func _load(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := "res://assets/tex/%s.png" % name
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]


## kind: a texture name. tint multiplies the colour (use white for the painted ones). scale is how often the texture repeats
## per unit. uv=true uses the mesh's own UVs (for lathe shapes), otherwise triplanar.
static func mat(kind: String, tint := Color.WHITE, scale := 1.0, uv := false, rough := 0.7, metal := 0.0, glow := 0.0, relief := 1.0, outline := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	var t := _load(kind)
	if t != null:
		m.albedo_texture = t
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var n := _load(kind + "_n")
		if n != null and relief > 0.0:
			m.normal_enabled = true
			m.normal_texture = n
			m.normal_scale = relief
		if uv:
			m.uv1_scale = Vector3(scale, scale, 1.0)
		else:
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(scale, scale, scale)
			m.uv1_world_triplanar = false
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = glow
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	if outline > 0.0:
		m.next_pass = _outline(outline)
	return m


static var _outlines := {}


static func _outline(width: float) -> StandardMaterial3D:
	var key := int(width * 1000.0)
	if not _outlines.has(key):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = Color(0.1, 0.05, 0.04)
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = width
		_outlines[key] = o
	return _outlines[key]


## Adds a mesh with a material at a position.
static func part(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi
