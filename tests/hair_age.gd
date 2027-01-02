extends SceneTree
## Sample the follicle clock directly and then verify actual fitted heads.
const Age := BTFaces.HairAge
var api := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")


func _initialize():
	var patterns := {}
	var ranges := [false,false,false,false]
	for i in 125:
		var person := people.child("port/%02d" % i if i < 25 else "check/%03d" % (i-25))
		var edits := BTFaces.Controls.new()
		var previous := {}
		for age in [6.,13.,15.5,17.,18.,25.,40.,55.,70.,85.]:
			edits.age_years = age
			var t := api.get_traits(person,edits)
			patterns[t.gray_pattern] = true
			assert(t.pigment_age == age and t.density_age == age)
			for field in Age.COLOR + Age.LOSS:
				assert(t[field] >= previous.get(field,0.) and t[field] <= 1.)
			if age == 15.5 and t.beard_style != "clean":
				assert(t.beard_density > 0. and t.beard_density <= .5)
			if age <= 13.:
				assert(t.beard_style == "clean" and t.beard_density == 0.)
			ranges[0] = ranges[0] or t.beard_gray > t.scalp_gray+.35
			ranges[1] = ranges[1] or t.scalp_gray > t.beard_gray+.35
			ranges[2] = ranges[2] or (age == 85 and Age.volume(t) > .94)
			ranges[3] = ranges[3] or (age == 85 and Age.volume(t) < .55)
			previous = t
	assert(patterns.size() == Age.PATTERNS.size() and not false in ranges)
	check_profiles()
	check_layers()
	check_fields()
	check_replay()
	print("Hair aging passed for 125 identities, four patterns and four detail levels")
	quit()


func check_fields():
	var person := people.child("port/07")
	var e := BTFaces.Controls.new()
	e.age_years = 55.
	e.gray_pattern = "streak"
	e.hair_length = .74
	e.hair_style = "crew"
	e.scalp_gray = .5
	e.beard_gray = 1.
	e.mustache_gray = 0.
	e.brow_gray = 0.
	e.crown_loss = .92
	e.temple_loss = 0.
	var a := api.get_traits(person,e)
	assert(Age.beard(a,Vector3(8,-52,-31)) == 0. and Age.beard(a,Vector3(8,-102,-25)) == 1.)
	assert(a.brow_gray == 0. and a.crown_loss == .92 and a.temple_loss == 0.)
	var spot := Vector3(a.streak_x,79.,60.)
	assert(Age.scalp(a,spot) > Age.scalp(a,Vector3(-a.streak_x,79.,60.))+.15)
	e.hair_style = "braid"
	var b := api.get_traits(person,e)
	assert(Age.scalp(b,spot) == Age.scalp(a,spot))
	e = BTFaces.Controls.new()
	e.age_years = 51.
	var before := api.get_traits(person,e)
	e.age_years = 51.001
	var after := api.get_traits(person,e)
	for key in Age.LOSS + Age.COLOR:
		assert(absf(after[key]-before[key]) < .00015)
	assert(absf(Age.scalp(after,spot)-Age.scalp(before,spot)) < .0003)
	e.age_years = 85.
	e.pigment_age = 51.
	var held := api.get_traits(person,e)
	for key in Age.COLOR:
		assert(held[key] == before[key])
	e.density_age = 51.
	held = api.get_traits(person,e)
	for key in Age.LOSS + ["brow_density"]:
		assert(held[key] == before[key])
	e.gray_amount = 0.
	e.beard_gray = .87
	var dark := api.get_traits(person,e)
	assert(dark.beard_gray == .87 and dark.scalp_gray == 0. and dark.mustache_gray == 0.)


func check_replay():
	var person := people.child("port/07")
	var e := BTFaces.Controls.new()
	e.hair_style = "high_tail"
	e.hair_length = .70
	e.beard_style = "full"
	var expected := {}
	var roots := []
	var volume := INF
	for age in [25.,55.,85.,55.,25.]:
		e.age_years = age
		var head := api.generate_portrait(person,e,1)
		var free := head.get_hair_guides()
		var points := []
		for lock in free:
			if lock.root:
				points.append([lock.root.indices,lock.root.weights])
		if roots.is_empty():
			roots = points
		assert(points == roots and not roots.is_empty())
		var fit := head.get_head_fit()
		var layers := []
		for key in ["scalp","beard","brows"]:
			layers.append(head.get_node(key).mesh.surface_get_arrays(0))
		if expected.has(age):
			assert(expected[age] == [free,layers,fit.hair])
		else:
			assert(fit.hair.volume < volume)
			volume = fit.hair.volume
			expected[age] = [free,layers,fit.hair]
		var cap := head.headwear_block("cap", {"rear":.026,"stretch":.005})
		assert(head.fit_headwear([cap],true).decision != "incompatible")
		assert(head.sample_hair_motion({"wind":Vector3.RIGHT*6.}))
		assert(head.get_hair_motion().size() == 1)
		assert(head.fit_headwear([]).decision == "fits")
		assert(head.get_hair_guides() == free)
		assert(head.get_node("scalp").mesh.surface_get_arrays(0) == layers[0])
		if age == 85.:
			for detail in [0,2,3,1]:
				assert(head.set_detail(detail))
				assert(head.get_hair_guides() == free and head.get_node("scalp").mesh)
		head.free()
	e.diffuse_loss = 1.
	var sparse := api.generate_portrait(person,e,2)
	var status: Dictionary = sparse.get_head_fit().hair
	assert(status.worn_style == "bare" and status.style == "high_tail" and status.limitation != "")
	sparse.free()


func check_profiles():
	var edits := BTFaces.Controls.new()
	edits.hair_length = .7
	var totals := {}
	for profile in [-1., 1.]:
		edits.facial_profile = profile
		var total := Vector4.ZERO
		var retained := 0
		for i in 64:
			var seed := people.child("check/%03d" % i)
			var prior := {}
			for age in [12., 18., 35., 50., 65., 85.]:
				edits.age_years = age
				var t := api.get_traits(seed, edits)
				for key in Age.LOSS + ["part_loss"]:
					assert(t[key] >= prior.get(key, 0.) and t[key] <= 1.)
					if age <= 18.:
						assert(t[key] == 0.)
				assert(t.hair_style == prior.get("hair_style", t.hair_style))
				prior = t
			total += Vector4(prior.temple_loss, prior.crown_loss, prior.diffuse_loss, prior.part_loss)
			if Age.volume(prior) > .93:
				retained += 1
		assert(retained > 0)
		totals[profile] = total
	assert(totals[-1.].x > totals[1.].x and totals[-1.].y > totals[1.].y)
	assert(totals[1.].z > totals[-1.].z and totals[1.].w > totals[-1.].w)
	var seed := people.child("port/07")
	edits.thinning = .72
	edits.loss_pattern = "profile"
	edits.hair_style = "crop"
	var short := api.get_traits(seed, edits)
	assert(short.part_loss > short.temple_loss)
	edits.hair_style = "braid"
	edits.crown_loss = .45
	var tied := api.get_traits(seed, edits)
	assert(tied.crown_loss == .45 and tied.part_loss == short.part_loss and tied.temple_loss == short.temple_loss)
	edits.loss_pattern = "uniform"
	var uniform := api.get_traits(seed, edits)
	assert(uniform.crown_loss == .45 and uniform.diffuse_loss == .72 and uniform.temple_loss == .72)


func check_layers():
	var edits := BTFaces.Controls.new()
	edits.hair_length = .64
	edits.hair_drop = .55
	edits.facial_profile = 1.
	edits.age_years = 65.
	for cut in ["straight", "layered", "wavy"]:
		edits.hair_style = cut
		var head := api.generate_portrait(people.child("port/07"), edits, 0)
		var guides := head.get_hair_guides()
		var ends := [[], []]
		for lock in guides:
			ends[int(lock.outer)].append(lock.path[-1].y)
		for layer in ends:
			assert(layer.size() > 0)
			layer.sort()
		assert(ends[0][ends[0].size()/2] < ends[1][ends[1].size()/2])
		assert(head.get_head_fit().hair.used_length <= edits.hair_length + .00001)
		var cap := head.headwear_block("cap", {"stretch":.005})
		assert(head.fit_headwear([cap],true).decision != "incompatible")
		assert(head.fit_headwear([]).decision == "fits")
		for level in [1,2,3,0]:
			assert(head.set_detail(level) and head.get_hair_guides() == guides)
			assert(head.get_node("scalp").mesh.get_aabb().end.y > .08)
		head.free()
	# A short cut ends above the collar. In still air its free sections
	# should hang beside the jaw even on a body with a deep chest.
	edits.hair_style = "center_part"
	edits.hair_drop = .25
	var short := api.generate_portrait(people.child("port/07"), edits, 1)
	assert(short.fit_back(Transform3D(Basis.IDENTITY, Vector3(0, -.20, .11)), .15))
	assert(short.sample_hair_motion({"wind": Vector3.ZERO}))
	var groups := short.get_hair_motion()
	assert(groups.size() == 4)
	for group in groups:
		assert(group.points[-1].distance_to(group.rest[-1]) < .001)
	short.free()
