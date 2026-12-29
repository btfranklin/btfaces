extends "optical.gd"
## Directional acoustic receivers built around a common amplifier and neck bearing.
const RIM := Color("91989a")
const BRONZE := Color("705441")
var alloy: Color
var petals: int
var flare: float
var dish: bool
var grille: bool
var horns := 0


func assemble() -> void:
	prepare("resonator")
	alloy = IRON.lerp(trim, .12 + choice("alloy", 10) * .046)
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
	drum(pivot + Vector3.DOWN * 6, 40, 6, alloy, METAL, UP)
	casting(Vector3(0, -18, 65), Vector3(117, 84, 74), 19, enamel)
	plate(Vector3(0, -18, 34), Vector3(121, 80, 16), 23, alloy, METAL)
	plate(Vector3(0, -18, 26), Vector3(116, 74, 10), 20, SEAL)
	for j in 11:
		plate(Vector3((j - 5) * 8, -18, 20), Vector3(3, 54, 5), 1.3, BRONZE, METAL)
	# Return pipes and spring-mounted side regulators carry the signal to the back.
	for side in [-1, 1]:
		var c := Vector3(61 * side, -27, 58)
		drum(c, 22, 17, IRON, METAL, SIDE)
		drum(c + Vector3(9 * side, 0, 0), 18, 6, alloy, METAL, SIDE)
		drum(c + Vector3(13 * side, 0, 0), 12, 5, SEAL, METAL, SIDE)
		var axis := Basis(Vector3.UP, -side*PI/2)
		bolt_circle(c-axis.z*12, 15., 8, 1.9, axis)
		fastener(c-axis.z*15.5, 6., axis)
		var p := c + Vector3(0, 0, 15)
		var q := p + Vector3(0, 0, 39)
		rod(p, q, 6, COPPER)
		rod(q, q + Vector3(-33 * side, 0, 0), 6, COPPER)
		drum(q, 8, 14, alloy, METAL, UP)
	for i in 4:
		plate(Vector3(0, -37 + i * 12, 107), Vector3(84, 7, 13), 3, IRON, METAL)


func _camera(x: float, y: float, radius: float):
	var p := Vector3(x, y, 0)
	drum(p + Vector3.BACK * 13, radius + 4, 34, enamel, PAINT)
	drum(p, radius + 2, 8, alloy)
	collar(p+Vector3.FORWARD*4, radius+2.3, radius, 4, trim)
	camera(p + Vector3.FORWARD * 4, radius, coating, .68, radius >= 20.)


func _receiver(p: Vector3, direction: Vector3, radius: float):
	var axis := Basis.looking_at(direction, Vector3.UP)
	var throat := .23 * radius
	var length := 37 + radius * (.49 if dish else .85)
	rod(Vector3(p.x * .65, -9, 65), p, throat * .91, BRONZE)
	drum(p, throat + 5, 23, SEAL, METAL, axis)
	drum(p, throat + 6, 8, alloy, METAL, axis)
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
	drum(center - axis.z * 2, r * .80, 3, alloy, METAL, axis, 6)
	drum(center - axis.z * 3, r * .68, 3, IRON, PAINT, axis, 6)
	drum(center - axis.z * 4, r * .44, 3, trim, METAL, axis, 6)
	bolt_circle(center-axis.z*4.5, r*.56, 6, 1.25, axis)
	drum(center - axis.z * 5, r * .31, 4, SEAL, METAL, axis, 6)
	drum(center-axis.z*7, r*.106, .7, lamp, LIGHT, axis, 4)
	select_joint(lift)
	if grille:
		var grille_depth := 11 + r * .22
		var reach := _radius(throat, radius, t + grille_depth / length)
		collar(center-axis.z*grille_depth, reach+1., reach-2., 3., GRAPHITE, axis, 8)
		for i in [-3, -1, 1, 3]:
			var size := Vector3(r*.105, 2.*sqrt(reach*reach - pow(i*r*.195, 2)), 2.5)
			plate(center - axis.z * grille_depth + axis.x * (i * r * .195), size, .7, TITANIUM, METAL, axis)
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
	loft(p, axes, profile, alloy, METAL, resolution, Vector2.ZERO, false, false)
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
			var amplitude := .023 * lip * u * u
			var offset := amplitude * wave
			batch.points[index] += (ray - axes.z) * offset * .001
			# Tilt the normal across the flutes, so highlights follow their edges.
			var grade := amplitude * slope / (profile[k].x + offset)
			var tilt := grade * batch.normals[index].dot(ray - axes.z)
			batch.normals[index] = (batch.normals[index] - tangent * tilt).normalized()
			if k < STEPS:
				batch.colors[index] = GRAPHITE.lerp(alloy, u).darkened(.1 - wave * .09)
			elif k <= STEPS + 3:
				batch.colors[index] = RIM
			else:
				batch.colors[index] = enamel.lerp(GRAPHITE, .25 - wave * .15)
	# A bolted pressure flange clamps the acoustic liner. Stiffening ribs
	# follow the outer wall from the throat to the perimeter.
	var end := p-axes.z*length
	collar(end, lip+5.8, lip-1.6, 6., GRAPHITE, axes, 16)
	bolt_circle(end-axes.z*3, lip+2.1, 12, 1.85, axes)
	# Sweep each rib along the fluted outer wall. The wall becomes thin
	# near the lip, so the foot only sinks a tenth of a mm into the metal.
	for j in range(0, 4*resolution, resolution >> 1):
		var edge := first + j*profile.size()
		var phi := TAU*j/(4*resolution)
		var tangent := axes.y*cos(phi) - axes.x*sin(phi)
		_rib(batch, edge+profile.size()-1, edge+STEPS+3, tangent)


func _rib(batch: Batch, start: int, end: int, tangent: Vector3):
	for k in range(start, end-1, -1):
		var normal := batch.normals[k]
		var p := batch.points[k]*1000.
		var row := batch.points.size()
		for side: float in [-1., 1.]:
			var out := tangent*side
			batch.vertex(p+out*1.8-normal*.1, out, trim)
			batch.vertex(p+out*.94+normal*1.7, normal, trim)
		if k == start:
			continue
		for pair in [Vector2i(0, 1), Vector2i(1, 3), Vector2i(3, 2)]:
			var a: int = row+pair.x
			var b: int = row+pair.y
			batch.face(a-4, b-4, b)
			batch.face(a-4, b, a)
