extends RefCounted
## Diagnostic cap envelope. Work on copies of the guide centerlines before tessellation.
## Rings follow the actual skin with a fixed gap and an optional rear aperture.
static func solve(fit: Dictionary, guides: Array, gap := .012, rear := .022) -> Dictionary:
	var hair: Dictionary = fit.hair
	if not is_finite(gap) or gap < hair.minimum_thickness:
		return {"error": "Crown needs %.1f mm for %s." % [1000. * hair.minimum_thickness, hair.style]}
	if not is_finite(rear) or rear < 0.:
		return {"error": "Rear opening needs a finite, nonnegative radius."}
	var origin: Vector3 = fit.colliders.skull.center
	var floor_y: float = fit.band.center.y
	var exit: Vector3 = fit.band.path[16] + Vector3(0., rear * .5, gap)
	var rings := []
	for ring in fit.crown.rings:
		var outer := PackedVector3Array()
		for point in ring:
			outer.append(point + (point - origin).normalized() * gap)
		rings.append(outer)
	var arranged := []
	var rear_tie: bool = "rear" in hair.exits and hair.alternate == "lower_tie" and rear >= .019
	for guide in guides:
		var path: PackedVector3Array = guide.path.duplicate()
		var tied: bool = guide.id.begins_with("gather/")
		var trailing: bool = guide.approach > 0.
		var ties: PackedVector3Array = hair.ties
		if rear_tie and tied and trailing:
			for i in path.size():
				path[i] = exit + path[i] - ties[0]
		else:
			for i in range(1, path.size()):
				var p := path[i]
				if rear_tie and tied:
					p = p.lerp(exit, pow(i / float(path.size()-1), 4.))
				if p.y >= floor_y:
					var skin := _contact(fit, p)
					var offset := (skin - origin).normalized()
					var limit: float = gap - .5 * hair.minimum_thickness
					p = skin + offset * clampf(offset.dot(p - skin), .5 * hair.minimum_thickness, limit)
				path[i] = p
			if rear_tie and tied:
				path[-1] = exit
		arranged.append(path)
	return {"rings": rings, "guides": arranged, "opening": exit, "radius": rear, "routed": rear_tie}


static func _contact(fit: Dictionary, p: Vector3) -> Vector3:
	var origin: Vector3 = fit.band.center
	var angle := fposmod(atan2(p.x - origin.x, origin.z - p.z), TAU) / TAU
	var last: Vector3
	for ring in fit.crown.rings:
		var cursor: float = ring.size() * angle
		var i: int = floori(cursor) % ring.size()
		var a: Vector3 = ring[i]
		var current := a.lerp(ring[(i+1) % ring.size()], fmod(cursor, 1.))
		if current.y >= p.y:
			if current.y <= origin.y:
				return current
			return last.lerp(current, inverse_lerp(last.y, current.y, p.y))
		last = current
	var top: Vector3 = fit.crown.top
	return last.lerp(top, clampf(inverse_lerp(last.y, top.y, p.y), 0., 1.))
