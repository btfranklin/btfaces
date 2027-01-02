extends RefCounted
## Parallel transport keeps highlights continuous through vertical bends.
const Flow := preload("hair_motion.gd")
const Mass := preload("hair_mass.gd")


static func draw(batch, groom, level: int) -> void:
	if level >= 2:
		Mass.draw(batch, groom, level == 3)
	for i in groom.locks.size():
		var lock: Dictionary = groom.locks[i]
		batch.binding = Flow.binding(lock, groom.style, groom is Dictionary)
		var hardware: bool = lock.kind in ["pin", "tie"]
		if level >= 2 and lock.id.begins_with("edge/"):
			if i % (4 if level == 3 else 2) == 0:
				_sweep(batch, lock, 3, 3, 1.24, false)
			continue
		if level >= 2 and not hardware:
			continue
		var lift: bool = lock.id.begins_with("lift/")
		var plait: bool = lock.kind == "plait"
		if level == 1 and lift and groom.style != "mohawk" and i % 2:
			continue
		var path: PackedVector3Array = lock.path
		var last := path.size() - 1
		var sides: int = [8, 4, 4, 3][level]
		var segments := last
		var width := 1.
		if hardware:
			segments = maxi(1, last / (1 + level))
		elif level == 1:
			# A folded, closed ribbon reads from either side. Group
			# adjacent curls, but retain alternating braid crossings.
			segments = mini(last, maxi(5, ceili(last * .32)))
			if plait:
				segments = ceili(last * .68)
			width = 1.36 if lift else 1.12
		elif not plait and last > 28:
			segments = ceili(last * .74)
		_sweep(batch, lock, sides, segments, width, level == 0 and not hardware and lock.seed % 3 == 0)


static func _sweep(batch, lock: Dictionary, sides: int, segments: int, width: float, wisp: bool) -> void:
	var path: PackedVector3Array = lock.path
	var last := path.size() - 1
	var across := Vector3.RIGHT
	var stride := sides + 1
	var fine := PackedVector3Array()
	var normals := PackedVector3Array()
	var fractions := PackedFloat32Array()
	var hair: bool = lock.kind == "hair"
	var seed_value: float = lock.seed
	var pigment: Color = lock.color
	var outer := lock.has("outer")
	if hair or lock.kind == "plait":
		batch.strands += 1
	var fall: bool = lock.id.begins_with("fall/") and last > 10
	var rim := 18 if sides == 8 else 7
	if fall:
		segments = rim + maxi(2, ceili((last - 9) * float(segments) / last))
	for j in range(segments + 1):
		var t := float(j) / segments
		# Spend more samples on the arc over the forehead than on straight falls.
		var u := float(last) * t
		if fall:
			u = 9. * j / rim if j <= rim else 9. + float((last-9)*(j-rim))/(segments-rim)
			t = u / last
		var i := mini(floori(u), last - 1)
		var pre := path[maxi(0, i-1)]
		var post := path[mini(last, i+2)]
		var center := path[i].cubic_interpolate(path[i+1], pre, post, u-i)
		var axis := (path[i+1] - pre).lerp(post - path[i], u-i).normalized()
		if axis == Vector3.ZERO:
			axis = Vector3.UP
		across = across.slide(axis)
		if across.length_squared() < .001:
			across = axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.BACK)
		across = across.normalized()
		var up := axis.cross(across)
		var radius: float = lock.radius * (1. - lock.taper * t * t) * width
		if hair:
			radius *= (.33 + .67 * smoothstep(0., minf(.16, 4./last), t)) * (1. + .072 * sin(t * 17. + lock.seed))
		if j == segments and lock.taper > 0.:
			radius *= .04
		# Flatten loose locks against the head. Transform the surface
		# normal by the inverse scale to avoid cylindrical highlights.
		var radial := Vector3.ZERO
		if outer:
			radial = (center - Vector3(0., .019, .074)).slide(axis).normalized()
		var start: int = batch.positions.size()
		for k in stride:
			var arc := float(k) / sides
			var a: float = TAU * arc + seed_value + (.55 * t if hair else 0.)
			var sine := sin(a)
			var n := across * cos(a) + up * sine
			var profile := 1.
			if hair:
				profile += .085 * cos(a*3. + seed_value) - .11 * sine * sine
			var color: Color = pigment.darkened(.036 * (1. + cos(4. * a + seed_value)))
			var section := n
			if radial != Vector3.ZERO:
				var depth := radial * n.dot(radial)
				section = 1.21 * (n - depth) + .54 * depth
				# Comb the normals across adjacent locks at grazing angles.
				n = (n + 1.24 * depth).normalized()
				n = (n + .55 * radial).normalized()
			batch.vertex((center + section * radius * profile) * 1000., n, color, Vector2(seed_value + 4. * arc, 2. + t))
			if j and k:
				var index := start + k
				_quad(batch.indices, index, stride)
		if wisp:
			var a: float = lock.seed + 1.7 * t
			var n := across * cos(a) + up * sin(a)
			var split := .93 + .54 * sin(PI*t) + .21 * sin(t*14.)
			var offset := axis.cross(n) * .00042 * (1. - t * .94)
			fine.append(center + n * radius * split - offset)
			fine.append(center + n * radius * split + offset)
			normals.append(n)
			fractions.append(t)
	if wisp:
		batch.strands += 1
		for i in fine.size():
			batch.vertex(fine[i] * 1000., normals[i/2], lock.color, Vector2(i%2, 2. + float(i/2)/segments), fractions[i/2])
			if i >= 3 and i % 2:
				var end: int = batch.positions.size()-1
				batch.indices.append_array(PackedInt32Array([end-3, end-2, end, end-3, end, end-1]))


static func _quad(indices: PackedInt32Array, end: int, stride: int) -> void:
	indices.append(end-stride-1)
	indices.append(end-1)
	indices.append(end)
	indices.append(end-stride-1)
	indices.append(end)
	indices.append(end-stride)
