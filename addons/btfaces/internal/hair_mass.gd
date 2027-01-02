extends RefCounted
## Turn ordered families of locks into opaque surfaces. Sample the actual
## bent paths, keeping both sides of a part and each tie independent.
const Flow := preload("hair_motion.gd")
const UP := Vector3.UP


static func draw(batch, groom, far: bool) -> void:
	var fall := []
	var lift := []
	var bundles := {}
	for lock in groom.locks:
		var key: String = lock.id
		if key.begins_with("fall/"):
			# Bridge the long underlayer at a distance. Interpolating to the
			# shorter face-framing tips would give the hem a sawtooth edge.
			if not lock.get("outer", false):
				fall.append(lock)
		elif key.begins_with("lift/"):
			lift.append(lock)
		elif "/tail/" in key or "/roll/" in key or lock.kind == "plait":
			var group := key.get_base_dir()
			if not bundles.has(group):
				bundles[group] = []
			bundles[group].append(lock)
	if fall:
		_curtain(batch, fall, far, groom.style)
	batch.binding = Vector2.ZERO
	if lift:
		_crown(batch, lift, far)
	for key in bundles:
		batch.binding = Flow.binding(bundles[key][0], groom.style, groom is Dictionary)
		_bundle(batch, bundles[key], key, far)


static func _point(lock: Dictionary, t: float) -> Vector3:
	var path: PackedVector3Array = lock.path
	var u := t * (path.size() - 1)
	var i := mini(int(u), path.size() - 2)
	return path[i].lerp(path[i+1], u - i)


static func _join(batch, start: int, stride: int) -> void:
	for i in stride:
		var a := start + i
		var b := start + (i+1) % stride
		batch.indices.append_array(PackedInt32Array([a-stride, b, b-stride, b, a-stride, a]))


# Closed cross section along the outside of the hair, then back on
# the inside. Keep the rim sample even for waist-length hair.
static func _curtain(batch, locks: Array, far: bool, style: String) -> void:
	var width := 10 if far else 21
	var steps := 6 if far else 11
	var rim := 2 if far else 4
	for j in range(steps+1):
		var start: int = batch.positions.size()
		for i in 2 * width:
			var side := 1. if i < width else -1.
			var u := float(mini(i, 2*width-1-i)) / (width - 1)
			var lock: Dictionary = locks[roundi(u * (locks.size()-1))]
			batch.binding = Flow.binding(lock, style, false)
			var corner := minf(.75, 9. / (lock.path.size()-1))
			var t := corner * j / rim if j < rim else lerpf(corner, 1., float(j-rim)/(steps-rim))
			var p := _point(lock, t)
			var angle := lerpf(1.09, TAU-1.09, u)
			var n := Vector3(sin(angle), 0., -cos(angle)).lerp(UP, .85 * maxf(0., 1. - float(j)/rim)).normalized()
			var radius: float = lock.radius * (1.25 if lock.id.count("/") > 1 else .97)
			radius *= (1. - lock.taper * t*t) * (.05 if j == steps else 1.)
			# Follow vertical comb channels with the cross-section normals.
			var flow := (n + Vector3(cos(angle), 0., sin(angle)) * (.17 if i%2 else -.17)).normalized()
			var shade := .1 if i%2 else .02
			batch.vertex((p + n * side * radius) * 1000., flow * side, lock.color.darkened(shade), Vector2(u, 2.+t))
		if j:
			_join(batch, start, 2 * width)


# Envelope of a crest or a cloud of curls. Support points in a small
# set of directions preserve asymmetric sweeps and the highest curl.
static func _crown(batch, locks: Array, far: bool) -> void:
	var cloud := PackedVector3Array()
	var color := Color(0,0,0,0)
	for lock in locks:
		color += lock.color
		for t in [0., .4, .68, .88, 1.]:
			cloud.append(_point(lock, t))
	color /= locks.size()
	var sides := 8 if far else 16
	var steps := 5 if far else 9
	for j in range(steps+1):
		var start: int = batch.positions.size()
		var h := PI * (float(j) / steps - .5)
		for k in sides:
			var a := TAU * k / sides
			var n := Vector3(sin(a)*cos(h), sin(h), cos(a)*cos(h))
			if j == 0 or j == steps:
				n = -UP if j == 0 else UP
			var best := -INF
			var tip := Vector3.ZERO
			for p in cloud:
				var distance := p.dot(n)
				if distance > best:
					best = distance
					tip = p
			batch.vertex((tip + n * locks[0].radius * .54) * 1000., n, color, Vector2(k, 2. + float(j)/steps))
		if j:
			_join(batch, start, sides)


static func _bundle(batch, locks: Array, key: String, far: bool) -> void:
	var braid := key.ends_with("/braid")
	var roll := key.ends_with("/roll")
	var row := key.begins_with("row/")
	var steps := 12 if braid else 8
	if far:
		steps = steps / 2
	var sides := 4 if far or row else 7
	var axis := Vector3.RIGHT
	var centers := PackedVector3Array()
	for j in range(steps+1):
		var center := Vector3.ZERO
		for lock in locks:
			center += _point(lock, float(j)/steps)
		centers.append(center / locks.size())
	for j in range(steps+1):
		var start: int = batch.positions.size()
		var t := float(j) / steps
		var tangent := (centers[mini(j+1,steps)] - centers[maxi(0,j-1)]).normalized()
		if tangent == Vector3.ZERO:
			tangent = UP
		axis = axis.slide(tangent).normalized()
		if axis == Vector3.ZERO:
			axis = tangent.cross(UP).normalized()
		for i in sides:
			var angle := TAU * i / sides
			var n := axis * cos(angle) + tangent.cross(axis) * sin(angle)
			var width := .0
			for lock in locks:
				var p := _point(lock, t)
				var r: float = lock.radius * (1. - lock.taper * t*t)
				width = maxf(width, (p - centers[j]).dot(n) + r)
			if not roll and not braid and j == steps:
				width *= .06
			var color: Color = locks[i % locks.size()].color
			batch.vertex((centers[j] + n * width) * 1000., n, color, Vector2(i, 2.+t))
		if j:
			_join(batch, start, sides)
