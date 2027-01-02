extends RefCounted
## Secondary outlines in the eye-centered reference frame. Express distances
## in millimeters here, then store sparse meter offsets for repeated use.
const KEYS := ["skull_depth", "forehead_slope", "cheek_fullness", "nasal_bridge",
		"nose_shape", "ear_projection", "ear_lobe", "jaw_angle", "chin_shape"]


class Field:
	var indices := PackedInt32Array()
	var offsets := PackedVector3Array()
	var triangles := PackedInt32Array()
	var edge_changes := PackedVector3Array()

	func bind(i: int, offset: Vector3) -> void:
		if offset.length_squared() > 1e-6:
			indices.append(i)
			offsets.append(offset * .001)

	# In the narrow folds of the helix, lobe and nose tip, even a small
	# offset can reverse a triangle compressed by the base controls.
	func guard(skin: PackedInt32Array) -> void:
		var delta := PackedVector3Array()
		delta.resize(14062)
		for j in indices.size():
			delta[indices[j]] = offsets[j]
		for j in range(0, skin.size(), 3):
			var a := skin[j]
			var b := skin[j + 1]
			var c := skin[j + 2]
			if delta[a] == delta[b] and delta[a] == delta[c]:
				continue
			triangles.append(a)
			triangles.append(b)
			triangles.append(c)
			edge_changes.append(delta[b] - delta[a])
			edge_changes.append(delta[c] - delta[a])

	func _safe_amount(points: PackedVector3Array, amount: float) -> float:
		# Preserve at least 20% of the current projected triangle area.
		# Use absolute quadratic loss as a conservative bound for 0..1.
		var factor := 1.0
		for j in range(0, triangles.size(), 3):
			var a := points[triangles[j]]
			var ab := points[triangles[j + 1]] - a
			var ac := points[triangles[j + 2]] - a
			var n := ab.cross(ac)
			var k := j / 3 * 2
			var u := edge_changes[k] * amount
			var v := edge_changes[k + 1] * amount
			var loss := absf(n.dot(u.cross(v))) - n.dot(ab.cross(v) + u.cross(ac))
			if loss > 0:
				factor = minf(factor, .8 * n.length_squared() / loss)
		return amount * factor

	func apply(points: PackedVector3Array, amount: float) -> void:
		if amount == 0:
			return
		if not triangles.is_empty():
			amount = _safe_amount(points, amount)
		for j in indices.size():
			points[indices[j]] += offsets[j] * amount


const Profile := preload("facial_profile.gd")
var fields := {}
var profile := Field.new()
var chin_support := Field.new()


static func _bell(x: float, y: float) -> float:
	return exp(-x * x - y * y)


func _init(rest: PackedVector3Array, faces: String) -> void:
	for key in KEYS:
		fields[key] = Field.new()
	for i in 14062:
		var p := rest[i] * 1000.0
		var x := absf(p.x)
		var side := signf(p.x)
		var y := p.y
		var z := p.z
		if y < -129:
			continue
		profile.bind(i, Profile.displacement(p))
		var support := smoothstep(76., 101., -y) * (1. - smoothstep(106., 128., -y))
		support *= (1. - smoothstep(8., 46., x)) * (1. - smoothstep(-16., 14., z))
		chin_support.bind(i, Vector3.FORWARD * 5. * support)
		# Occiput behind the ears. Pivot the forehead above the brow ridge.
		var skull := smoothstep(92, 169, z) * smoothstep(-89, -16, y)
		var forehead := smoothstep(20, 65, y) * (1 - smoothstep(8, 90, z))
		fields.skull_depth.bind(i, Vector3.BACK * 11.0 * skull)
		fields.forehead_slope.bind(i, Vector3.BACK * 7.0 * forehead)

		# The helix flares away from its attachment. Lengthen the free
		# lobe below the concha, with a gentler lateral displacement.
		var ear := smoothstep(60, 83, z) * (1 - smoothstep(94, 107, z)) * (1 - smoothstep(-5, 7, y))
		var rim := smoothstep(72, 94, x) * ear
		var lobe := ear * smoothstep(65, 80, x) * smoothstep(30, 53, -y)
		fields.ear_projection.bind(i, Vector3(6.2 * side, 0, -2.1) * rim)
		fields.ear_lobe.bind(i, Vector3(1.4 * side, -5.5, .7) * lobe)

		if z > 48 or y > 5:
			continue
		# Leave the measured nasal root, tip and alar width fixed. Change
		# the dorsum in profile and the breadth and roll of the tip flanks.
		var bridge := _bell(x / 9.5, (y + 13) / 13) * (1 - smoothstep(8, 16, x))
		bridge *= smoothstep(-33, -23, y) * (1 - smoothstep(-6, 5, y))
		fields.nasal_bridge.bind(i, Vector3.FORWARD * 3.7 * bridge)
		var tip := _bell((x - 6) / 6.5, (y + 35) / 10) * smoothstep(0, 5, x)
		tip *= (1 - smoothstep(12, 18, x)) * smoothstep(32, 45, -z)
		fields.nose_shape.bind(i, Vector3(1.85 * side, 1.3, -1.2) * tip)

		# Buccal volume between cheekbone and jaw, independent of descent
		# with age. The displacement turns outward around the side of the face.
		var cheek := _bell((x - 48) / 25, (y + 47) / 25)
		cheek *= smoothstep(20, 36, -y) * smoothstep(25, 36, x) * (1 - smoothstep(4, 26, z))
		var turn := smoothstep(30, 65, x)
		fields.cheek_fullness.bind(i, Vector3(side * (2 + 5 * turn), 0, -5 + 4 * turn) * cheek)

		# Lower the jaw corner and fill the diagonal towards the chin,
		# preserving the jaw span and the midline chin landmarks.
		var jaw := _bell((x - 48) / 20, (y + 85) / 20) * smoothstep(27, 42, x)
		jaw *= (1 - smoothstep(27, 48, z)) * smoothstep(-122, -99, y)
		var widen := 1.0 - smoothstep(6, 26, z)
		fields.jaw_angle.bind(i, Vector3(side * 4.5 * widen, -6.2, -.7) * jaw)
		var chin := _bell((x - 20) / 16, (y + 102) / 15)
		chin *= smoothstep(0, 14, x) * smoothstep(81, 98, -y) * smoothstep(-129, -109, y)
		chin *= 1 - smoothstep(-15, 12, z)
		fields.chin_shape.bind(i, Vector3(side * 4.0, -2.6, -2.0) * chin)

	var skin := PackedInt32Array()
	for line in faces.substr(0, faces.find("g M_GumsTongue")).split("\n", false):
		if line.begins_with("f "):
			var polygon := line.substr(2).split_floats(" ", false)
			for j in range(2, polygon.size()):
				skin.append(int(polygon[0]) - 1)
				skin.append(int(polygon[j - 1]) - 1)
				skin.append(int(polygon[j]) - 1)
	for key in ["ear_projection", "ear_lobe", "nose_shape"]:
		fields[key].guard(skin)


func apply(points: PackedVector3Array, traits: Dictionary, values: Dictionary) -> void:
	var blend := Profile.strength(traits)
	profile.apply(points, blend if blend > 0. else blend * .46)
	# Narrowing the jaw can pull the chin farther back than the lip.
	# Compensate only on profiles with a pronounced existing setback.
	if blend > 0.:
		var setback := points[964].z - points[5945].z
		chin_support.apply(points, blend * smoothstep(.005, .017, setback))
	if traits.contour_strength == 0:
		return
	# Leave less room for a second push towards an anatomical extreme.
	var extent := {
		"skull_depth": values.length, "forehead_slope": -values.brow,
		"cheek_fullness": values.cheeks, "nasal_bridge": values.nose_tip,
		"nose_shape": values.nose_width, "ear_projection": values.width,
		"ear_lobe": values.length, "jaw_angle": values.jaw, "chin_shape": values.chin,
	}
	for key in KEYS:
		var amount: float = traits[key] * traits.contour_strength
		if key in ["cheek_fullness", "jaw_angle", "chin_shape", "nasal_bridge"]:
			amount *= .30 + .70 * smoothstep(13.0, 18.0, traits.age_years)
		var room := 1.0 - .45 * smoothstep(1.25, 2.1, extent[key] * signf(amount))
		fields[key].apply(points, amount * room)
