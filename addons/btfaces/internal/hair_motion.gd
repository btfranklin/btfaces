extends RefCounted
## The guide index and the fraction of free length travel in UV2.
## Four loose sections and up to two tied bundles share six links each.
const STEPS := 6
const SIZE := 42
const UP := Vector3.UP
const BACK := Vector3.BACK
var guides := {}
var offsets := PackedVector3Array()
var curl := 0.


static func binding(lock: Dictionary, style: String, fitted: bool) -> Vector2:
	var key: String = lock.id
	var last: int = lock.path.size() - 1
	if key.begins_with("fall/") and last > 10:
		var width := 10 if style in ["twists", "locs", "coils", "ringlets"] else 15
		return Vector2(1 + int(key.get_slice("/", 1)) / width, 9. / last)
	if key.begins_with("gather/"):
		var group := 5 + int(key.get_slice("/", 1))
		if "/tail/" in key or "/braid/" in key:
			# Hold the binding and the path through a hat opening motionless.
			var skip := 2 if fitted else 0
			return Vector2(group, minf(.85, (skip + (last - skip) * .11) / last))
		if "/end/" in key:
			return Vector2(group, -1.)
	return Vector2.ZERO


func _init(locks: Array, style: String, fitted: bool, texture: float, mass: float):
	offsets.resize(SIZE)
	curl = texture
	for lock in locks:
		var uv := binding(lock, style, fitted)
		if uv.x == 0. or uv.y < 0.:
			continue
		var index := int(uv.x)-1
		if not guides.has(index):
			var line := PackedVector3Array()
			line.resize(STEPS+1)
			var kind := "braid" if lock.kind == "plait" else ("tail" if index >= 4 else "loose")
			guides[index] = {"rest":line, "kind":kind, "count":0, "index":index,
					"radius":lerpf(.46,1.,mass)*(.017 if kind == "braid" else (.026 if kind == "tail" else .021))}
		var group: Dictionary = guides[index]
		group.count += 1
		var path: PackedVector3Array = lock.path
		for i in STEPS+1:
			var u := lerpf(uv.y, 1., i / float(STEPS)) * (path.size()-1)
			var j := mini(int(u), path.size()-2)
			group.rest[i] += path[j].lerp(path[j+1], u-j)
	for group in guides.values():
		var rest: PackedVector3Array = group.rest
		var length := 0.
		for j in rest.size():
			rest[j] /= group.count
			if j:
				length += rest[j].distance_to(rest[j-1])
		group.length = length


static func valid(sample: Dictionary) -> bool:
	for key in sample:
		var value: Variant = sample[key]
		match key:
			"time", "extra_depth":
				if (value is not float and value is not int) or not is_finite(value):
					return false
				if key == "extra_depth" and (value < 0. or value > .5):
					return false
			"wind", "gravity", "inertia", "turn":
				if value is not Vector3 or not value.is_finite():
					return false
			"contacts":
				if value is not Array or value.size() > 32:
					return false
				for sphere in value:
					if sphere is not Vector4 or not sphere.is_finite() or sphere.w <= 0. or sphere.w > 2.:
						return false
			_: return false
	return true


# Rotate a link just far enough around the root to put its end on the
# outside of a ball. This preserves the span even for a deep bend.
static func clear_link(p: Vector3, q: Vector3, ball: Vector4, radius: float) -> Vector3:
	var axis := Vector3(ball.x,ball.y,ball.z) - p
	var r := ball.w + radius
	var v := q-p
	if (v-axis).length_squared() >= r*r:
		return q
	var d := axis.length()
	var length := v.length()
	if d < .00001 or length < .00001:
		return q
	axis /= d
	var z := clampf((length*length+d*d-r*r)/(2.*d), -length, length)
	var tangent := v.slide(axis)
	if tangent.length_squared() < 1e-10:
		tangent = BACK.slide(axis) if absf(axis.z) < .95 else UP.slide(axis)
	return p + axis*z + tangent.normalized()*sqrt(maxf(0.,length*length-z*z))


func sample(input: Dictionary, turn: Transform3D, covered: bool, distant: bool, chest: Transform3D, depth: float):
	var inverse := turn.inverse()
	var wind: Vector3 = inverse.basis * input.get("wind", Vector3.ZERO)
	var gravity: Vector3 = inverse.basis * input.get("gravity", Vector3.DOWN * 9.81)
	var lag: Vector3 = inverse.basis * input.get("inertia", Vector3.ZERO)
	var rotation: Vector3 = inverse.basis * input.get("turn", Vector3.ZERO)
	var seconds := float(input.get("time", 0.))
	var support := chest.inverse() * turn
	var stride := 2 if distant and not input.get("contacts", []) and depth == 0. else 1
	var ambient := (gravity * .102 + UP) * .72
	var extra_depth := float(input.get("extra_depth", 0.))
	var support_inverse := support.basis.transposed()
	wind = wind.limit_length(18.)
	lag = lag.limit_length(14.)
	var contacts: Array[Vector4] = []
	for ball: Vector4 in input.get("contacts", []):
		var center := inverse * Vector3(ball.x, ball.y, ball.z)
		contacts.append(Vector4(center.x, center.y, center.z, ball.w))
	for group in guides.values():
		var rest: PackedVector3Array = group.rest
		var points := rest.duplicate()
		var plait: bool = group.kind == "braid"
		var spring := (.52 if plait else (.87 if group.kind == "tail" else 1.)) / (1. + .33*curl)
		var drag := wind * (.048 * spring * minf(1., group.length * 4.))
		var base := ambient + lag * (.09 if plait else .068)
		# Loose sides can hang beside the neck. Only route a section over
		# the back when it actually reaches the collar. Short bobs still
		# respond to gravity, wind and the individual contact spheres.
		var loose: bool = group.kind == "loose"
		var clearance := smoothstep(.05, -.06, (support * rest[STEPS]).y) if loose else 1.
		for j in range(stride, STEPS+1, stride):
			var f := float(j)/STEPS
			var p := points[j-stride]
			var v := rest[j]-rest[j-stride]
			var flutter := .12 * sin(seconds*5.7 + group.index*1.5 - 4.*f) if not plait else 0.
			var air := drag * (1. + flutter) * (smoothstep(0., .72, f) if covered else 1.)
			var arm := rest[j] - Vector3(0.,0.,.074)
			var swing := rotation.cross(arm).limit_length(.72)
			var bend := (air + base + swing).limit_length(.98) * (.24 + .76*f)
			# Keep exposed hair behind the sightline in a headwind.
			bend.z = maxf(bend.z, -.24)
			var aim := (v.normalized() + bend).normalized()
			if depth > 0. and clearance > 0.:
				# Aim over the shoulder before the first link reaches the collar.
				# A purely radial collision can trap a lock inside a backpack.
				var a := support * p
				var extra := extra_depth * smoothstep(.22, .135, absf(a.x))
				var gap: float = depth + extra + group.radius - a.z
				var slope := clampf(gap / maxf(.044, a.y-.038), 0., 2.6)
				if loose:
					slope *= clearance * smoothstep(.21, .035, a.y)
				var local := support.basis * aim
				if gap > 0. and local.z < -local.y * slope:
					var reach := Vector2(local.y,local.z).length()
					local.y = -reach / sqrt(1. + slope*slope)
					local.z = -local.y * slope
				aim = support_inverse * local
			var q := p + aim * v.length()
			for pass_id in (7 if contacts else 0):
				var start := q
				for ball in contacts:
					q = clear_link(p, q, ball, group.radius)
				if q.is_equal_approx(start):
					break
			points[j] = q
			if stride == 2:
				var pivot := Quaternion(v.normalized(), (q-p).normalized())
				points[j-1] = p + pivot * (rest[j-1]-rest[j-2])
		for j in STEPS+1:
			offsets[group.index * (STEPS+1) + j] = points[j] - rest[j]
		group.points = points
