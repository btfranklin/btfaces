extends RefCounted
## Shape the paired bones and dental arches in millimetres around the eye line.
const Motion := preload("articulation.gd")
static var field: Resource
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var joints := PackedInt32Array()
var seed: Seedpath.Seed
var bone: Color
var breadth: float
var height: float
var length: float
var orbit: float
var brow: float
var jaw: float
var chin: float
var cheek: float
var aperture: float
var tilt: float
var angle: float
var projection: float
var arch: float
var bite: float
var asymmetry: float
var suture: float


static func generate(person: Seedpath.Seed) -> MeshInstance3D:
	if not field:
		field = load("res://addons/btfaces/data/skull.res")
		if not field:
			push_error("BTFaces could not load the skull surface.")
			return null
	var skull := new()
	return skull._build(person.child("skull"))


func _sample(key: String) -> float:
	return seed.child(key).random().random() * 2. - 1.


func _build(identity: Seedpath.Seed) -> MeshInstance3D:
	seed = identity
	bone = Color("b59e78").lerp(Color("eee3cb"), .54 + .46 * _sample("ivory"))
	breadth = _sample("breadth")
	height = _sample("height")
	length = _sample("length")
	orbit = _sample("orbit")
	brow = _sample("brow")
	jaw = _sample("jaw")
	chin = _sample("chin")
	cheek = _sample("cheek")
	aperture = _sample("aperture")
	tilt = _sample("tilt")
	angle = _sample("angle")
	projection = _sample("projection")
	arch = _sample("arch")
	bite = _sample("bite")
	asymmetry = _sample("asymmetry")
	suture = _sample("suture")
	var mandible: Resource = field.get_meta("mandible")
	for side in [1, -1]:
		_half(field, side, 0)
		_teeth(side, true)
		_half(mandible, side, 1)
		_teeth(side, false)
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var normal := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in normals.size():
		var n := normals[i]
		if absf(vertices[i].x) < .000001:
			n.x = 0.
		normals[i] = n.normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_COLOR] = colors
	Motion.bind_vertices(arrays, joints)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .74
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var head := Motion.new()
	head.name = "Skull"
	var condyle: Vector3 = field.get_meta("condyle")
	var hinge := (_shape(condyle, 1) + _shape(condyle, -1)) * .5
	head.setup_jaw(hinge)
	head.mesh = mesh
	head.finish()
	return head


func _shape(p: Vector3, side: int) -> Vector3:
	var face := smoothstep(28., 64., p.z)
	var lower := smoothstep(28., 78., -p.y)
	var socket := face * (1. - smoothstep(18., 40., absf(p.y)))
	var malar := smoothstep(30., 63., p.x) * (1. - smoothstep(14., 42., absf(p.y + 13.)))
	var occiput := 1. - smoothstep(-72., 14., p.z)
	var vault := smoothstep(21., 73., p.y)
	var ramus := smoothstep(17., 40., p.x) * (1. - smoothstep(22., 68., p.z))
	var x := p.x * (1. + .085 * breadth + .14 * jaw * lower + .075 * cheek * malar)
	x += 1.9 * arch * smoothstep(5., 20., p.x) * face * (1. - lower)
	x += 3. * angle * lower * ramus
	x += aperture * p.x * .18 * face * (1. - smoothstep(12., 26., p.x))
	var y := p.y * (1. + height * .08 + .16 * orbit * socket + .07 * chin * lower)
	y += 5. * angle * lower * ramus + 5. * vault * length * occiput
	y += 1.5 * socket * side * asymmetry * smoothstep(0., 22., p.x)
	y += 2.8 * arch * socket * smoothstep(5., 19., absf(p.x - 32.)) * clampf(p.y / 12., -1., 1.)
	y += tilt * (p.x - 28.) * .11 * socket
	var z := p.z - length * 11. * occiput
	z += 5.5 * projection * face * smoothstep(12., 60., -p.y)
	z += 4.5 * bite * face * smoothstep(68., 95., -p.y)
	z -= 6. * brow * vault * face
	z += 4. * brow * face * (1. - smoothstep(3., 27., absf(p.y - 18.)))
	z += 4. * chin * lower * face + 3. * cheek * malar
	return Vector3(side * x, y, 65. - z) * .001


# Serrated coronal, sagittal and lambdoid sutures meet on the vault.
func _sutures(p: Vector3, side: int) -> float:
	if p.y < 0.:
		return 1.
	var u := p.x * side + .59 * p.z + .31 * p.y + 6. * suture
	var serration := .8 * sin(1.3 * u) + .48 * sin(4.7 * u) + .72 * sin(.32 * u)
	var coronal := p.z - 12. - .17 * (90. - p.y)
	var lambdoid := p.z + 85. - .57 * p.x
	var seam := minf(absf(coronal + serration), absf(lambdoid - serration))
	if coronal <= 0. and lambdoid >= 0. and p.y > 38.:
		seam = minf(seam, absf(p.x * side + serration))
	return 1. - .20 * (1. - smoothstep(.1, 1.9, seam)) * smoothstep(0., 28., p.y)


func _half(part: Resource, side: int, joint: int):
	var points: PackedVector3Array = part.get_meta("points")
	var shading: PackedFloat32Array = part.get_meta("shade")
	var triangles: PackedInt32Array = part.get_meta("triangles")
	var start := vertices.size()
	for i in points.size():
		var p := points[i]
		vertices.append(_shape(p, side))
		joints.append(joint)
		var shade := shading[i] * _sutures(p, side)
		shade *= .988 + .012 * sin(37.7 * p.y + 53.63 * p.z + 17.91 * p.x * side)
		colors.append(Color(bone.r * shade, bone.g * shade, bone.b * shade))
	for i in range(0, triangles.size(), 3):
		indices.append(start + triangles[i])
		indices.append(start + triangles[i + (1 if side > 0 else 2)])
		indices.append(start + triangles[i + (2 if side > 0 else 1)])


func _teeth(side: int, upper: bool):
	const STEPS := 12
	const ANGLES := [.146, .412, .641, .854, 1.059, 1.29, 1.543, 1.78]
	const WIDTHS := [8.1, 6.7, 7., 6.8, 7.2, 9.3, 9.5, 8.2]
	const WIDTH := [.55, .94, 1., .90]
	const DEPTH := [.50, .97, 1., .72]
	const HEIGHT := [14., 9., 4., .57]
	const SHADE := [.45, .79, 1., .95]
	var joint := 0 if upper else 1
	var tooth := bone.lerp(Color("fff7e4"), .48)
	for i in ANGLES.size():
		var rng := seed.child("tooth", side, int(upper), i).random()
		var t: float = ANGLES[i]
		var x := 28. * sin(t)
		var z := 44. + 38. * cos(t) - (0. if upper else 2.4)
		var y := -60. + 4. * sin(t) * sin(t)
		var basis := Vector2(28. * cos(t), -38. * sin(t)).normalized().rotated((rng.random() - .5) * .18)
		var half_width: float = WIDTHS[i] * (.45 + rng.random() * .055)
		var depth := 3.1 if i < 3 else 5.1
		var wear := .36 * rng.random()
		var start := vertices.size()
		var winding := 1 if upper == (side > 0) else -1
		for row in HEIGHT.size():
			for j in STEPS:
				var u := TAU * j / STEPS
				var w := signf(cos(u)) * pow(absf(cos(u)), .60)
				var d := signf(sin(u)) * pow(absf(sin(u)), .60)
				var width := half_width * w * float(WIDTH[row])
				var thick := depth * d * float(DEPTH[row])
				var h: float = HEIGHT[row] + wear
				if i < 2 and row >= 3:
					thick *= .58
				if i > 2 and row == 3:
					h += .8 - .99 * absf(w * d)
				if i == 2 and row >= 3:
					h += absf(w) * 1.7 - .5
				var point := Vector3(x + basis.x * width - basis.y * thick, y + (h if upper else -h),
						z + basis.y * width + basis.x * thick)
				vertices.append(_shape(point, side))
				joints.append(joint)
				var shade: float = SHADE[row]
				colors.append(Color(tooth.r * shade, tooth.g * shade, tooth.b * shade))
				if row > 0:
					var a := start + (row - 1) * STEPS + j
					var b := start + (row - 1) * STEPS + posmod(j + winding, STEPS)
					indices.append_array(PackedInt32Array([a, b, b + STEPS, a, b + STEPS, a + STEPS]))
		# Fan the enamel into the cusp and close the buried root.
		var tip := vertices.size()
		var h := wear + (-.2 if i == 2 else .12)
		vertices.append(_shape(Vector3(x, y + (h if upper else -h), z), side))
		vertices.append(_shape(Vector3(x, y + (15. if upper else -15.), z), side))
		joints.append(joint)
		joints.append(joint)
		colors.append(tooth.darkened(.18))
		colors.append(tooth.darkened(.58))
		var crown := start + (HEIGHT.size() - 1) * STEPS
		for j in STEPS:
			var next := posmod(j + winding, STEPS)
			indices.append_array(PackedInt32Array([crown + j, crown + next, tip, start + next, start + j, tip + 1]))
