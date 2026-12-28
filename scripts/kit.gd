class_name Kit
## Soft clay-like building blocks, so the blockout needs no imported models.

static var _materials := {}
static var _meshes := {}


static func material(color: Color, glow := 0.0, roughness := 0.85) -> StandardMaterial3D:
	var key := [color, glow, roughness]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic_specular = 0.25
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]


static func add(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(color, glow)
	node.position = pos
	parent.add_child(node)
	return node


## A rounded box (superellipsoid). `sharp` near 0 is boxy, 1 is an ellipsoid.
static func soft_box(size: Vector3, sharp := 0.25) -> Mesh:
	return _super(size, sharp, sharp)


## A rounded cylinder standing on its end.
static func soft_disc(radius: float, height: float) -> Mesh:
	return _super(Vector3(radius * 2, height, radius * 2), 0.25, 1.0)


static func ball(radius: float) -> Mesh:
	return _super(Vector3.ONE * radius * 2, 1.0, 1.0)


static func capsule(radius: float, height: float) -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 16
	m.rings = 4
	return m


static func ring(inner: float, outer: float) -> Mesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 32
	m.ring_segments = 8
	return m


static func label(parent: Node3D, text: String, pos: Vector3, size := 48, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.05, 0.1, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.008
	l.position = pos
	parent.add_child(l)
	return l


static func _pow(v: float, e: float) -> float:
	# sin(TAU) is not quite zero; without this the mesh tears at its seam.
	return 0.0 if absf(v) < 1e-6 else signf(v) * pow(absf(v), e)


static func _super(size: Vector3, ev: float, eu: float) -> Mesh:
	var key := [size, ev, eu]
	if _meshes.has(key):
		return _meshes[key]
	const RINGS := 16
	const SEGMENTS := 32
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var h := size / 2.0
	for r in RINGS + 1:
		var v := -PI / 2 + PI * r / RINGS
		for s in SEGMENTS + 1:
			var u := TAU * s / SEGMENTS
			verts.append(Vector3(
				h.x * _pow(cos(v), ev) * _pow(cos(u), eu),
				h.y * _pow(sin(v), ev),
				h.z * _pow(cos(v), ev) * _pow(sin(u), eu)))
			normals.append(Vector3(
				_pow(cos(v), 2 - ev) * _pow(cos(u), 2 - eu) / h.x,
				_pow(sin(v), 2 - ev) / h.y,
				_pow(cos(v), 2 - ev) * _pow(sin(u), 2 - eu) / h.z).normalized())
	for r in RINGS:
		for s in SEGMENTS:
			var a := r * (SEGMENTS + 1) + s
			var b := a + SEGMENTS + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = mesh
	return mesh
