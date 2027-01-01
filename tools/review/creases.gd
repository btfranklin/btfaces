extends SceneTree
## Matched raking light, expressions, palette, motion and aging studies.
const Studio := preload("res://examples/face_workshop/studio.gd")
const ACTIONS := {
	"neutral": {},
	"smile": {"smile": .95, "cheek_lift": .82},
	"squint": {"blink_left": .46, "blink_right": .41, "brow_pinch": .8, "cheek_lift": .53},
	"raise": {"brow_lift": .96, "jaw_open": .12},
}
const PATTERNS := {
	"off": [], "forehead": ["forehead_lines", "brow_furrows"],
	"eyes": ["crow_feet", "under_eye_lines"],
	"mouth": ["smile_folds", "corner_folds", "lip_lines"],
}
var stage := Studio.new()
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var folder: String


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0].path_join("creases")
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	if "--motion" in args:
		await motion()
	elif "--patterns" in args:
		for key in PATTERNS:
			var edits := clean(78)
			for group in PATTERNS.values():
				for field in group:
					assert(field in BTFaces.TRAITS)
					edits.set(field, 1. if field in PATTERNS[key] else 0.)
			install(9, edits)
			await capture(key)
	elif "--sample" in args:
		for i in [9, 3, 12]:
			install(i, clean(85))
			for key in ["neutral", "smile", "squint", "raise"]:
				await pose(key, "%02d-%s" % [i, key])
	else:
		for i in 25:
			install(i, clean(70))
			for key in ACTIONS:
				var tag := "%02d-%s" % [i, key]
				await pose(key, tag)
				if key == "smile":
					await capture(tag + "-directory", Vector2i(160, 174))
					await capture(tag + "-call", Vector2i(80, 87))
			print("port/%02d" % i)
		for i in 5:
			var edits := clean(85)
			edits.skin_tone = i * .25
			install(9, edits)
			for light in ["front", "side", "low"]:
				stage.light_angle(68. if light == "side" else 0.)
				if light == "low":
					stage.key_light.rotation_degrees.x = 17.
				await capture("tone-%d-%s" % [i, light])
	stage.free()
	quit()


func clean(years: float) -> BTFaces.Controls:
	var edits := BTFaces.Controls.new()
	edits.age_years = years
	edits.beard_style = "clean"
	edits.hair_style = "crop"
	return edits


func install(index: int, edits: BTFaces.Controls) -> void:
	stage.light_angle(68.)
	stage.replace_head(faces.generate_portrait(people.child("port/%02d" % index), edits))


func pose(key: String, tag: String) -> void:
	assert(stage.subject.set_pose("neutral", ACTIONS[key]))
	await capture(tag)


func motion() -> void:
	install(9, clean(70))
	for frame in 96:
		var t := float(frame) / 95.
		var phase := t * 3.
		var key: String = ["raise", "squint", "smile"][mini(int(phase), 2)]
		var amount := pow(sin(PI * phase), 2.)
		var pose_values := {}
		for channel in ACTIONS[key]:
			pose_values[channel] = ACTIONS[key][channel] * amount
		assert(stage.subject.set_pose("neutral", pose_values))
		await capture("turn-%03d" % frame, Vector2i(600, 600), .53 * sin(t * TAU))
	for age in range(25, 86):
		install(9, clean(age))
		await capture("age-%02d" % age)


func capture(tag: String, size := Vector2i(600, 600), turn := 0.) -> void:
	var small := size.x < 600
	stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .038, 0) if small else Vector3(
			.025 * sin(turn), Studio.CENTER_Y + .004, 0)
	stage.pivot.rotation.y = -.49 if small else turn
	stage.camera.size = .48 if small else .216
	stage.viewport.size = size
	stage.subject.set_auto_detail(stage.camera)
	stage.refresh()
	await RenderingServer.frame_post_draw
	assert(stage.subject.detail_level == (0 if not small else (1 if size.x == 160 else 2)))
	var image := stage.viewport.get_texture().get_image()
	assert(image.get_size() == size)
	assert(image.save_png(folder.path_join(tag + ".png")) == OK)
