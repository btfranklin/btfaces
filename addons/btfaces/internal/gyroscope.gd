extends "optical.gd"
## Build from the rotor outwards. Each hoop turns on a pair of pins along
## the line common to its plane and the plane of the preceding hoop.
const HUB := Vector3(0, 14, 40)


func assemble() -> void:
	prepare("gyroscope")
	var count := 2 + choice("gimbals", 3)
	var rotor := 35. + choice("rotor", 13)
	var gauge := 5. + choice("gauge", 3)
	var span := 8. + choice("band", 7)
	var gap := 7. + choice("clearance", 5)
	var pitch := deg_to_rad(14 + choice("pitch", 20))
	var turn := deg_to_rad(39 + choice("crossing", 55))
	if choice("hand", 2):
		turn = -turn
	var planes: Array[Basis] = []
	var axles: Array[Vector3] = []
	var previous := Vector3.BACK
	for i in count:
		# The outer hoop sits on the cradle's horizontal axle. The other
		# axles lie in the planes of both of their connected parts.
		var tilt := pitch if i == count - 1 else deg_to_rad(25 + choice("tilt%d" % i, 25))
		var axes := Basis(Vector3.BACK, (count - i - 1) * turn) * Basis(Vector3.RIGHT, tilt)
		planes.append(axes)
		axles.append(previous.cross(axes.z).normalized())
		previous = axes.z

	# Define the joints from the cradle inward so each bearing carries the
	# full assembly inside it. The geometry below still builds outward.
	var rings: Array[int] = []
	rings.resize(count)
	var parent := 0
	for i in range(count - 1, -1, -1):
		var axis := Vector3.RIGHT if i == count - 1 else axles[i + 1]
		rings[i] = _gimbal("Gimbal%d" % (count - i), axis, 16. if i == count - 1 else 12., parent)
		parent = rings[i]
	var core := _gimbal("Rotor", axles[0], 17., rings[0])
	var radius := _core(rotor)
	# Concentric rings keep a full spherical clearance around the rotor
	# and the beveled edges of the next hoop throughout hinge travel.
	gap = minf(gap, (122. - radius) / count - gauge)
	for i in count:
		var outer := i == count - 1
		var inner := radius + gap
		_bearings(axles[i], rotor * .78 if i == 0 else radius - 1., inner, gauge,
				core if i == 0 else rings[i - 1], rings[i])
		radius = inner + gauge
		var color := enamel if outer else (trim if i % 2 == 0 else IRON)
		_race(planes[i], radius, gauge, span, color, PAINT if outer else METAL)
		if outer:
			_register(planes[i], radius, gauge, span)
	select_joint(0)
	_cradle(radius)


func _gimbal(label: String, axis: Vector3, degrees: float, parent: int) -> int:
	if absf(axis.x) > absf(axis.y):
		return hinge(label, HUB, axis * signf(axis.x), deg_to_rad(degrees), Drive.PITCH, parent)
	return hinge(label, HUB, axis * signf(axis.y), deg_to_rad(degrees), Drive.YAW, parent)


func _core(r: float) -> float:
	var shape := choice("rotor_shape", 3)
	var front := r * .56
	var aperture := r * (.57 + .02 * choice("aperture", 10))
	if shape == 0:
		var profile: Array[Vector3] = []
		for i in 15:
			var angle := lerpf(-.78, 1.49, i / 14.)
			profile.append(Vector3(r * cos(angle), r * sin(angle), angle))
		loft(HUB, Basis.IDENTITY, profile, enamel, PAINT, 10)
		front = .68 * r
	else:
		var steps := 2 if shape == 1 else 8
		var axes := Basis(Vector3.BACK, PI / 8. if shape == 1 else 0.)
		drum(HUB, r, 1.14 * r, enamel, PAINT, axes, steps)
		drum(HUB + Vector3.BACK * r * .59, r * .79, .13 * r, IRON, METAL, axes, steps)
		drum(HUB + Vector3.BACK * r * .66, r * .58, .12 * r, trim, METAL, axes, steps)
	drum(HUB, r + 1., 6., SEAL)
	drum(HUB, r + 1.4, 2.3, trim)
	for i in 8:
		var frame := Basis(Vector3.BACK, i*PI/4)
		var key := HUB+frame.x*(r*.91)
		casting(key, Vector3(7, 10, r*.68), 3., GRAPHITE, frame)
		plate(key+frame.x*3.5, Vector3(1, 3, r*.55), .4, trim, METAL, frame)
	var socket := HUB + Vector3.FORWARD * front
	drum(socket, aperture * 1.15, 7., SEAL)
	camera(socket + Vector3.FORWARD * 3., aperture, coating, .69, true)
	collar(socket, aperture*1.16, aperture*1.03, 8., TITANIUM)
	bolt_circle(socket + Vector3.FORWARD*4, aperture*1.095, 8, 1.45)
	# Sweep the lens bezel as well as the rotor before sizing the next race.
	return maxf(r * 1.2, Vector2(aperture*1.04, front + 4. + aperture * .64).length())


func _bearings(axis: Vector3, start: float, end: float, gauge: float, axle: int, ring: int):
	for sign_x: float in [-1., 1.]:
		var pin := axis * sign_x
		var foot := HUB + pin * start
		var seat := HUB + pin * end
		select_joint(axle)
		rod(foot, seat + pin * 2., 3.6, STEEL)
		select_joint(ring)
		rod(seat - pin * 4., seat + pin * 2., gauge + 1., SEAL)
		rod(seat - pin * 4.5, seat - pin * 2., gauge + 1.5, trim)
		rod(seat - pin * 5., seat - pin * 4., gauge + 1., TITANIUM)


func _race(axes: Basis, r: float, gauge: float, span: float, color: Color, finish: int):
	# Close the section around the inside wall, leaving the bore open.
	var inner := r - gauge
	var half := span * .5
	var section: Array[Vector3] = [
		Vector3(inner, -half + 1., PI), Vector3(inner + 1., -half, -PI/2),
		Vector3(r - 1., -half, -PI/2), Vector3(r, -half + 1., 0),
		Vector3(r, half - 1., 0), Vector3(r - 1., half, PI/2),
		Vector3(inner + 1., half, PI/2), Vector3(inner, half - 1., PI),
		Vector3(inner, -half + 1., PI),
	]
	loft(HUB, axes, section, color, finish, 14, Vector2.ZERO, false, false)


func _register(axes: Basis, r: float, gauge: float, span: float):
	var teeth := choice("drive", 2) == 0
	var count := 48 if teeth else 36
	var face := HUB - axes.z * (span*.5+.15)
	collar(HUB+axes.z*span*.26, r+.55, r-1., 1.6, GRAPHITE, axes, 14)
	for i in 4:
		ticks(face, r-.9, i*PI/2+.09, PI/2-.18, 21, axes, gauge-1.6)
	for i in count:
		var frame := axes * Basis(Vector3.BACK, TAU * i / count)
		if teeth:
			var cog := HUB + frame.x * (r + 1.5)
			plate(cog, Vector3(5, 5, span * .74), 1., trim, METAL, frame)
		if (4*i) % count == 0:
			var tick := face + frame.x * (r - gauge*.5)
			plate(tick, Vector3(gauge - 2, 3, .9), .4, lamp, LIGHT, frame)
	if choice("counterweights", 2):
		var angle := deg_to_rad(35 + choice("weight_angle", 110))
		for side in 2:
			var frame := axes * Basis(Vector3.BACK, angle + side * PI)
			var p := HUB + frame.x * (r + 1.)
			plate(p, Vector3(11, 28, span + 10), 4, IRON, METAL, frame)
			drum(p - frame.z * (span * .5 + 5), 4., 3., trim, METAL, frame, 2)


func _cradle(r: float):
	# The yoke leans behind the rotor and meets the neck at the lower swivel.
	var socket := Vector3(0, -75, 65)
	drum(socket, 35, 17, SEAL, METAL, UP)
	drum(socket, 36, 5, trim, METAL, UP)
	drum(socket + Vector3.UP * 10, 32, 8, enamel, PAINT, UP)
	for side: float in [-1., 1.]:
		var axis := Vector3.RIGHT * side
		var hub := HUB + axis * (r + 10)
		drum(hub, 7, 26, STEEL, METAL, SIDE)
		drum(hub, 16, 13, IRON, METAL, SIDE)
		drum(hub + axis * 7, 13, 6, enamel, PAINT, SIDE)
		drum(hub + axis * 11, 8, 5, trim, METAL, SIDE)
		var out := Basis(Vector3.UP, -side*PI/2)
		fastener(hub + axis * 13.5, 4.2, out)
		bolt_circle(hub + axis * 10, 10.5, 6, 1.55, out)
		var bend := hub + Vector3(0, -43, 38)
		var end := socket + axis * 26
		rod(hub, bend, 7, IRON)
		drum(bend, 9, 16, enamel, PAINT, SIDE)
		rod(bend, end, 7, IRON)
		rod(bend.lerp(end, .16), bend.lerp(end, .68), 8.6, trim)
		for i in 5:
			rod(bend.lerp(end, .2+i*.09), bend.lerp(end, .23+i*.09), 9.2, GRAPHITE)
