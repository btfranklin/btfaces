extends SceneTree
## Compare live attachments to the skin shader through level swaps and seeks.
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var worst := 0.
var samples := 0


func _initialize() -> void:
	var controls := BTFaces.Controls.new()
	var person := people.child("port/09")
	controls.hair_style = "high_tail"
	controls.hair_length = .1
	assert(not faces.generate_portrait(person, controls) and "hair_length" in faces.last_error)
	controls.hair_length = 1.
	controls.thinning = 0.
	controls.asymmetry = 1.
	controls.ear_projection = .92
	for years in [6., 13., 15.5, 17., 18., 35., 85.]:
		controls.age_years = years
		controls.width = -1.7 if years < 18. else 1.7
		var cache := BTFaces.PortraitCache.new(2)
		var a := faces.generate_portrait(person, controls, 2, cache)
		var b := faces.generate_portrait(person, controls, 2, cache)
		check_wind(a, b)
		var fit := a.get_head_fit()
		assert(fit.anchors.size() == 7 and fit.band.path.size() == 32 and fit.band.circumference > .38)
		assert(fit.band.center == fit.anchors.HatAnchor.origin)
		assert(fit.landmarks.bridge == fit.anchors.EyewearAnchor.origin)
		assert(fit.landmarks.left.ear == fit.anchors.LeftEarAnchor.origin)
		assert(fit.landmarks.right.ear == fit.anchors.RightEarAnchor.origin)
		assert(fit.landmarks.left.ear.x < 0. and fit.landmarks.right.ear.x > 0.)
		assert(fit.landmarks.nape == fit.anchors.NapeAnchor.origin)
		assert(fit.band.path[0] == fit.anchors.HeadwrapAnchor.origin)
		assert(a.get_node("HatAnchor").get_meta("hat_size") == fit.band.inner_radii)
		for key in fit.anchors:
			var base: Transform3D = fit.anchors[key]
			assert(base.is_finite() and is_equal_approx(base.basis.determinant(), 1.))
		var snapshot := b.get_head_fit()
		snapshot.anchors.clear()
		snapshot.band.path[0] = Vector3.ONE
		assert(b.get_head_fit() == fit)
		var free := a.get_hair_guides()
		var arranged := a.inspect_cap()
		assert(arranged.routed and not a.inspect_cap(.012, 0.).routed)
		assert("Crown" in a.inspect_cap(.001).error)
		assert(free == a.get_hair_guides() and fit == a.get_head_fit())
		if years == 35.:
			_check_staged(a, b)
		_check_arrangement(a, b, free)
		var points := faces.generate_vertices(person, controls)
		for i in free.size():
			var guide: Dictionary = free[i]
			if guide.approach == 0. and guide.kind == "hair":
				var ids: Vector3i = guide.root.indices
				var w: Vector3 = guide.root.weights
				assert(is_equal_approx(w.x + w.y + w.z, 1.))
				var target := points[ids.x] * w.x + points[ids.y] * w.y + points[ids.z] * w.z
				assert(target.distance_to(guide.path[0]) < .00001)
				assert(guide.path[-1] == fit.hair.ties[0])
				assert(arranged.guides[i][-1] == arranged.opening)
		var back := Transform3D(Basis(Vector3.RIGHT, .18), Vector3(0., -.18, .08))
		assert(a.fit_back(back, .137))
		for level in [0, 3, 1, 2]:
			assert(a.set_detail(level))
			assert(fit == a.get_head_fit() and free == a.get_hair_guides())
			var material: ShaderMaterial = a.get_node("scalp").get_active_material(0)
			assert(is_equal_approx(material.get_shader_parameter("back_depth"), .137))
			for time in [2.3, 10., .26, 1., 2.3]:
				assert(a.sample_at(time))
				a.pause()
				var turn: Transform3D = a._skin.get_shader_parameter("head_turn")
				for key in fit.anchors:
					var marker := a.get_node(NodePath(key)) as Marker3D
					var target: Transform3D = turn * fit.anchors[key]
					worst = maxf(worst, target.origin.distance_to(marker.position) * 1000.)
					samples += 1
					assert(target.basis.is_equal_approx(marker.basis))
					assert(b.get_node(NodePath(key)).transform == fit.anchors[key])
				var live := a.get_head_colliders()
				for key in live:
					assert(live[key].center.is_equal_approx(turn * fit.colliders[key].center))
			var fixed: Transform3D = a.get_node("HatAnchor").transform
			assert(a.set_pose("smile", {"jaw_open": 1.}))
			assert(a.get_node("HatAnchor").transform == fixed)
			a.reset_pose()
			assert(a.get_node("HatAnchor").transform == fit.anchors.HatAnchor)
		a.clear_back()
		a.free()
		b.free()
	assert(worst <= 1.)
	print("Head fittings passed, %d marker samples, maximum drift %.6f mm" % [samples, worst])
	quit()


func _finish(job: BTFaces.Portrait.Fitting) -> void:
	assert(job != null)
	while not job.advance():
		OS.delay_msec(1)


func _check_staged(a: BTFaces.Portrait, b: BTFaces.Portrait) -> void:
	var prop := preload("res://examples/face_workshop/prop.gd")
	var open := prop.cap(a)
	var closed := prop.cap(a, 0.)
	var bare := a.get_node("scalp").mesh as ArrayMesh
	var options := [{"items": [closed]}, {"items": [open]}]
	var staged := a.prepare_headwear(options)
	options[1].items.clear()
	_finish(staged)
	assert(a.get_node("scalp").mesh == bare and a.get_headwear().is_empty())
	assert(a.inspect_headwear([closed]).section == "rear")
	var answer := a.inspect_headwear([open])
	answer.locks.clear()
	assert(a.fit_headwear([open]) == b.fit_headwear([open]))
	var worn := a.get_headwear()
	assert(worn.locks == b.get_hair_guides() and not worn.locks.is_empty())
	var fitted := a.get_node("scalp").mesh as ArrayMesh
	assert(fitted.surface_get_arrays(0) == b.get_node("scalp").mesh.surface_get_arrays(0))
	_finish(a.prepare_worn_level(3))
	assert(a.detail_level == 2 and a.get_node("scalp").mesh == fitted)
	assert(a.set_detail(3) and b.set_detail(3))
	assert(a.get_node("scalp").mesh.surface_get_arrays(0) == b.get_node("scalp").mesh.surface_get_arrays(0))
	assert(a.set_detail(2) and b.set_detail(2))
	var removed := a.prepare_worn_level(1)
	a.fit_headwear([])
	_finish(removed)
	assert(a.get_headwear().is_empty() and a.get_node("scalp").mesh == bare)
	var cancelled := a.prepare_headwear([{"items": [closed], "restyle": true}])
	cancelled.request_cancel()
	_finish(cancelled)
	assert(a.get_headwear().is_empty() and a.get_node("scalp").mesh == bare)
	b.fit_headwear([])


func _check_arrangement(a: BTFaces.Portrait, b: BTFaces.Portrait, free: Array):
	var prop := preload("res://examples/face_workshop/prop.gd")
	var open := prop.cap(a)
	var closed := prop.cap(a, 0.)
	var mesh := a.get_node("scalp").mesh as ArrayMesh
	var expected := a.inspect_headwear([open])
	assert(expected.decision == "fits" and expected.route_samples > 0 and expected.exit_slack > 0.)
	assert(expected.exits[0] == expected.items[0].frame * open.exits[0].position)
	assert(expected.ties[0].z > expected.exits[0].z)
	for head in [a, b]:
		for i in 2:
			var answer: Dictionary = head.fit_headwear([open])
			assert(answer == expected and head.get_hair_guides() == answer.locks)
			answer.items[0].rings.clear()
			assert(head.get_headwear() == expected)
			assert(head.fit_headwear([closed]).section == "rear")
			assert(head.fit_headwear([prop.cap(head, .008)]).decision == "incompatible")
			assert(head.get_headwear() == expected)
			var low: Dictionary = head.fit_headwear([closed], true)
			assert(low.adjustment == "lower_tie" and low.ties[0].y < head.get_head_fit().band.center.y)
			assert(head.fit_headwear([]).decision == "fits")
			assert(head.get_hair_guides() == free and head.get_node("scalp").mesh == mesh)
		assert(a.get_hair_guides() == b.get_hair_guides())
	assert(a.fit_headwear([open,closed]).section == "layers")
	var small := a.headwear_block("lining", {"gap":.003, "stretch":.006})
	var grown := a.inspect_headwear([small], true)
	assert(grown.decision == "adjusted" and grown.items[0].expansion > 0.)
	assert(grown.items[0].minimum >= a.get_head_fit().hair.minimum_thickness + small.clearance - .00001)
	var rigid := small.duplicate(true)
	rigid.stretch = 0.
	assert(a.inspect_headwear([rigid], true).section == "crown")
	var malformed := open.duplicate(true)
	malformed.rings[1][2].y = INF
	assert(a.inspect_headwear([malformed]).section == "item")
	var jaw := {"id": "mask", "slot": "jaw", "anchor": "FaceCoverAnchor", "offset": Transform3D.IDENTITY,
			"over": [], "stretch": 0., "clearance": .002, "thickness": .001, "depth": .001, "material": "steel"}
	assert(a.inspect_headwear([jaw]).section == "jaw")
	jaw.stretch = .15
	var centered := a.inspect_headwear([jaw])
	assert(centered.decision == "adjusted")
	jaw.offset.origin.z = .005
	var inset := a.inspect_headwear([jaw])
	assert(is_equal_approx(inset.items[0].expansion, centered.items[0].expansion + .005))
	jaw.anchor = "EyewearAnchor"
	assert(a.inspect_headwear([jaw]).section == "item")


func check_wind(a: BTFaces.Portrait, b: BTFaces.Portrait):
	var sample := {"time":.83, "wind":Vector3.RIGHT * 11., "turn":Vector3.UP * .73}
	var before := a.get_hair_guides()
	assert(a.sample_hair_motion(sample))
	var motion := a.get_hair_motion()
	assert(motion.size() == 1 and motion[0].kind == "tail")
	assert(b.get_hair_motion().is_empty())
	assert(b.sample_hair_motion({"wind":Vector3.LEFT * 8.}))
	assert(b.get_hair_motion()[0].points[-1].x < motion[0].points[-1].x)
	for level in [3, 2]:
		assert(a.set_detail(level))
		var guide: Dictionary = a.get_hair_motion()[0]
		assert(guide.points[0] == guide.rest[0])
		for k in range(1,guide.points.size()):
			var length: float = guide.rest[k].distance_to(guide.rest[k-1])
			assert(absf(guide.points[k].distance_to(guide.points[k-1]) - length) < .000001)
		assert(guide.points[-1].x > guide.rest[-1].x)
	var p: Vector3 = motion[0].points[-1] + Vector3.LEFT*.012
	var contact := sample.duplicate()
	contact.contacts = [Vector4(p.x,p.y,p.z,.006)]
	assert(a.sample_hair_motion(contact))
	assert(a.get_hair_motion()[0].points[-1].distance_to(p) >= .03199)
	assert(a.sample_hair_motion(sample))
	assert(a.get_hair_motion() == motion and a.get_hair_guides() == before)
	assert(a.sample_hair_motion({}) and b.sample_hair_motion({}))
	assert(a.get_hair_motion().is_empty())
