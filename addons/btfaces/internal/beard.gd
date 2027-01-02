extends RefCounted
## The reference skin supplies a fixed follicle distribution. Sample barycentric
## roots in the corresponding deformed triangles, even on the underside of the chin.
const Hair := preload("hair_color.gd")
const Strips := preload("groom.gd").Strips
const Stubble := preload("stubble.gdshader")

var source := PackedInt32Array()
var triangles := PackedInt32Array()
var rest := PackedVector3Array()
var normals := PackedVector3Array()
var areas := PackedFloat32Array()
var model
var layouts
var coats := [null, null, null, null]
var _masks := {}
var _mask_lock := Mutex.new()


# Coordinates are millimeters on the neutral face, with y increasing downward.
static func _coverage(p: Vector3, style: String) -> float:
	var x := absf(p.x)
	var y := -p.y
	var z := p.z
	var temple := smoothstep(23, 31, z) * smoothstep(50, 61, x) * smoothstep(-5, 6, y)
	temple *= 1.0 - smoothstep(43, 50, z)
	if style == "sideburns":
		return temple * (1.0 - smoothstep(43, 53, y))
	# Keep a clear channel around the mouth, ending just outside its corners.
	var upper := smoothstep(46 + .27 * x, 51 + .27 * x, y)
	upper *= 1.0 - smoothstep(56 + .32 * x, 59 + .32 * x, y)
	upper *= (1.0 - smoothstep(21, 27, x)) * (1.0 - smoothstep(-23, -19, z))
	upper *= smoothstep(0, 2.5, x)
	if style == "mustache":
		return upper
	var jaw := smoothstep(78, 89, y) * (1.0 - smoothstep(11, 24, z))
	jaw *= 1.0 - smoothstep(116, 123, y)
	var corner := smoothstep(22, 27, x) * smoothstep(56, 65, y)
	if style == "goatee":
		return maxf(upper, maxf(jaw, corner) * (1.0 - smoothstep(27, 34, x)) * (1.0 - smoothstep(-15, -7, z)))
	var cheek := smoothstep(23, 31, x) * smoothstep(81 - .85 * x, 92 - .85 * x, y)
	cheek *= 1.0 - smoothstep(34, 47, z)
	cheek *= 1.0 - smoothstep(86, 106, y) * smoothstep(0, 21, z)
	return maxf(upper, maxf(temple, maxf(cheek, jaw)))


func _init(data, surfaces, level := 0) -> void:
	model = data
	layouts = surfaces
	var skin = surfaces.at_level(level)[0]
	var local := {}
	for j in range(0, skin.indices.size(), 3):
		var a: int = skin.source[skin.indices[j]]
		var b: int = skin.source[skin.indices[j + 1]]
		var c: int = skin.source[skin.indices[j + 2]]
		var p: Vector3 = model.rest[a] * 1000.0
		if p.y > 15 or p.y < -138 or p.z > 60:
			continue
		var q: Vector3 = model.rest[b] * 1000.0
		var r: Vector3 = model.rest[c] * 1000.0
		if _coverage(p, "full") + _coverage(q, "full") + _coverage(r, "full") <= 0:
			continue
		# Filter the inward-facing skin behind the mouth and nostrils.
		var cross := (r - p).cross(q - p)
		if cross.dot(Vector3(p.x, -20, p.z - 50)) <= 0:
			continue
		for idx in [a, b, c]:
			if not local.has(idx):
				local[idx] = source.size()
				source.append(idx)
				rest.append(model.rest[idx] * 1000.0)
				normals.append(Vector3.ZERO)
			triangles.append(local[idx])
			normals[local[idx]] += cross
		areas.append(cross.length() * .5)
	for i in normals.size():
		normals[i] = normals[i].normalized()


func prepare(level: int) -> void:
	if level and not coats[level]:
		coats[level] = get_script().new(model, layouts, level)


# Sparse beard levels still select follicles on the original topology.
# Their coverage depends only on the named cut, never on the person.
func _mask(style: String) -> PackedFloat32Array:
	_mask_lock.lock()
	if not _masks.has(style):
		var values := PackedFloat32Array()
		for p in rest:
			values.append(_coverage(p, style))
		_masks[style] = values
	var mask: PackedFloat32Array = _masks[style]
	_mask_lock.unlock()
	return mask


func geometry(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary, level: int,
		stop: Semaphore = null) -> Dictionary:
	var style: String = traits.beard_style
	var density: float = traits.beard_density
	if style == "clean" or density <= 0:
		return {}
	var beard := person.child("face", "beard")
	var length: float = 0 if style == "stubble" else traits.beard_length
	var shadow := .64 if style == "stubble" else .36
	if level and length > 0:
		shadow = .20 if level == 1 else .12
	var coat = coats[level] if level else self
	var mask := PackedFloat32Array()
	var coords := PackedVector2Array()
	var colors := PackedColorArray()
	var shell := PackedVector3Array()
	for i in coat.source.size():
		var p: Vector3 = coat.rest[i]
		var amount := _coverage(p, style)
		mask.append(amount)
		var position: Vector3 = points[coat.source[i]] + coat.normals[i] * .00014
		var volume := 0.0
		if level and length > 0:
			volume = length * amount * float([0., .26, .62, .84][level])
			var drop := smoothstep(60., 103., -p.y) * 20.0 + 2.0
			position += (coat.normals[i] * 3.6 + Vector3.DOWN * drop) * volume * .001
		shell.append(position)
		coords.append(Vector2(atan2(p.x, 53 - p.z) * 73, p.y - .45 * p.z))
		var tint := Hair.sample(traits,.44,Hair.Age.beard(traits,p)).darkened(shadow)
		colors.append(Color(tint, minf(1., amount * density + .6 * volume)))
	var indices := PackedInt32Array()
	for i in range(0, coat.triangles.size(), 3):
		var a: int = coat.triangles[i]
		var b: int = coat.triangles[i + 1]
		var c: int = coat.triangles[i + 2]
		if mask[a] + mask[b] + mask[c] > 0:
			indices.append(a)
			indices.append(b)
			indices.append(c)
	if level and length > 0:
		mask = _mask(style)
	var batch := Strips.new()
	var seeds := beard.child("follicles")
	var surface = layouts.at_level(level)[0]
	var stride: int = [1, 3, 9, 27][level]
	var width_factor := pow(stride, .68)
	for i in (areas.size() if length > 0 else 0):
		if stop and i % 128 == 0 and stop.try_wait():
			return {}
		var a := triangles[i * 3]
		var b := triangles[i * 3 + 1]
		var c := triangles[i * 3 + 2]
		if mask[a] + mask[b] + mask[c] <= 0:
			continue
		var upper := -rest[a].y < 68 and absf(rest[a].x) < 28
		# Area weighting prevents dense topology near the lips from
		# overpowering the cheek. Retain each candidate as density rises.
		var amount := areas[i] * (1.35 if upper else .28)
		for j in range(i % stride, ceili(amount), stride):
			var r := seeds.child(i + j * areas.size()).bytes
			if j + r[0] / 256.0 >= amount:
				continue
			var u := sqrt((r[1] + .5) / 256.0)
			var v := (r[2] + .5) / 256.0
			var w := Vector3(1 - u, u * (1 - v), u * v)
			var coverage := w.dot(Vector3(mask[a], mask[b], mask[c]))
			if r[3] / 256.0 >= density * coverage:
				continue
			var p := rest[a] * w.x + rest[b] * w.y + rest[c] * w.z
			var root := (points[source[a]] * w.x + points[source[b]] * w.y + points[source[c]] * w.z) * 1000.0
			var n := (normals[a] * w.x + normals[b] * w.y + normals[c] * w.z).normalized()
			if level:
				root = surface.project(p, n, points, model.rest)
				if root == Vector3.ZERO:
					continue
			var silver := Hair.Age.beard(traits,p)
			var pigment := Hair.sample(traits, r[4] / 255.0, silver, r[5] / 256.0).darkened(.12 + r[10] / 1300.0)
			var curl := (r[6] / 255.0 - .5) * (1. + .13*silver)
			var size := (length * .88 + .12) * (.61 + r[7] / 390.0)
			var wave := sin(p.x * .37 + p.z * .28 + p.y * .11) * .06
			var mid: Vector3
			var tip: Vector3
			if upper:
				var along := signf(p.x) * (5 + absf(p.x) * .22 + curl * 3) * size
				var drop := minf(8 + .25 * absf(p.x), 62 + .38 * absf(p.x) + p.y) * size
				mid = root + Vector3(along * .4, -drop * (.26 + curl * .2), -3.0 * size)
				tip = root + Vector3(along, -drop, -1.9 * size)
			else:
				size *= 8 + 19 * smoothstep(40, 115, -p.y)
				var flow := Vector3(-p.x * .004 + curl * .32 + wave, -1, -.15)
				mid = root + (flow * .47 + n * .29 + Vector3.RIGHT * (.64 * wave + .11 * curl)) * size
				tip = root + (flow + n * .21) * size
			batch.strand(root, mid, tip, n, (.72 + r[8] / 510.0) * (.51 if upper else 1.0) * width_factor, pigment, p)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = shell
	arrays[Mesh.ARRAY_CUSTOM0] = coat.rest.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_NORMAL] = coat.normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	return {"batch": batch, "arrays": arrays, "growth": traits.beard_length if style == "stubble" else 1.0,
			"coat": length * (1.4 if level else 1.0)}


static func commit(data: Dictionary) -> ArrayMesh:
	var layers := {}
	data.batch.commit(layers, "beard")
	var mesh: ArrayMesh = layers.beard if layers.has("beard") else ArrayMesh.new()
	if data.arrays[Mesh.ARRAY_INDEX].is_empty():
		return mesh if mesh.get_surface_count() else null
	var material := ShaderMaterial.new()
	material.shader = Stubble
	material.set_shader_parameter("growth", data.growth)
	material.set_shader_parameter("coat", data.coat)
	material.render_priority = -1
	var index := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(index, material)
	mesh.surface_set_name(index, "stubble")
	return mesh
