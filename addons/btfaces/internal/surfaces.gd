extends RefCounted

const Model := preload("model.gd")
const SkinShader := preload("../materials/skin.gdshader")
const Eye := preload("../materials/eye.gdshader")
const GROUPS := {
	"M_Face": 0, "M_BackHead": 0, "M_GumsTongue": 1, "M_Teeth": 2,
	"M_ScleraLeft": 3, "M_ScleraRight": 3, "M_IrisLeft": 4, "M_IrisRight": 4
}
const NAMES := ["Skin", "Mouth", "Teeth", "Eyes", "Irises"]


class Surface:
	var source := PackedInt32Array()
	var indices := PackedInt32Array()
	var rest := PackedFloat32Array()
	var uv := PackedVector2Array()
	var moisture := PackedVector2Array()
	var projector: TriangleMesh

	# Shoot from just outside the reference skin. Interpolate the displayed
	# triangle's current positions, including age, contours and asymmetry.
	func project(root: Vector3, normal: Vector3, points: PackedVector3Array, reference: PackedVector3Array, reach := 8.0) -> Vector3:
		var hit := binding(root + normal * reach, root - normal * reach, reference)
		if hit.is_empty():
			return Vector3.ZERO
		var ids: Vector3i = hit.indices
		var w: Vector3 = hit.weights
		return (points[ids.x] * w.x + points[ids.y] * w.y + points[ids.z] * w.z) * 1000.0

	func prepare_projector(reference: PackedVector3Array) -> void:
		if projector:
			return
		var faces := PackedVector3Array()
		for index in indices:
			faces.append(reference[source[index]] * 1000.0)
		projector = TriangleMesh.new()
		projector.create_from_faces(faces)

	func binding(start: Vector3, end: Vector3, reference: PackedVector3Array) -> Dictionary:
		prepare_projector(reference)
		var hit := projector.intersect_segment(start, end)
		if hit.is_empty():
			return {}
		var i: int = hit.face_index * 3
		var a := source[indices[i]]
		var b := source[indices[i + 1]]
		var c := source[indices[i + 2]]
		var w := Geometry3D.get_triangle_barycentric_coords(hit.position,
				reference[a] * 1000, reference[b] * 1000, reference[c] * 1000)
		return {"indices": Vector3i(a,b,c), "weights": w}

	func reduced(map: Array) -> Surface:
		var result := Surface.new()
		result.indices = map[1]
		for i in map[0]:
			result.source.append(source[i])
			if not rest.is_empty():
				result.rest.append(rest[i * 3])
				result.rest.append(rest[i * 3 + 1])
				result.rest.append(rest[i * 3 + 2])
				result.moisture.append(moisture[i])
			if not uv.is_empty():
				result.uv.append(uv[i])
		return result

	func arrays(points: PackedVector3Array, lids := PackedVector3Array()) -> Array:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		normals.resize(source.size())
		for i in source:
			vertices.append(points[i])
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var normal := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
			normals[a] += normal
			normals[b] += normal
			normals[c] += normal
		for i in normals.size():
			normals[i] = normals[i].normalized() if normals[i] != Vector3.ZERO else Vector3.UP
		var result := []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = vertices
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_INDEX] = indices
		if not rest.is_empty():
			result[Mesh.ARRAY_CUSTOM0] = rest
		if not rest.is_empty() and not lids.is_empty():
			var motion := PackedVector3Array()
			for i in source:
				motion.append(lids[i])
			result[Mesh.ARRAY_CUSTOM1] = motion.to_byte_array().to_float32_array()
		if not moisture.is_empty():
			result[Mesh.ARRAY_TEX_UV2] = moisture
		if not uv.is_empty():
			result[Mesh.ARRAY_TEX_UV] = uv
		return result


var surfaces: Array[Surface] = []
var model_data: Model
var lid_data
var lip_loops := PackedInt32Array()
var levels := [null, null, null, null]


func at_level(level: int) -> Array[Surface]:
	if level == 0:
		return surfaces
	if levels[level] == null:
		var maps: Array = load("res://addons/btfaces/data/detail.res").get_meta("level_%d" % level)
		var selected: Array[Surface] = []
		for i in surfaces.size():
			selected.append(surfaces[i].reduced(maps[i]))
		levels[level] = selected
	return levels[level]


# Near the opening the lips overlap in height. Follow their separate
# edge loops until just before they join at the mouth corners.
func _bind_lips() -> void:
	var skin := surfaces[0]
	var neighbors := {}
	for i in skin.source:
		var p := model_data.rest[i] * 1000.0
		if absf(p.x) < 21 and p.y < -56 and p.y > -81 and p.z < -15:
			neighbors[i] = []
	for i in range(0, skin.indices.size(), 3):
		for j in 3:
			var a := skin.source[skin.indices[i + j]]
			var b := skin.source[skin.indices[i + (j + 1) % 3]]
			if neighbors.has(a) and neighbors.has(b):
				neighbors[a].append(b)
				neighbors[b].append(a)
	for start in [5526, 5517]:
		var queue := [start]
		while not queue.is_empty():
			var i: int = queue.pop_back()
			if neighbors.has(i):
				lip_loops.append(i if start == 5517 else -i)
				queue.append_array(neighbors[i])
				neighbors.erase(i)


func _init(model: Model, lids) -> void:
	model_data = model
	lid_data = lids
	var lookup := []
	for name in NAMES:
		surfaces.append(Surface.new())
		lookup.append({})
	var group := 0
	for line in model.faces.split("\n", false):
		if line.begins_with("g "):
			group = GROUPS[line.substr(2)]
			continue
		var surface := surfaces[group]
		var polygon := PackedInt32Array()
		for number in line.substr(2).split(" ", false):
			var idx := number.to_int() - 1
			if not lookup[group].has(idx):
				lookup[group][idx] = surface.source.size()
				surface.source.append(idx)
			polygon.append(lookup[group][idx])
		# OBJ is counterclockwise. Godot front faces wind clockwise.
		for i in range(2, polygon.size()):
			surface.indices.append(polygon[0])
			surface.indices.append(polygon[i])
			surface.indices.append(polygon[i - 1])
	# Lower teeth form one rigid set in ICT order. The tongue and gums
	# blend between mandible and palate behind the lip opening.
	for i in surfaces[1].source:
		var p := model.rest[i] * 1000.0
		surfaces[1].uv.append(Vector2(smoothstep(65, 74, -p.y), 0))
	for i in surfaces[2].source:
		surfaces[2].uv.append(Vector2(1.0 if i >= 19247 else 0.0, 0))
	var left := model._eye(model.reference, 21451)
	var right := model._eye(model.reference, 23021)
	for i in surfaces[0].source:
		surfaces[0].moisture.append(lids.moisture.get(i, Vector2.ZERO))
		var p := model.rest[i] * 1000.0
		surfaces[0].rest.append(p.x)
		surfaces[0].rest.append(p.y)
		surfaces[0].rest.append(p.z)
	for surface in [surfaces[3], surfaces[4]]:
		for i in surface.source:
			var delta := model.reference[i] - (left if i < 23021 else right)
			surface.uv.append(Vector2(delta.x, delta.y) / 0.585)


# Pigment is independent of anatomy. Interpolate the palette in sRGB.
const PALETTE := ["b1917f", "a77c60", "936043", "75432d", "482921"]


static func _unit(seed_node: Seedpath.Seed, key: String) -> float:
	return seed_node.child(key).random().uint32() / 4294967296.0


static func skin_color(traits: Dictionary) -> Color:
	var t: float = traits.skin_tone * (PALETTE.size() - 1)
	var i := mini(int(t), PALETTE.size() - 2)
	var color := Color(PALETTE[i]).lerp(Color(PALETTE[i + 1]), t - i)
	var tan_amount: float = traits.get("history",{}).get("tan",0.)
	return preload("history.gd").apply_tan(color, tan_amount)


func _complexion(seed_node: Seedpath.Seed, traits: Dictionary) -> ShaderMaterial:
	var pigment := skin_color(traits)
	var skin := ShaderMaterial.new()
	skin.shader = SkinShader
	skin.set_shader_parameter("pigment", pigment)
	skin.set_shader_parameter("facial_profile", preload("facial_profile.gd").strength(traits))
	if traits.has("history"):
		skin.set_shader_parameter("sun", traits.history.sun)
		skin.set_shader_parameter("strain", traits.history.strain)
	skin.set_shader_parameter("maturity", smoothstep(24, 85, traits.age_years))
	skin.set_shader_parameter("seniority", preload("aging.gd").progress(traits, traits.age_years))
	for key in ["undertone", "freckling", "marks", "grain", "lines"]:
		skin.set_shader_parameter(key, _unit(seed_node, key))
	preload("creases.gd").bind(skin, seed_node, traits)
	return skin


func _material(i: int, iris: Color, seed_node: Seedpath.Seed, traits: Dictionary) -> Material:
	if i == 0:
		return _complexion(seed_node, traits)
	if i >= 3:
		var eye := ShaderMaterial.new()
		eye.shader = Eye
		eye.set_shader_parameter("iris", iris)
		return eye
	var mat := ShaderMaterial.new()
	mat.shader = preload("../materials/mouth.gdshader")
	mat.set_shader_parameter("tint", Color("e8decd") if i == 2 else Color("803339"))
	mat.set_shader_parameter("roughness", .49 if i == 2 else .78)
	return mat


func prepare(level: int) -> void:
	if lip_loops.is_empty():
		_bind_lips()
	surfaces[0].prepare_projector(model_data.rest)
	at_level(level)[0].prepare_projector(model_data.rest)


func geometry(points: PackedVector3Array, animated: bool, level: int) -> Array:
	var bindings: PackedVector3Array = lid_data.bind_closure(model_data, points) if animated else PackedVector3Array()
	if animated:
		for i in lip_loops:
			bindings[absi(i)] = Vector3(1 if i > 0 else 0, 0, -1)
	var arrays := []
	for surface in at_level(level):
		arrays.append(surface.arrays(points, bindings))
	return arrays


func build(arrays: Array, iris: Color, seed_node: Seedpath.Seed, traits: Dictionary, animated: bool, level: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in arrays.size():
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if i == 0 else 0
		if i == 0 and animated:
			flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays[i], [], {}, flags)
		mesh.surface_set_name(i, NAMES[i])
		var material := _material(i, iris, seed_node, traits)
		if level > 0 and (i == 0 or i >= 3):
			material.set_shader_parameter("detail_level", level)
		mesh.surface_set_material(i, material)
	return mesh
