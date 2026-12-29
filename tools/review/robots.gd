extends SceneTree
## Render the workshop reference cast with the same pose and lighting on every sheet.
const WORLD := 2857927792
const LAYOUTS := [
	BTFaces.RobotLayout.CYCLOPS, BTFaces.RobotLayout.CLUSTER, BTFaces.RobotLayout.SCANNER,
	BTFaces.RobotLayout.BINOCULAR, BTFaces.RobotLayout.DOME,
	BTFaces.RobotLayout.HAMMERHEAD, BTFaces.RobotLayout.GYROSCOPE,
	BTFaces.RobotLayout.PERISCOPE, BTFaces.RobotLayout.RESONATOR, BTFaces.RobotLayout.SENTINEL,
]
const SIZE := 2500
const STEP := Vector2(484, 456)
const FIRST := Vector2(282, 375)
var faces := BTFaces.new()
var sheet := SubViewport.new()
var camera := Camera3D.new()


func _initialize():
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply an existing output directory after --")
		quit(1)
		return
	sheet.size = Vector2i(SIZE, SIZE)
	sheet.msaa_3d = Viewport.MSAA_4X
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(sheet)
	studio()
	var title := label("", Vector2(65, 47), 58, Color("f4f6fc"))
	label("BTFaces    /    Robot heads", Vector2(65, 17), 24, Color("70e1cf"))
	label("World  %d     /     25 seeds" % WORLD, Vector2(1680, 73), 28, Color("b1c5d6"), 750)
	for i in 25:
		label("port/%02d" % i, cell(i) + Vector2(-100, 188), 25, Color("9dbdd0"), 200, true)
	for i in 6:
		line(Vector2(40, 175 + i * STEP.y), Vector2(2420, 2))
		if i > 0 and i < 5:
			line(Vector2(40 + i * STEP.x, 175), Vector2(2, 2280))
	for layout in LAYOUTS:
		title.text = BTFaces.RobotLayout.find_key(layout).to_pascal_case()
		var cast := Node3D.new()
		sheet.add_child(cast)
		arrange(cast, layout)
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var path := args[0].path_join(title.text + ".png")
		var result := sheet.get_texture().get_image().save_png(path)
		cast.free()
		if result != OK:
			push_error("Could not save " + path)
			quit(1)
			return
		print(path)
	quit()


func studio():
	sheet.add_child(camera)
	camera.rotation.y = PI
	camera.position.z = -1.1
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("131f2d")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d4e0ff")
	camera.environment.ambient_light_energy = .45
	for item in [[Vector3(-31, 148, 0), "fff1e0", 1.10], [Vector3(-16, 226, 0), "b6d8fb", .48],
			[Vector3(-26, -38, 0), "ffedc8", .85]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = item[0]
		light.light_color = Color(item[1])
		light.light_energy = item[2]
		sheet.add_child(light)


func cell(i: int) -> Vector2:
	return FIRST + STEP * Vector2(i % 5, floori(i / 5.))


func arrange(cast: Node3D, layout: BTFaces.RobotLayout):
	var people := Seedpath.create(WORLD).child("person")
	var scale := 0.
	for i in 25:
		var head := faces.generate_robot(people.child("port/%02d" % i), layout)
		head.rotation = Vector3(.11, -.37, 0)
		cast.add_child(head)
		# Project the actual vertices. Rotating a whole bounding box leaves
		# excessive empty space around narrow stalks and flared horns.
		var bounds := AABB()
		for surface in head.mesh.get_surface_count():
			var points: PackedVector3Array = head.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in points:
				bounds = bounds.expand(head.basis * point)
		head.position = -bounds.get_center()
		scale = maxf(scale, maxf(bounds.size.x / 426., bounds.size.y / 353.))
	camera.size = SIZE * scale
	for i in 25:
		var shift := (Vector2.ONE * SIZE * .5 - cell(i)) * scale
		cast.get_child(i).position += Vector3(shift.x, shift.y, 0)


func label(text: String, pos: Vector2, size: int, color: Color, width := 0, centered := false) -> Label:
	var node := Label.new()
	node.text = text
	node.position = pos
	node.size.x = width
	if width:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_RIGHT
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	sheet.add_child(node)
	return node


func line(pos: Vector2, size: Vector2):
	var bar := ColorRect.new()
	bar.position = pos
	bar.size = size
	bar.color = Color("2a3c4d")
	sheet.add_child(bar)
