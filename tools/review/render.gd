extends SceneTree
## Capture the public generator at native resolution using the workshop lights.
const Studio := preload("res://examples/face_workshop/studio.gd")
const LARGE := Vector2i(800, 870)
const VIEWS := {
	"large": [LARGE, 1, 0], "directory": [Vector2i(160, 174), 1, 0],
	"call": [Vector2i(80, 87), 1, 0], "front": [LARGE, 0, 1],
	"clay": [LARGE, 1, 1], "profile": [LARGE, 2, 1]
}
var stage: Studio
var out: String
var generator := BTFaces.new()
var index: int

func _initialize() -> void:
	run.call_deferred()

func shot(view: String, size: Vector2i) -> void:
	stage.viewport.size = size
	stage.refresh()
	await RenderingServer.frame_post_draw
	var image := stage.viewport.get_texture().get_image()
	var folder := out.path_join(view)
	DirAccess.make_dir_recursive_absolute(folder)
	if image.get_size() != size or image.save_png(folder.path_join("port-%02d.png" % index)) != OK:
		push_error("Failed to capture ", view, " ", index)
		quit(1)

func inspect(person: Seedpath.Seed, views: Dictionary) -> void:
	for view in views:
		var settings: Dictionary = views[view]
		var controls := BTFaces.Controls.new()
		for key in settings.edits:
			controls.set(key, settings.edits[key])
		stage.replace_head(generator.generate(person, controls))
		stage.set_mode(int(settings.get("mode", 0)))
		stage.camera.size = settings.height_m
		stage.pivot.rotation = Vector3(0, settings.yaw, 0)
		stage.pivot.position = Vector3(settings.get("shift_x", 0), Studio.CENTER_Y + settings.shift_y, 0)
		stage.light_angle(settings.key_degrees)
		await shot(view, Vector2i(settings.size[0], settings.size[1]))


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var diagnostics: Dictionary = JSON.parse_string(args[1]) if args.size() > 1 else {}
	stage = Studio.new()
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	var people := Seedpath.create(2857927792).child("person")
	for i in 25:
		index = i
		var person := people.child("port/%02d" % i)
		stage.light_angle(32)
		stage.replace_head(generator.generate(person))
		for view in VIEWS:
			var settings: Array = VIEWS[view]
			stage.orient(settings[1], true)
			# Fixed offsets keep the longest neck and the back of the head in frame.
			stage.pivot.position = Vector3([0.0, .029, .062][settings[1]], Studio.CENTER_Y + .046, 0)
			stage.set_mode(settings[2])
			await shot(view, settings[0])
		await inspect(person, diagnostics)
		print("Captured port/%02d" % i)
	stage.queue_free()
	await process_frame
	quit()
