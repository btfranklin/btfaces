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

	func arrays(points: PackedVector3Array) -> Array:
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
		if not moisture.is_empty():
			result[Mesh.ARRAY_TEX_UV2] = moisture
		if not uv.is_empty():
			result[Mesh.ARRAY_TEX_UV] = uv
		return result


var surfaces: Array[Surface] = []


func _init(model: Model, lids) -> void:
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


func _complexion(seed_node: Seedpath.Seed, traits: Dictionary) -> ShaderMaterial:
	var t: float = traits.skin_tone * (PALETTE.size() - 1)
	var i := mini(int(t), PALETTE.size() - 2)
	var pigment := Color(PALETTE[i]).lerp(Color(PALETTE[i + 1]), t - i)
	var skin := ShaderMaterial.new()
	skin.shader = SkinShader
	skin.set_shader_parameter("pigment", pigment)
	skin.set_shader_parameter("maturity", smoothstep(24, 85, traits.age_years))
	for key in ["undertone", "freckling", "marks", "grain", "lines"]:
		skin.set_shader_parameter(key, _unit(seed_node, key))
	return skin


func _material(i: int, iris: Color, seed_node: Seedpath.Seed, traits: Dictionary) -> Material:
	if i == 0:
		return _complexion(seed_node, traits)
	if i >= 3:
		var eye := ShaderMaterial.new()
		eye.shader = Eye
		eye.set_shader_parameter("iris", iris)
		return eye
	var mat := StandardMaterial3D.new()
	mat.albedo_color = [Color.WHITE, Color("803339"), Color("e8decd")][i]
	mat.roughness = 0.49 if i == 2 else 0.78
	return mat


func build(points: PackedVector3Array, iris: Color, seed_node: Seedpath.Seed, traits: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in surfaces.size():
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if i == 0 else 0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[i].arrays(points), [], {}, flags)
		mesh.surface_set_name(i, NAMES[i])
		mesh.surface_set_material(i, _material(i, iris, seed_node, traits))
	return mesh
