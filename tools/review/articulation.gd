extends SceneTree
## Capture a complete motion cycle at a fixed clock, independent of render time.
const WORLD := 2857927792
const IDS := [8, 0, 7, 3, 10, 4, 4, 14, 8, 17, 12, 12]
const FPS := 24
var stage := SubViewport.new()
var cast: Array[BTFaces.Articulated] = []


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply an empty output directory after --")
		quit(1)
		return
	stage.size = Vector2i(1920, 1296)
	stage.msaa_3d = Viewport.MSAA_2X
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.rotation.y = PI
	camera.position.z = -2.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.296
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("14212e")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d4e0ff")
	camera.environment.ambient_light_energy = .39
	for lamp in [[Vector3(-31, 148, 0), "fff1e0", .98], [Vector3(-16, 226, 0), "b6d8fb", .42],
			[Vector3(-26, -38, 0), "ffedc8", .76]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = Color(lamp[1])
		light.light_energy = lamp[2]
		stage.add_child(light)
	var faces := BTFaces.new()
	for i in IDS.size():
		var person := Seedpath.create(WORLD).child("person", "port/%02d" % IDS[i])
		var skull := i >= 10
		var head: BTFaces.Articulated
		if skull:
			head = faces.generate_head(person, BTFaces.HeadType.SKULL)
			head.rotation.y = -.16 if i == 10 else -PI/2
		else:
			head = faces.generate_robot(person, i as BTFaces.RobotLayout)
			head.rotation = Vector3(.06, -.31, 0)
		cast.append(head)
		stage.add_child(head)
		var size := (head.transform * head.mesh.get_aabb()).size
		var zoom := 1.32 if skull else minf(.405 / size.x, .315 / size.y)
		head.scale = Vector3.ONE * zoom
		var x := (i % 4) * 480 + 240
		var y := floori(i / 4.) * 432 + 195
		head.position = Vector3(960-x, 648-y, 0) * .001 - head.basis * head.mesh.get_aabb().get_center()
		if skull:
			head.position.y += .021
		var caption := Label.new()
		caption.text = ("Skull" if i == 10 else "Skull profile") if skull else head.mesh.resource_name
		caption.position = Vector2(x - 240, y + 177)
		caption.size.x = 480
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 26)
		caption.add_theme_color_override("font_color", Color("b0deda"))
		stage.add_child(caption)
	await process_frame
	var frames := roundi(FPS * BTFaces.Articulated.PERIOD)
	for i in frames:
		if "--stills" in args and i not in [0, 27, 82, 99]:
			continue
		for head in cast:
			head.sample_at(float(i) / FPS)
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var path := args[0].path_join("%03d.png" % i)
		if stage.get_texture().get_image().save_png(path) != OK:
			push_error("Could not save " + path)
			quit(1)
			return
	quit()
