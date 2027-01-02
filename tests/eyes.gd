extends SceneTree

const Lids := BTFaces.Lids
var worst := 0.0
var blink_clearance := INF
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
		check_closure(faces, id, points)
		var reference := BTFaces.Controls.new()
		reference.age_years = 35
		check_folds(id, points, faces.generate_vertices(person, reference))
		if i < 25:
			for profile in [-1., 1.]:
				var shape := BTFaces.Controls.new()
				shape.facial_profile = profile
				var variant := faces.generate_vertices(person, shape)
				var label := "%s profile %d" % [id, profile]
				inspect(faces, label, variant, neutral)
				check_closure(faces, label, variant)
		if i < 25 or "--lifetimes" in OS.get_cmdline_user_args():
			check_growth(faces, person, id, neutral)
			check_seniors(faces, person, id, neutral)
		reference.age_years = null
		reference.asymmetry = 0.0
		var off := faces.generate_vertices(person, reference)
		changes.append(difference(id, points, off))
		check_contours(faces, person, id, i, neutral)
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
	# With a narrow opening the upper lid above the rim once showed
	# a pupil through the fully closed eye.
	var narrow := BTFaces.Controls.new()
	narrow.age_years = 18
	narrow.asymmetry = 1
	narrow.opening = -2.1
	narrow.brow = -2.1
	narrow.lip_gap = -2.1
	narrow.lips = 2.1
	narrow.chin_shape = -1
	narrow.ear_projection = -1
	var stress := faces.generate_vertices(people.child("port/22"), narrow)
	var binding := faces._lids.bind_closure(faces._model, stress)
	var translation: Vector3 = faces._lids.centers[0] - faces._model._eye(stress, Lids.START[0])
	for vertex in [2920, 2921, 3261, 3262]:
		var shift := binding[vertex]
		var p := stress[vertex] + translation + Vector3(0, shift.x, shift.y) * .001
		if faces._lids.clearance(p) < .0008:
			printerr("Closed lid pierced above rim at ", vertex)
			failed = true
	print("Minimum intermediate blink clearance %.5f mm" % blink_clearance)
	print("Worst lid error %.5f mm at %s" % [worst, where])
	if not failed:
		print("Eye contact passed")
	quit(int(failed))


# Check the closed seam and the intermediate arc from pose.gdshaderinc
# independently of the contact targets used for the open eye.
func check_closure(faces: BTFaces, id: String, points: PackedVector3Array) -> void:
	var offsets := faces._lids.bind_closure(faces._model, points)
	for side in 2:
		var center := faces._model._eye(points, Lids.START[side])
		var delta: Vector3 = faces._lids.centers[side] - center
		var rim: Array = Lids.RIMS[side]
		for j in rim.size():
			if Lids.influence(j) < 1:
				continue
			var vertex: int = rim[j]
			var shift := offsets[vertex]
			var lower := j > 11 and j <= 36
			var closed := points[vertex] + Vector3(0, shift.x, shift.y) * .001
			var mm := (closed - center) * 1000
			var seam := -3.3 + .008 * mm.x * mm.x
			var contact := faces._lids.clearance(closed + delta) * 1000
			if absf(mm.y - seam - (.36 if lower else -.36)) > .001 or absf(contact - (.88 if lower else 1.22)) > .01:
				printerr(id, " missed blink contact ", vertex, " ", contact, " ", mm.y - seam)
				failed = true
			for t in [.25, .5, .75]:
				var point: Vector3 = points[vertex].lerp(closed, t)
				point.z -= absf(shift.x) * .00029 * t * (1.0 - t)
				var gap := faces._lids.clearance(point + delta) * 1000
				blink_clearance = minf(blink_clearance, gap)
				if not is_finite(gap) or gap < .05:
					printerr(id, " blink intersects globe ", vertex, " ", gap)
					failed = true


func check_contours(faces: BTFaces, person: Seedpath.Seed, id: String, index: int,
		neutral: PackedVector3Array) -> void:
	# Cycle through opposing signs, including the two all-at-once extremes.
	var edits := BTFaces.Controls.new()
	edits.age_years = 85 if index & 1 else 18
	edits.asymmetry = 1
	for j in BTFaces.Contours.KEYS.size():
		edits.set(BTFaces.Contours.KEYS[j], 1 if index & (1 << (j % 6)) else -1)
	inspect(faces, id + " contours", faces.generate_vertices(person, edits), neutral)
	# Simultaneously pinning all 15 original controls can already carry
	# the far corners outside the globe. Check exact rim preservation under
	# those combinations independently from the contact test above.
	for j in BTFaces.CONTROLS.size():
		edits.set(BTFaces.CONTROLS[j], 2.1 if index & (1 << ((j + 1) % 6)) else -2.1)
	edits.contour_strength = 0
	var before := faces.generate_vertices(person, edits)
	edits.contour_strength = 1
	var after := faces.generate_vertices(person, edits)
	if after.slice(14062) != before.slice(14062):
		printerr(id, " contours moved eyes or mouth interior")
		failed = true
	for i in [239, 2480, 746, 2987, 4853, 5312, 6128, 5623]:
		if absf(after[i].x - before[i].x) > .000001:
			printerr(id, " contour breadth drift at ", i)
			failed = true
	for i in [965, 964, 4, 4341, 2148, 1358, 121, 2362, 4841, 5525, 5945, 5526, 5517]:
		if after[i].distance_to(before[i]) > .000001:
			printerr(id, " contour landmark drift at ", i)
			failed = true
	for rim in Lids.RIMS:
		for i in rim:
			if after[i] != before[i]:
				printerr(id, " contour lid drift at ", i)
				failed = true
	var skin = faces._surfaces.surfaces[0]
	var indices: PackedInt32Array = skin.indices
	var source: PackedInt32Array = skin.source
	for j in range(0, indices.size(), 3):
		var a := source[indices[j]]
		var b := source[indices[j + 1]]
		var c := source[indices[j + 2]]
		var initial := (before[b] - before[a]).cross(before[c] - before[a])
		var final := (after[b] - after[a]).cross(after[c] - after[a])
		if not final.is_finite() or initial.dot(final) <= 0:
			printerr(id, " contour folded skin at ", [a, b, c])
			failed = true
			break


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

func check_growth(faces: BTFaces, person: Seedpath.Seed, id: String, neutral: PackedVector3Array) -> void:
	var edits := BTFaces.Controls.new()
	edits.age_years = 18
	var adult := faces.generate_vertices(person, edits)
	var chin := adult[965].y
	for years in [17.5, 17, 15.5, 15, 13, 9, 6]:
		edits.age_years = years
		var points := faces.generate_vertices(person, edits)
		var label := "%s at %s" % [id, years]
		inspect(faces, label, points, neutral)
		check_closure(faces, label, points)
		check_folds(label, points, adult)
		assert(points[965].y > chin, label)
		assert(points[4841].z > adult[4841].z, label)
		assert(points[10527].is_equal_approx(adult[10527]), label)
		chin = points[965].y


func check_seniors(faces: BTFaces, person: Seedpath.Seed, id: String, neutral: PackedVector3Array) -> void:
	var edits := BTFaces.Controls.new()
	edits.age_years = 65
	var mature := faces.generate_vertices(person, edits)
	edits.age_years = 85
	var older := faces.generate_vertices(person, edits)
	var label := id + " at 85"
	inspect(faces, label, older, neutral)
	check_closure(faces, label, older)
	check_folds(label, older, mature)
	# The outer brow and jaw descend as the lower cheek recedes.
	assert(older[99].y < mature[99].y, label)
	assert(older[769].y < mature[769].y, label)
	assert(older[2212].z > mature[2212].z, label)
