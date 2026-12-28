extends SubViewportContainer
## A self-contained preview stage. The camera looks along +Z at the neutral face.

const Wire := preload("wire.gdshader")
const VIEWS := [0.0, -0.49, -PI / 2.0]
const HEIGHT := 0.42
const CENTER_Y := -0.026
const GALLERY_RATIO := 1.12
const CELL := 0.42

var viewport := SubViewport.new()
var camera := Camera3D.new()
var key_light: DirectionalLight3D
var fill: DirectionalLight3D
var rim: DirectionalLight3D
var pivot := Node3D.new()
var subject: MeshInstance3D
var original: ArrayMesh
var lines: ArrayMesh
var clay := StandardMaterial3D.new()
var mode := 0
var drag := false

signal rotated


func _init(gallery := false) -> void:
	stretch = true
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	viewport.add_child(camera)
	viewport.add_child(pivot)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CELL * 5.0 if gallery else HEIGHT
	camera.position = Vector3(0.0, 0.0 if gallery else CENTER_Y, -0.6)
	camera.rotation.y = PI
	camera.near = 0.01
	camera.far = 3.0
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d4e0ff")
	key_light = _light(Vector3.ZERO, Color("ffebd6"))
	fill = _light(Vector3(-16, 226, 0), Color("ccdfff"))
	rim = _light(Vector3(-26, -38, 0), Color("ffdfb2"))
	light_angle(32.0)
	bone_lighting(false)
	if not gallery:
		pivot.position.y = CENTER_Y
		pivot.rotation.y = VIEWS[1]
		clay.albedo_color = Color("d0bba0")
		clay.roughness = 0.84
		gui_input.connect(_orbit)
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		mouse_exited.connect(func(): drag = false)
	resized.connect(refresh)


func refresh() -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _light(angles: Vector3, color: Color) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	viewport.add_child(lamp)
	return lamp


func bone_lighting(enabled: bool) -> void:
	# Preserve highlights on the ivory crest and individual teeth.
	camera.environment.ambient_light_energy = .30 if enabled else .38
	key_light.light_energy = .65 if enabled else 1.28
	fill.light_energy = .33 if enabled else .46
	rim.light_energy = .72 if enabled else 1.
	refresh()


func light_angle(degrees: float) -> void:
	key_light.rotation_degrees = Vector3(-31, 180 - degrees, 0)
	refresh()


func _orbit(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			drag = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			_zoom(pow(1.12, step * event.factor))
	elif event is InputEventMouseMotion and drag:
		pivot.rotation.y += event.relative.x * 0.009
		pivot.rotation.x = clampf(pivot.rotation.x + event.relative.y * 0.009, -1.2, 1.2)
		rotated.emit()
		refresh()
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / maxf(event.factor, 0.01))
	elif event is InputEventPanGesture:
		_zoom(pow(1.04, event.delta.y))


func _zoom(factor: float) -> void:
	camera.size = clampf(camera.size * factor, 0.085, 0.72)
	refresh()


func orient(index: int, reset := false) -> void:
	pivot.rotation = Vector3(0, VIEWS[index], 0)
	if reset:
		camera.size = HEIGHT
	refresh()


func replace_head(head: MeshInstance3D) -> void:
	if subject:
		subject.free()
	subject = head
	original = head.mesh
	lines = null
	subject.position.y = -CENTER_Y
	pivot.add_child(subject)
	set_mode(mode)


func set_mode(index: int) -> void:
	mode = index
	if not subject:
		return
	# Inspect the mechanism inside a dome without covering it in opaque clay.
	var inspected := original
	if index != 0:
		var canopy := original.surface_find_by_name("Canopy")
		if canopy >= 0:
			inspected = original.duplicate()
			inspected.surface_remove(canopy)
	if index == 2 and not lines:
		lines = _wire_mesh(inspected)
	subject.mesh = lines if index == 2 else inspected
	subject.material_override = clay if index == 1 else null
	refresh()


func _wire_mesh(inspected: ArrayMesh) -> ArrayMesh:
	# Nonindexed triangles give every vertex a unique barycentric corner.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if subject is BTFaces.Articulated:
		var points := PackedVector3Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in inspected.get_surface_count():
			var surface := inspected.surface_get_arrays(i)
			var source_points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var source_bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
			var source_weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
			for index in surface[Mesh.ARRAY_INDEX]:
				points.append(source_points[index])
				for slot in range(index * 4, index * 4 + 4):
					bones.append(source_bones[slot])
					weights.append(source_weights[slot])
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	else:
		arrays[Mesh.ARRAY_VERTEX] = inspected.get_faces()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var wire := ShaderMaterial.new()
	wire.shader = Wire
	mesh.surface_set_material(0, wire)
	return mesh


func add_portrait(head: MeshInstance3D, index: int) -> void:
	head.position = Vector3((2 - index % 5) * CELL * GALLERY_RATIO, (2 - floori(index / 5.0)) * CELL + 0.066, 0)
	head.rotation.y = VIEWS[1]
	pivot.add_child(head)
	refresh()
