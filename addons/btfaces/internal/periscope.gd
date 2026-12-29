extends "optical.gd"
## A bearing block carries up to three independent camera booms.
enum Boom { TELESCOPIC, ELBOW, GOOSENECK }
enum Camera { BARREL, BOX, ORB }


func assemble() -> void:
	prepare("periscope")
	var count := 1 + choice("count", 3)
	var boom := choice("boom", Boom.size())
	var housing := choice("camera", Camera.size())
	var pitch := 40. + choice("pitch", 12)
	var span := maxf(112., (count - 1) * pitch + 40.) + choice("housing", 15)
	var reach := 55. + choice("reach", 53)
	var spacing := 79. + choice("spread", 29)
	var high_center := choice("crown", 2) == 1
	var lean := choice("lean", 45) - 22.
	_base(span)
	for i in count:
		var offset := i - (count - 1) * .5
		var channel := seed.child("stalk", i)
		var side := signf(offset) if offset else (1. if lean > 0. else -1.)
		var size := 22. + channel.child("size").random().below(7) + (3 - count) * 4
		var level := reach
		if count == 3:
			level = (94. if (i == 1) == high_center else 36.) + channel.child("rise").random().below(25)
		elif count == 2:
			level += side * (choice("stagger", 61) - 30.)
		var foot := Vector3(offset * pitch, -23, 62)
		var eye := Vector3(offset * spacing + lean, level, channel.child("focus").random().below(13))
		var yaw := channel.child("pan").random().random() * .55 - .275
		var tilt := channel.child("tilt").random().random() * .39 - .16
		var axes := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
		var pivot := eye + axes.z * (2. * size + 5.)
		select_joint(0)
		var travel := channel.child("focus_travel").random().random()
		var stalk := _stalk(foot, pivot - Vector3.UP * 14., side, boom, i + 1, travel)
		var pan := hinge("Pan%d" % (i + 1), pivot, Vector3.UP,
				deg_to_rad(14. + channel.child("pan_travel").random().below(5)), Drive.YAW, stalk)
		_gimbal(pivot, axes, size)
		hinge("Tilt%d" % (i + 1), pivot, axes.x,
				deg_to_rad(19. + channel.child("tilt_travel").random().below(8)), Drive.PITCH, pan)
		# The camera pivots on a cross pin concentric with the yoke ears.
		drum(pivot, 6, size * 1.2 + 5., STEEL, METAL, axes * SIDE)
		rod(pivot, pivot - axes.z * (size * .5 + 10.), 8, IRON)
		# A secondary camera can serve a different purpose than the main pair.
		var mode := housing
		if count > 1 and i == count - 1 and choice("mixed", 2):
			mode = (housing + 1) % Camera.size()
		_camera(eye, axes, size, mode)
	select_joint(0)


func _gimbal(pivot: Vector3, axes: Basis, size: float):
	# The yaw shaft enters the stationary cable socket. The fork above it
	# carries pitch bearings on the sides, clear of the turning barrel.
	drum(pivot - Vector3.UP * 15., 8, 15, STEEL, METAL, UP)
	var root := pivot - Vector3.UP * 10. + axes.z * 3.
	for side: float in [-1., 1.]:
		var ear := pivot + axes.x * side * (size * .6 + 3.)
		rod(root, ear, 4.7, IRON)
		drum(ear, 9, 7, IRON, METAL, axes * SIDE)
		drum(ear + axes.x * side * 4., 6, 3, trim, METAL, axes * SIDE)


func _base(span: float):
	var center := Vector3(0, -48, 62)
	drum(center + Vector3.DOWN * 23, 38, 15, IRON, METAL, UP)
	drum(center + Vector3.DOWN * 28, 36, 5, trim, METAL, UP)
	var rounded := choice("shoulder", 2)
	if rounded:
		loft(center, UP, [Vector3(30, -23, -PI/2), Vector3(38, -17, -.5),
			Vector3(46, 9, .28), Vector3(37, 19, PI/2)], enamel, PAINT, 6, Vector2(span*.5 - 46, 1))
	else:
		casting(center, Vector3(span, 40, 81), 12, enamel)
	casting(center + Vector3.UP * 19, Vector3(span - 7, 68, 8), 7, GRAPHITE, UP)
	casting(center + Vector3.UP * 23, Vector3(span - 12, 61, 4), 6, IRON, UP)
	for side: int in [-1, 1]:
		for j: int in [-1, 1]:
			fastener(center + Vector3(side*(span*.5-14), 25, j*23), 2.6, UP)
			fastener(center + Vector3(side*span*.25, j*9-1, -48.5), 2.2)
	plate(center + Vector3(0, -1, -42), Vector3(span*.61, 27, 13), 10, SEAL, METAL)
	var slots := 5 + choice("grille", 5)
	for j in slots:
		var x := (float(j) / (slots - 1) - .5) * span * .42
		plate(center + Vector3(x, -1, -49), Vector3(3, 14, 3), 1, lamp if j == 0 else STEEL,
				LIGHT if j == 0 else METAL)
	for side in [-1, 1]:
		var axle := center + Vector3(side * span * .5, 0, 0)
		drum(axle, 16, 14, SEAL, METAL, SIDE, 5)
		drum(axle + Vector3.RIGHT * side * 7, 12, 6, trim, METAL, SIDE, 5)
		drum(axle + Vector3.RIGHT * side * 10, 6, 4, IRON, METAL, SIDE, 2)
		bolt_circle(axle+Vector3.RIGHT*side*10, 9, 6, 1.6, Basis(Vector3.UP,-side*PI/2))


func _stalk(foot: Vector3, pivot: Vector3, side: float, boom: int, index: int, travel: float) -> int:
	drum(foot, 14, 11, trim, METAL, UP, 5)
	drum(foot + Vector3.UP * 6, 12, 7, SEAL, METAL, UP, 5)
	var bend := Vector3(side * 21, 0, 15)
	var joint := 0
	var cable_end := pivot
	match boom:
		Boom.TELESCOPIC:
			rod(foot, foot.lerp(pivot, .54), 10, enamel, PAINT)
			rod(foot.lerp(pivot, .43), foot.lerp(pivot, .54), 11, IRON)
			rod(foot.lerp(pivot, .48), foot.lerp(pivot, .51), 11.4, trim)
			for i in 4:
				rod(foot.lerp(pivot,.14+i*.068), foot.lerp(pivot,.17+i*.068), 10.6, GRAPHITE)
			# Leave the shaft engaged at full extension. The fixed service
			# loop enters the gland and feeds an internal coiled lead.
			cable_end = foot.lerp(pivot, .49)
			var stroke := minf(26., foot.distance_to(pivot) * lerpf(.18, .25, travel))
			joint = slide("Extension%d" % index, foot.direction_to(pivot) * stroke, Drive.FOCUS)
			rod(foot.lerp(pivot, .24), pivot, 7, STEEL)
		Boom.ELBOW:
			var elbow := foot.lerp(pivot, .53) + bend
			rod(foot, elbow, 9, IRON)
			rod(foot.lerp(elbow, .22), foot.lerp(elbow, .76), 10, enamel, PAINT)
			drum(elbow, 13, 17, IRON, METAL, Basis.IDENTITY, 5)
			drum(elbow + Vector3.FORWARD * 9, 10, 4, trim, METAL, Basis.IDENTITY, 5)
			drum(elbow + Vector3.FORWARD * 12, 5, 3, SEAL, METAL, Basis.IDENTITY, 2)
			bolt_circle(elbow + Vector3.FORWARD*11, 7.5, 5, 1.45)
			cable_end = elbow + Vector3.BACK * 6.
			joint = hinge("Elbow%d" % index, elbow, Vector3.FORWARD * side,
					deg_to_rad(lerpf(8., 12., travel)), Drive.FOCUS)
			for sign_x in [-1, 1]:
				var shift := Vector3(5 * sign_x, 0, 0)
				rod(elbow + shift, pivot + shift, 4, STEEL)
			# Both cable segments meet inside the elbow's hollow axle.
			_hose(cable_end, cable_end + Vector3.BACK * 18., pivot + Vector3.BACK * 20.,
					pivot, 2.9, SEAL, METAL)
		Boom.GOOSENECK:
			var upper := pivot - Vector3.UP * 34 + bend
			var control := foot + Vector3.UP * 46 - bend * .35
			_hose(foot, control, upper, pivot, 8, SEAL, PAINT)
			# Interlocking sleeves follow the curved spine.
			for j in 12:
				var a := foot.bezier_interpolate(control, upper, pivot, j/12.)
				var b := foot.bezier_interpolate(control, upper, pivot, (j+.76)/12.)
				rod(a, b, 9.25, trim if j%4 == 0 else IRON)
			rod(foot, foot + Vector3.UP * 14, 11, STEEL)
	drum(pivot, 12, 16, IRON, METAL, UP, 5)
	drum(pivot + Vector3.UP * 6., 10, 5, trim, METAL, UP, 5)
	select_joint(0)
	var socket := foot + Vector3(side * 12, -6, 10)
	var slack := Vector3(side * 37, 0, 23) if boom == Boom.GOOSENECK else Vector3(side * 18, 0, 20)
	_hose(socket, socket + slack, cable_end + slack + Vector3.DOWN * 21, cable_end, 2.9, SEAL, METAL)
	return joint


# Sweep a continuous cable along a cubic centerline.
func _hose(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: float, hue: Color, finish: int):
	const SIDES := 10
	var batch: Batch = surfaces[finish]
	var tangent := a.direction_to(b)
	var reference := Vector3.UP if absf(tangent.z) > .98 else Vector3.BACK
	var u := tangent.cross(reference).normalized()
	for i in 17:
		var t := i / 16.
		var center := a.bezier_interpolate(b, c, d, t)
		var axis := a.bezier_derivative(b, c, d, t).normalized()
		u = (u - axis * axis.dot(u)).normalized()
		var v := axis.cross(u)
		var start := batch.points.size()
		for j in SIDES:
			var angle := j * TAU / SIDES
			var n := u * cos(angle) + v * sin(angle)
			batch.vertex(center + r * n, n, hue)
			if i:
				var p := start + j
				var q := start + (j + 1) % SIDES
				batch.face(p - SIDES, p, q)
				batch.face(p - SIDES, q, q - SIDES)


func _camera(eye: Vector3, axes: Basis, r: float, mode: int):
	var center := eye + axes.z * r
	match mode:
		Camera.BARREL:
			drum(center, r, 2*r, enamel, PAINT, axes)
			drum(center + axes.z * (r - 2), r*.83, 8, IRON, METAL, axes)
			drum(eye + axes.z * 7, r + 2, 6, trim, METAL, axes)
			for i in 4:
				drum(center+axes.z*(i-1)*4., r+1, 2, GRAPHITE, METAL, axes)
		Camera.BOX:
			casting(center, Vector3(2*r, 1.84*r, 2*r), 8, enamel, axes)
			for i: int in [-1,1]:
				for j: int in [-1,1]:
					fastener(eye+axes*Vector3(i*r*.72, j*r*.65, 0), 1.7, axes)
			plate(eye + axes * Vector3(0, r*.91, 7), Vector3(2*r + 4, 6, 1.67*r), 2, IRON, METAL, axes)
			plate(eye + axes * Vector3(0, r*.91, 5 - r*.83), Vector3(r, 2, 5), 1, lamp, LIGHT, axes)
		Camera.ORB:
			var profile: Array[Vector3] = []
			for j in 13:
				var a := lerpf(-.97, 1.22, j / 12.)
				profile.append(Vector3(cos(a) * r * 1.1, sin(a) * r * 1.1, a))
			loft(center, axes, profile, enamel, PAINT, 7)
			drum(center, r * 1.14, 5, IRON, METAL, axes)
			drum(eye + axes.z * 5, r * .91, 12, trim, METAL, axes)
	var radius := r * (.78 if mode == Camera.BOX else .86)
	drum(eye, radius*1.1, 8, SEAL, METAL, axes)
	collar(eye-axes.z*4, radius*1.1, radius, 3, trim, axes)
	camera(eye-axes.z*4, radius, coating, .66, radius >= 22., axes)
