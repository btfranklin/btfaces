extends SceneTree
## Matched forced, automatic, zoom, close motion and crowd views.
const Studio := preload("res://examples/face_workshop/studio.gd")
const SWEEP := [280,267,256,246,234,224,219,213,203,181,159,140,122,105,92,81,77,74,70,67,64,56,48,41,36,33,31,29,28,25]
const LIGHT := Color("e7dfd2")
const DARK := Color("232d3a")
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var stage := Studio.new()
var edits := BTFaces.Controls.new()
var folder: String
var records := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[1]
	folder = args[0].path_join(mode)
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = DARK
	root.add_child(stage)
	await process_frame
	edits.age_years = 40
	match mode:
		"levels":
			for i in 25:
				await levels(i)
		"zoom":
			for i in [0,4,22]:
				await zoom(i)
		"motion":
			for style in ["wavy", "twin_braids", "high_curls"]:
				await motion(style)
		"crowd":
			await crowd()
		_: assert(false, "Expected levels, zoom, motion or crowd")
	var out := FileAccess.open(folder.path_join("capture.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify(records, "  "))
	out.close()
	stage.free()
	quit()


func present(index: int) -> BTFaces.Portrait:
	var person := people.child("port/%02d" % index)
	var head := faces.generate_portrait(person, edits)
	stage.replace_head(head)
	stage.pivot.rotation = Vector3(0., -.49, 0.)
	head.position = Vector3(0., 0., -.075)
	stage.pivot.position = Vector3.UP * Studio.CENTER_Y
	return head


func capture(key: String, head: BTFaces.Portrait, cue: String) -> void:
	stage.refresh()
	await RenderingServer.frame_post_draw
	var frame := stage.viewport.get_texture().get_image()
	assert(frame.save_png(folder.path_join(key + ".png")) == OK)
	var row := {"cue": cue, "age": edits.age_years}
	if head:
		row.level = head.detail_level
		row.pixels = head.projected_height(stage.camera)
		var scalp := head.get_node_or_null("scalp") as MeshInstance3D
		row.scalp = scalp.mesh.surface_get_array_index_len(0) / 3 if scalp else 0
		if head.has_method("hair_cost"):
			row.strands = head.call("hair_cost").strands
	records[key] = row
	print(key)


func levels(i: int) -> void:
	stage.viewport.size = Vector2i(312, 424)
	var head := present(i)
	var style: String = faces.get_traits(people.child("port/%02d" % i), edits).hair_style
	var long_hair := style in ["locs", "twists", "twin_tails", "low_tail"]
	stage.camera.size = 1.08 if long_hair else .62
	head.position.y = .23 if long_hair else -.026
	for level in 5:
		if level == 4:
			head.set_auto_detail(stage.camera)
		else:
			head.set_detail(level)
		await capture("%02d-%d" % [i,level], head, style)


func zoom(i: int) -> void:
	stage.viewport.size = Vector2i(448, 1184 if i == 0 else 566)
	var head := present(i)
	head.prewarm_levels()
	head.position.y = .251 if i == 0 else .01
	var scale := stage.camera.size * head.projected_height(stage.camera)
	var samples := []
	for pixels in SWEEP:
		samples.append(["Out", pixels])
		if pixels in [246,74,33]:
			for f in [.97,1.025,.98,1.01]:
				samples.append(["Jitter", {246:240, 74:72, 33:32}[pixels] * f])
	for j in range(SWEEP.size()-2, -1, -1):
		samples.append(["In", SWEEP[j]])
	for target in [23, 280, 44, 134, 23, 280]:
		samples.append(["Jump", target])
	for j in samples.size():
		var sample: Array = samples[j]
		var previous := head.detail_level
		stage.camera.size = scale / sample[1]
		var smile := .4 * (1.-cos(j*.42))
		head.set_pose("neutral", {"smile": smile, "cheek_lift": smile * .6})
		head.select_detail(head.projected_height(stage.camera))
		if sample[0] == "Jitter":
			assert(head.detail_level == previous)
		if sample[0] == "Jump":
			assert(head.detail_level == BTFaces.Portrait.level_for_pixels(sample[1]))
		await capture("%02d-%02d" % [i,j], head, sample[0])


func motion(style: String) -> void:
	edits.hair_style = style
	edits.hair_length = .91
	edits.hair_drop = .48
	edits.thinning = 0.
	edits.gray_amount = 0.
	edits.hair_rise = .9
	stage.viewport.size = Vector2i(410, 768)
	for light in [false,true]:
		edits.hair_color = .96 if light else .03
		var head := present(9)
		stage.camera.environment.background_color = DARK if light else LIGHT
		stage.camera.size = .80 if style != "high_curls" else .75
		head.position.y = .156 if style != "high_curls" else -.05
		for j in 48:
			var t := j / 48.
			stage.pivot.rotation.y = -TAU * t
			stage.light_angle(32. + 120. * sin(PI * t))
			head.sample_at(j / 12.)
			await capture("%s-%d-%02d" % [style,int(light),j], head, "Turn")


func crowd() -> void:
	stage.viewport.size = Vector2i(896, 624)
	stage.camera.size = 3.97
	stage.pivot.rotation = Vector3.ZERO
	var heads := []
	for i in 36:
		var head := faces.generate_portrait(people.child("port/%02d" % i), edits, 2)
		stage.pivot.add_child(head)
		head.set_auto_detail(stage.camera)
		heads.append(head)
	for j in 60:
		var t := j / 60.
		for i in 36:
			heads[i].position = Vector3((4-i%9)*.59 + .043*sin(i+TAU*t), 1.63 - .97*(i/9), 0.)
			heads[i].rotation.y = 1.64 * sin(i * 2.3 + TAU*t)
			heads[i].sample_at(j / 12.)
		await capture("%02d" % j, null, "Crowd")
