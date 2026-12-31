extends SceneTree
## Record actual skin positions with matched clay views for the volume study.
const Studio := preload("res://examples/face_workshop/studio.gd")
const ANGLES := ["front", "quarter", "profile"]
var stage := Studio.new()
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var out: String


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0].path_join("clay")
	assert(DirAccess.make_dir_recursive_absolute(out) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.viewport.size = Vector2i(800, 870)
	stage.camera.environment.background_color = Color("232d3a")
	stage.camera.size = .48
	stage.set_mode(1)
	root.add_child(stage)
	await process_frame
	for age in [25, 40, 55, 70, 85]:
		for i in 25:
			var edits := BTFaces.Controls.new()
			edits.age_years = age
			await capture(i, edits, "%02d-%d" % [i, age])
	if "--patterns" in args:
		var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		for name in table:
			var edits := BTFaces.Controls.new()
			edits.age_years = 85.
			for key in table[name]:
				assert(key in BTFaces.TRAITS)
				edits.set(key, table[name][key])
			await capture(9, edits, name)
	stage.free()
	quit()


func capture(index: int, edits: BTFaces.Controls, key: String) -> void:
	var prefix := out.path_join(key)
	if FileAccess.file_exists(prefix + ".bin"):
		return
	var person := people.child("port/%02d" % index)
	var points := faces.generate_vertices(person, edits)
	var head := MeshInstance3D.new()
	head.mesh = faces._mesh(points, person, faces.get_traits(person, edits))
	stage.replace_head(head)
	if not FileAccess.file_exists(out.path_join("triangles.bin")):
		var skin := faces._surfaces.surfaces[0]
		var triangles := PackedInt32Array()
		for j in skin.indices:
			triangles.append(skin.source[j])
		write(out.path_join("triangles.bin"), triangles.to_byte_array())
	for angle in ANGLES.size():
		stage.pivot.position = Vector3([0., .029, .055][angle], Studio.CENTER_Y + .038, 0)
		stage.orient(angle)
		await RenderingServer.frame_post_draw
		var image := stage.viewport.get_texture().get_image()
		assert(image.get_size() == Vector2i(800, 870))
		assert(image.save_png(prefix + "-" + ANGLES[angle] + ".png") == OK)
	write(prefix + ".bin", points.slice(0, 14062).to_byte_array())
	print("Captured ", key)


func write(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(data)
	file.close()
