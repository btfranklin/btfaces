class_name BTFaces
extends RefCounted
## Generate a neutral Godot head from a Seedpath person.
## The nose points toward -Z. The origin is midway between the eyes.

const Surfaces := preload("internal/surfaces.gd")
const Model := preload("internal/model.gd")
const Lids := preload("internal/lids.gd")
const VERTICES := Model.COUNT
const CONTROLS := [
	"width", "length", "jaw", "chin", "cheeks", "spacing", "opening", "tilt",
	"brow", "nose_length", "nose_width", "nose_tip", "mouth", "lips", "lip_gap"
]
const DETAILS := 20
const FIELD_COUNT := Model.FIELDS
# Bounds on measurements in cm, after the earlier controls have been applied.
const LIMITS := {
	"width": [12.8, 15.8], "length": [9.95, 12.75], "jaw": [10.25, 13.45],
	"spacing": [5.63, 6.77], "opening": [.755, 1.055], "tilt": [-.22, .245],
	"nose_width": [2.91, 4.64], "mouth": [4.13, 5.63], "lips": [.98, 2.13],
	"lip_gap": [.046, .165]
}

# Favor profile and brow relief over changes in overall head size.
const CONTRAST := {
	"width": .57, "length": .57, "brow": .95,
	"nose_length": .88, "nose_tip": .96, "jaw": .84,
}

static var _model: Model
static var _lids: Lids
static var _surfaces: Surfaces


## Leave a value null for its seeded default. Zero is an explicit edit.
class Controls extends RefCounted:
	var width: Variant = null
	var length: Variant = null
	var jaw: Variant = null
	var chin: Variant = null
	var cheeks: Variant = null
	var spacing: Variant = null
	var opening: Variant = null
	var tilt: Variant = null
	var brow: Variant = null
	var nose_length: Variant = null
	var nose_width: Variant = null
	var nose_tip: Variant = null
	var mouth: Variant = null
	var lips: Variant = null
	var lip_gap: Variant = null


func _init() -> void:
	if _model == null:
		var model := Model.new()
		if model.decode(load("res://addons/btfaces/data/head.res")):
			_model = model
		else:
			push_error("BTFaces could not verify the installed model.")


func _sample(channel: Seedpath.Seed) -> float:
	var stream := channel.random()
	var a := (stream.uint32() + .5) / 4294967296.0
	var b := (stream.uint32() + .5) / 4294967296.0
	return sqrt(-2.0 * log(a)) * cos(TAU * b)


## Optional controls range from -2.1 to 2.1. Bounded controls target a
## position within their measurement range. Others set a conditional weight.
func get_weights(person: Seedpath.Seed, controls: Controls = null) -> PackedFloat32Array:
	if _model == null:
		return PackedFloat32Array()
	var edits := {}
	if controls != null:
		for key in CONTROLS:
			var value: Variant = controls.get(key)
			if value == null:
				continue
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value):
				return PackedFloat32Array()
			edits[key] = value
	if person == null:
		return PackedFloat32Array()
	var face := person.child("face")
	var anatomy := face.child("anatomy")
	var detail := face.child("detail")
	var w := PackedFloat32Array()
	w.resize(FIELD_COUNT)
	for i in DETAILS:
		# Temper the four largest residuals and bring out the finer contours.
		var sample := _sample(detail.child(i))
		w[CONTROLS.size() + i] = 1.75 * tanh(sample / 1.75) if i < 4 else 2.25 * tanh(.8 * sample)
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		var value := 2.1 * tanh(_sample(anatomy.child(key)) * float(CONTRAST.get(key, .62)))
		# Length and jaw span retain some independence from the width field.
		if key == "length" or key == "jaw":
			value = clampf(value - .38 * w[0], -2.1, 2.1)
		elif key == "opening":
			value = -.64 + value * .67
		if key == "lip_gap":
			value = -.24 + value * .48
		w[i] = clampf(edits.get(key, value), -2.1, 2.1)
		if LIMITS.has(key):
			var row: Array = _model.responses[key]
			var current: float = row[0]
			for j in FIELD_COUNT:
				current += row[j + 1] * w[j]
			var target := clampf(current, LIMITS[key][0], LIMITS[key][1])
			if key == "lip_gap":
				# The last landmark inherits movement from every earlier field.
				# Center its remaining range before the mouth hits either limit.
				target = .1055 + .0595 * tanh((current - .1055) / .067)
			if edits.has(key):
				target = lerpf(LIMITS[key][0], LIMITS[key][1], (w[i] + 2.1) / 4.2)
			w[i] += (target - current) / row[i + 1]
	return w


## Return current slider positions, including the effects of earlier controls.
func get_control_values(person: Seedpath.Seed, controls: Controls = null) -> Dictionary:
	var weights := get_weights(person, controls)
	var values := {}
	if weights.is_empty():
		return values
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		if not LIMITS.has(key):
			values[key] = weights[i]
			continue
		var row: Array = _model.responses[key]
		var measured: float = row[0]
		for j in FIELD_COUNT:
			measured += row[j + 1] * weights[j]
		var ratio := inverse_lerp(LIMITS[key][0], LIMITS[key][1], measured)
		values[key] = clampf(ratio * 4.2 - 2.1, -2.1, 2.1)
	return values


## Return a new position array in meters in the original vertex order.
func generate_vertices(person: Seedpath.Seed, controls: Controls = null) -> PackedVector3Array:
	var weights := get_weights(person, controls)
	if weights.is_empty():
		return PackedVector3Array()
	if _lids == null:
		_lids = Lids.new(_model)
	var points := _model.vertices(weights)
	_lids.fit(_model, points)
	return points


## Build a new, indexed mesh. Each call owns its materials.
func generate_mesh(person: Seedpath.Seed, controls: Controls = null) -> ArrayMesh:
	var points := generate_vertices(person, controls)
	if points.is_empty():
		return null
	if _surfaces == null:
		_surfaces = Surfaces.new(_model, _lids)
	var pigments := ["513323", "76462c", "936538", "635335", "546245", "4c646d", "597c90"]
	var index := person.child("face", "eyes", "iris").random().below(pigments.size())
	return _surfaces.build(points, Color(pigments[index]))


## The caller owns the returned node and must add it to a tree or free it.
func generate(person: Seedpath.Seed, controls: Controls = null) -> MeshInstance3D:
	var mesh := generate_mesh(person, controls)
	if mesh == null:
		return null
	var head := MeshInstance3D.new()
	head.mesh = mesh
	return head


## Export the original polygon groups in meters with attribution.
func export_obj(path: String, person: Seedpath.Seed, controls: Controls = null) -> Error:
	var points := generate_vertices(person, controls)
	if points.is_empty() or path.is_empty():
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_line("# BTFaces | meters | +Y up | -Z forward")
	for line in _model.notice.split("\n"):
		file.store_line("# " + line)
	for p in points:
		file.store_line("v %.9f %.9f %.9f" % [p.x, p.y, p.z])
	file.store_string(_model.faces)
	file.flush()
	return file.get_error()
