extends RefCounted
## Full-resolution anatomical measurements, in portrait-local meters.
## Bind the upper skull edges once. Slice the final, fitted head at each height.
const SAMPLES := 32
const LEFT := [3963, 4362, 6814, 7430, 7299, 3667, 4273]
const RIGHT := [1760, 2169, 7541, 8157, 8026, 1453, 2079]
var _edges := PackedInt32Array()


func _init(model, surfaces) -> void:
	var skin = surfaces.at_level(0)[0]
	var known := {}
	for i in range(0, skin.indices.size(), 3):
		for j in 3:
			var a: int = skin.source[skin.indices[i + j]]
			var b: int = skin.source[skin.indices[i + (j + 1) % 3]]
			if maxf(model.rest[a].y, model.rest[b].y) < .004:
				continue
			var edge := Vector2i(mini(a, b), maxi(a, b))
			if not known.has(edge):
				_edges.append(a)
				_edges.append(b)
				known[edge] = true


static func _angle(p: Vector3, center: Vector3) -> float:
	return atan2(p.x - center.x, center.z - p.z)


# Intersect a horizontal plane with the skin, then resample its perimeter
# radially from the front toward +X. The last point closes onto the first.
func _sections(points: PackedVector3Array, top: float) -> Array[Dictionary]:
	# Cut all six rings in one traversal. Most edges miss every plane.
	var heights: Array[float] = [top*.21, top*.39, top*.56, top*.73, top*.87, top*.95]
	var rings := [[], [], [], [], [], []]
	for i in range(0, _edges.size(), 2):
		var a := points[_edges[i]]
		var b := points[_edges[i+1]]
		var low := minf(a.y, b.y)
		var high := maxf(a.y, b.y)
		if high <= heights[0] or low > heights[-1]:
			continue
		for j in heights.size():
			var height := heights[j]
			if height >= high:
				break
			if height >= low:
				rings[j].append(a.lerp(b, (height - a.y) / (b.y - a.y)))
	var sections: Array[Dictionary] = []
	for ring in rings:
		sections.append(_section(ring))
	return sections


func _section(cuts: Array) -> Dictionary:
	var box := AABB(cuts[0], Vector3.ZERO)
	for v in cuts:
		box = box.expand(v)
	var center := box.get_center()
	var radii := Vector2(box.size.x, box.size.z) * .5
	cuts.sort_custom(func(a: Vector3, b: Vector3): return _angle(a, center) < _angle(b, center))
	var loop := PackedVector3Array()
	var circumference := 0.
	var index := 0
	for j in SAMPLES:
		var angle := TAU * j / SAMPLES - PI
		while index < cuts.size() and _angle(cuts[index], center) < angle:
			index += 1
		var a: Vector3 = cuts[index - 1]
		var b: Vector3 = cuts[index % cuts.size()]
		var tangent := Vector3(cos(angle), 0., sin(angle))
		var span := tangent.dot(b - a)
		var fraction := clampf(tangent.dot(center - a) / span, 0., 1.) if absf(span) > 1e-8 else 0.
		loop.append(a.lerp(b, fraction))
	var path := loop.slice(SAMPLES / 2)
	path.append_array(loop.slice(0, SAMPLES / 2))
	for i in path.size():
		circumference += path[i-1].distance_to(path[i])
	return {"center": center, "radii": radii, "path": path, "circumference": circumference}


static func _collider(center: Vector3, radii: Vector3, patch: String) -> Dictionary:
	return {"center": center, "radii": radii, "contact": patch}


func measure(points: PackedVector3Array, model) -> Dictionary:
	var high := points[10527]
	var sections := _sections(points, high.y)
	var band := sections[1]
	var center: Vector3 = band.center
	var radii: Vector2 = band.radii
	var rings := [band.path]
	var curvature := PackedVector2Array()
	var allowance := 1.
	for section in sections.slice(2):
		rings.append(section.path)
		curvature.append((radii - section.radii) / (section.center.y - center.y))
	for ring in rings:
		for p in ring:
			var delta: Vector3 = p - center
			allowance = maxf(allowance, (Vector2(delta.x, delta.z) / radii).length())
	band.inner_radii = radii * allowance + Vector2(.004, .004)
	band.forehead_height = center.y - points[933].y
	band.slope = (points[976] - points[2138]).normalized()
	var crown := {"rings": rings, "top": high, "height": high.y - center.y, "curvature": curvature}
	var bridge := points[971]
	var tip := points[4841]
	var nape := points[9504]
	var chin := points[965]
	var marks := {"bridge": bridge, "nose_tip": tip, "nape": nape, "chin": chin,
			"hairline": points[976], "mouth": points[5522]}
	var anchors := {"HatAnchor": Transform3D(Basis.IDENTITY, center),
			"HeadwrapAnchor": Transform3D(Basis.IDENTITY, band.path[0]),
			"NapeAnchor": Transform3D(Basis(Vector3.UP, PI), nape)}
	var colliders := {
		"skull": _collider(Vector3(center.x, high.y * .18, center.z),
				Vector3(radii.x, high.y * .82, radii.y), "band"),
		"face": _collider((tip + center) * .5 + Vector3.DOWN * .029,
				Vector3(.86 * radii.x, .65 * high.y, (center.z - tip.z) * .5), "protected")}
	var sides := {}
	for i in 2:
		var side := "left" if i == 0 else "right"
		var ids: Array = LEFT if i == 0 else RIGHT
		var ear := points[ids[2]]
		var support := points[ids[3]]
		var outer := points[ids[4]]
		var direction := (outer - Vector3(center.x, outer.y, center.z)).normalized()
		var eye: Vector3 = model._eye(points, 21451 if i == 0 else 23021)
		var temple := points[ids[0]]
		var cheek := points[ids[1]]
		marks[side] = {"eye": eye, "temple": temple, "cheek": cheek, "ear": ear,
				"ear_support": support, "ear_outward": direction, "jaw": points[ids[5]]}
		anchors[side.capitalize() + "EarAnchor"] = Transform3D(Basis.looking_at(direction, Vector3.UP), ear)
		colliders[side + "_ear"] = _collider(ear.lerp(support, .5),
				Vector3(.016, ear.distance_to(support) * .75, .021), "protected")
		var sign_x := -1. if i == 0 else 1.
		var hinge := Vector3(eye.x + sign_x * .03, eye.y, bridge.z - .004)
		var width := maxf(absf(temple.x - center.x) + .006, radii.x)
		var bend := Vector3(center.x + sign_x * width, eye.y, temple.z)
		sides[side] = PackedVector3Array([hinge, bend, support + .005 * Vector3.UP,
				support + Vector3(0., -.005, .011)])
	var lenses := minf(bridge.z - .006, minf(marks.left.eye.z, marks.right.eye.z) - .023)
	var eyewear := {"bridge_width": points[LEFT[6]].distance_to(points[RIGHT[6]]),
			"spacing": marks.left.eye.distance_to(marks.right.eye), "lens_z": lenses, "arms": sides}
	anchors.EyewearAnchor = Transform3D(Basis.IDENTITY, bridge)
	var travel := Vector3(0., -.032, .048).distance_to(chin) * .108
	var jaw: Vector3 = points[LEFT[5]].lerp(points[RIGHT[5]], .5)
	var cover: Vector3 = marks.mouth.lerp(tip, .26)
	anchors.FaceCoverAnchor = Transform3D(Basis.IDENTITY, cover)
	colliders.jaw = _collider(jaw.lerp(chin, .46), Vector3(.82 * radii.x, absf(jaw.y - chin.y) * .65 +
			travel, absf(jaw.z - chin.z) * .8), "protected")
	return {"anchors": anchors, "band": band, "crown": crown, "landmarks": marks,
			"eyewear": eyewear, "colliders": colliders, "jaw_travel": travel,
			"nose_projection": cover.z - tip.z, "neck_clearance": nape.z - center.z,
			"rear_exit": Vector3.BACK, "wrap": [sections[0].path, band.path, rings[1]]}
