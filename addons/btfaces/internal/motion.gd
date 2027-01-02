extends RefCounted
## Bind each channel to the surfaces that actually use it. Every surface
## follows the head turn, including the rigid scalp.
var materials: Array[ShaderMaterial] = []
var gaze: Array[ShaderMaterial] = []
var brow: Array[ShaderMaterial] = []
var jaw: Array[ShaderMaterial] = []
var _moving := false
var _eyes := Vector4.ZERO
var _brows := Vector3.ZERO
var _mouth := Vector3.ZERO
var _turn := Transform3D.IDENTITY


# Use the selected level's vertices before upload. Reading a mesh back
# on the first blink would synchronize with the renderer.
static func eye_centers(eyes: PackedVector3Array) -> PackedVector3Array:
	var bounds: Array[AABB] = [AABB(eyes[0], Vector3.ZERO), AABB(eyes[-1], Vector3.ZERO)]
	for p in eyes:
		var side := int(p.x > 0)
		bounds[side] = bounds[side].expand(p)
	return PackedVector3Array([bounds[0].get_center() * 1000., bounds[1].get_center() * 1000.])


func _init(head: MeshInstance3D, centers: PackedVector3Array) -> void:
	_bind(head)
	for child in head.get_children():
		if child is MeshInstance3D and child.mesh:
			_bind(child)
	for material in gaze:
		material.set_shader_parameter("eye_left", centers[0])
		material.set_shader_parameter("eye_right", centers[1])


func _bind(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var material := part.get_active_material(i) as ShaderMaterial
		if not material:
			continue
		materials.append(material)
		match part.mesh.surface_get_name(i):
			"Skin":
				gaze.append(material)
				brow.append(material)
				jaw.append(material)
			"Eyes", "Irises":
				gaze.append(material)
			"Mouth", "Teeth":
				jaw.append(material)
			"lashes":
				gaze.append(material)
				brow.append(material)
			"brows", "stubble", "beard":
				brow.append(material)
				jaw.append(material)


func apply(values: Dictionary, rotation: Vector3, rise: float) -> Transform3D:
	var eyes := Vector4(values.blink_left, values.blink_right, values.gaze_x, values.gaze_y)
	var brows := Vector3(values.brow_lift, values.brow_pinch, values.cheek_lift)
	var mouth := Vector3(values.smile, values.lip_press, values.jaw_open)
	var basis := Basis.from_euler(rotation)
	var pivot := Vector3(0, -.078, .066)
	var turn := Transform3D(basis, pivot - basis * pivot + Vector3.UP * rise)
	if not _moving:
		for material in materials:
			material.set_shader_parameter("moving", true)
	if not _moving or eyes != _eyes:
		for material in gaze:
			material.set_shader_parameter("eye_pose", eyes)
		_eyes = eyes
	if not _moving or brows != _brows:
		for material in brow:
			material.set_shader_parameter("brow_pose", brows)
		_brows = brows
	if not _moving or mouth != _mouth:
		for material in jaw:
			material.set_shader_parameter("mouth_pose", mouth)
		_mouth = mouth
	if not _moving or turn != _turn:
		for material in materials:
			material.set_shader_parameter("head_turn", turn)
		_turn = turn
	_moving = true
	return turn


func reset() -> void:
	for material in materials:
		material.set_shader_parameter("moving", false)
	_moving = false
