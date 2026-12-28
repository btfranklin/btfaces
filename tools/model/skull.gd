extends SceneTree
## Neutral half cranium and mandible in millimetres, +Z anterior. Seeded
## landmarks shape each bone at runtime without resampling either volume.
const CONDYLE := Vector3(52, -22, 3)
const STEP := 2.45
const ORIGIN := Vector3(-STEP * .5, -109, -114)
const SIZE := Vector3i(37, 91, 90)
const Y := SIZE.x
const Z := SIZE.x * SIZE.y
var density := PackedFloat32Array()
var points := PackedVector3Array()
var triangles := PackedInt32Array()
var shade := PackedFloat32Array()


func _initialize():
	_cranium()
	var data := _bake()
	_mandible()
	data.set_meta("mandible", _bake())
	data.set_meta("condyle", CONDYLE)
	var error := ResourceSaver.save(data, "res://addons/btfaces/data/skull.res", ResourceSaver.FLAG_COMPRESS)
	quit(error)


func _cranium():
	density.resize(Z * SIZE.z)
	density.fill(100.)
	# Vault, occiput, frontal bone and cranial base.
	_sculpt(Vector3(0, 29, -14), Vector3(73, 70, 90))
	_sculpt(Vector3(0, 10, -42), Vector3(65, 50, 62), 12)
	_sculpt(Vector3(0, 39, 35), Vector3(63, 53, 46), 11)
	_sculpt(Vector3(0, 2, 26), Vector3(55, 38, 44), 8)
	_sculpt(Vector3(0, -23, -25), Vector3(45, 22, 38), 8)
	_sculpt(Vector3(0, -45, -19), Vector3(15, 22, 17), 3, true)
	_sculpt(Vector3(57, -22, -19), Vector3(8, 14, 11), 6)
	_sculpt(Vector3(64, 9, 35), Vector3(12, 34, 30), 8, true)
	# Frontal process, zygoma and the temporal arch returning to the ear.
	_sculpt(Vector3(28, 22, 66), Vector3(28, 10, 12), 6, false, Vector3(.24, -.17, 0))
	_sculpt(Vector3(53, 1, 54), Vector3(9, 21, 14), 6)
	_sculpt(Vector3(51, -14, 56), Vector3(16, 15, 19), 6, false, Vector3(.33, .15, 0))
	_sculpt(Vector3(63, -10, 25), Vector3(5, 5, 32), 3, false, Vector3(0, 0, .07))
	_sculpt(Vector3(58, -12, 0), Vector3(7, 7, 14), 4)
	_sculpt(Vector3(65, -17, -10), Vector3(15, 4, 4), 1.8, true)
	# Maxillary buttresses, palate and nasal bridge.
	_sculpt(Vector3(0, -28, 58), Vector3(34, 24, 27), 6)
	_sculpt(Vector3(0, -32, 45), Vector3(33, 16, 22), 6)
	_sculpt(Vector3(30, -21, 63), Vector3(22, 10, 13), 6)
	_sculpt(Vector3(32, -34, 53), Vector3(9, 16, 17), 5, false, Vector3(.3, 0, 0))
	_sculpt(Vector3(0, 2, 75), Vector3(12, 23, 12), 5)
	_sculpt(Vector3(0, -8, 83), Vector3(9, 15, 10), 4)
	_sculpt(Vector3(13, -19, 72), Vector3(9, 22, 10), 4)
	# Orbit tapers towards the optic canal. Give the lateral rim a setback.
	_sculpt(Vector3(32, 0, 71), Vector3(21, 18, 37), 2.3, true, Vector3(-.16, -.1, -.21))
	_sculpt(Vector3(29, 2, 56), Vector3(17, 14, 24), 4, true)
	_sculpt(Vector3(24, 3, 35), Vector3(4, 4, 10), 1, true)
	_sculpt(Vector3(27, -24, 74), Vector3(2.4, 2.4, 5), 1, true)
	# Piriform aperture, conchae and a thin central septum.
	_sculpt(Vector3(0, -24, 81), Vector3(10.5, 16.4, 29), 1.6, true)
	_sculpt(Vector3(0, -13, 92), Vector3(6, 10, 13), 1.5, true)
	_sculpt(Vector3(6, -30, 78), Vector3(6.5, 8, 21), 1.5, true)
	_sculpt(Vector3(0, -27, 65), Vector3(1.8, 15, 14), 1)
	_sculpt(Vector3(9, -28, 65), Vector3(4, 4, 11), 1)
	_sculpt(Vector3(0, -40, 83), Vector3(4, 4, 5), 2)
	for i in 8:
		var t := (i + .5) * .21
		var rise := 5 * sin(t) * sin(t)
		_sculpt(Vector3(28 * sin(t), -43 + rise, 43 + 38 * cos(t)), Vector3(6, 9, 7), 2)
	# The temporal socket is slightly wider than the condyle. The shallow
	# depression extends forward along the path of the opening joint.
	_sculpt(CONDYLE + Vector3(0, 0, 3), Vector3(12, 6.5, 12), 2, true)


func _mandible():
	density.resize(Z * SIZE.z)
	density.fill(100.)
	# The ramus splits into a blunt hinge and a smaller forward process.
	_sculpt(CONDYLE, Vector3(9, 4.5, 6), 2)
	_sculpt(Vector3(50, -39, 5), Vector3(5.5, 18, 7), 3, false, Vector3(-.12, 0, 0))
	_sculpt(Vector3(46, -36, 24), Vector3(4, 15, 8), 2)
	_sculpt(Vector3(46, -51, 14), Vector3(6, 22, 18), 4)
	_sculpt(Vector3(43, -62, 21), Vector3(7, 14, 21), 4)
	_sculpt(Vector3(36, -71, 44), Vector3(8, 12, 26), 5, false, Vector3(0, .32, .32))
	_sculpt(Vector3(0, -82, 75), Vector3(29, 11, 11), 5)
	for i in 8:
		var t := (i + .5) * .21
		var x := 28 * sin(t)
		var z := 44 + 38 * cos(t)
		var rise := 5 * sin(t) * sin(t)
		_sculpt(Vector3(x, -78 + rise, z - 5), Vector3(7, 12, 10), 3)
	_sculpt(Vector3(23, -75, 72), Vector3(2.5, 2.2, 5), 1, true)


func _bake() -> Resource:
	_extract()
	density.clear()
	_smooth()
	var data := Resource.new()
	data.set_meta("points", points)
	data.set_meta("shade", shade)
	data.set_meta("triangles", triangles)
	points = PackedVector3Array()
	triangles = PackedInt32Array()
	shade = PackedFloat32Array()
	return data


# A shear in XY, YZ or XZ inclines a landmark without rotating the field.
func _sculpt(center: Vector3, radii: Vector3, blend := 4., cut := false, shear := Vector3.ZERO):
	var extent := radii + Vector3.ONE * (blend + 2.)
	extent.x += absf(shear.x) * extent.y + absf(shear.z) * extent.z
	extent.y += absf(shear.y) * extent.z
	var lo := Vector3i(((center - extent - ORIGIN) / STEP).floor()).max(Vector3i.ZERO)
	var hi := Vector3i(((center + extent - ORIGIN) / STEP).ceil()).min(SIZE)
	var radius := minf(radii.x, minf(radii.y, radii.z))
	var sign_factor := -1. if cut else 1.
	for k in range(lo.z, hi.z):
		var z := ORIGIN.z + k * STEP - center.z
		for j in range(lo.y, hi.y):
			var y := ORIGIN.y + j * STEP - center.y
			var v := (y + z * shear.y) / radii.y
			var d := v * v + z * z / (radii.z * radii.z)
			var offset := ORIGIN.x - center.x + y * shear.x + z * shear.z
			var base := k * Z + j * Y
			for i in range(lo.x, hi.x):
				var u := (offset + i * STEP) / radii.x
				var b := (sqrt(u * u + d) - 1.) * radius
				var a := density[base + i] * sign_factor
				var h := maxf(blend - absf(a - b), 0.)
				density[base + i] = sign_factor * (minf(a, b) - h * h / (4. * blend))


# Surface nets place one vertex at the mean of a cell's edge crossings.
func _extract():
	var cells := PackedInt32Array()
	cells.resize(density.size())
	var stride := [1, Y, Z]
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for k in SIZE.z - 1:
		for j in SIZE.y - 1:
			for i in SIZE.x - 1:
				var cell := i + j * Y + k * Z
				var inside := density[cell] < 0.
				if (inside == (density[cell + 1] < 0.) and inside == (density[cell + Y] < 0.)
						and inside == (density[cell + Z] < 0.) and inside == (density[cell + Y + Z] < 0.)
						and inside == (density[cell + 1 + Y] < 0.) and inside == (density[cell + 1 + Z] < 0.)
						and inside == (density[cell + 1 + Y + Z] < 0.)):
					continue
				var sum := Vector3.ZERO
				var count := 0
				cells[cell] = points.size()
				for axis in 3:
					var a: int = stride[axis]
					var b: int = stride[(axis + 1) % 3]
					var c: int = stride[(axis + 2) % 3]
					for corner in 4:
						var edge := cell + (corner & 1) * b + (corner >> 1) * c
						var d := density[edge]
						var other := density[edge + a]
						if (d < 0.) == (other < 0.):
							continue
						sum += axes[axis] * (d / (d - other))
						sum += axes[(axis + 1) % 3] * (corner & 1)
						sum += axes[(axis + 2) % 3] * (corner >> 1)
						count += 1
						if corner == 0 and (i > 0 or axis == 0):
							var p := cells[cell]
							var q := cells[cell - b] if inside else cells[cell - c]
							var r := cells[cell - b - c]
							var s := cells[cell - c] if inside else cells[cell - b]
							triangles.append_array(PackedInt32Array([p, q, r, p, r, s]))
				var point := ORIGIN + (Vector3(i, j, k) + sum / count) * STEP
				point.x = 0. if i == 0 else point.x
				points.append(point)
				shade.append(_occlusion(point))


func _occlusion(p: Vector3) -> float:
	var cell := Vector3i(((p - ORIGIN) / STEP).round())
	var blocked := 0.
	for dx in [-4, 0, 4]:
		for dy in [-4, 0, 4]:
			for dz in [-4, 0, 4]:
				var q := cell + Vector3i(dx, dy, dz)
				q.x = absi(q.x)
				if q.x < SIZE.x and q.y >= 0 and q.y < SIZE.y and q.z >= 0 and q.z < SIZE.z:
					blocked += 1. - smoothstep(-7., 7., density[q.x + q.y * Y + q.z * Z])
	var orbit := Vector2((p.x - 31) / 23, p.y / 20).length()
	var nose := Vector2(p.x / 14, (p.y + 23) / 19).length()
	var dark := (1. - smoothstep(.85, 1.1, orbit)) * (1. - smoothstep(49, 74, p.z))
	dark = maxf(dark, (1. - smoothstep(.83, 1.1, nose)) * (1. - smoothstep(65, 86, p.z)))
	dark *= smoothstep(19, 29, p.z)
	return (1. - .55 * smoothstep(13., 23., blocked)) * (1. - dark * .94)


# Relax grid-scale pinching without rounding away the thin nasal bones.
func _smooth():
	var count := PackedInt32Array()
	count.resize(points.size())
	for i in triangles:
		count[i] += 1
	for pass_index in 4:
		var positions := PackedVector3Array()
		var shadows := PackedFloat32Array()
		positions.resize(points.size())
		shadows.resize(points.size())
		for i in range(0, triangles.size(), 3):
			for j in 3:
				var a := triangles[i + j]
				var b := triangles[i + (j + 1) % 3]
				var c := triangles[i + (j + 2) % 3]
				positions[a] += points[b] + points[c]
				shadows[a] += shade[b] + shade[c]
		for i in points.size():
			var weight := .5 / count[i]
			var mean := positions[i] * weight
			if points[i].x == 0.:
				mean.x = 0.
			points[i] = points[i].lerp(mean, .42)
			shade[i] = lerpf(shade[i], shadows[i] * weight, .68)
