extends RefCounted
## Loft bevelled housings, turned optics and fittings in millimetres.
## Each finish is one indexed surface, independent of the number of fittings.
enum { PAINT, METAL, LIGHT, GLASS, LENS }
const Motion := preload("articulation.gd")
const Drive := Motion.Drive
const Glass := preload("../materials/canopy.gdshader")
const Lens := preload("../materials/objective.gdshader")
const FINISH := ["Enamel", "Alloy", "Optics", "Canopy", "Glass elements"]
const SIDE := Basis(Vector3.UP, -PI / 2)
const UP := Basis(Vector3.RIGHT, PI / 2)


class Batch:
	var joint := 0
	var material: ShaderMaterial
	var ids := PackedInt32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func vertex(point: Vector3, normal: Vector3, color: Color):
		ids.append(joint)
		points.append(point * .001)
		normals.append(normal)
		colors.append(color)

	func face(a: int, b: int, c: int):
		indices.append(a)
		indices.append(b)
		indices.append(c)

	func submit(mesh: ArrayMesh, finish: int):
		if points.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		if not uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		Motion.bind_vertices(arrays, ids)
		var surface := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(surface, FINISH[finish])
		if material:
			mesh.surface_set_material(surface, material)
			return
		if finish == GLASS or finish == LENS:
			var glass := ShaderMaterial.new()
			glass.shader = Glass if finish == GLASS else Lens
			mesh.surface_set_material(surface, glass)
			return
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .31 if finish == METAL else .47
		mat.metallic = .54 if finish == METAL else .14
		if finish == LIGHT:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.surface_set_material(surface, mat)


var head := Motion.new()
var surfaces := [Batch.new(), Batch.new(), Batch.new(), Batch.new()]


func select_joint(index: int) -> int:
	for batch in surfaces:
		batch.joint = index
	return index


func hinge(label: String, pivot: Vector3, axis: Vector3, travel: float, drive: int, parent := 0) -> int:
	return select_joint(head.add_joint(label, pivot * .001, axis.normalized(), travel, Vector3.ZERO, drive, parent))


func slide(label: String, travel: Vector3, drive: int, parent := 0) -> int:
	return select_joint(head.add_joint(label, Vector3.ZERO, Vector3.UP, 0., travel * .001, drive, parent))


func mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in surfaces.size():
		surfaces[i].submit(result, i)
	return result


# Sections are (radius, depth, normal angle). A negative angle faces the viewer.
# Straight spans between quarters turn a circular profile into a rounded rectangle.
func loft(center: Vector3, axes: Basis, profile: Array[Vector3], color: Color, finish: int,
		steps: int, straight := Vector2.ZERO, cap_front := true, cap_back := true):
	var batch: Batch = surfaces[finish]
	var start := batch.points.size()
	var square := straight != Vector2.ZERO
	var count := 4 * (steps + int(square))
	var i := 0
	for quadrant in 4:
		var shift := Vector3(signf(cos((quadrant+.5)*PI/2)), signf(sin((quadrant+.5)*PI/2)), 0)
		shift *= Vector3(straight.x, straight.y, 0)
		for step in steps + int(square):
			var angle := (quadrant + float(step)/steps) * PI/2
			var ray := Vector3(cos(angle), sin(angle), 0)
			var a := start + i * profile.size()
			var b := start + ((i+1) % count) * profile.size()
			for k in profile.size():
				var section := profile[k]
				var pos := shift + ray * section.x + Vector3.BACK * section.y
				var normal := ray * cos(section.z) + Vector3.BACK * sin(section.z)
				batch.vertex(center + axes * pos, axes * normal, color)
				if k:
					batch.face(a+k-1, a+k, b+k)
					batch.face(a+k-1, b+k, b+k-1)
			i += 1
	for end in 2:
		if (end == 0 and not cap_front) or (end == 1 and not cap_back):
			continue
		var offset := end * (profile.size() - 1)
		var pole := batch.points.size()
		var normal := axes.z * (2 * end - 1)
		batch.vertex(center + axes.z * profile[offset].y, normal, color)
		for j in count:
			var edge := start + j * profile.size() + offset
			batch.vertex(batch.points[edge] * 1000., normal, color)
			var next := pole + 1 + ((j+1) % count)
			if end:
				batch.face(pole, next, pole + 1 + j)
			else:
				batch.face(pole, pole + 1 + j, next)


func plate(p: Vector3, size: Vector3, radius: float, color: Color, finish := PAINT,
		axes := Basis.IDENTITY):
	var r := minf(radius, minf(size.x, size.y) * .495)
	var bevel := minf(4., minf(r * .43, size.z * .28))
	var z := size.z * .5
	loft(p, axes, [Vector3(r-bevel, -z, -PI/2), Vector3(r, -z+bevel, 0),
		Vector3(r, z-bevel, 0), Vector3(r-bevel, z, PI/2)],
		color, finish, 4 if r > 5 else 2, Vector2(size.x, size.y)*.5 - Vector2.ONE*r)


func drum(p: Vector3, r: float, depth: float, color: Color, finish := METAL,
		axes := Basis.IDENTITY, steps := 8):
	var b := minf(r*.14, minf(depth*.24, 2.6))
	var z := depth * .5
	loft(p, axes, [Vector3(r-b, -z, -PI/2), Vector3(r, -z+b, 0),
		Vector3(r, z-b, 0), Vector3(r-b, z, PI/2)], color, finish, steps)


func rod(a: Vector3, b: Vector3, r: float, color: Color, finish := METAL):
	var direction := a.direction_to(b)
	var up := Vector3.RIGHT if absf(direction.y) > .95 else Vector3.UP
	drum((a+b)*.5, r, a.distance_to(b), color, finish, Basis.looking_at(direction, up), 4)
