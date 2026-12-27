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
	if not failed:
		print("BTFaces tests passed")
	quit(1 if failed else 0)

