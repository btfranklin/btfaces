extends RefCounted
## Outer lid rims in ICT source order, starting at the upper midpoint.
## 10–12 turn at the temple. 30–39 surround the inner tear duct.
const RIMS := [
	[3265, 2924, 4163, 2850, 2932, 3243, 2846, 2856, 4134, 3200, 2810, 2811,
	4435, 3833, 2812, 2830, 2828, 3101, 2822, 2823, 2820, 2817, 2904, 2833,
	2832, 2831, 2839, 3605, 3606, 2950, 3592, 2841, 2844, 2842, 4424, 2861,
	2867, 2868, 2869, 3586, 2898, 2899, 2859, 2857, 2858, 4129],
	[1045, 683, 1963, 609, 691, 1023, 605, 615, 1934, 980, 569, 570,
	2244, 1624, 571, 589, 587, 860, 581, 582, 579, 576, 663, 592,
	591, 590, 598, 1390, 1391, 709, 1377, 600, 603, 601, 2233, 620,
	626, 627, 628, 1371, 657, 658, 618, 616, 617, 1929]
]
const START := [21451, 23021]
var globe := TriangleMesh.new()
var centers := PackedVector3Array()
var indices := PackedInt32Array()
var edges := PackedInt32Array()
var factors := PackedVector2Array()
var moisture := {}

func _init(model) -> void:
	var weights := PackedFloat32Array()
	weights.resize(model.fields.size())
	var neutral: PackedVector3Array = model.vertices(weights)
	for start in START:
		centers.append(model._eye(neutral, start))
	# Both assemblies translate rigidly. Index the actual front surface
	# in millimeters so small triangles clear the intersection epsilon.
	var triangles := PackedVector3Array()
	var lines: String = model.faces.substr(model.faces.find("g M_ScleraLeft"))
	for line in lines.split("\n", false):
		if not line.begins_with("f "):
			continue
		var polygon := line.substr(2).split_floats(" ", false)
		for i in range(2, polygon.size()):
			for j in [0, i, i - 1]:
				triangles.append(neutral[int(polygon[j]) - 1] * 1000.0)
	globe.create_from_faces(triangles)
	for i in 9409:
		var p := neutral[i]
		var side := int(p.x > 0)
		var d := p - centers[side]
		if absf(d.x) < .022 and absf(d.y) < .014 and d.z < -.002:
			_bind(neutral, side, i)


func _bind(points: PackedVector3Array, side: int, i: int) -> void:
	var rim: Array = RIMS[side]
	var nearest := .006
	var edge := -1
	var t := 0.0
	for j in rim.size():
		var a := points[rim[j]]
		var b := points[rim[(j + 1) % rim.size()]]
		var foot := Geometry3D.get_closest_point_to_segment(points[i], a, b)
		var distance := foot.distance_to(points[i])
		if distance < nearest:
			nearest = distance
			edge = j
			t = a.distance_to(foot) / a.distance_to(b)
	if edge < 0:
		return
	indices.append(i)
	edges.append(edge + side * (rim.size() + 1))
	factors.append(Vector2(t, 1.0 - smoothstep(.0008, .006, nearest)))
	var at := edge + t
	var duct := smoothstep(28, 32, at) * (1.0 - smoothstep(37, 41, at))
	var wet := (1.0 - smoothstep(.0002, .0012, nearest)) * (1.0 if at > 11 and at < 38 else .45)
	moisture[i] = Vector2(wet, duct * (1.0 - smoothstep(.0004, .002, nearest)))


static func influence(i: int) -> float:
	# Avoid flattening the corners where the lid turns away from the globe.
	return smoothstep(0, 4, absf(i - 11)) * smoothstep(3, 8, absf(i - 34))


func clearance(point: Vector3) -> float:
	point *= 1000.0
	var hit := globe.intersect_segment(Vector3(point.x, point.y, -25), Vector3(point.x, point.y, 0))
	return INF if hit.is_empty() else (hit.position.z - point.z) * .001


func fit(model, points: PackedVector3Array) -> void:
	var shifts := PackedFloat32Array()
	for side in 2:
		var delta: Vector3 = centers[side] - model._eye(points, START[side])
		var rim: Array = RIMS[side]
		for i in rim.size():
			var gap := clearance(points[rim[i]] + delta)
			var thickness := .00065 if i > 11 and i < 34 else .00105
			var move := clampf(gap - thickness, -.0025, .0035) if is_finite(gap) else 0.0
			shifts.append(move * influence(i))
		shifts.append(shifts[shifts.size() - rim.size()])
	for i in indices.size():
		var edge := edges[i]
		var f := factors[i]
		points[indices[i]].z += f.y * lerpf(shifts[edge], shifts[edge + 1], f.x)
