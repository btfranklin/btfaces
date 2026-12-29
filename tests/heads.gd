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
		var head: BTFaces.Articulated = generate.call(seed)
		assert(head.transform == Transform3D.IDENTITY and head.get_parent() == null)
		var mesh := head.mesh as ArrayMesh
		check_motion(head)
		check_surface(mesh, head.rig.get_bone_count())
		if layout != BTFaces.RobotLayout.GENERATED:
			assert(mesh.resource_name == BTFaces.RobotLayout.find_key(layout).to_pascal_case())
			assert(mesh.surface_find_by_name("Optics") >= 0)
			var glass := mesh.surface_find_by_name("Glass elements")
			assert(glass >= 0 and mesh.surface_get_material(glass) is ShaderMaterial)
			var arrays := mesh.surface_get_arrays(glass)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			assert(uv.size() == arrays[Mesh.ARRAY_VERTEX].size())
			for point in uv:
				assert(point.is_finite() and point.length() <= 1.001)
		if layout == BTFaces.RobotLayout.DOME:
			check_dome_clearance(head)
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


func check_motion(head: BTFaces.Articulated):
	var rig := head.rig
	var mesh := head.mesh
	assert(head.get_node(head.skeleton) == rig)
	assert(rig.get_bone_count() > 1 and head.skin.get_bind_count() == rig.get_bone_count())
	assert(not head.playing and not head.is_processing())
	assert(head.sample_at(1.15))
	var sample: Array[Transform3D] = []
	for i in rig.get_bone_count():
		sample.append(rig.get_bone_pose(i))
	assert(head.sample_at(4.))
	assert(head.sample_at(1.15 + BTFaces.Articulated.PERIOD))
	for i in rig.get_bone_count():
		assert(rig.get_bone_pose(i).is_equal_approx(sample[i]))
	if head.name == "Skull":
		assert(head.set_jaw(1.))
		var jaw := rig.get_bone_pose(rig.find_bone("Mandible"))
		var incisor := Vector3(0, -.060, -.014)
		assert((jaw * incisor).y < incisor.y - .025)
		assert(not head.set_jaw(1.1) and head.jaw_open == 1.)
		assert(not head.set_controls(Vector2.ZERO))
	else:
		assert(head.set_controls(Vector2(1., -1.), 1., 1.))
		assert(not head.set_controls(Vector2(NAN, 0)))
		assert(not head.set_jaw(.5))
	assert(rig.get_bone_pose(0) == Transform3D.IDENTITY)
	for i in range(1, rig.get_bone_count()):
		var pose := rig.get_bone_pose(i)
		assert(pose.is_finite() and is_equal_approx(pose.basis.determinant(), 1.))
		assert(not pose.is_equal_approx(Transform3D.IDENTITY))
	head.reset_pose()
	assert(head.mesh == mesh and head.transform == Transform3D.IDENTITY)
	for i in rig.get_bone_count():
		assert(rig.get_bone_pose(i).is_equal_approx(Transform3D.IDENTITY))


func check_surface(mesh: ArrayMesh, joint_count: int):
	assert(mesh.get_surface_count() > 0)
	for i in mesh.get_surface_count():
		assert(mesh.surface_get_material(i))
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		assert(weights.size() == points.size() * 4 and weights.size() == bones.size())
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		assert(points.size() > 0 and points.size() == normals.size() and points.size() == colors.size())
		assert(indices.size() > 0 and indices.size() % 3 == 0)
		for j in points.size():
			assert(weights[j*4] == 1. and bones[j*4] >= 0 and bones[j*4] < joint_count)
			assert(points[j].is_finite() and absf(normals[j].length() - 1.) < .001)
		for j in range(0, indices.size(), 3):
			var joint := bones[4*indices[j]]
			assert(joint == bones[4*indices[j + 1]] and joint == bones[4*indices[j + 2]])
			var a := points[indices[j]]
			var b := points[indices[j + 1]]
			var c := points[indices[j + 2]]
			assert((b - a).cross(c - a).length() > 1e-12)


# The cover is cylindrical below the equator, spherical above it. Check
# the moving camera against both the cover and the top of the table.
func check_dome_clearance(head: BTFaces.Articulated):
	var mesh := head.mesh as ArrayMesh
	var cover := mesh.surface_get_arrays(mesh.surface_find_by_name("Canopy"))
	var bounds := AABB()
	for point: Vector3 in cover[Mesh.ARRAY_VERTEX]:
		bounds = bounds.expand(point)
	var radius := bounds.size.x * .5
	var center := Vector3(0, bounds.end.y - radius, bounds.get_center().z)
	var trunnion := head.rig.find_bone("Trunnion")
	for pitch: float in [-1., 0., 1.]:
		assert(head.set_controls(Vector2(1., pitch)))
		var pose := head.rig.get_bone_global_pose(trunnion)
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			for i in points.size():
				if bones[4*i] != trunnion:
					continue
				var p := pose * points[i]
				assert(p.y > -.013)
				var delta := p-center
				delta.y = maxf(0., delta.y)
				assert(delta.length() < radius)
