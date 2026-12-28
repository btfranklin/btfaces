extends SceneTree

const WORLD := 2857927792
const SKULL := BTFaces.HeadType.SKULL
const ROBOT := BTFaces.HeadType.ROBOT


func _initialize():
	var faces := BTFaces.new()
	var root_seed := Seedpath.create(WORLD).child("person")
	var first := root_seed.child("port/00")
	assert(faces.generate_head(null, SKULL) == null)
	assert(faces.generate_head(first, 99 as BTFaces.HeadType) == null)
	assert(faces.generate_robot(null) == null)
	assert(faces.generate_robot(first, 99 as BTFaces.RobotLayout) == null)
	var other := BTFaces.new()
	for kind in [SKULL, ROBOT]:
		check_cast(root_seed, faces.generate_head.bind(kind), other.generate_head.bind(kind))
	var human := faces.generate_head(first)
	assert(human is BTFaces.Portrait and human.set_pose("resting"))
	human.free()
	for layout in BTFaces.RobotLayout.values():
		if layout != BTFaces.RobotLayout.GENERATED:
			check_cast(root_seed, faces.generate_robot.bind(layout), other.generate_robot.bind(layout), layout)
	print("Head generation passed")
	quit()


func check_cast(root_seed: Seedpath.Seed, generate: Callable, regenerate: Callable,
		layout := BTFaces.RobotLayout.GENERATED):
	var first := root_seed.child("port/00")
	var shapes := {}
	for i in 25:
		var seed := root_seed.child("port/%02d" % i)
		var head: MeshInstance3D = generate.call(seed)
		assert(head.transform == Transform3D.IDENTITY and head.get_parent() == null)
		var mesh := head.mesh as ArrayMesh
		check_surface(mesh)
		if layout != BTFaces.RobotLayout.GENERATED:
			assert(mesh.resource_name == BTFaces.RobotLayout.find_key(layout).to_pascal_case())
			assert(mesh.surface_find_by_name("Optics") >= 0)
		if layout == BTFaces.RobotLayout.DOME:
			assert(mesh.surface_get_material(mesh.surface_find_by_name("Canopy")) is ShaderMaterial)
		var bounds := mesh.get_aabb()
		assert(bounds.has_point(Vector3.ZERO))
		assert(bounds.has_point(Vector3(0., -.018, .065)))
		assert(bounds.size.x > .11 and bounds.size.x < .32)
		var signature := mesh.get_faces().to_byte_array()
		assert(not shapes.has(signature))
		shapes[signature] = true
		head.free()
	first.child("body").random().uint32()
	var replay: MeshInstance3D = regenerate.call(Seedpath.from_hash(first.hex))
	var original: MeshInstance3D = generate.call(first)
	assert(replay.mesh != original.mesh)
	assert(shapes.has(replay.mesh.get_faces().to_byte_array()))
	for i in original.mesh.get_surface_count():
		assert(original.mesh.surface_get_arrays(i) == replay.mesh.surface_get_arrays(i))
		assert(original.mesh.surface_get_material(i) != replay.mesh.surface_get_material(i))
	replay.free()
	original.free()


func check_surface(mesh: ArrayMesh):
	assert(mesh.get_surface_count() > 0)
	for i in mesh.get_surface_count():
		assert(mesh.surface_get_material(i))
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		assert(points.size() > 0 and points.size() == normals.size() and points.size() == colors.size())
		assert(indices.size() > 0 and indices.size() % 3 == 0)
		for j in points.size():
			assert(points[j].is_finite() and absf(normals[j].length() - 1.) < .001)
		for j in range(0, indices.size(), 3):
			var a := points[indices[j]]
			var b := points[indices[j + 1]]
			var c := points[indices[j + 2]]
			assert((b - a).cross(c - a).length() > 1e-12)
