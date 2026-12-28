extends SceneTree

const Lids := BTFaces.Lids
var worst := 0.0
var where := ""
var failed := false
const Balance := BTFaces.Asymmetry
var changes: Array[PackedFloat32Array] = []

func _initialize() -> void:
	var faces := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	var first := people.child("port/00")
	var mesh := faces.generate_mesh(first)
	var other := faces.generate_mesh(first)
	var iris: Color = mesh.surface_get_material(3).get_shader_parameter("iris")
	assert(iris == mesh.surface_get_material(4).get_shader_parameter("iris"))
	mesh.surface_get_material(3).set_shader_parameter("iris", Color.WHITE)
	assert(other.surface_get_material(3).get_shader_parameter("iris") == iris)
	var neutral := faces.generate_vertices(first)
	for i in 125:
		var id := "port/%02d" % i if i < 25 else "check/%03d" % (i - 25)
		var person := people.child(id)
		var points := faces.generate_vertices(person)
		inspect(faces, id, points, neutral)
		var reference := BTFaces.Controls.new()
		reference.age_years = 35
		check_folds(id, points, faces.generate_vertices(person, reference))
		reference.age_years = null
		reference.asymmetry = 0.0
		var off := faces.generate_vertices(person, reference)
		changes.append(difference(id, points, off))
	for j in Balance.KEYS.size():
		var low := INF
		var high := -INF
		var total := 0.0
		for row in changes:
			low = minf(low, row[j])
			high = maxf(high, row[j])
			total += row[j]
		var mean := total / changes.size()
		print("%s signed mm %.4f to %.4f, mean %.4f" % [Balance.KEYS[j], low, high, mean])
		if low >= 0 or high <= 0 or absf(mean) > .2:
			failed = true
	for i in 8:
		var edits := BTFaces.Controls.new()
		edits.opening = 2.1 if i & 1 else -2.1
		edits.spacing = 2.1 if i & 2 else -2.1
		edits.tilt = 2.1 if i & 4 else -2.1
		edits.mouth = -edits.spacing
		edits.lip_gap = edits.tilt
		edits.lips = edits.opening
		var initial := PackedFloat32Array()
		for age in [18, 35, 85]:
			edits.age_years = age
			var name := "port/00 extremes %d at %d" % [i, age]
			edits.asymmetry = 0.0
			var off := faces.generate_vertices(first, edits)
			edits.asymmetry = 1.0
			var points := faces.generate_vertices(first, edits)
			inspect(faces, name, points, neutral)
			var shift := difference(name, points, off)
			if age == 18:
				initial = shift
			for j in shift.size():
				if initial[j] * shift[j] < -.00001:
					printerr(name, " reversed tendency ", Balance.KEYS[j])
					failed = true
	print("Worst lid error %.5f mm at %s" % [worst, where])
	if not failed:
		print("Eye contact passed")
	quit(int(failed))


func inspect(faces: BTFaces, id: String, points: PackedVector3Array, neutral: PackedVector3Array) -> void:
	for side in 2:
		var start: int = Lids.START[side]
		var shift := points[start] - neutral[start]
		for i in range(start, start + 1570):
			if (points[i] - neutral[i] - shift).length() > .000001:
				printerr(id, " distorted eye at ", i)
				failed = true
				break
		var delta: Vector3 = faces._lids.centers[side] - faces._model._eye(points, start)
		for j in Lids.RIMS[side].size():
			if Lids.influence(j) < 1.0:
				continue
			var vertex: int = Lids.RIMS[side][j]
			var gap := faces._lids.clearance(points[vertex] + delta) * 1000
			var error := absf(gap - (.65 if j > 11 and j < 34 else 1.05))
			if error > worst:
				worst = error
				where = "%s vertex %d" % [id, vertex]
			if not is_finite(gap) or gap < .1 or gap > 2.0:
				printerr(id, " lid ", vertex, " gap ", gap)
				failed = true

# Thin folds and joins that reversed in the first age masks.
const FOLDS := [
	[13333, 6589, 6548], [6551, 6580, 13351], [6580, 6550, 13330],
	[6593, 6622, 13735], [6622, 6592, 13714], [696, 678, 1040],
	[2937, 3259, 3260], [4124, 3260, 3259], [2919, 4168, 4169],
	[6204, 6231, 6230], [6702, 6676, 12582], [5748, 5726, 5751], [5703, 5730, 5727]
]


func check_folds(id: String, points: PackedVector3Array, base: PackedVector3Array) -> void:
	for f in FOLDS:
		var before := (base[f[1]] - base[f[0]]).cross(base[f[2]] - base[f[0]])
		var after := (points[f[1]] - points[f[0]]).cross(points[f[2]] - points[f[0]])
		if before.dot(after) <= 0.0:
			printerr(id, " folded skin at ", f)
			failed = true

func difference(id: String, points: PackedVector3Array, off: PackedVector3Array) -> PackedFloat32Array:
	var delta := Balance.measure(points)
	var base := Balance.measure(off)
	var limits := [1.95, 1.0, 2.51, 1.11, 1.1, 1.36]
	for i in delta.size():
		delta[i] -= base[i]
		if absf(delta[i]) > limits[i]:
			printerr(id, " ", Balance.KEYS[i], " changed by ", delta[i], " mm")
			failed = true
	return delta
