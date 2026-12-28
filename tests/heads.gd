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
	for kind in [SKULL, ROBOT]:
		var shapes := {}
		for i in 25:
			var seed := root_seed.child("port/%02d" % i)
			var head := faces.generate_head(seed, kind)
			assert(head.transform == Transform3D.IDENTITY and head.get_parent() == null)
			var mesh := head.mesh as ArrayMesh
			check_surface(mesh)
			var bounds := mesh.get_aabb()
			assert(bounds.has_point(Vector3.ZERO))
			assert(bounds.has_point(Vector3(0., -.018, .065)))
			assert(bounds.size.x > .11 and bounds.size.x < .32)
			var signature := mesh.get_faces().to_byte_array()
			assert(not shapes.has(signature))
			shapes[signature] = true
			head.free()
		first.child("body").random().uint32()
		var replay := BTFaces.new().generate_head(Seedpath.from_hash(first.hex), kind)
		var original := faces.generate_head(first, kind)
		assert(replay.mesh != original.mesh)
		assert(shapes.has(replay.mesh.get_faces().to_byte_array()))
		for i in original.mesh.get_surface_count():
			assert(original.mesh.surface_get_arrays(i) == replay.mesh.surface_get_arrays(i))
			assert(original.mesh.surface_get_material(i) != replay.mesh.surface_get_material(i))
		replay.free()
		original.free()
	var human := faces.generate_head(first)
	assert(human is BTFaces.Portrait and human.set_pose("resting"))
	human.free()
	for layout in BTFaces.RobotLayout.values():
		var robot := faces.generate_robot(first, layout)
		var mesh := robot.mesh as ArrayMesh
		assert(mesh.surface_find_by_name("Optics") >= 0)
		if layout == BTFaces.RobotLayout.DOME:
			assert(mesh.surface_get_material(mesh.surface_find_by_name("Canopy")) is ShaderMaterial)
		if layout != BTFaces.RobotLayout.GENERATED:
			assert(mesh.resource_name == BTFaces.RobotLayout.find_key(layout).to_pascal_case())
		robot.free()
	print("Head generation passed")
	quit()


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
