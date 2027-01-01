extends SceneTree
## Direct, full-detail silhouettes. The ordinary and wide matrices use automatic detail.
const Studio := preload("res://examples/face_workshop/studio.gd")
const Frames := preload("res://examples/face_workshop/hair_comparison.gd")
const Fittings := preload("res://examples/face_workshop/fittings.gd")
const Rules := BTFaces.Hairstyles
const ANGLES := {"front": Vector3.ZERO, "side": Vector3(0., -PI/2., 0.),
	"back": Vector3(0., PI, 0.), "top": Vector3(-PI/2., 0., 0.)}
const EXAMPLES := ["curly", "bob", "wavy", "high_tail", "twin_braids", "high_bun",
	"high_curls", "mohawk", "ringlets", "crown_loss"]
var stage := Studio.new()
var faces := BTFaces.new()
var folder: String
var world := Seedpath.create(2857927792)
var edits := BTFaces.Controls.new()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	stage.viewport.size = Vector2i(400, 480)
	edits.age_years = 35
	edits.thinning = .0
	if "--angles" in args:
		await angles()
	elif "--turn" in args:
		await turn()
	else:
		for family in Rules.FAMILIES:
			if args.size() == 1 or family in args:
				for i in 25:
					await sample(i, family)
	stage.free()
	quit()


func present(index: int, style: String) -> BTFaces.Portrait:
	var person := world.child("person", "port/%02d" % index)
	edits.hair_style = style
	edits.hair_length = maxf(Rules.LENGTH[style] + .065, faces.get_traits(person).hair_length)
	var head := faces.generate_portrait(person, edits)
	assert(head, faces.last_error)
	stage.replace_head(head)
	Frames.frame(stage, Frames.bounds(head))
	return head


func sample(index: int, family: String) -> void:
	var key := "%s-%02d" % [family, index]
	var path := folder.path_join(key + ".json")
	if FileAccess.file_exists(path):
		return
	var styles: Array = Rules.FAMILIES[family]
	var style: String = styles[index % styles.size()]
	var head := present(index, style)
	var fit := head.get_head_fit()
	assert(fit.hair.used_length <= fit.hair.available_length + .00001)
	var rear := family in ["braided", "gathered", "pinned"] or style == "crown_loss"
	var yaw := -2.36 if rear else -.59
	await capture(key, Vector3(0., yaw, 0.))
	var person := world.child("person", "port/%02d" % index)
	var traits := faces.get_traits(person, edits)
	var row := {"family": family, "style": style, "person": person.hex, "age": traits.age_years,
			"available_m": traits.hair_length, "required_m": fit.hair.minimum_length,
			"used_m": fit.hair.used_length, "yaw": yaw, "ties": fit.hair.ties.size(),
			"native_m": faces.get_traits(person).hair_length, "locks": head.get_hair_guides().size()}
	var record := FileAccess.open(path, FileAccess.WRITE)
	record.store_line(JSON.stringify(row))
	record.close()
	print(key, " ", style)


func angles() -> void:
	for style in EXAMPLES:
		var head := present(9, style)
		var box := Frames.bounds(head)
		stage.camera.size = maxf(box.size.length() * 1.02, stage.camera.size)
		for key in ANGLES:
			await capture(style + "-" + key, ANGLES[key])
		if style == "high_tail":
			for cap in [false, true]:
				Fittings.display(head, false, false, false, not cap, cap)
				await capture("cap" if cap else "free", Vector3(0., -1.74, 0.))


func turn() -> void:
	stage.viewport.size = Vector2i(560, 600)
	edits.hair_rise = 1.
	present(9, "high_curls")
	for i in 96:
		await capture("turn-%02d" % i, Vector3(-.12, TAU * i / 96., 0.))


func capture(key: String, rotation: Vector3) -> void:
	stage.pivot.rotation = rotation
	stage.refresh()
	await RenderingServer.frame_post_draw
	var image := stage.viewport.get_texture().get_image()
	assert(image.get_size() == stage.viewport.size)
	assert(image.save_png(folder.path_join(key + ".png")) == OK)
