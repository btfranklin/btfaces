extends RefCounted
## BTFaces. Head positions in centimeters, +Y up, +Z toward the viewer.
## Load once, reuse across identities. Vertex order matches faces.txt.

const VERTICES := 24591
const CONTROLS := [
	"width", "length", "jaw", "chin", "cheeks", "spacing", "opening", "tilt",
	"brow", "nose_length", "nose_width", "nose_tip", "mouth", "lips", "lip_gap"
]
const DETAILS := 20
const FIELD_COUNT := 15 + DETAILS
# Bounds on measurements in cm, after the earlier controls have been applied.
const LIMITS := {
	"width": [12.8, 15.8], "length": [9.95, 12.75], "jaw": [10.25, 13.45],
	"spacing": [5.63, 6.77], "opening": [.755, 1.055], "tilt": [-.22, .245],
	"nose_width": [2.91, 4.64], "mouth": [4.13, 5.63], "lips": [.98, 2.13],
	"lip_gap": [.046, .165]
}

var reference: PackedVector3Array
var _fields: Array[PackedVector3Array] = []
var _responses: Dictionary


func load_model(directory: String) -> bool:
	var file := FileAccess.open(directory.path_join("shape.bin"), FileAccess.READ)
	var size_bytes := VERTICES * 3
	if not file or file.get_length() != size_bytes * 4 + FIELD_COUNT * (4 + size_bytes):
		return false
	var table = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("landmarks.json")))
	if not table is Dictionary:
		return false
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		if not table.has(key) or not table[key] is Array or table[key].size() != FIELD_COUNT + 1:
			return false
		for number in table[key]:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(number):
				return false
		if table[key][i + 1] <= 0:
			return false
	_responses = table
	reference = file.get_buffer(size_bytes * 4).to_vector3_array()
	_fields.clear()
	for i in FIELD_COUNT:
		var scale := file.get_float()
		var data := file.get_buffer(size_bytes)
		var field := PackedVector3Array()
		field.resize(VERTICES)
		for j in VERTICES:
			var at := 3 * j
			field[j] = Vector3(data[at] - 128, data[at + 1] - 128, data[at + 2] - 128) * scale
		_fields.append(field)
	return true


func _sample(channel: Seedpath.Seed) -> float:
	var stream := channel.random()
	var a := (stream.uint32() + .5) / 4294967296.0
	var b := (stream.uint32() + .5) / 4294967296.0
	return sqrt(-2.0 * log(a)) * cos(TAU * b)


## Optional controls range from -2.1 to 2.1. Bounded controls target a
## position within their measurement range. Others set a conditional weight.
func weights(person: Seedpath.Seed, edits: Dictionary = {}) -> PackedFloat32Array:
	if _fields.size() != FIELD_COUNT:
		return PackedFloat32Array()
	for key in edits:
		if key not in CONTROLS or typeof(edits[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(edits[key]):
			return PackedFloat32Array()
	if person == null:
		return PackedFloat32Array()
	var face := person.child("face")
	var anatomy := face.child("anatomy")
	var detail := face.child("detail")
	var w := PackedFloat32Array()
	w.resize(FIELD_COUNT)
	for i in DETAILS:
		w[CONTROLS.size() + i] = clampf(_sample(detail.child(i)), -2.25, 2.25)
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		var value := 2.1 * tanh(_sample(anatomy.child(key)) * .62)
		if key == "opening":
			value = -.64 + value * .67
		if key == "lip_gap":
			value = -.24 + value * .48
		w[i] = clampf(edits.get(key, value), -2.1, 2.1)
		if LIMITS.has(key):
			var row: Array = _responses[key]
			var current: float = row[0]
			for j in FIELD_COUNT:
				current += row[j + 1] * w[j]
			var target := clampf(current, LIMITS[key][0], LIMITS[key][1])
			if edits.has(key):
				target = lerpf(LIMITS[key][0], LIMITS[key][1], (w[i] + 2.1) / 4.2)
			w[i] += (target - current) / row[i + 1]
	return w


func build(person: Seedpath.Seed, edits: Dictionary = {}) -> PackedVector3Array:
	var w := weights(person, edits)
	if w.is_empty():
		return PackedVector3Array()
	var points := reference.duplicate()
	for i in w.size():
		var field := _fields[i]
		var scale := w[i]
		for j in VERTICES:
			points[j] += field[j] * scale
	return points
