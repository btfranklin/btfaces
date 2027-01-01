extends SceneTree
## Inspect fit props independently of any body.
const Studio := preload("res://examples/face_workshop/studio.gd")
const Fittings := preload("res://examples/face_workshop/fittings.gd")
var stage := Studio.new()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var faces := BTFaces.new()
	var person := Seedpath.create(2857927792).child("person", "port/09")
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	stage.camera.size = .34
	stage.viewport.size = Vector2i(480, 480)
	for age in [6, 35, 85]:
		var edits := BTFaces.Controls.new()
		edits.age_years = age
		edits.hair_style = "crop"
		var head := faces.generate_portrait(person, edits)
		stage.replace_head(head)
		for mode in ["front", "side", "axes", "contact"]:
			Fittings.display(head, mode in ["front", "side"], mode == "axes", mode == "contact")
			stage.pivot.position = Vector3(.055 if mode == "side" else .027, Studio.CENTER_Y + .013, 0)
			stage.pivot.rotation.y = -1.34 if mode == "side" else -.36
			stage.refresh()
			await RenderingServer.frame_post_draw
			var image := stage.viewport.get_texture().get_image()
			assert(image.save_png(folder.path_join("%02d-%s.png" % [age, mode])) == OK)
	stage.free()
	quit()
