extends RefCounted
## Sweep one continuous, tapered cross section along each guide.
## Parallel transport avoids a sudden roll as the path passes vertical.
static func draw(batch, groom, level: int) -> void:
	var sides: int = [10, 7, 5, 4][level]
	for lock in groom.locks:
		var path: PackedVector3Array = lock.path
		var last := path.size() - 1
		var segments := maxi(1, ceili(last / float([1., 1.45, 2.2, 3.5][level])))
		if lock.kind == "plait":
			segments = last if level < 2 else maxi(2, last / 2)
		var across := Vector3.RIGHT
		var stride := sides + 1
		for j in range(segments + 1):
			var t := float(j) / segments
			var i := roundi(t * last)
			var axis := (path[mini(i+1,last)] - path[maxi(0,i-1)]).normalized()
			if axis == Vector3.ZERO:
				axis = Vector3.UP
			across = across.slide(axis)
			if across.length_squared() < .001:
				across = axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.BACK)
			across = across.normalized()
			var up := axis.cross(across)
			var radius: float = lock.radius * (1. - lock.taper * t * t)
			if lock.kind == "hair":
				radius *= (.4 + .6 * smoothstep(0., .15, t)) * (1. + .07 * sin(t * 17. + lock.seed))
			if j == segments and lock.taper > 0.:
				radius *= .04
			var start: int = batch.positions.size()
			for k in stride:
				var u := float(k) / sides
				var a := TAU * u
				var n := across * cos(a) + up * sin(a)
				var color: Color = lock.color.darkened(.037 * (1. + cos(4. * a + lock.seed)))
				batch.vertex((path[i] + n * radius) * 1000., n, color, Vector2(lock.seed + 4. * u, 2. + t))
				if j and k:
					var index := start + k
					batch.indices.append_array(PackedInt32Array([index-stride-1, index-1, index,
							index-stride-1, index, index-stride]))
