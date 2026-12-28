extends RefCounted
## Decoded once per process. All data stays private to the generator.

const COUNT := 24591
const FIELDS := 35
const CHECKSUMS := {
	"shape": "0a6756fd36f5b97b260d63b6d7761b4d0d8bfa7002bedf23ad0f96819bda32a7",
	"faces": "4cec10a809a8549857a2c0530797109fa066e52bcabcd4914605f22a9549d3b1",
	"landmarks": "450d8e735d85be87409a5270121a7989928a3e5d7b0de7c44ef9b80949918c81",
}
var reference: PackedVector3Array
var rest: PackedVector3Array
var fields: Array[PackedVector3Array] = []
var responses: Dictionary
var faces: String
var notice: String


func decode(data: Resource) -> bool:
	if not data or not data.has_meta("notice"):
		return false
	for key in CHECKSUMS:
		if not data.has_meta(key) or not data.get_meta(key) is PackedByteArray:
			return false
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(data.get_meta(key))
		if digest.finish().hex_encode() != CHECKSUMS[key]:
			return false
	var packed: PackedByteArray = data.get_meta("shape")
	var table: PackedByteArray = data.get_meta("landmarks")
	var topology: PackedByteArray = data.get_meta("faces")
	responses = JSON.parse_string(table.get_string_from_utf8())
	notice = data.get_meta("notice")
	faces = topology.get_string_from_ascii()
	var offset := COUNT * 12
	reference = packed.slice(0, offset).to_vector3_array()
	fields.clear()
	for i in FIELDS:
		var scale := packed.decode_float(offset)
		offset += 4
		var field := PackedVector3Array()
		field.resize(COUNT)
		for j in COUNT:
			field[j] = Vector3(packed[offset] - 128, packed[offset + 1] - 128, packed[offset + 2] - 128) * scale
			offset += 3
		fields.append(field)
	rest = _center(reference.duplicate())
	return true


func vertices(weights: PackedFloat32Array) -> PackedVector3Array:
	var points := reference.duplicate()
	for i in FIELDS:
		var field := fields[i]
		var scale := weights[i]
		for j in COUNT:
			points[j] += field[j] * scale
	return _center(points)


func _center(points: PackedVector3Array) -> PackedVector3Array:
	var center := (_eye(points, 21451) + _eye(points, 23021)) * 0.5
	# A half turn about Y keeps handedness and turns the nose toward -Z.
	for j in COUNT:
		points[j] = (points[j] - center) * Vector3(-0.01, 0.01, -0.01)
	return points


func _eye(points: PackedVector3Array, start: int) -> Vector3:
	var bounds := AABB(points[start], Vector3.ZERO)
	for i in range(start + 1, start + 1570):
		bounds = bounds.expand(points[i])
	return bounds.get_center()
