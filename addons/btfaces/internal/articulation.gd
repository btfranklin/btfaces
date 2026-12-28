extends MeshInstance3D
## Rigid parts share one mesh. Each vertex belongs to exactly one joint.
const PERIOD := 6.0
enum Drive { YAW, PITCH, FOCUS, SIGNAL }

class Joint:
	var pivot: Vector3
	var axis: Vector3
	var angle: float
	var travel: Vector3
	var drive: int

var rig := Skeleton3D.new()
var _joints: Array[Joint] = []
var _hinge: Vector3
var _skull := false
var _playing := false
var _seconds := 0.
var _opening := 0.
var playing: bool:
	get: return _playing
var time_seconds: float:
	get: return _seconds
var jaw_open: float:
	get: return _opening


func _init():
	set_process(false)
	rig.name = "Mechanism"
	rig.add_bone("Mount")
	add_child(rig)
	skeleton = ^"Mechanism"


static func bind_vertices(arrays: Array, ids: PackedInt32Array):
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(ids.size() * 4)
	weights.resize(bones.size())
	for i in ids.size():
		bones[i * 4] = ids[i]
		weights[i * 4] = 1.
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


func setup_jaw(pivot: Vector3):
	_skull = true
	_hinge = pivot
	rig.add_bone("Mandible")
	rig.set_bone_parent(1, 0)


func add_joint(label: String, pivot: Vector3, axis: Vector3, angle: float,
		travel: Vector3, drive: int, parent: int) -> int:
	var id := rig.add_bone(label)
	rig.set_bone_parent(id, parent)
	var joint := Joint.new()
	joint.pivot = pivot
	joint.axis = axis
	joint.angle = angle
	joint.travel = travel
	joint.drive = drive
	_joints.append(joint)
	return id


func finish():
	# All pivot coordinates are in the original head frame. Identity rests
	# let a child's local displacement inherit its parent's complete motion.
	skin = rig.create_skin_from_rest_transforms()
	extra_cull_margin = .08


func set_jaw(opening: float) -> bool:
	if not _skull or not is_finite(opening) or opening < 0. or opening > 1.:
		return false
	_opening = opening
	# Initial rotation about the condyles, then an anterior and inferior glide.
	var turn := Basis(Vector3.RIGHT, -.48 * opening)
	var glide := Vector3(0, -.0035, -.008) * smoothstep(.28, 1., opening)
	rig.set_bone_pose(1, Transform3D(turn, _hinge - turn * _hinge + glide))
	return true


func set_controls(aim: Vector2, focus := 0., signal_level := 0.) -> bool:
	if _skull or not aim.is_finite() or absf(aim.x) > 1. or absf(aim.y) > 1.:
		return false
	if not is_finite(focus) or focus < 0. or focus > 1.:
		return false
	if not is_finite(signal_level) or signal_level < 0. or signal_level > 1.:
		return false
	var input := Vector4(aim.x, aim.y, focus, signal_level)
	for i in _joints.size():
		var joint := _joints[i]
		var amount: float = input[joint.drive]
		var turn := Basis(joint.axis, amount * joint.angle)
		var shift := joint.pivot - turn * joint.pivot + joint.travel * amount
		rig.set_bone_pose(i + 1, Transform3D(turn, shift))
	return true


func sample_at(seconds: float) -> bool:
	if not is_finite(seconds) or seconds < 0.:
		return false
	_seconds = fposmod(seconds, PERIOD)
	var t := time_seconds
	if _skull:
		# Short syllables alternate with a held opening and a closed rest.
		var opening := .41 * _pulse(t, .15, .82) + .65 * _pulse(t, .73, 1.62)
		opening += .29 * _pulse(t, 1.55, 2.12) + _pulse(t, 2.36, 4.48)
		opening += .52 * _pulse(t, 4.65, 5.54)
		return set_jaw(opening)
	var yaw := _pulse(t, 0., 2.35) - _pulse(t, 2.21, 5.12) + .24 * _pulse(t, 5., 6.)
	var pitch := .82 * _pulse(t, .62, 2.78) - _pulse(t, 3.41, 5.7)
	var focus := _pulse(t, .45, 1.98) + _pulse(t, 2.55, 4.67)
	var beat := sin(t * TAU * 2.5)
	return set_controls(Vector2(yaw, pitch), focus, focus * (.6 + .4 * beat))


static func _pulse(t: float, start: float, end: float) -> float:
	var ramp := (end - start) * .41
	return smoothstep(start, start + ramp, t) * (1. - smoothstep(end - ramp, end, t))


func play():
	_playing = true
	_update_processing()


func pause():
	_playing = false
	_update_processing()


func reset_pose():
	pause()
	sample_at(0.)


func _ready():
	visibility_changed.connect(_update_processing)
	_update_processing()


func _update_processing():
	set_process(playing and is_visible_in_tree())


func _process(delta: float):
	sample_at(time_seconds + delta)
