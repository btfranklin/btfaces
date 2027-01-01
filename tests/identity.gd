extends SceneTree


func _initialize():
	var faces := BTFaces.new()
	var seed := Seedpath.create(2857927792).child("person", "port/14")
	var edits := BTFaces.Controls.new()
	edits.age_years = 12.5
	edits.history = {"sun": .4}
	edits.width = .3
	var identity := faces.resolve(seed, edits)
	assert(identity.person.equals(seed) and identity.age_years == 12.5)
	assert(identity.traits == faces.get_traits(seed, edits))
	assert(identity.traits.beard_style == "clean")
	assert(faces.resolve(seed).age_years == BTFaces.seeded_age(seed))
	assert(faces.resolve(null) == null and faces.last_error)
	var expected := faces.generate_portrait(seed, edits, 1)
	edits.age_years = 75.
	edits.history.sun = .9
	edits.width = -.7
	var copy := identity.traits
	copy.age_years = 80.
	assert(identity.age_years == 12.5 and identity.history.sun == .4)
	var cache := BTFaces.PortraitCache.new(1)
	assert(faces.prewarm_resolved(cache, identity, 1))
	var actual := faces.generate_resolved(identity, 1, cache) as BTFaces.Portrait
	assert(cache.hits == 1)
	assert(actual.skin_color == expected.skin_color and actual.skin_color == identity.skin_color)
	assert(actual.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == expected.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	actual.free()
	expected.free()
	for type in [BTFaces.HeadType.ROBOT, BTFaces.HeadType.SKULL]:
		var machine := faces.resolve(seed, null, type)
		var head := faces.generate_resolved(machine) as BTFaces.Articulated
		var direct := faces.generate_head(seed, type) as BTFaces.Articulated
		assert(head.mesh.get_faces() == direct.mesh.get_faces())
		assert(head.rig != direct.rig and head.rig.get_bone_count() == direct.rig.get_bone_count())
		head.sample_at(1.15)
		direct.sample_at(1.15)
		for bone in head.rig.get_bone_count():
			assert(head.rig.get_bone_pose(bone).is_equal_approx(direct.rig.get_bone_pose(bone)))
		head.free()
		direct.free()
	print("Resolved identities passed")
	quit()
