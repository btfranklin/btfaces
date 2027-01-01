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
