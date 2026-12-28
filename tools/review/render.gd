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

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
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
		stage.replace_head(generator.generate(person))
		for view in VIEWS:
			var settings: Array = VIEWS[view]
			stage.orient(settings[1], true)
			# Fixed offsets keep the longest neck and the back of the head in frame.
			stage.pivot.position = Vector3([0.0, .029, .062][settings[1]], Studio.CENTER_Y + .046, 0)
			stage.set_mode(settings[2])
			await shot(view, settings[0])
		print("Captured port/%02d" % i)
	stage.queue_free()
	await process_frame
	quit()
