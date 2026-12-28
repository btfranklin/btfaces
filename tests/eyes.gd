extends SceneTree

const Lids := BTFaces.Lids
var worst := 0.0
var where := ""
var failed := false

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
		inspect(faces, id, faces.generate_vertices(people.child(id)), neutral)
	for i in 8:
		var edits := BTFaces.Controls.new()
		edits.opening = 2.1 if i & 1 else -2.1
		edits.spacing = 2.1 if i & 2 else -2.1
		edits.tilt = 2.1 if i & 4 else -2.1
		inspect(faces, "port/00 extremes %d" % i, faces.generate_vertices(first, edits), neutral)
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
