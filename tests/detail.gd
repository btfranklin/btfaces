extends SceneTree
## Check camera selection, topology, independent animation and loading jobs.

const Portrait := BTFaces.Portrait
const MAX_TRIANGLES := [48836, 16000, 4000, 1000]
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var person := people.child("port/00")
	var independent := BTFaces.new().generate_portrait(person, null, 2)
	independent.set_detail(1)
	check(independent.detail_level == 1, "A portrait must own its detail builder")
	independent.free()
	var head := faces.generate_portrait(person)
	var full := head.mesh
	var before := faces.generate_vertices(person)
	check(head.detail_level == 0 and not head.is_processing(), "New portraits must be static at full resolution")
	check(not head.set_detail(4) and head.select_detail(-1) == -1, "Invalid detail request")
	check(faces.generate_portrait(person, null, -1) == null, "Negative level")
	head.prewarm_levels()
	head.set_layer("brows", false)
	head.set_pose("smile", {"blink_left": .81, "gaze_y": .4})
	head.sample_at(.915)
	var sample := head.get_pose()
	for i in 4:
		head.set_detail(i)
		check(head.get_pose() == sample and head.elapsed == .915, "Changed blink phase")
		check(not head.get_node("brows").visible, "Changed visibility")
		check(head.mesh.get_surface_count() == 5, "Missing material")
		var triangles := 0
		for j in 5:
			var arrays := head.mesh.surface_get_arrays(j)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3
			check(points.size() == normals.size() and not indices.is_empty(), "Missing geometry")
			for k in points.size():
				if not points[k].is_finite() or absf(normals[k].length() - 1) > .001:
					check(false, "Invalid point or normal")
					break
			for index in indices:
				if index < 0 or index >= points.size():
					check(false, "Invalid detail index")
					break
			if j == 0:
				check(arrays[Mesh.ARRAY_CUSTOM0].size() == 3 * points.size(), "Lost reference coordinates")
				check(arrays[Mesh.ARRAY_CUSTOM1].size() == 3 * points.size(), "Lost blink binding")
				check(arrays[Mesh.ARRAY_TEX_UV2].size() == points.size(), "Lost moisture mask")
			if j >= 3:
				check(arrays[Mesh.ARRAY_TEX_UV].size() == points.size(), "Lost eye mapping")
		check(triangles <= MAX_TRIANGLES[i], "Over budget level %d" % i)
		check(head._skin.get_shader_parameter("moving") == true, "Pose binding missing")
	head.reset_pose()
	head.set_detail(0)
	check(head.mesh == full and not head._skin.get_shader_parameter("moving"), "Stale level or pose")
	check(faces.generate_vertices(person) == before, "Detail affected neutral geometry")
	for i in 3:
		var boundary: float = Portrait.THRESHOLDS[i]
		head.set_detail(0)
		check(head.select_detail(boundary) == i, "Initial threshold")
		for factor in [.99, 1.02, .91, 1.07]:
			check(head.select_detail(boundary * factor) == i, "Jitter reduced level")
		check(head.select_detail(boundary * .89) == i + 1, "Failed to reduce level")
		check(head.select_detail(boundary * 1.09) == i + 1, "Jitter raised level")
		check(head.select_detail(boundary * 1.11) == i, "Failed to increase level")
	await _cameras(head)
	_hair(person)
	_cache(person)
	_loading_lifetime(person)
	_parallel_levels(person)
	if failures == 0:
		print("Detail and cache passed")
	quit(int(failures > 0))


func _cameras(head: BTFaces.Portrait) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(400, 400)
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.position.z = 1
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .3
	viewport.add_child(camera)
	viewport.add_child(head)
	head.set_auto_detail(camera)
	check(head.detail_level == 0, "Orthographic selection")
	var height := head.projected_height(camera)
	head.set_pose("amusement")
	head.set_grooming(false)
	check(head.projected_height(camera) == height, "Unstable projection")
	viewport.size = Vector2i(200, 200)
	await process_frame
	await process_frame
	check(is_equal_approx(head.projected_height(camera), height * .5) and head.detail_level == 1, "Resize")
	var second := Camera3D.new()
	second.position.z = 8
	viewport.add_child(second)
	head.set_auto_detail(second)
	check(head.detail_level == 3, "Perspective selection")
	second.position.z = 4
	var near := head.projected_height(second)
	second.position.z = 8
	check(is_equal_approx(head.projected_height(second), near * .5), "Perspective distance")
	head.hide()
	await process_frame
	check(not head.is_processing(), "Hidden camera work")
	head.show()
	second.free()
	await process_frame
	await process_frame
	check(not head.is_processing(), "Disposed camera")
	viewport.free()


func _loading_lifetime(person: Seedpath.Seed) -> void:
	var identity := faces.resolve(person)
	var spare := BTFaces.PortraitCache.new(1)
	var retired := faces.prepare_resolved(spare, identity, 2)
	retired.request_cancel()
	while not retired.advance():
		OS.delay_msec(1)
	check(spare.size() == 0, "Retiring a job must leave its cache available for the next request")
	for background in [false, true]:
		var cache := BTFaces.PortraitCache.new(1)
		var generator := BTFaces.new()
		var owner: WeakRef = weakref(generator)
		var cancelled := generator.prepare(cache, person, null, 2, background)
		generator = null
		cancelled.cancel()
		check(cancelled.advance() and owner.get_ref() == null and cache.size() == 0,
				"Cancellation must release the generator without publishing a level")
		generator = BTFaces.new()
		owner = weakref(generator)
		var job := generator.prepare_resolved(cache, identity, 2, background)
		generator = null
		check(owner.get_ref() != null, "A pending job must retain its generator")
		if not owner.get_ref():
			continue
		var done := false
		for attempt in 5000:
			if job.advance():
				done = true
				break
			OS.delay_msec(1)
		check(done and owner.get_ref() == null, "Completion must release the generator")
		var head := faces.generate_resolved(identity, 2, cache)
		check(cache.hits == 1 and head.mesh != null, "Consume a staged level")
		head.free()


func _cache(person: Seedpath.Seed) -> void:
	var cache := BTFaces.PortraitCache.new(2)
	var edits := BTFaces.Controls.new()
	edits.cheek_fullness = 2
	var first := faces.prepare(cache, person, edits, 2)
	edits.cheek_fullness = -1
	while not first.advance():
		OS.delay_msec(1)
	edits.cheek_fullness = 1
	var a := faces.generate_portrait(person, edits, 2, cache)
	var b := faces.generate_portrait(Seedpath.from_hash(person.hex), edits, 2, cache)
	check(cache.size() == 1 and cache.misses == 1 and cache.hits == 2, "Resolved cache key")
	check(a.mesh == b.mesh and a._skin != b._skin, "Expected shared geometry with private materials")
	var collar := Transform3D(Basis(Vector3.RIGHT, .2), Vector3(0., -.15, .08))
	var radii := Vector2(.052, .049)
	check(a.fit_neck(collar, radii), "Collar attachment failed")
	check(a._skin.get_shader_parameter("collar") == collar, "Collar frame")
	check(b._skin.get_shader_parameter("collar_radii") == Vector2.ZERO, "Collar leaked across instances")
	check(a.skin_color == b.skin_color, "Pigment depends on the collar")
	a.set_pose("anger")
	a.set_layer("brows", false)
	check(not b._skin.get_shader_parameter("moving") and b.get_node("brows").visible, "Leaked pose")
	var direct := faces.generate_portrait(person, edits, 2)
	check(a.mesh.surface_get_arrays(0) == direct.mesh.surface_get_arrays(0), "Worker divergence")
	direct.free()
	edits.cheek_fullness = -1
	var cancelled := faces.prepare(cache, person, edits, 2)
	cancelled.cancel()
	check(cancelled.advance() and cache.size() == 1, "Published a cancelled job")
	var staged := faces.prepare(cache, person, edits, 2, false)
	while not staged.advance():
		pass
	var changed := faces.generate_portrait(person, edits, 2, cache)
	check(changed.mesh != a.mesh, "Stale edit")
	changed.free()
	var old := a.mesh
	edits.cheek_fullness = 1
	check(faces.prewarm(cache, person, edits, 2), "Cache hit")
	edits.beard_style = "clean"
	check(faces.prewarm(cache, person, edits, 2) and cache.size() == 2, "Unbounded cache")
	edits.beard_style = null
	var again := faces.generate_portrait(person, edits, 2, cache)
	check(again.mesh == old, "Evicted most recent mesh")
	cache.evict_oldest()
	check(cache.size() == 1, "Evict")
	cache.clear()
	check(cache.size() == 0 and again.mesh == old, "Clearing invalidated a live mesh")
	a.set_detail(1)
	check(cache.size() == 1, "Missing level key")
	check(a._skin.get_shader_parameter("collar_radii") == radii, "Collar lost across levels")
	check(a.skin_color == b.skin_color, "Pigment changed across levels")
	a.clear_collar()
	check(a._skin.get_shader_parameter("collar_radii") == Vector2.ZERO, "Collar release")
	# Discard an in-flight request without publishing to a later scene.
	var abandoned := faces.prepare(cache, people.child("port/04"), null, 2)
	abandoned = null
	check(cache.size() == 1, "Published a discarded request")
	a.free()
	b.free()
	again.free()


func _hair(person: Seedpath.Seed) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(400, 400)
	root.add_child(view)
	var close := Camera3D.new()
	close.position.z = 1.
	close.projection = Camera3D.PROJECTION_ORTHOGONAL
	close.size = .3
	view.add_child(close)
	var far := Camera3D.new()
	far.position.z = 8.
	view.add_child(far)
	var cache := BTFaces.PortraitCache.new(2)
	var edits := BTFaces.Controls.new()
	edits.hair_length = 1.
	edits.thinning = 0.
	for style in ["twists", "high_curls", "mohawk", "twin_braids", "high_tail", "chignon", "cornrows"]:
		edits.hair_style = style
		var job := faces.prepare(cache, person, edits, 3, false)
		while not job.advance():
			pass
		var a := faces.generate_portrait(person, edits, 3, cache)
		var b := faces.generate_portrait(person, edits, 3, cache)
		view.add_child(a)
		view.add_child(b)
		var remote: MeshInstance3D = b.get_node("scalp")
		check(a.get_node("scalp").mesh == remote.mesh and remote.extra_cull_margin > 0., style)
		a.set_auto_detail(close)
		b.set_auto_detail(far)
		check(a.detail_level == 0 and b.detail_level == 3, "Independent cameras")
		var guides := a.get_hair_guides()
		var last := a.hair_cost()
		check(last.strands > 0 and last.triangles > 0, style)
		for level in [1, 2, 3]:
			a.set_detail(level)
			var cost := a.hair_cost()
			check(cost.triangles < last.triangles and cost.triangles > 0, style + " scalp triangles")
			check(cost.strands < last.strands if level <= 2 else cost.strands == 0, style + " fiber batches")
			check(a.get_hair_guides() == guides and b.get_hair_guides() == guides, style + " guides")
			check(a.get_node("scalp").get_active_material(0).get_shader_parameter("detail") == level, style)
			last = cost
		cache.clear()
		check(b.hair_cost() == last and b.detail_level == 3, "Live distant instance")
		a.free()
		b.free()
	view.free()


# Publish out of order. The reduced head must survive eviction while another
# view of the same person builds a finer level from its fit and guide paths.
func _parallel_levels(person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	edits.beard_style = "full"
	edits.beard_density = .82
	edits.hair_style = "wavy"
	edits.hair_length = .62
	var identity := faces.resolve(person, edits)
	var cache := BTFaces.PortraitCache.new(2)
	var near := faces.prepare_resolved(cache, identity, 1)
	var far := faces.prepare_resolved(cache, identity, 3)
	var other := faces.prepare(cache, people.child("port/01"), edits, 2)
	while not far.advance():
		OS.delay_msec(1)
	var small := faces.generate_resolved(identity, 3, cache) as Portrait
	var middle := faces.prepare_resolved(cache, identity, 2)
	other.cancel()
	while not middle.advance():
		OS.delay_msec(1)
	var medium := faces.generate_resolved(identity, 2, cache) as Portrait
	check(medium.get_head_fit() == small.get_head_fit(), "Shared anatomical fit across levels")
	check(medium.get_hair_guides() == small.get_hair_guides(), "Shared neutral hair across levels")
	while not near.advance():
		OS.delay_msec(1)
	var large := faces.generate_resolved(identity, 1, cache) as Portrait
	var direct := faces.generate_portrait(person, edits, 1)
	check(cache.hits == 3 and cache.misses == 4 and cache.size() == 2, "Concurrent cache accounting")
	for key in ["scalp", "brows", "beard"]:
		var layer: ArrayMesh = large.get_node(key).mesh
		var expected: ArrayMesh = direct.get_node(key).mesh
		check(layer.get_surface_count() == expected.get_surface_count(), key + " layer count")
		for i in expected.get_surface_count():
			check(layer.surface_get_arrays(i) == expected.surface_get_arrays(i), key + " worker geometry")
	large.set_pose("smile", {"gaze_x": .45, "blink_right": .8})
	large.sample_at(.9)
	var iris := large.get_active_material(4) as ShaderMaterial
	var scalp := large.get_node("scalp").get_active_material(0) as ShaderMaterial
	var beard := large.get_node("beard").get_active_material(0) as ShaderMaterial
	check(iris.get_shader_parameter("eye_pose") == large._skin.get_shader_parameter("eye_pose"),
			"Eyes follow the skin's blink and gaze")
	check(scalp.get_shader_parameter("head_turn") == large.scalp_frame(), "Hair follows the head")
	check(beard.get_shader_parameter("mouth_pose") == large._skin.get_shader_parameter("mouth_pose"),
			"Beard follows the lips")
	check(small.get_head_fit() == large.get_head_fit() and small.mesh != large.mesh, "Live evicted level")
	for head in [small, medium, large, direct]:
		head.free()
