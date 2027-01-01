extends RefCounted
## Bind the portrait's own materials. Keep neutral mesh buffers untouched.
var materials: Array[ShaderMaterial] = []
var centers := PackedVector3Array()


func _init(head: MeshInstance3D) -> void:
	var eyes: PackedVector3Array = head.mesh.surface_get_arrays(3)[Mesh.ARRAY_VERTEX]
	var bounds := [AABB(eyes[0], Vector3.ZERO), AABB(eyes[-1], Vector3.ZERO)]
	for p in eyes:
		var side := int(p.x > 0)
		bounds[side] = bounds[side].expand(p)
	for box in bounds:
		centers.append(box.get_center() * 1000.0)
	_bind(head)
	for child in head.get_children():
		if child is MeshInstance3D and child.mesh:
			_bind(child)


func _bind(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var material := part.get_surface_override_material(i) as ShaderMaterial
		if not material:
			material = part.mesh.surface_get_material(i) as ShaderMaterial
		if material:
			material.set_shader_parameter("eye_left", centers[0])
			material.set_shader_parameter("eye_right", centers[1])
			materials.append(material)


func apply(values: Dictionary, rotation: Vector3, rise: float) -> Transform3D:
	var eyes := Vector4(values.blink_left, values.blink_right, values.gaze_x, values.gaze_y)
	var brows := Vector3(values.brow_lift, values.brow_pinch, values.cheek_lift)
	var mouth := Vector3(values.smile, values.lip_press, values.jaw_open)
	var basis := Basis.from_euler(rotation)
	var pivot := Vector3(0, -.078, .066)
	var turn := Transform3D(basis, pivot - basis * pivot + Vector3.UP * rise)
	for material in materials:
		material.set_shader_parameter("moving", true)
		material.set_shader_parameter("eye_pose", eyes)
		material.set_shader_parameter("brow_pose", brows)
		material.set_shader_parameter("mouth_pose", mouth)
		material.set_shader_parameter("head_turn", turn)
	return turn


func reset() -> void:
	for material in materials:
		material.set_shader_parameter("moving", false)
