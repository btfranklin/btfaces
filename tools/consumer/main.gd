extends Node3D


func _ready() -> void:
	var person := Seedpath.create(42).child("person", "captain")
	var faces := BTFaces.new()
	var edits := BTFaces.Controls.new()
	edits.age_years = 73
	edits.asymmetry = .85
	var traits := faces.get_traits(person, edits)
	if traits.age_years != 73 or traits.asymmetry != .85 or not traits.has("skin_tone"):
		get_tree().quit(1)
		return
	var head := faces.generate(person, edits)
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
