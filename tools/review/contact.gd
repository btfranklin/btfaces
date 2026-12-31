extends SceneTree
## Inspect the moving lip and lid seams under combined volume edits.
const Studio := preload("res://examples/face_workshop/studio.gd")
const POSES := {
	"press": {"smile": -1., "lip_press": 1., "blink_left": 1., "blink_right": 1.},
	"smile": {"smile": 1., "lip_press": 1., "cheek_lift": 1., "blink_right": 1.},
	"open": {"smile": 1., "jaw_open": 1., "cheek_lift": 1.},
}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var out := OS.get_cmdline_user_args()[0].path_join("contact")
	assert(DirAccess.make_dir_recursive_absolute(out) == OK)
	var stage := Studio.new()
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.viewport.size = Vector2i(480, 480)
	stage.camera.environment.background_color = Color("232d3a")
	stage.camera.size = .162
	stage.pivot.position.y = Studio.CENTER_Y + .030
	stage.orient(0)
	root.add_child(stage)
	await process_frame
	var faces := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	for id in ["port/09", "check/066", "check/005", "check/076"]:
		for direction in [-1., 1.]:
			var edits := BTFaces.Controls.new()
			edits.age_years = 85
			edits.beard_style = "clean"
			for name in BTFaces.AGING_REGIONS:
				edits.set(name + "_onset", 35.)
				edits.set(name + "_duration", 25.)
				edits.set(name + "_strength", 1.)
			for key in BTFaces.VOLUME_REGIONS:
				edits.set(key, direction)
			var head := faces.generate_portrait(people.child(id), edits)
			stage.replace_head(head)
			for pose in POSES:
				assert(head.set_pose("neutral", POSES[pose]))
				stage.refresh()
				await RenderingServer.frame_post_draw
				var file := "%s-%s-%s.png" % [id.get_file(), "low" if direction < 0. else "high", pose]
				assert(stage.viewport.get_texture().get_image().save_png(out.path_join(file)) == OK)
	stage.free()
	quit()
