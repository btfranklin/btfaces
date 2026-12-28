extends "instrument.gd"
## Directional acoustic receivers built around a common amplifier and neck bearing.
const GOLD := Color("ebbd69")
const BRONZE := Color("946038")
var brass: Color
var petals: int
var flare: float
var dish: bool
var grille: bool
var horns := 0


func assemble() -> void:
	seed = seed.child("resonator")
	brass = GOLD.lerp(COPPER, choice("alloy", 10) * .072)
	petals = [0, 0, 6, 8, 10][choice("fluting", 5)]
	flare = 1.7 + choice("flare", 17) * .1
	dish = choice("depth", 3) == 0
	grille = choice("grille", 2) == 1
	var style := choice("arrangement", 4)
	var hand := 1 if choice("hand", 2) else -1
	var cant := .18 + choice("splay", 24) * .01
	_amplifier()
	match style:
		0:
			# A single collector with an optical rangefinder under the lip.
			var r := 60. + choice("radius", 17)
			_receiver(Vector3(0, 30, 63), Vector3(.09 * hand, cant + .095, -1), r)
			_camera(0, -42, 17)
			if choice("pilot", 2):
				_camera(hand * 32, -41, 10)
		1:
			# A matched stereo pair around a central optical post.
			var r := 40. + choice("radius", 16)
			for side in [-1, 1]:
				_receiver(Vector3(side * 58, 18, 55), Vector3(side * cant, .24, -1), r)
			_camera(0, -15, 26)
		2:
			# Bass and treble collectors share a side-mounted amplifier.
			var r := 53. + choice("radius", 15)
			_receiver(Vector3(hand * 34, 22, 57), Vector3(hand * .29, .22, -1), r)
			_receiver(Vector3(-hand * 52, 30, 54), Vector3(-hand * cant, .38, -1), 31 + choice("tweeter", 11))
			_camera(-hand * 30, -23, 22)
		3:
			# Three diverging horns on a common manifold.
			var r := 32. + choice("radius", 13)
			_receiver(Vector3(0, 38, 58), Vector3(0, .58, -1), r + 6)
			for side in [-1, 1]:
				_receiver(Vector3(side * 57, 4, 53), Vector3(side * (cant + .09), .08, -1), r)
			_camera(0, -27, 19)


func _amplifier():
	var pivot := Vector3(0, -59, 65)
	drum(pivot, 39, 20, SEAL, METAL, UP)
	drum(pivot + Vector3.DOWN * 6, 40, 6, brass, METAL, UP)
	plate(Vector3(0, -18, 65), Vector3(117, 84, 74), 24, enamel)
	plate(Vector3(0, -18, 34), Vector3(121, 80, 16), 23, brass, METAL)
	plate(Vector3(0, -18, 26), Vector3(116, 74, 10), 20, SEAL)
	for j in 11:
		plate(Vector3((j - 5) * 8, -18, 20), Vector3(3, 54, 5), 1.3, BRONZE, METAL)
	# Return pipes and spring-mounted side regulators carry the signal to the back.
	for side in [-1, 1]:
		var c := Vector3(61 * side, -27, 58)
		drum(c, 22, 17, IRON, METAL, SIDE)
		drum(c + Vector3(9 * side, 0, 0), 18, 6, brass, METAL, SIDE)
		drum(c + Vector3(13 * side, 0, 0), 12, 5, SEAL, METAL, SIDE)
		drum(c + Vector3(16 * side, 0, 0), 7, 4, lamp, LIGHT, SIDE)
		var p := c + Vector3(0, 0, 15)
		var q := p + Vector3(0, 0, 39)
		rod(p, q, 6, COPPER)
		rod(q, q + Vector3(-33 * side, 0, 0), 6, COPPER)
		drum(q, 8, 14, brass, METAL, UP)
	for i in 4:
		plate(Vector3(0, -37 + i * 12, 107), Vector3(84, 7, 13), 3, IRON, METAL)


func _camera(x: float, y: float, radius: float):
	var p := Vector3(x, y, 0)
	drum(p + Vector3.BACK * 13, radius + 4, 34, enamel, PAINT)
	drum(p, radius + 2, 8, brass)
	lens(p + Vector3.FORWARD * 3, radius, lamp)


func _receiver(p: Vector3, direction: Vector3, radius: float):
	var axis := Basis.looking_at(direction, Vector3.UP)
	var throat := .23 * radius
	var length := 37 + radius * (.49 if dish else .85)
	rod(Vector3(p.x * .65, -9, 65), p, throat * .91, BRONZE)
	drum(p, throat + 5, 23, SEAL, METAL, axis)
	drum(p, throat + 6, 8, brass, METAL, axis)
	horns += 1
	# Sweep each collector on its throat bearing, preserving the splay
	# between adjacent bells. A short throw drives its recessed diaphragm.
	var aim := hinge("Bell%d" % horns, p, Vector3.UP, .22, Drive.YAW)
	var lift := hinge("Throat%d" % horns, p, Vector3.RIGHT, .21, Drive.PITCH, aim)
	var start := p - axis.z * 7
	_bell(start, axis, throat, radius, length)
	# The membrane sits part way up the flare. Its size follows the bore.
	var t := .49 if dish else .31
	var center := start - axis.z * length * t
	var r := _radius(throat, radius, t)
	slide("Diaphragm%d" % horns, -axis.z * r * .22, Drive.SIGNAL, lift)
	drum(center, r + 1, 5, BLACK, PAINT, axis, 6)
	drum(center - axis.z * 2, r * .80, 3, brass, METAL, axis, 6)
	drum(center - axis.z * 3, r * .68, 3, IRON, PAINT, axis, 6)
	drum(center - axis.z * 4, r * .44, 3, lamp, LIGHT, axis, 6)
	drum(center - axis.z * 5, r * .31, 4, SEAL, METAL, axis, 6)
	select_joint(lift)
	if grille:
		var grille_depth := 11 + r * .22
		var reach := _radius(throat, radius, t + grille_depth / length)
		for i in [-3, -1, 1, 3]:
			var size := Vector3(r * .13, reach * 2., 4)
			plate(center - axis.z * grille_depth + axis.x * (i * r * .195), size, .7, BRONZE, METAL, axis)
	select_joint(0)


func _radius(throat: float, lip: float, t: float) -> float:
	return lerpf(throat, lip, .22 * t + .78 * pow(t, flare))


func _bell(p: Vector3, axes: Basis, throat: float, lip: float, length: float):
	# Trace the air-facing wall up to the rolled edge and back down the outside.
	const STEPS := 10
	var profile: Array[Vector3] = []
	for i in STEPS + 1:
		var t := i / float(STEPS)
		var slope := (lip - throat) * (.22 + .78 * flare * pow(t, flare - 1))
		profile.append(Vector3(_radius(throat, lip, t), -length * t, atan2(-slope, -length)))
	profile.append(Vector3(lip + 2, -length - 1, -PI / 2))
	profile.append(Vector3(lip + 4, -length, 0))
	profile.append(Vector3(lip + 3, -length + 2.4, PI / 3))
	for i in range(STEPS - 1, -1, -1):
		var inner := profile[i]
		profile.append(Vector3(inner.x + 2, inner.y, inner.z + PI))
	var batch: Batch = surfaces[METAL]
	var first := batch.points.size()
	var resolution := 12 if petals == 0 else 2 * petals
	loft(p, axes, profile, brass, METAL, resolution, Vector2.ZERO, false, false)
	# Fold the bell into petals. Shift both walls together so the lip stays sealed.
	for j in resolution * 4:
		var phi := TAU * j / (4 * resolution)
		var wave := sin(phi * petals)
		var slope := petals * cos(phi * petals)
		var ray := axes.x * cos(phi) + axes.y * sin(phi)
		var tangent := axes.z.cross(ray)
		for k in profile.size():
			var index := first + j * profile.size() + k
			var u := clampf(-profile[k].y / length, 0., 1.)
			var amplitude := .075 * lip * u * u
			var offset := amplitude * wave
			batch.points[index] += (ray - axes.z) * offset * .001
			# Tilt the normal across the flutes, so highlights follow their edges.
			var grade := amplitude * slope / (profile[k].x + offset)
			var tilt := grade * batch.normals[index].dot(ray - axes.z)
			batch.normals[index] = (batch.normals[index] - tangent * tilt).normalized()
			if k < STEPS:
				batch.colors[index] = Color("482613").lerp(brass, u).darkened(.06 - wave * .06)
			elif k <= STEPS + 3:
				batch.colors[index] = GOLD
			else:
				batch.colors[index] = brass.lerp(BRONZE, .24 - wave * .2)
