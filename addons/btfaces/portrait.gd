extends MeshInstance3D
## A head with optional, independently visible attachment meshes.

const Motion := preload("internal/motion.gd")
const Schedule := preload("internal/schedule.gd")
const CHANNELS := {
	"blink_left": [0., 1.], "blink_right": [0., 1.], "gaze_x": [-1., 1.], "gaze_y": [-1., 1.],
	"brow_lift": [-1., 1.], "brow_pinch": [0., 1.], "cheek_lift": [0., 1.],
	"smile": [-1., 1.], "lip_press": [0., 1.], "jaw_open": [0., 1.],
}
const EXPRESSIONS := ["neutral", "smile", "suspicion", "anger", "concern", "amusement", "resting"]
const PRESETS := {
	"neutral": {},
	"smile": {"smile": .84, "cheek_lift": .6, "brow_lift": .1},
	"suspicion": {"brow_lift": -.35, "brow_pinch": .52, "lip_press": .5, "gaze_x": .46,
			"blink_left": .22, "blink_right": .09, "smile": -.18},
	"anger": {"brow_lift": -.82, "brow_pinch": .93, "smile": -.53, "lip_press": .86},
	"concern": {"brow_lift": .72, "brow_pinch": .7, "smile": -.62, "jaw_open": .11},
	"amusement": {"brow_lift": .47, "cheek_lift": .86, "smile": .96, "jaw_open": .46},
}

var playing: bool:
	get: return _playing
var elapsed: float:
	get: return _elapsed

var _playing := false
var _elapsed := 0.0
var _idle := false
var _person: Seedpath.Seed
var _schedule: Schedule
var _motion: Motion
var _pose := {}
var _directed := {}
var _layers := {}
var _enabled := {}
var _grooming := true
var _skin: ShaderMaterial


func _init(head: ArrayMesh, layers: Dictionary, person: Seedpath.Seed) -> void:
	_person = person
	set_process(false)
	visibility_changed.connect(_update_processing)
	for key in CHANNELS:
		_pose[key] = 0.0
	mesh = head
	_skin = head.surface_get_material(head.surface_find_by_name("Skin"))
	for key in layers:
		var layer := MeshInstance3D.new()
		layer.name = key
		layer.mesh = layers[key]
		add_child(layer)
		_layers[key] = layer
		set_layer(key, true)


## Restore each layer's own setting after inspecting the bare head.
func set_grooming(enabled: bool) -> void:
	_grooming = enabled
	for key in _layers:
		set_layer(key, _enabled[key])


func set_layer(layer: String, enabled: bool) -> void:
	if not _layers.has(layer):
		return
	_enabled[layer] = enabled
	_layers[layer].visible = _grooming and enabled
	if layer == "brows":
		_skin.set_shader_parameter("drawn_brow", .12 if _grooming and enabled else 1.0)


## Replace the expression and its overrides together. Reject a bad edit atomically.
func set_pose(expression: String, edits: Dictionary = {}) -> bool:
	if expression not in EXPRESSIONS:
		return false
	var next: Dictionary
	if expression == "resting":
		next = _timing().rest.duplicate()
	else:
		next = PRESETS[expression].duplicate()
	for key in edits:
		if not CHANNELS.has(key):
			return false
		var value: Variant = edits[key]
		if value == null:
			continue
		if (typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT) or not is_finite(value):
			return false
		next[key] = clampf(value, CHANNELS[key][0], CHANNELS[key][1])
	_directed = next
	_evaluate()
	return true


func get_pose() -> Dictionary:
	return _pose.duplicate()


## Seek without changing whether the clock is running.
func sample_at(seconds: float) -> bool:
	if not is_finite(seconds) or seconds < 0:
		return false
	_idle = true
	_elapsed = seconds
	_evaluate()
	return true


func play() -> void:
	_playing = true
	sample_at(_elapsed)
	_update_processing()


func pause() -> void:
	_playing = false
	_update_processing()


func reset_pose() -> void:
	pause()
	_idle = false
	_elapsed = 0.0
	_directed.clear()
	_evaluate()


func _timing() -> Schedule:
	if _schedule == null:
		_schedule = Schedule.new(_person.child("face", "motion"))
	return _schedule


func _evaluate() -> void:
	for key in CHANNELS:
		_pose[key] = 0.0
	if _idle:
		_timing().sample(_elapsed, _pose)
	_pose.merge(_directed, true)
	if not _idle and _directed.is_empty():
		if _motion:
			_motion.reset()
		return
	if not _motion:
		_motion = Motion.new(self)
	_motion.apply(_pose, _schedule.rotation if _idle else Vector3.ZERO, _schedule.rise if _idle else 0.0)


func _update_processing() -> void:
	set_process(_playing and is_visible_in_tree())


func _enter_tree() -> void:
	_update_processing()


# Godot enables an overridden _process when a node first becomes ready.
func _ready() -> void:
	_update_processing()


func _process(delta: float) -> void:
	if _playing:
		sample_at(_elapsed + delta)
