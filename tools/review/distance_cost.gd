extends SceneTree
## One row per workload and requested level. Include scene lifetime and cache residency.
const Studio := preload("res://examples/face_workshop/studio.gd")
const WARMUP := 3
const SAMPLES := 12
const MODES := ["full", "medium", "low", "distant", "auto"]
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var output := OS.get_cmdline_user_args()[0]
	var rows := []
	for work in ["parted", "twists", "high_curls", "gallery", "crowd"]:
		for mode in MODES:
			var report := await measure(work, mode)
			print(JSON.stringify(report))
			rows.append(report)
			var file := FileAccess.open(output.path_join("distance-cost.json"), FileAccess.WRITE)
			file.store_string(JSON.stringify(rows, "  "))
			file.close()
	quit()


func measure(work: String, mode: String) -> Dictionary:
	var count := 36 if work == "crowd" else (25 if work == "gallery" else 1)
	var width := 6 if work == "crowd" else 5
	var stage := Studio.new(true)
	stage.stretch = false
	stage.viewport.size = Vector2i(800, 870) if count > 1 else Vector2i(160, 174)
	stage.camera.size = 7.5 if count == 36 else (2.65 if count == 25 else .48)
	root.add_child(stage)
	await process_frame
	var level := MODES.find(mode)
	if mode == "auto":
		level = BTFaces.Portrait.level_for_pixels(.22 * stage.viewport.size.y / stage.camera.size)
	var base := OS.get_static_memory_usage()
	var cache := BTFaces.PortraitCache.new(count * 2)
	var edits := BTFaces.Controls.new()
	edits.age_years = 40
	if count == 1:
		edits.hair_style = work
		edits.hair_length = .92
	var cast := []
	for i in count:
		cast.append(people.child("port/%02d" % (9 if count == 1 else i)))
	var start := Time.get_ticks_usec()
	var heads := []
	for i in count:
		var head := faces.generate_portrait(cast[i], edits, level, cache)
		if count > 1:
			head.position = Vector3((width-1)*.5 - i%width, (width-1)*.5 - i/width, 0.) * (.47 if count == 25 else .98)
		head.rotation.y = -.49
		stage.pivot.add_child(head)
		if mode == "auto":
			head.set_auto_detail(stage.camera)
		heads.append(head)
	var row := {"work": work, "mode": mode, "count": count, "build_us": Time.get_ticks_usec()-start,
			"warmup": WARMUP, "samples": SAMPLES, "levels": [0,0,0,0], "triangles": 0, "scalp": 0}
	var elapsed := []
	var peak := OS.get_static_memory_usage()
	for i in WARMUP + SAMPLES:
		start = Time.get_ticks_usec()
		if count == 36:
			for j in count:
				heads[j].rotation.y = sin(j * 2.4 + i * .13)
				heads[j].position.x += .007 * cos(j + i * .2)
				heads[j].sample_at(i / 30.)
		stage.refresh()
		await RenderingServer.frame_post_draw
		var delta := Time.get_ticks_usec() - start
		peak = maxi(peak, OS.get_static_memory_usage())
		if i == 0:
			row.first_us = delta
		if i >= WARMUP:
			elapsed.append(delta)
	elapsed.sort()
	row.median_us = (elapsed[5] + elapsed[6]) * .5
	row.p95_us = elapsed[ceili(.95 * SAMPLES) - 1]
	row.draws = stage.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	for head in heads:
		row.levels[head.detail_level] += 1
		for part in [head] + head.get_children():
			if part is MeshInstance3D and part.visible and part.mesh:
				for j in part.mesh.get_surface_count():
					var triangles: int = part.mesh.surface_get_array_index_len(j) / 3
					row.triangles += triangles
					if part.name == &"scalp":
						row.scalp += triangles
	start = Time.get_ticks_usec()
	for id in cast:
		faces.generate_portrait(id, edits, level, cache).free()
	row.reuse_us = Time.get_ticks_usec() - start
	row.hits = cache.hits
	row.peak_bytes = maxi(peak, OS.get_static_memory_usage()) - base
	row.process_peak_bytes = OS.get_static_memory_peak_usage()
	stage.free()
	await process_frame
	row.retained_bytes = OS.get_static_memory_usage() - base
	cache.clear()
	await process_frame
	return row
