extends RefCounted
const Profile := preload("facial_profile.gd")
const HairAge := preload("hair_age.gd")
## Tapered strips in millimeters. The root mesh follows the same source
## triangles as Skin. Reuse the reference index across all generated heads.

const Lids := preload("lids.gd")
var brow_surface := TriangleMesh.new()
var source := PackedInt32Array()
var lids: Lids
var rest: PackedVector3Array
var model
var layouts


class Strips:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var offsets := PackedVector3Array()
	var binding := PackedVector4Array()
	var roots := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()

	func strand(root: Vector3, mid: Vector3, tip: Vector3, normal: Vector3, width: float, color: Color,
			anchor: Vector3, lid: float = 0.0) -> void:
		var start := vertices.size()
		var offset := normal.cross(tip - root).normalized() * width * .0005
		var data := Vector4(anchor.x, anchor.y, anchor.z, lid)
		_pair(root, offset, .88)
		_pair(mid, offset * .88, .84)
		_pair(tip, offset * .34, .08)
		for i in 6:
			normals.append(normal)
			colors.append(color)
			binding.append(data)
			if lid:
				roots.append(root * .001)
		for j in STRIP:
			indices.append(start + j)

	const STRIP := [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5]

	func _pair(point: Vector3, offset: Vector3, alpha: float) -> void:
		var center := point * .001
		vertices.append(center - offset)
		vertices.append(center + offset)
		offsets.append(-offset)
		offsets.append(offset)
		uv.append(Vector2(-1, alpha))
		uv.append(Vector2(1, alpha))

	func commit(result: Dictionary, key: String) -> void:
		if vertices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_CUSTOM0] = offsets.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = binding.to_byte_array().to_float32_array()
		var material := ShaderMaterial.new()
		material.shader = preload("strand.gdshader")
		var mesh := ArrayMesh.new()
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		if not roots.is_empty():
			arrays[Mesh.ARRAY_CUSTOM2] = roots.to_byte_array().to_float32_array()
			flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(0, material)
		mesh.surface_set_name(0, key)
		result[key] = mesh


func _init(data, fitted: Lids, surfaces) -> void:
	lids = fitted
	model = data
	layouts = surfaces
	rest = data.rest
	var skin = surfaces.surfaces[0]
	var faces := PackedVector3Array()
	for i in range(0, skin.indices.size(), 3):
		var a: int = skin.source[skin.indices[i]]
		var p := rest[a] * 1000.0
		if p.y < 0 or p.y > 44 or p.z > 30:
			continue
		for j in 3:
			var v: int = skin.source[skin.indices[i + j]]
			faces.append(rest[v] * 1000.0)
			source.append(v)
	brow_surface.create_from_faces(faces)


func _bind(points: PackedVector3Array, x: float, y: float, audit: Dictionary, level: int) -> Vector3:
	if level:
		var skin = layouts.at_level(level)[0]
		return skin.project(Vector3(x, y, -20), Vector3.FORWARD, points, rest, 45.0)
	var hit := brow_surface.intersect_segment(Vector3(x, y, -60), Vector3(x, y, 45))
	if hit.is_empty():
		return Vector3.ZERO
	var i: int = hit.face_index * 3
	var a := source[i]
	var b := source[i + 1]
	var c := source[i + 2]
	var w := Geometry3D.get_triangle_barycentric_coords(hit.position,
			rest[a] * 1000.0, rest[b] * 1000.0, rest[c] * 1000.0)
	var p := (points[a] * w.x + points[b] * w.y + points[c] * w.z) * 1000.0
	if audit.has("inspect"):
		var nearest := Plane(points[a] * 1000, points[b] * 1000, points[c] * 1000).project(p)
		audit.root_mm = maxf(audit.root_mm, nearest.distance_to(p))
		audit.weight_error = maxf(audit.weight_error, absf(w.x + w.y + w.z - 1.0))
		audit.min_weight = minf(audit.min_weight, w[w.min_axis_index()])
	return p


func _brows(batch: Strips, points: PackedVector3Array, seed_node: Seedpath.Seed,
		traits: Dictionary, pigment: Color, gray: float, audit: Dictionary, level: int) -> void:
	if traits.brow_density <= 0:
		return
	var shape := seed_node.child("shape").random()
	var inner := lerpf(9.25, 15.75, shape.random())
	var span := lerpf(36.0, 43.0, shape.random())
	var y := lerpf(11.0, 16.0, shape.random())
	var rise: float = -1.0 + 8.0 * traits.brow_arch
	var peak := lerpf(.54, .74, shape.random())
	var depth := lerpf(3.6, 8.8, shape.random())
	var profile := Profile.strength(traits)
	y += 1.25 * profile
	rise += 1.75 * profile
	depth *= 1. - .32 * profile
	var fall := lerpf(1.0, 5.0, shape.random())
	var width := lerpf(.29, .44, shape.random()) * float([1, 1.85, 5.5, 11.0][level])
	var unruly := lerpf(.3, 1.6, shape.random())
	for side in 2:
		var sign_x := side * 2 - 1
		var strand_seed := seed_node.child(side)
		var shift := strand_seed.child("height").random().random() * 1.3 - .65
		for i in range(0, 580, [1, 2, 8, 32][level]):
			# Fixed candidate indices keep roots stable across density changes.
			var r := strand_seed.child(i).bytes
			if r[0] / 256.0 >= traits.brow_density:
				continue
			var u := (i + r[1] / 256.0) / 580.0
			u *= .72 + .28 * u
			var v := (r[2] - 127.5) / 255.0
			v *= .72 + absf(v) * .56
			var thickness := depth * (1.0 - .77 * smoothstep(.22, 1, u))
			var lift := (r[3] - 127.5) / 128.0 * unruly
			var length := lerpf(3.35, 7.2, r[4] / 255.0)
			var sweep := smoothstep(0, .33, u)
			var along := length * lerpf(.49, .95, sweep) / span
			var across := length * (1.0 - sweep) * .64 - v * thickness * .6 + lift
			var arc := Vector3.ZERO
			var path := PackedVector3Array()
			for t in [0.0, .5, 1.0]:
				var at: float = u + t * along
				var tail := maxf(0.0, (at - peak) / (1.16 - peak))
				var arch := rise * (1.0 - pow(maxf(0, 1.0 - at / peak), 2)) - (fall + rise * .5) * tail * tail
				var h: float = y + shift + arch + v * thickness + across * t
				if t == .5:
					h += .25 + r[9] / 550.0
				var pos := _bind(points, sign_x * (inner + at * span), h, audit, level)
				if pos == Vector3.ZERO:
					break
				arc = Vector3(sign_x * .55 * at, .1, -1).normalized()
				path.append(pos + arc * float(t) * (1.5 - t) * (.8 + r[5] / 255.0))
			if path.size() != 3:
				continue
			var silver := HairAge.silver(gray, r[6] / 256.)
			var color := pigment.lerp(Color("928981"),silver * (.66+.34*r[5]/255.))
			color = color.lerp(Color("ccb299"), .14 * r[7] / 255.0)
			batch.strand(path[0], path[1], path[2], arc, width * (.75 + .5 * r[8] / 255.0), color,
					Vector3(sign_x * (inner + u * span), y + rise * (1 - pow(maxf(0, 1.0 - u / peak), 2)) + v * thickness, -10))


func _lashes(batch: Strips, points: PackedVector3Array, seed_node: Seedpath.Seed,
		length: float, pigment: Color, audit: Dictionary, level: int) -> void:
	if length <= 0 or level >= 2:
		return
	var closure := lids.closure(model, points)
	for side in 2:
		var rim: Array = Lids.RIMS[side]
		var sign_x := side * 2 - 1
		var delta: Vector3 = lids.centers[side] - model._eye(points, Lids.START[side])
		for lower in 2:
			var count := 43 if lower else 96
			var seeds := seed_node.child(side, lower)
			for i in range(0, count, 2 if level else 1):
				var r := seeds.child(i).bytes
				var t := (i + r[0] / 256.0) / count
				var at := lerpf(29.0, 12.0, t) if lower else lerpf(39.0, 56.0, t)
				var a := points[rim[int(at) % rim.size()]]
				var b := points[rim[(int(at) + 1) % rim.size()]]
				var root := a.lerp(b, at - int(at)) * 1000.0
				var size := smoothstep(0, .32, t) * (1.0 - smoothstep(.78, 1.0, t))
				size = length * (2.4 + 6.0 * size) * (.78 + r[1] / 512.0) * (.55 if lower else 1.0)
				var sideways := sign_x * ((t - .4) * 1.1 + (r[2] - 127.5) / 610.0)
				var curl := (.42 + r[3] / 740.0) * (-1 if lower else 1)
				var mid := root + Vector3(sideways * .34, curl * .11, -.51) * size
				var tip := root + Vector3(sideways, curl, -.79) * size
				# Omit a candidate at the corner if the fitted rim folds behind
				# the globe. Leave margin for the strip's finite width.
				var gap := lids.clearance(root * .001 + delta)
				gap = minf(gap, lids.clearance(mid * .001 + delta))
				gap = minf(gap, lids.clearance(tip * .001 + delta))
				if gap < .00016:
					continue
				if audit.has("inspect"):
					audit.lash_mm = minf(audit.lash_mm, gap * 1000.0)
				var normal := Vector3(0, -signf(curl), -absf(curl)).normalized()
				var edge: int = side * (rim.size() + 1) + int(at) % rim.size()
				var binding := closure[edge].lerp(closure[edge + 1], at - int(at))
				batch.strand(root, mid, tip, normal, (.18 if lower else .28) * (1.65 if level else 1.0), pigment, binding, lower + 1.0)


func build(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary,
		audit: Dictionary = {}, level: int = 0) -> Dictionary:
	return commit(geometry(points, person, traits, audit, level))


func geometry(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary,
		audit: Dictionary, level: int) -> Dictionary:
	var face := person.child("face")
	var color: float = traits.hair_color
	var gray: float = traits.brow_gray
	var pigment := Color("1d1310").lerp(Color("60381e"), color * color)
	var brows := Strips.new()
	var lashes := Strips.new()
	if audit.has("inspect"):
		audit.merge({"root_mm": 0.0, "weight_error": 0.0, "min_weight": 1.0, "lash_mm": INF}, true)
	_brows(brows, points, face.child("brows"), traits, pigment, gray, audit, level)
	var lash: float = traits.lash_length
	if lash > 0.:
		lash = Profile.shift(lash, Vector2(-.09, .48), Profile.strength(traits), 1.)
	_lashes(lashes, points, face.child("lashes"), lash, pigment.darkened(.55), audit, level)
	return {"brows": brows, "lashes": lashes}


static func commit(strips: Dictionary) -> Dictionary:
	var result := {}
	strips.brows.commit(result, "brows")
	strips.lashes.commit(result, "lashes")
	return result
