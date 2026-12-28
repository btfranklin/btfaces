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
	_test_skin(faces, first)
	_test_mesh(faces, first, heads[0])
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
		for value in [-500, 0, 500]:
			edits.set(key, value)
			var expected := traits.duplicate()
			expected[key] = clampf(value, bounds[0], bounds[1])
			check(faces.get_traits(person, edits) == expected, "Trait edit " + key)
			check(faces.get_weights(person, edits) == weights, "Trait changed weights " + key)
		edits.set(key, null)
		check(faces.generate_vertices(person, edits) == current, "Reset " + key)
	edits.asymmetry = 0
	var symmetric := faces.generate_vertices(person, edits)
	var aged := faces._model.vertices(weights)
	faces._aging.apply(aged, person.child("face", "age"), traits.age_years)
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
	check(faces.generate_vertices(person, edits) == current, "Age restored")


func _test_skin(faces: BTFaces, person: Seedpath.Seed) -> void:
	var edits := BTFaces.Controls.new()
	var mesh := faces.generate_mesh(person)
	var skin := mesh.surface_get_material(0)
	var other := faces.generate_mesh(Seedpath.from_hash(person.hex)).surface_get_material(0)
	for key in ["pigment", "maturity", "undertone", "freckling", "marks", "grain", "lines"]:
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
	check(aged.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] == rest, "Skin moved with edits")
	for key in ["undertone", "freckling", "marks", "grain", "lines"]:
		check(aged.surface_get_material(0).get_shader_parameter(key) == other.get_shader_parameter(key), "Changed " + key)
