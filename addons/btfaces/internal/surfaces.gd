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
	var colors := PackedColorArray()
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
		if not colors.is_empty():
			result[Mesh.ARRAY_COLOR] = colors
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
		surfaces[0].colors.append(_pigment(model.reference[i] - (left + right) * 0.5))
	for surface in [surfaces[3], surfaces[4]]:
		for i in surface.source:
			var delta := model.reference[i] - (left if i < 23021 else right)
			surface.uv.append(Vector2(delta.x, delta.y) / 0.585)


# Paint the reference once so the shading follows the deformed landmarks.
func _pigment(p: Vector3) -> Color:
	var skin := Color("d6a388")
	if p.z < 0.0:
		return skin
	var x := absf(p.x)
	var socket := Vector2((x - 3.1) / 2.0, p.y / 1.35)
	skin = skin.lerp(Color("874839"), 0.64 * exp(-socket.length_squared()))
	var cheek := Vector2((x - 4.5) / 2.5, (p.y + 3.1) / 1.7)
	skin = skin.lerp(Color("ce7562"), 0.43 * exp(-cheek.length_squared()))
	var lip := Vector2(x / 2.47, (p.y + 6.78) / 0.98)
	var tint := (1.0 - smoothstep(0.67, 1.18, lip.length())) * smoothstep(1.7, 2.5, p.z)
	return skin.lerp(Color("ad5252"), tint)


func _material(i: int, iris: Color) -> Material:
	if i == 0:
		var skin := ShaderMaterial.new()
		skin.shader = SkinShader
		return skin
	if i >= 3:
		var eye := ShaderMaterial.new()
		eye.shader = Eye
		eye.set_shader_parameter("iris", iris)
		return eye
	var mat := StandardMaterial3D.new()
	mat.albedo_color = [Color.WHITE, Color("803339"), Color("e8decd")][i]
	mat.roughness = 0.49 if i == 2 else 0.78
	return mat


func build(points: PackedVector3Array, iris: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in surfaces.size():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[i].arrays(points))
		mesh.surface_set_name(i, NAMES[i])
		mesh.surface_set_material(i, _material(i, iris))
	return mesh
