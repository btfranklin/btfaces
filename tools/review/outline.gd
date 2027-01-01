extends SceneTree
## Matched wide cast and controlled hairstyle references. Runs on both revisions.
const Studio := preload("res://examples/face_workshop/studio.gd")
const AGES := [25, 40, 55, 70, 85]
const REFERENCE := ["bare", "crop", "curly", "parted", "swept"]
var stage := Studio.new()
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var folder: String


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	var references := "--references" in args
	var sub := "base" if references else "wide"
	assert(DirAccess.make_dir_recursive_absolute(folder.path_join(sub)) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	stage.viewport.size = Vector2i(400, 480)
	var edits := BTFaces.Controls.new()
	for index in 25:
		var person := people.child("port/%02d" % index)
		for key in (REFERENCE if references else AGES):
			var name := "%s/%02d-%s" % [sub, index, key]
			var file := folder.path_join(name)
			if FileAccess.file_exists(file + ".json"):
				continue
			if references:
				edits.age_years = 35
				edits.thinning = 0.
				edits.hair_style = key
			else:
				edits.age_years = key
			var head := faces.generate_portrait(person, edits)
			stage.replace_head(head)
			stage.orient(1)
			# Include the longest ends, using the same camera on both sides.
			stage.camera.size = .48 if references else 1.18
			stage.pivot.position = Vector3(.029, Studio.CENTER_Y + (.038 if references else .21), 0)
			head.set_auto_detail(stage.camera)
			stage.refresh()
			await RenderingServer.frame_post_draw
			assert(stage.viewport.get_texture().get_image().save_png(file + ".png") == OK)
			var record := {"person": person.hex, "age": edits.age_years, "level": head.detail_level,
					"style": faces.get_traits(person, edits).hair_style}
			var log := FileAccess.open(file + ".json", FileAccess.WRITE)
			log.store_line(JSON.stringify(record))
			log.close()
			print(name)
	stage.free()
	quit()
