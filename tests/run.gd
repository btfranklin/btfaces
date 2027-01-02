extends SceneTree

const WORLD := 2857927792
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failed = true


func _initialize() -> void:
	var faces := BTFaces.new()
	var root := Seedpath.create(WORLD).child("person")
	var fixtures: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/weights.json"))
	var heads: Array[PackedVector3Array] = []
	for i in 25:
		var id := "port/%02d" % i
		var person := root.child(id)
		var weights := faces.get_weights(person)
		check(weights.size() == 35, "Missing coefficients")
		for j in weights.size():
			check(absf(weights[j] - fixtures[i][j]) < 0.00002, id + " coefficient drift")
		var points := faces.generate_vertices(person)
		check(points.size() == 24591 and points not in heads, "Empty or repeated head")
		for p in points:
			if not p.is_finite():
				check(false, id + " nonfinite coordinate")
				break
		check(points[4841].z < -0.03, "Nose should point toward -Z")
		for start in [21451,23021]:
			var diameter := points[start].distance_to(points[start + 370])
			check(is_equal_approx(diameter, heads[0][start].distance_to(heads[0][start+370])) if i else true, "Eye shape")
		heads.append(points)
	for i in range(24, -1, -1):
		check(faces.generate_vertices(root.child("port/%02d" % i)) == heads[i], "Order changed shape")
	var first := root.child("port/00")
	first.child("name").random().uint32()
	check(faces.generate_vertices(Seedpath.from_hash(first.hex)) == heads[0], "Restored identity")
	check(faces.generate_vertices(null).is_empty(), "Null identity")
	check(faces.generate_vertices(Seedpath.create(7).child("person","port/00")) != heads[0], "World seed")
	var bad := BTFaces.Controls.new()
	bad.jaw = NAN
	check(faces.get_weights(first, bad).is_empty(), "Nonfinite edit")
	for key in BTFaces.CONTROLS:
		var edited := BTFaces.Controls.new()
		edited.set(key, 0.0)
		check(absf(faces.get_control_values(first, edited)[key]) < 0.12, "Explicit zero " + key)
		edited.set(key, -2.1)
		var low := faces.get_weights(first, edited)
		edited.set(key, 2.1)
		var high := faces.get_weights(first, edited)
		var index := BTFaces.CONTROLS.find(key)
		check(low[index] < high[index] and low.slice(0,index) == high.slice(0,index), "Control " + key)
		check(low.slice(15) == high.slice(15), "Independent detail")
		edited.set(key, null)
		check(faces.get_weights(first, edited) == faces.get_weights(first), "Reset")
	check(not BTFaces.Model.new().decode(Resource.new()), "Invalid model")
	_test_traits(faces, first)
	_test_aging(faces, root)
	_test_volume(faces, root.child("port/09"))
	_test_creases(faces, root)
	_test_contours(faces, first)
	_test_skin(faces, first)
	_test_mesh(faces, first, heads[0])
	_test_portraits(faces, root, heads)
	_test_hair(faces, root)
	_test_motion(faces, root)
	_check_population(faces, root)
	var asset := FileAccess.open("res://addons/btfaces/data/head.res", FileAccess.READ)
	check(asset.get_length() < 5 * 1024 * 1024, "Packed model exceeds 5 MiB")
	var smallest := INF
	var largest := 0.0
	for i in range(1, 25):
		var d := 0.0
		for j in 9409:
			d += heads[i][j].distance_squared_to(heads[0][j])
		var rms := sqrt(d / 9409.0)
		smallest = minf(smallest, rms)
		largest = maxf(largest, rms)
	print("Facial RMS distance from port/00 in meters ", smallest, " to ", largest)
	check(smallest > .005 and largest < .014, "Unexpected variation")
	if not failed:
		print("BTFaces tests passed")
	quit(1 if failed else 0)



func _test_mesh(faces: BTFaces, person: Seedpath.Seed, points: PackedVector3Array) -> void:
	var mesh := faces.generate_mesh(person)
	var second := BTFaces.new().generate(person)
	var names := ["Skin", "Mouth", "Teeth", "Eyes", "Irises"]
	check(mesh.get_surface_count() == 5 and mesh != second.mesh, "Independent meshes")
	var count := 0
	var triangles := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		check(mesh.surface_get_name(i) == names[i], "Surface name")
		check(mesh.surface_get_material(i) != null and mesh.surface_get_material(i) != second.mesh.surface_get_material(i), "Shared material")
		check(normals.size() == positions.size() and indices.size() % 3 == 0, "Mesh dimensions")
		count += positions.size()
		triangles += indices.size() / 3
		for index in indices:
			if index < 0 or index >= positions.size() or not normals[index].is_normalized():
				check(false, "Invalid normal or index")
				break
		var aligned := 0
		for j in range(0, indices.size(), 3):
			var a := indices[j]
			var b := indices[j+1]
			var c := indices[j+2]
			var n := (positions[c] - positions[a]).cross(positions[b] - positions[a])
			if n.dot(normals[a] + normals[b] + normals[c]) > 0:
				aligned += 1
		check(aligned > indices.size() * 0.30, "Incorrect winding")
		if i == 0:
			var tip := 0
			for j in positions.size():
				if positions[j].z < positions[tip].z:
					tip = j
			check(normals[tip].z < -0.3, "Nose normals point inward")
	print("Mesh vertices ", count, " triangles ", triangles)
	check(count == 24591 and triangles == 48836, "Topology")
	second.free()
	check(faces.generate(null) == null and faces.generate_mesh(null) == null, "Null person")
	check(faces.export_obj("",person) == ERR_INVALID_PARAMETER, "Empty path")
	var path := "user://btfaces-%d.obj" % OS.get_process_id()
	check(faces.export_obj(path, person) == OK, "OBJ error")
	var obj := FileAccess.get_file_as_string(path)
	check(obj.count("\nv ") == points.size() and obj.contains("USC Institute") and obj.contains("g M_Face"), "OBJ contents")
	var i := 0
	for line in obj.split("\n"):
		if line.begins_with("v "):
			var v := line.substr(2).split_floats(" ")
			if Vector3(v[0], v[1], v[2]).distance_to(points[i]) > .000001:
				check(false, "OBJ vertex %d" % i)
				break
			i += 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check_population(faces: BTFaces, people: Seedpath.Seed) -> void:
	var near_limit := 0
	for i in 100:
		var id := "check/%03d" % i
		var person := people.child(id)
		var values := faces.get_control_values(person)
		for key in BTFaces.CONTROLS:
			check(is_finite(values[key]) and absf(values[key]) <= 2.10002, id + " " + key)
		if absf(values.lip_gap) > 2.09:
			near_limit += 1
		var weights := faces.get_weights(person)
		for j in BTFaces.DETAILS:
			check(absf(weights[15 + j]) <= (1.75 if j < 4 else 2.25), id + " residual")
	check(near_limit < 10, "Too many mouths pinned at a limit")
	for key in BTFaces.LIMITS:
		for value in [-2.1, 0.0, 2.1]:
			var edit := BTFaces.Controls.new()
			edit.set(key, value)
			var person := people.child("check/000")
			var actual := faces.get_control_values(person, edit)
			var limits: Array = BTFaces.LIMITS[key]
			var error_mm: float = absf(actual[key] - value) * (limits[1] - limits[0]) * 10.0 / 4.2
			check(error_mm < .05, key + " target within 0.05 mm after quantization")
			var base := faces.get_control_values(person)
			for earlier in BTFaces.CONTROLS:
				if earlier == key:
					break
				# Quantized displacement fields leave small cross-responses.
				check(absf(actual[earlier] - base[earlier]) < .12, earlier + " drift from " + key)

func _test_traits(faces: BTFaces, person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	var traits := faces.get_traits(person)
	var weights := faces.get_weights(person)
	var current := faces.generate_vertices(person)
	check(faces.get_traits(null).is_empty(), "Null traits")
	check(traits == BTFaces.new().get_traits(Seedpath.from_hash(person.hex)), "Trait replay")
	for key in BTFaces.TRAITS:
		var bounds: Array = BTFaces.TRAITS[key]
		for invalid in [NAN, INF, -INF, true, "1"]:
			edits.set(key, invalid)
			check(faces.get_traits(person, edits).is_empty() and faces.generate(person, edits) == null, "Invalid " + key)
			check(faces.generate_portrait(person, edits) == null, "Invalid portrait " + key)
		for value in [-500, 0, 500]:
			edits.set(key, value)
			var expected := traits.duplicate()
			expected[key] = clampf(value, bounds[0], bounds[1])
			var actual := faces.get_traits(person, edits)
			if key == "thinning":
				expected.loss_pattern = "uniform"
			if key in ["hair_length", "thinning", "facial_profile"]:
				expected.hair_style = BTFaces.Hairstyles.choose(person.child("face", "hair"), expected)
				check(BTFaces.Hairstyles.LENGTH[actual.hair_style] <= actual.hair_length, "Feasible automatic style")
			if key == "gray_amount":
				for field in BTFaces.HairAge.COLOR:
					expected[field] = expected.gray_amount
			if key == "thinning":
				for field in BTFaces.HairAge.LOSS:
					expected[field] = expected.thinning
			if key == "age_years":
				expected.pigment_age = expected.age_years
				expected.density_age = expected.age_years
			# The clock tests exercise the dependent curves across 125 people.
			# Keep strict equality here for every unrelated trait.
			if key in ["age_years","pigment_age"]:
				for field in BTFaces.HairAge.COLOR + ["gray_amount"]:
					expected[field] = actual[field]
			if key == "facial_profile":
				for field in BTFaces.HairAge.LOSS + ["part_loss"]:
					expected[field] = actual[field]
			if key in ["age_years","density_age"]:
				for field in BTFaces.HairAge.LOSS + ["brow_density"]:
					expected[field] = actual[field]
			if key == "age_years":
				if expected.age_years <= 13.0:
					expected.merge({"beard_style": "clean", "beard_density": 0.0, "thinning": 0.0}, true)
			check(actual == expected, "Trait edit " + key)
			check(faces.get_weights(person, edits) == weights, "Trait changed weights " + key)
		edits.set(key, null)
		check(faces.generate_vertices(person, edits) == current, "Reset " + key)
	edits.contour_strength = 0
	edits.asymmetry = 0
	var symmetric := faces.generate_vertices(person, edits)
	var aged := faces._model.vertices(weights)
	faces._aging.apply(aged, person.child("face", "age"), traits, faces.get_control_values(person))
	faces._lids.fit(faces._model, aged)
	check(symmetric == aged, "Zero added asymmetry")
	edits.age_years = 35
	var base := faces._model.vertices(weights)
	faces._lids.fit(faces._model, base)
	check(faces.generate_vertices(person, edits) == base, "Age at reference")
	var last := -INF
	for years in range(18, 86):
		edits.age_years = years
		var points := faces.generate_vertices(person, edits)
		var cheek := points[1163].z
		check(cheek >= last and (years == 18 or cheek - last < .00015), "Cheek at age %d" % years)
		for i in [4841, 21451, 23021]:
			check(points[i].distance_to(base[i]) < .00002, "Protected landmark %d age %d" % [i, years])
		last = cheek
	edits.asymmetry = null
	edits.age_years = traits.age_years
	edits.contour_strength = null
	check(faces.generate_vertices(person, edits) == current, "Age restored")


func _test_contours(faces: BTFaces, person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	var traits := faces.get_traits(person)
	var weights := faces.get_weights(person)
	check(traits.contour_strength == 1.0, "Contour default strength")
	var before := faces._model.vertices(weights)
	faces._aging.apply(before, person.child("face", "age"), traits, faces.get_control_values(person))
	faces._asymmetry.apply(before, person.child("face", "asymmetry"), traits.asymmetry,
			traits.age_years, faces.get_control_values(person))
	faces._lids.fit(faces._model, before)
	edits.contour_strength = 0
	check(faces.generate_vertices(person, edits) == before, "Zero strength changed pre-contour shape")
	edits.contour_strength = 1
	for key in BTFaces.Contours.KEYS:
		edits.set(key, 0.0)
	check(faces.generate_vertices(person, edits) == before, "Nonzero offset at zero fields")
	for key in BTFaces.Contours.KEYS:
		var expected := person.child("face", "contours", key).random().uint32() / 2147483648.0 - 1.0
		check(traits[key] == expected, "Contour path " + key)
		edits.set(key, -1)
		var negative := faces.generate_vertices(person, edits)
		edits.set(key, 1)
		var positive := faces.generate_vertices(person, edits)
		check(negative != before and positive != before and negative != positive, "No effect from " + key)
		edits.set(key, 0.0)


func _test_skin(faces: BTFaces, person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	var mesh := faces.generate_mesh(person)
	var skin := mesh.surface_get_material(0)
	var other := faces.generate_mesh(Seedpath.from_hash(person.hex)).surface_get_material(0)
	for key in ["pigment", "maturity", "seniority", "undertone", "freckling", "marks", "grain", "lines"]:
		var value: Variant = skin.get_shader_parameter(key)
		check(value != null and value == other.get_shader_parameter(key), "Skin replay " + key)
	skin.set_shader_parameter("pigment", Color.WHITE)
	check(other.get_shader_parameter("pigment") != Color.WHITE, "Independent skin materials")
	var rest: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	var surface = faces._surfaces.surfaces[0]
	check(rest.size() == 3 * surface.source.size(), "Reference coordinates")
	var path := "user://skin-%d.obj" % OS.get_process_id()
	var geometry := faces.generate_vertices(person)
	var digest := ""
	for tone in [0.0, 1.0]:
		edits.skin_tone = tone
		check(faces.generate_vertices(person, edits) == geometry, "Tone changed vertices")
		check(faces.export_obj(path, person, edits) == OK, "Tone export")
		var current := FileAccess.get_sha256(path)
		check(not current.is_empty() and (digest.is_empty() or digest == current), "Tone changed OBJ")
		digest = current
		var material := faces.generate_mesh(person, edits).surface_get_material(0)
		var palette := BTFaces.Surfaces.PALETTE
		check(material.get_shader_parameter("pigment") == Color(palette[0 if tone == 0 else -1]), "Tone endpoint")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	edits.width = -2.1
	edits.age_years = 85
	var aged := faces.generate_mesh(person, edits)
	check(aged.surface_get_material(0).get_shader_parameter("seniority") ==
			BTFaces.Aging.progress(faces.get_traits(person, edits), 85.0), "Senior shading")
	check(aged.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] == rest, "Skin moved with edits")
	for key in ["undertone", "freckling", "marks", "grain", "lines"]:
		check(aged.surface_get_material(0).get_shader_parameter(key) == other.get_shader_parameter(key), "Changed " + key)


func _test_portraits(faces: BTFaces, people: Seedpath.Seed, heads: Array[PackedVector3Array]) -> void:
	check(faces.generate_portrait(null) == null, "Missing portrait identity")
	var person := people.child("port/00")
	var head := faces.generate_portrait(person)
	var brows := head.get_node("brows") as MeshInstance3D
	var lashes := head.get_node("lashes") as MeshInstance3D
	check(brows.visible and lashes.visible, "Hidden portrait features")
	head.set_layer("brows", false)
	check(not brows.visible and lashes.visible, "Independent brow visibility")
	head.set_grooming(false)
	check(not brows.visible and not lashes.visible, "Hidden grooming")
	var skin := head.mesh.surface_get_material(0)
	check(skin.get_shader_parameter("drawn_brow") == 1.0, "Bare skin brow shading")
	head.set_grooming(true)
	check(not brows.visible and lashes.visible, "Lost per-layer settings")
	head.set_layer("brows", true)
	check(skin.get_shader_parameter("drawn_brow") < 1.0, "Duplicate brow shading")
	var other := faces.generate_portrait(people.child("port/01"))
	person.child("name").random().uint32()
	var replay := BTFaces.new().generate_portrait(Seedpath.from_hash(person.hex))
	for layer in ["brows", "lashes"]:
		var first := head.get_node(layer) as MeshInstance3D
		var copy := replay.get_node(layer) as MeshInstance3D
		var second := other.get_node(layer) as MeshInstance3D
		check(first.mesh != copy.mesh and first.mesh.surface_get_material(0) != copy.mesh.surface_get_material(0),
				layer + " shared mutable storage")
		var arrays := first.mesh.surface_get_arrays(0)
		check(arrays == copy.mesh.surface_get_arrays(0), layer + " changed after restoring identity")
		check(arrays != second.mesh.surface_get_arrays(0), layer + " repeated across people")
	replay.free()
	other.free()
	var edits := BTFaces.Controls.new()
	edits.brow_density = 0
	var edited := faces.generate_portrait(person, edits)
	check(not edited.has_node("brows") and edited.get_node("lashes").mesh.surface_get_arrays(0)
			== lashes.mesh.surface_get_arrays(0), "Zero brow density changed lashes")
	edited.free()
	edits.brow_density = null
	edits.lash_length = 0
	edited = faces.generate_portrait(person, edits)
	check(not edited.has_node("lashes") and edited.get_node("brows").mesh.surface_get_arrays(0)
			== brows.mesh.surface_get_arrays(0), "Zero lash length changed brows")
	edited.free()
	edits.brow_density = 1.0
	edited = faces.generate_portrait(person, edits)
	var full: PackedVector3Array = edited.get_node("brows").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var seeded: PackedVector3Array = brows.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var kept := 0
	for vertex in full:
		if kept < seeded.size() and vertex == seeded[kept]:
			kept += 1
	check(full.size() > seeded.size() and kept == seeded.size(), "Density moved existing brow hairs")
	edited.free()
	head.free()
	edits.brow_arch = 1.0
	check(faces.generate_vertices(person, edits) == heads[0], "Grooming changed neutral anatomy")
	for i in heads.size():
		_check_roots(faces, people, "port/%02d" % i, heads[i])
	for i in 2:
		var id := "check/%03d" % i
		for key in BTFaces.Contours.KEYS:
			edits.set(key, -1 if i else 1)
		edits.brow_arch = i
		edits.lash_length = 1
		edits.tilt = -2.1 if i else 2.1
		edits.opening = -edits.tilt
		edits.age_years = 85 if i else 18
		edits.asymmetry = 1
		_check_roots(faces, people, id, faces.generate_vertices(people.child(id), edits), edits)


func _check_roots(faces: BTFaces, people: Seedpath.Seed, id: String, points: PackedVector3Array,
		edits: BTFaces.Controls = null) -> void:
	var person := people.child(id)
	var audit := {"inspect": true}
	var layers := faces._groom.build(points, person, faces.get_traits(person, edits), audit)
	check(audit.root_mm < .001 and audit.weight_error < .00001 and audit.min_weight >= -.001,
			id + " invalid attachment " + str(audit))
	check(is_finite(audit.lash_mm) and audit.lash_mm >= .05, id + " lash clearance " + str(audit.lash_mm))
	for key in ["brows", "lashes"]:
		var mesh: ArrayMesh = layers[key]
		check(mesh.get_surface_count() == 1, id + " expected one batch for " + key)
		var arrays := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		check(indices.size() > 0 and indices.size() % 3 == 0 and normals.size() == vertices.size(),
				id + " invalid mesh size " + key)
		for index in indices:
			if index < 0 or index >= vertices.size() or not vertices[index].is_finite() or not normals[index].is_normalized():
				check(false, "%s %s invalid strand vertex %d" % [id, key, index])
				break


func _test_hair(faces: BTFaces, people: Seedpath.Seed) -> void:
	var person := people.child("port/04")
	var edits := BTFaces.Controls.new()
	var defaults := faces.get_traits(person)
	for key in BTFaces.STYLES:
		for invalid in ["unknown", "", true, 1]:
			edits.set(key, invalid)
			check(faces.generate_portrait(person, edits) == null, "Invalid style " + key)
		edits.set(key, null)
		check(faces.get_traits(person, edits) == defaults, "Style reset " + key)
	for i in 125:
		var id := "port/%02d" % i if i < 25 else "check/%03d" % (i - 25)
		var seed_node := people.child(id)
		var previous := -1.0
		var style: String = faces.get_traits(seed_node).hair_style
		for age in [6, 13, 15, 18, 35, 55, 75, 85]:
			edits.age_years = age
			var values := faces.get_traits(seed_node, edits)
			check(values.gray_amount >= previous and values.gray_amount <= 1, "Gray progression " + id)
			check(values.hair_style == style, "Age changed style " + id)
			if age <= 13:
				check(values.beard_style == "clean" and values.beard_density == 0.0 and values.thinning == 0.0, "Child grooming " + id)
			previous = values.gray_amount
	edits.gray_amount = 0
	edits.thinning = 0
	edits.beard_density = .6
	edits.hair_style = "parted"
	check(faces.get_traits(person, edits).gray_amount == 0, "Explicit gray override")
	var scalp := []
	var brows := []
	for style in BTFaces.STYLES.beard_style:
		edits.beard_style = style
		var head := faces.generate_portrait(person, edits)
		var hair: Array = head.get_node("scalp").mesh.surface_get_arrays(0)
		var arch: Array = head.get_node("brows").mesh.surface_get_arrays(0)
		check(scalp.is_empty() or scalp == hair, "Beard changed scalp")
		check(brows.is_empty() or brows == arch, "Beard changed brows")
		scalp = hair
		brows = arch
		check(head.has_node("beard") == (style != "clean"), "Beard selection " + style)
		_check_hair_meshes(head)
		head.free()
	var beard := []
	edits.hair_length = 1.2
	var skin := faces.generate_vertices(person, edits)
	for style in BTFaces.STYLES.hair_style:
		edits.hair_style = style
		var head := faces.generate_portrait(Seedpath.from_hash(person.hex), edits)
		check(head._levels[0].points == skin, "Skin identity with " + style)
		check(head.has_node("scalp") == (style != "bare"), "Hair selection " + style)
		var chin: Array = head.get_node("beard").mesh.surface_get_arrays(0)
		check(beard.is_empty() or beard == chin, "Hair changed beard")
		beard = chin
		_check_hair_meshes(head)
		head.free()
	edits.thinning = 1
	edits.beard_density = 0
	var bare := faces.generate_portrait(person, edits)
	check(not bare.has_node("beard") and not bare.has_node("scalp"), "Bare head")
	bare.free()


func _check_hair_meshes(head: MeshInstance3D) -> void:
	for layer in ["scalp", "beard"]:
		var child := head.get_node_or_null(layer) as MeshInstance3D
		if not child:
			continue
		var mesh := child.mesh
		check(mesh.get_surface_count() > 0, "Missing surfaces " + layer)
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			check(vertices.size() == normals.size(), "Invalid normals " + layer)
			for j in vertices.size():
				if not vertices[j].is_finite() or not normals[j].is_normalized():
					check(false, "Invalid hair vertex %s %d" % [layer, j])
					break
			for j in arrays[Mesh.ARRAY_INDEX]:
				if j < 0 or j >= vertices.size():
					check(false, "Invalid hair index " + layer)
					break


func _test_motion(faces: BTFaces, people: Seedpath.Seed) -> void:
	var person := people.child("port/00")
	var head := faces.generate_portrait(person)
	var neutral := head.get_pose()
	var mesh := head.mesh
	var original := mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var skin := mesh.surface_get_material(0) as ShaderMaterial
	var other := BTFaces.new().generate_portrait(Seedpath.from_hash(person.hex))
	head.position = Vector3.ONE
	check(not head.playing and not head.is_processing() and head._motion == null, "Static by default")
	for name in BTFaces.Portrait.EXPRESSIONS:
		check(head.set_pose(name) and other.set_pose(name), "Unknown expression " + name)
		check(head.get_pose() == other.get_pose(), "Restored expression " + name)
		check((name == "neutral") == (neutral == head.get_pose()), "Missing expression " + name)
	other.reset_pose()
	var before := head.get_pose()
	for invalid in [{"typo": 0}, {"smile": INF}, {"jaw_open": NAN}, {"gaze_x": true}]:
		check(not head.set_pose("smile", invalid), "Accepted invalid pose")
	check(not head.set_pose("unknown") and not head.sample_at(-1) and not head.sample_at(NAN), "Invalid playback")
	check(before == head.get_pose(), "Rejected edit modified pose")
	check(head.set_pose("smile", {"smile": null}) and head.get_pose().smile > 0, "Null pose reset")
	check(head.set_pose("smile", {"smile": 0, "gaze_x": -2, "blink_left": 2}), "Directed pose")
	head.sample_at(.7)
	var pose := head.get_pose()
	check(pose.smile == 0 and pose.gaze_x == -1 and pose.blink_left == 1, "Idle overwrote pose")
	pose.smile = 1
	check(head.get_pose().smile == 0, "Shared pose dictionary")
	head.reset_pose()
	var samples := {}
	for t in [3., 2., 1., 0.]:
		head.sample_at(t)
		samples[t] = head.get_pose()
		other.sample_at(t)
		check(other.get_pose() == samples[t], "Restored playback at " + str(t))
	other.sample_at(head._schedule._first_blink + .09)
	check(other.get_pose().blink_left == 1 and other.get_pose().blink_right == 1, "Incomplete blink")
	other.reset_pose()
	for hz in [30, 60]:
		head.reset_pose()
		head.play()
		for frame in 3 * hz:
			head._process(1.0 / hz)
			if (frame + 1) % hz == 0:
				var second: float = float(frame + 1) / hz
				var current := head.get_pose()
				for key in current:
					check(is_equal_approx(current[key], samples[second][key]), "Frame rate drift in " + key)
		head.pause()
		check(is_equal_approx(head.elapsed, 3.) and not head.is_processing(), "Pause")
		head.play()
		check(is_equal_approx(head.elapsed, 3.), "Resume")
	check(head.position == Vector3.ONE and head.mesh == mesh, "Animation replaced transform or mesh")
	check(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == original, "Overwrote neutral geometry")
	check(mesh.surface_get_material(0) == skin and skin.get_shader_parameter("moving"), "Lost motion binding")
	check(other.get_pose() == neutral and not other.playing, "Playback changed another instance")
	check(not other.mesh.surface_get_material(0).get_shader_parameter("moving"), "Shared animated skin")
	check(head.set_pose("amusement", {"jaw_open": 1, "lip_press": 1, "blink_right": 1}), "Mixed pose")
	head.reset_pose()
	check(head.get_pose() == neutral and not head.playing and head.elapsed == 0, "Idle reset")
	check(not skin.get_shader_parameter("moving"), "Reset left deformation enabled")
	var object: WeakRef = weakref(head)
	head.free()
	check(object.get_ref() == null, "Held portrait after disposal")
	other.free()


func _test_creases(faces: BTFaces, people: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	for index in 6:
		var person := people.child("port/%02d" % index)
		var binding := ShaderMaterial.new()
		binding.shader = preload("res://addons/btfaces/materials/skin.gdshader")
		var path := PackedVector4Array()
		var samples := {}
		for years in [6., 17., 25., 46.5, 55., 70., 85., 46.5, 70.]:
			edits.age_years = years
			var traits := faces.get_traits(person, edits)
			preload("res://addons/btfaces/internal/creases.gd").bind(binding, person.child("face", "skin"), traits)
			var current: PackedVector4Array = binding.get_shader_parameter("crease_path")
			var depth: PackedVector4Array = binding.get_shader_parameter("crease_depth")
			if path.is_empty():
				path = current
			check(current == path and path.size() == 14, "Persistent paths through aging")
			if samples.has(years):
				check(depth == samples[years], "Crease replay")
			else:
				for i in depth.size():
					if samples.size() > 0:
						check(depth[i].z >= samples.values()[-1][i].z, "Cumulative crease depth")
					if years == 85.:
						check(depth[i].z > 0. and depth[i].w > 0., "Mature creases and expression gain")
					if i % 2 == 0:
						check(path[i] != path[i + 1], "Independent crease sides")
			samples[years] = depth
		if index > 0:
			continue
		var head := faces.generate_portrait(person, edits)
		check(head.set_pose("smile") and head._skin.get_shader_parameter("crease_depth") == samples[70.],
				"Independent expression and history")
		head.reset_pose()
		check(head._skin.get_shader_parameter("crease_path") == path, "Portrait path binding")
		head.free()
		var shape := faces.generate_vertices(person, edits)
		edits.crow_feet = 0.
		var skin := faces.generate_mesh(person, edits).surface_get_material(0)
		var changed: PackedVector4Array = skin.get_shader_parameter("crease_depth")
		for i in changed.size():
			if i in [4, 5]:
				check(changed[i].z == 0. and changed[i].w == 0., "Zero at both temples")
			else:
				check(changed[i] == samples[70.][i], "Local crease edit")
		check(faces.generate_vertices(person, edits) == shape, "Crease edit preserves anatomy")
		edits.crow_feet = null


func _test_aging(faces: BTFaces, people: Seedpath.Seed) -> void:
	var earliest := Vector4.ONE * 100.
	var latest := Vector4.ZERO
	var least := Vector4.ONE
	var most := Vector4.ZERO
	for i in 125:
		var id := "port/%02d" % i if i < 25 else "check/%03d" % (i - 25)
		var traits := faces.get_traits(people.child(id))
		var previous := Vector4.ZERO
		for step in range(201):
			var value := BTFaces.Aging.progress(traits, 35. + step * .25)
			check(value.min(previous) == previous and value.max(Vector4.ONE) == Vector4.ONE, id + " aging")
			previous = value
		for j in 4:
			var region: String = BTFaces.AGING_REGIONS[j]
			var start: float = traits[region + "_onset"]
			var stop: float = start + traits[region + "_duration"]
			var limit: float = traits[region + "_strength"]
			earliest[j] = minf(earliest[j], start)
			latest[j] = maxf(latest[j], start)
			least[j] = minf(least[j], limit)
			most[j] = maxf(most[j], limit)
			check(BTFaces.Aging.progress(traits, start)[j] == 0., region + " onset")
			check(is_equal_approx(BTFaces.Aging.progress(traits, stop)[j], limit), region + " plateau")
			check(is_equal_approx(BTFaces.Aging.progress(traits, (start + stop) * .5)[j], limit * .5), region + " midpoint")
	for j in 4:
		check(latest[j] - earliest[j] > 10. and most[j] - least[j] > .25, "Regional variation")
	var person := people.child("port/09")
	var edits := BTFaces.Controls.new()
	var samples := {}
	for age in [35., 40.25, 55., 70., 84.5, 85., 84.5, 70., 55., 40.25, 35., 70., 85., 40.25]:
		edits.age_years = age
		var points := faces.generate_vertices(person, edits)
		if age in samples:
			check(samples[age] == points, "Replay at %s" % age)
		samples[age] = points
	edits.eyes_onset = 40.
	edits.eyes_duration = 25.
	edits.eyes_strength = .8
	var early := faces.get_traits(person, edits)
	edits.eyes_onset = 55.
	var late := faces.get_traits(person, edits)
	edits.eyes_strength = .4
	var mild := faces.get_traits(person, edits)
	var at_55 := BTFaces.Aging.progress(early, 55.)
	check(at_55.x > .4, "Early orbit")
	at_55.x = 0.
	check(at_55 == BTFaces.Aging.progress(late, 55.), "Independent orbit onset")
	check(BTFaces.Aging.progress(early, 85.) == BTFaces.Aging.progress(late, 85.), "Shared plateau")
	check(is_equal_approx(BTFaces.Aging.progress(mild, 85.).x, .4), "Independent strength")


func _test_volume(faces: BTFaces, person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	edits.age_years = 85.
	for key in BTFaces.VOLUME_REGIONS:
		edits.set(key, 0.)
	for region in BTFaces.AGING_REGIONS:
		edits.set(region + "_onset", 35.)
		edits.set(region + "_duration", 25.)
		edits.set(region + "_strength", 1.)
	var reference := faces.generate_vertices(person, edits)
	var targets := {"temple_volume": 430, "under_eye_volume": 1082, "cheek_pad_volume": 2170,
			"lower_cheek_volume": 356, "jowl_volume": 772, "chin_volume": 452, "throat_volume": 1683}
	for key in targets:
		var i: int = targets[key]
		var outward := Vector3.RIGHT if key == "temple_volume" else Vector3.FORWARD
		for direction in [-1., 1.]:
			edits.set(key, direction)
			var points := faces.generate_vertices(person, edits)
			check(direction * outward.dot(points[i] - reference[i]) > .001, key + " signed projection")
			for landmark in [4841, 5526, 5517, 10527, 21451, 23021]:
				check(points[landmark] == reference[landmark], key + " protected anatomy")
		edits.set(key, 0.)
	edits.cheek_descent = 1.
	var shifted := faces.generate_vertices(person, edits)
	check(shifted[2170].y < reference[2170].y and shifted[2170].z > reference[2170].z,
			"Descending cheek leaves less fullness above")
	check(shifted[356].z < reference[356].z, "Descending cheek gains fullness below")
	edits.midface_strength = 0.
	var held := faces.generate_vertices(person, edits)
	edits.cheek_descent = -1.
	check(held == faces.generate_vertices(person, edits), "Midface timeline controls descent")
	edits.age_years = 35.
	var neutral := faces.generate_vertices(person, edits)
	for key in BTFaces.VOLUME_REGIONS:
		edits.set(key, 1.)
	check(neutral == faces.generate_vertices(person, edits), "Adult reference volume")
