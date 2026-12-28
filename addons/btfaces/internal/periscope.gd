extends "instrument.gd"
## A bearing block carries up to three independent camera booms.
enum Boom { TELESCOPIC, ELBOW, GOOSENECK }
enum Camera { BARREL, BOX, ORB }


func assemble() -> void:
	seed = seed.child("periscope")
	var count := 1 + choice("count", 3)
	var boom := choice("boom", Boom.size())
	var camera := choice("camera", Camera.size())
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
		var pivot := eye + axes.z * (size + 17.)
		_stalk(foot, pivot, side, boom)
		# A secondary camera can serve a different purpose than the main pair.
		var mode := camera
		if count > 1 and i == count - 1 and choice("mixed", 2):
			mode = (camera + 1) % Camera.size()
		_camera(eye, axes, size, mode)


func _base(span: float):
	var center := Vector3(0, -48, 62)
	drum(center + Vector3.DOWN * 23, 38, 15, IRON, METAL, UP)
	drum(center + Vector3.DOWN * 28, 36, 5, trim, METAL, UP)
	var rounded := choice("shoulder", 2)
	if rounded:
		loft(center, UP, [Vector3(30, -23, -PI/2), Vector3(38, -17, -.5),
			Vector3(46, 9, .28), Vector3(37, 19, PI/2)], enamel, PAINT, 6, Vector2(span*.5 - 46, 1))
	else:
		plate(center, Vector3(span, 40, 81), 12, enamel)
	plate(center + Vector3.UP * 19, Vector3(span - 7, 8, 68), 4, IRON, METAL)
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


func _stalk(foot: Vector3, pivot: Vector3, side: float, boom: int):
	drum(foot, 14, 11, trim, METAL, UP, 5)
	drum(foot + Vector3.UP * 6, 12, 7, SEAL, METAL, UP, 5)
	var bend := Vector3(side * 21, 0, 15)
	match boom:
		Boom.TELESCOPIC:
			rod(foot, pivot, 7, STEEL)
			rod(foot, foot.lerp(pivot, .54), 10, enamel, PAINT)
			rod(foot.lerp(pivot, .43), foot.lerp(pivot, .54), 11, IRON)
			rod(foot.lerp(pivot, .48), foot.lerp(pivot, .51), 11.4, trim)
		Boom.ELBOW:
			var joint := foot.lerp(pivot, .53) + bend
			rod(foot, joint, 9, IRON)
			rod(foot.lerp(joint, .22), foot.lerp(joint, .76), 10, enamel, PAINT)
			for i in [-1, 1]:
				var shift := Vector3(5*i, 0, 0)
				rod(joint + shift, pivot + shift, 4, STEEL)
			drum(joint, 13, 17, IRON, METAL, Basis.IDENTITY, 5)
			drum(joint + Vector3.FORWARD * 9, 10, 4, trim, METAL, Basis.IDENTITY, 5)
			drum(joint + Vector3.FORWARD * 12, 5, 3, SEAL, METAL, Basis.IDENTITY, 2)
		Boom.GOOSENECK:
			var upper := pivot - Vector3.UP * 34 + bend
			_hose(foot, foot + Vector3.UP * 46 - bend * .35, upper, pivot, 8, enamel, PAINT)
			rod(foot, foot + Vector3.UP * 14, 11, STEEL)
	drum(pivot, 12, 27, IRON, METAL, SIDE, 5)
	# Leave a service loop outside the moving linkage.
	var socket := foot + Vector3(side * 12, -6, 10)
	var slack := Vector3(side * 37, 0, 23)
	_hose(socket, socket + slack, pivot + slack + Vector3.DOWN * 21, pivot, 2.9, SEAL, METAL)


# Sweep a continuous cable along a cubic centerline.
func _hose(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: float, hue: Color, finish: int):
	const SIDES := 10
	var batch: Batch = surfaces[finish]
	for i in 17:
		var t := i / 16.
		var center := a.bezier_interpolate(b, c, d, t)
		var axis := a.bezier_derivative(b, c, d, t).normalized()
		var u := axis.cross(Vector3.BACK).normalized()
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
		Camera.BOX:
			plate(center, Vector3(2*r, 1.84*r, 2*r), 8, enamel, PAINT, axes)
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
	lens(eye, r * (.78 if mode == Camera.BOX else .86), lamp, axes)
