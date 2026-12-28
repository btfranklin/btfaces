extends SceneTree
## Wall time between completed draws, including the host and renderer.
## Add -- --sweeps for the zoom and jitter test, or -- --sweeps-only.
const Studio := preload("res://examples/face_workshop/studio.gd")
const SIZE := Vector2i(800, 870)
const HEIGHT := .48
const WARMUP := 5
const SAMPLES := 12

var flags := OS.get_cmdline_user_args()
var people := Seedpath.create(2857927792).child("person")
var automatic := false
var generator: BTFaces


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var start := Time.get_ticks_usec()
	generator = BTFaces.new()
	print("Generator init %.3f ms, viewport %s" % [(Time.get_ticks_usec() - start) / 1000.0, SIZE])
	# Allow the same measurement script to run on the previous full-only portrait.
	var supports_levels := false
	for method in generator.get_method_list():
		if method.name == "generate_portrait":
			supports_levels = method.args.size() >= 3
	for auto in [false, true]:
		if auto and (not supports_levels or "--full-only" in flags):
			continue
		if not auto and "--auto-only" in flags:
			continue
		automatic = auto
		print("Automatic" if auto else "Forced full")
		if "--sweeps-only" not in flags:
			if "--gallery-only" not in flags:
				await _measure(1)
			await _measure(25)
		if auto and ("--sweeps" in flags or "--sweeps-only" in flags):
			await _sweeps()
	quit()


func _stage(count: int) -> SubViewportContainer:
	var stage := Studio.new(count > 1)
	stage.stretch = false
	stage.viewport.size = SIZE
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	stage.camera.size = HEIGHT
	if count > 1:
		stage.camera.size = HEIGHT * Studio.GALLERY_RATIO * 5.0 * SIZE.y / SIZE.x
	else:
		stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .038, 0)
	return stage


func _populate(stage: SubViewportContainer, count: int) -> Array:
	var heads := []
	var level := 0
	if automatic:
		var portrait = load("res://addons/btfaces/portrait.gd")
		level = portrait.level_for_pixels(.22 * SIZE.y / stage.camera.size)
	for i in count:
		var person := people.child("port/%02d" % i)
		var head = generator.call("generate_portrait", person, null, level) if automatic else generator.generate_portrait(person)
		if count > 1:
			head.position.x = (2 - i % 5) * HEIGHT * Studio.GALLERY_RATIO
			head.position.y = (2 - floori(i / 5.0)) * HEIGHT + .038
			head.rotation.y = Studio.VIEWS[1]
			stage.pivot.add_child(head)
		else:
			stage.replace_head(head)
		if automatic:
			head.set_auto_detail(stage.camera)
		heads.append(head)
	return heads


func _measure(count: int) -> void:
	var stage := _stage(count)
	var start := Time.get_ticks_usec()
	var heads := _populate(stage, count)
	print("%d head(s), build %.3f ms" % [count, (Time.get_ticks_usec() - start) / 1000.0])
	for animated in [false, true]:
		if animated and "--static-only" in flags:
			continue
		var mode := "animated" if animated else "static"
		var elapsed: Array[int] = []
		for i in WARMUP + SAMPLES:
			start = Time.get_ticks_usec()
			if animated:
				for head in heads:
					if i == 0:
						head.set_pose("amusement")
					head.sample_at(i / 30.0)
			stage.refresh()
			await RenderingServer.frame_post_draw
			var micros := Time.get_ticks_usec() - start
			if i == 0:
				print(mode, " first draw %.3f ms" % (micros / 1000.0))
			if i >= WARMUP:
				elapsed.append(micros)
		_report(mode, elapsed)
		if not animated:
			_geometry(heads, stage.viewport)
	stage.queue_free()
	await process_frame


func _geometry(heads: Array, viewport: SubViewport) -> void:
	var levels := [0, 0, 0, 0]
	var base := 0
	var attachments := 0
	var surfaces := 0
	var materials := {}
	for head in heads:
		levels[head.detail_level if automatic else 0] += 1
		for node in [head] + head.get_children():
			if not (node is MeshInstance3D and node.visible):
				continue
			var mesh: ArrayMesh = node.mesh
			for i in mesh.get_surface_count():
				materials[node.get_active_material(i)] = true
				surfaces += 1
				var indices := mesh.surface_get_array_index_len(i)
				var triangles := (indices if indices > 0 else mesh.surface_get_array_len(i)) / 3
				if node == head:
					base += triangles
				else:
					attachments += triangles
	print("Levels ", levels, ", head triangles ", base, ", attachments ", attachments,
		", total ", base + attachments, ", surfaces ", surfaces, ", materials ", materials.size())
	print("Viewport visible draw calls ", viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		", primitives ", viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))


func _sweeps() -> void:
	var stage := _stage(1)
	var head = _populate(stage, 1)[0]
	var scale: float = stage.camera.size * head.projected_height(stage.camera)
	head.set_pose("amusement")
	var targets: Array[float] = []
	for boundary in head.THRESHOLDS:
		for step in range(8, -9, -1):
			targets.append(boundary * (1.0 + step * .025))
	var back := targets.duplicate()
	back.reverse()
	targets.append_array(back)
	for phase in ["cold", "warm", "jitter"]:
		if phase == "warm":
			head.prewarm_levels()
		if phase == "jitter":
			targets.clear()
			for boundary in head.THRESHOLDS:
				for i in 20:
					targets.append(boundary * (1.02 if i % 2 == 0 else .98))
		var elapsed: Array[int] = []
		var switches := 0
		var worst := 0
		var worst_pixels := 0.0
		for cycle in (3 if phase == "warm" else 1):
			for pixels in targets:
				var previous: int = head.detail_level
				var start := Time.get_ticks_usec()
				stage.camera.size = scale / pixels
				head.sample_at(elapsed.size() / 30.0)
				stage.refresh()
				await RenderingServer.frame_post_draw
				var micros := Time.get_ticks_usec() - start
				if previous != head.detail_level:
					switches += 1
					print("  %d -> %d at %.1f px, %.3f ms" % [previous, head.detail_level, pixels, micros / 1000.0])
				elapsed.append(micros)
				if micros > worst:
					worst = micros
					worst_pixels = pixels
		_report(phase, elapsed)
		print(switches, " switches, worst frame at %.1f px" % worst_pixels)
	stage.queue_free()
	await process_frame


func _report(label: String, elapsed: Array[int]) -> void:
	elapsed.sort()
	var n := elapsed.size()
	var median := (elapsed[(n - 1) / 2] + elapsed[n / 2]) / 2000.0
	print("%s wall ms median %.3f, p95 %.3f, worst %.3f (%d draws), process static peak %.2f MiB" % [
		label, median, elapsed[ceili(n * .95) - 1] / 1000.0, elapsed.back() / 1000.0, n,
		OS.get_static_memory_peak_usage() / 1048576.0])
