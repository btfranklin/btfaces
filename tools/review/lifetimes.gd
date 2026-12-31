extends SceneTree
## Run against either revision with the same studio. Split by sample, never by view.
const Studio := preload("res://examples/face_workshop/studio.gd")
const AGES := [25, 40, 55, 70, 85]
const CAST := [9, 0, 3, 28, 60]
const VIEWS := {"large": Vector2i(800, 870), "directory": Vector2i(160, 174), "call": Vector2i(80, 87)}
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var stage := Studio.new()
var folder: String
var shard: int
var count: int
var sequence := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	count = 1
	if args.size() == 3 and args[1].is_valid_int():
		shard = int(args[1])
		count = int(args[2])
	assert(shard >= 0 and shard < count)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	stage.orient(1)
	stage.camera.size = .48
	stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .038, 0)
	if "--inspect" in args:
		var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		for cast in ["port", "check"]:
			for pair in report[cast].change_from_original.largest_identity_changes_mm:
				var id: String = pair[0]
				var index := int(id.get_file())
				await capture(index, 0, "inspect/" + cast, id)
		stage.free()
		quit()
		return
	if "--frames" in args:
		await measure_frames()
		stage.free()
		quit()
		return
	if "--curves" in args:
		# Same full-strength endpoint at 85. At 55 only the early curves have risen.
		for age in [55, 85]:
			for treatment in ["off", "early", "late", "mild"]:
				await capture(19, age, "curves/" + treatment)
		stage.free()
		quit()
		return
	for age in AGES:
		for i in 25:
			await capture(i, age, "cast")
	for age in range(6, 86):
		for i in CAST:
			await capture(i, age, "lifetime")
	for age in AGES:
		for i in CAST:
			await capture(i, age, "dark")
			await capture(i, age, "bare")
	stage.free()
	quit()


func capture(index: int, age: int, group: String, id := "") -> void:
	sequence += 1
	if (sequence - 1) % count != shard:
		return
	var tag := "%s/%02d-%02d" % [group, index, age] if id.is_empty() else "inspect/" + id
	var dir := folder.path_join(group)
	assert(DirAccess.make_dir_recursive_absolute(dir) == OK)
	var record := folder.path_join(tag + ".json")
	if FileAccess.file_exists(record):
		return
	var person := people.child("port/%02d" % index if id.is_empty() else id)
	var edits := BTFaces.Controls.new()
	if age > 0:
		edits.age_years = age
	if group in ["dark", "bare"]:
		edits.beard_style = "clean"
		edits.gray_amount = 0.
		edits.hair_color = 0.
		if group == "bare":
			edits.hair_style = "bare"
	if group.begins_with("curves/"):
		var treatment := group.get_file()
		edits.hair_style = "crop"
		edits.hair_color = .1
		edits.beard_style = "clean"
		edits.gray_amount = 0.
		for region in ["eyes", "midface", "lower", "skin"]:
			assert(region + "_strength" in BTFaces.TRAITS)
			edits.set(region + "_onset", 55. if treatment == "late" else 35.)
			edits.set(region + "_duration", 25.)
			edits.set(region + "_strength", {"off": 0., "mild": .35}.get(treatment, 1.))
	var start := Time.get_ticks_usec()
	var head := faces.generate_portrait(person, edits)
	var traits := faces.get_traits(person, edits)
	var row := {"person": person.hex, "age": traits.age_years, "traits": traits,
		"build_us": Time.get_ticks_usec() - start, "levels": {}}
	stage.replace_head(head)
	for view in VIEWS:
		if group != "cast" and view != "large":
			continue
		var size: Vector2i = VIEWS[view]
		stage.viewport.size = size
		head.set_auto_detail(stage.camera)
		stage.refresh()
		await RenderingServer.frame_post_draw
		var image := stage.viewport.get_texture().get_image()
		assert(image.get_size() == size)
		assert(image.save_png(folder.path_join(tag + "-" + view + ".png")) == OK)
		row.levels[view] = head.detail_level
	var file := FileAccess.open(record, FileAccess.WRITE)
	file.store_line(JSON.stringify(row))
	file.close()
	print(tag, " ", row.levels)


func measure_frames() -> void:
	var edits := BTFaces.Controls.new()
	edits.age_years = 70
	var portrait := faces.generate_portrait(people.child("port/09"), edits)
	stage.replace_head(portrait)
	var report := {}
	for view in VIEWS:
		stage.viewport.size = VIEWS[view]
		portrait.set_auto_detail(stage.camera)
		var samples := PackedFloat64Array()
		for i in 35:
			var start := Time.get_ticks_usec()
			portrait.sample_at(i / 30.)
			stage.refresh()
			await RenderingServer.frame_post_draw
			if i >= 5:
				samples.append((Time.get_ticks_usec() - start) / 1000.)
		samples.sort()
		report[view] = {"level": portrait.detail_level, "median_ms": (samples[14] + samples[15]) / 2.,
				"p95_ms": samples[28], "samples_ms": Array(samples)}
	var file := FileAccess.open(folder.path_join("frames.json"), FileAccess.WRITE)
	file.store_line(JSON.stringify(report))
	file.close()
