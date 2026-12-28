extends Node3D


func _ready() -> void:
	var person := Seedpath.create(42).child("person", "captain")
	var faces := BTFaces.new()
	var edits := BTFaces.Controls.new()
	edits.age_years = 73
	edits.contour_strength = .875
	edits.cheek_fullness = .5
	edits.asymmetry = .85
	edits.hair_style = "parted"
	edits.beard_style = "full"
	edits.thinning = .1
	edits.brow_density = .75
	edits.lash_length = .6
	var traits := faces.get_traits(person, edits)
	if traits.age_years != 73 or traits.asymmetry != .85 or not traits.has("skin_tone"):
		get_tree().quit(1)
		return
	if traits.contour_strength != .875 or traits.cheek_fullness != .5:
		get_tree().quit(1)
		return
	var shaped := faces.generate_vertices(person, edits)
	edits.contour_strength = 0
	if shaped == faces.generate_vertices(person, edits):
		get_tree().quit(1)
		return
	edits.contour_strength = .875
	var head := faces.generate_portrait(person, edits)
	if not head:
		get_tree().quit(1)
		return
	add_child(head)
	var mesh := head.mesh
	if not mesh is ArrayMesh or mesh.get_surface_count() == 0:
		get_tree().quit(1)
		return

	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var skin := mesh.surface_get_material(0)
	for key in ["pigment", "maturity", "undertone", "freckling", "marks", "grain", "lines"]:
		var value: Variant = skin.get_shader_parameter(key)
		if value == null:
			get_tree().quit(1)
			return
		digest.update(var_to_bytes(value))
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if points.is_empty() or indices.is_empty() or indices.size() % 3 != 0:
			get_tree().quit(1)
			return
		if i == 0:
			var rest: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
			if rest.size() != points.size() * 3:
				get_tree().quit(1)
				return
			digest.update(rest.to_byte_array())
		digest.update(points.to_byte_array())
		digest.update(indices.to_byte_array())
	for layer in ["brows", "lashes", "scalp", "beard"]:
		var child := head.get_node_or_null(layer) as MeshInstance3D
		if not child or not child.visible or not child.mesh is ArrayMesh or child.mesh.get_surface_count() == 0:
			get_tree().quit(1)
			return
		digest.update(layer.to_utf8_buffer())
		for i in child.mesh.get_surface_count():
			var arrays := child.mesh.surface_get_arrays(i)
			if arrays[Mesh.ARRAY_VERTEX].is_empty() or not child.mesh.surface_get_material(i):
				get_tree().quit(1)
				return
			for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX, Mesh.ARRAY_COLOR]:
				digest.update(var_to_bytes(arrays[slot]))
	var neutral := head.get_pose()
	if not head.set_pose("smile", {"gaze_x": .2}) or not head.sample_at(.75):
		get_tree().quit(1)
		return
	head.play()
	head.pause()
	if head.playing or head.get_pose().gaze_x != .2 or head.mesh != mesh:
		get_tree().quit(1)
		return
	head.reset_pose()
	if head.get_pose() != neutral:
		get_tree().quit(1)
		return
	head.set_pose("smile")
	var cache := BTFaces.PortraitCache.new(2)
	var job := faces.prepare(cache, person, edits, 2)
	while not job.advance():
		await get_tree().process_frame
	var small := faces.generate_portrait(person, edits, 2, cache)
	if not small or cache.hits != 1 or small.detail_level != 2:
		get_tree().quit(1)
		return
	small.set_pose("concern")
	for i in [2, 3, 1]:
		small.set_detail(i)
		if small.mesh.get_surface_count() != 5 or small.mesh.surface_get_array_len(0) >= mesh.surface_get_array_len(0):
			get_tree().quit(1)
			return
		digest.update(small.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].to_byte_array())
	small.free()
	cache.clear()
	var generators := [faces.generate_head.bind(BTFaces.HeadType.SKULL)]
	for layout in BTFaces.RobotLayout.values():
		generators.append(faces.generate_robot.bind(layout))
	for generate: Callable in generators:
		var rigid: BTFaces.Articulated = generate.call(person)
		if not rigid or not rigid.mesh or rigid.mesh.get_surface_count() == 0:
			get_tree().quit(1)
			return
		if not rigid.sample_at(1.25) or rigid.rig.get_bone_count() < 2:
			get_tree().quit(1)
			return
		for i in rigid.rig.get_bone_count():
			digest.update(var_to_bytes(rigid.rig.get_bone_pose(i)))
		for i in rigid.mesh.get_surface_count():
			var arrays := rigid.mesh.surface_get_arrays(i)
			for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				digest.update(var_to_bytes(arrays[slot]))
		rigid.free()
	print("BTFaces mesh ", digest.finish().hex_encode())
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		await portrait(args[0])
	else:
		get_tree().quit()


func portrait(path: String) -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, -.068, -.6)
	camera.rotation.y = PI
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .42
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("232d3a")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d4e0ff")
	camera.environment.ambient_light_energy = .48
	get_viewport().msaa_3d = Viewport.MSAA_2X
	add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-28, 152, 0)
	light.light_energy = 1.35
	add_child(light)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	get_tree().quit(int(image.save_png(path) != OK))
