extends SceneTree
## Capture the public generator at native resolution using the workshop lights.
const Studio := preload("res://examples/face_workshop/studio.gd")
const LARGE := Vector2i(800, 870)
const VIEWS := {
	"large": [LARGE, 1, 0], "directory": [Vector2i(160, 174), 1, 0],
	"call": [Vector2i(80, 87), 1, 0], "front": [LARGE, 0, 1],
	"clay": [LARGE, 1, 1], "profile": [LARGE, 2, 1]
}
var stage: Studio
var out: String
var generator := BTFaces.new()
var index: int
var poses := {}
var detail := {}

func _initialize() -> void:
	run.call_deferred()

func shot(view: String, size: Vector2i, mirror := false) -> void:
	stage.viewport.size = size
	stage.refresh()
	await RenderingServer.frame_post_draw
	var image := stage.viewport.get_texture().get_image()
	if mirror:
		image.flip_x()
	var folder := out.path_join(view)
	DirAccess.make_dir_recursive_absolute(folder)
	if image.get_size() != size or image.save_png(folder.path_join("port-%02d.png" % index)) != OK:
		push_error("Failed to capture ", view, " ", index)
		quit(1)

# Diagnostic only. Magnify the displacement from the zero-strength head
# and map its original magnitude from cool to warm at a fixed 1 mm scale.
func displacement(person: Seedpath.Seed, controls: BTFaces.Controls, factor: float) -> void:
	var edited := generator.generate_vertices(person, controls)
	controls.set("asymmetry", 0.0)
	var base := generator.generate_vertices(person, controls)
	var colors := PackedColorArray()
	var surface = generator._surfaces.surfaces[0]
	for i in surface.source:
		var offset := edited[i] - base[i]
		colors.append(Color("163359").lerp(Color("ff9d38"), minf(1, offset.length() * 1000)))
		base[i] += offset * factor
	var arrays: Array = surface.arrays(base)
	arrays[Mesh.ARRAY_CUSTOM0] = null
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, mat)
	stage.subject.mesh = mesh


# Show the signed movement along the zero-strength outward normal. Use an
# unlit ramp so a shadow cannot change the apparent sign of the measurement.
func contour_map(before: Mesh, after: Mesh, limit_mm: float) -> ArrayMesh:
	var arrays := before.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var edited: PackedVector3Array = after.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for i in points.size():
		var mm := (edited[i] - points[i]).dot(normals[i]) * 1000.0
		var end := Color("0c5299") if mm < 0 else Color("db4a13")
		colors.append(Color("edece6").lerp(end, minf(1, absf(mm) / limit_mm)))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.surface_set_material(0, mat)
	return mesh


# The same harness must also run against the unmodified baseline add-on.
func portrait(person: Seedpath.Seed, controls: BTFaces.Controls = null) -> MeshInstance3D:
	if generator.has_method("generate_portrait"):
		return generator.call("generate_portrait", person, controls)
	return generator.generate(person, controls)


func present(mode: int, hidden: Array = []) -> void:
	stage.set_mode(mode)
	if stage.subject.has_method("set_grooming"):
		stage.subject.call("set_grooming", mode == 0)
		for layer in ["brows", "lashes", "scalp", "beard"]:
			stage.subject.call("set_layer", layer, not hidden.has(layer))


# Keep all motion on the same live subject, including the final neutral reset.
func pose(view: String, settings: Dictionary) -> bool:
	var head := stage.subject
	if not head.has_method("set_pose"):
		return false
	if settings.get("reset", false):
		head.call("reset_pose")
	else:
		if not head.call("set_pose", settings.expression, settings.get("channels", {})):
			return false
		if settings.has("seconds") and not head.call("sample_at", settings.seconds):
			return false
	var id := "port/%02d" % index
	if not poses.has(id):
		poses[id] = {}
	poses[id][view] = head.call("get_pose")
	return true


# Keep one prewarmed portrait throughout the zoom. Studio.set_mode restores
# the original mesh, so only change the clay override and layer visibility.
func choose_detail(view: String, settings: Dictionary) -> bool:
	var head := stage.subject
	if not head.has_method("select_detail"):
		return false
	if view == "auto-large":
		head.call("prewarm_levels")
	head.material_override = null
	stage.viewport.size = Vector2i(settings.size[0], settings.size[1])
	var moving := settings.has("target_pixels")
	if moving:
		var pixels: float = head.call("projected_height", stage.camera)
		stage.camera.size *= pixels / settings.target_pixels
		if not pose(view, settings):
			return false
	if settings.detail is String:
		if not moving:
			head.call("set_detail", 0)
		head.call("select_detail", head.call("projected_height", stage.camera))
	elif not head.call("set_detail", int(settings.detail)):
		return false
	var clay: bool = settings.get("mode", 0) == 1
	head.material_override = stage.clay if clay else null
	head.call("set_grooming", not clay)
	return true


func record_detail(view: String, requested: Variant) -> void:
	var head := stage.subject
	var materials := {}
	var surfaces := 0
	var triangles := [0, 0]
	var parts: Array[Node] = head.get_children()
	parts.append(head)
	for part in parts:
		if not part is MeshInstance3D or not part.is_visible_in_tree():
			continue
		var mesh: ArrayMesh = part.mesh
		for i in mesh.get_surface_count():
			var count: int = mesh.surface_get_array_index_len(i)
			if count <= 0:
				count = mesh.surface_get_array_len(i)
			triangles[int(part != head)] += count / 3
			materials[part.get_active_material(i)] = true
			surfaces += 1
	var id := "port/%02d" % index
	if not detail.has(id):
		detail[id] = {}
	detail[id][view] = {
		"requested": requested, "level": head.get("detail_level"),
		"height_m": stage.camera.size, "pixels": head.call("projected_height", stage.camera),
		"head_triangles": triangles[0], "hair_triangles": triangles[1],
		"materials": materials.size(), "surfaces": surfaces,
		"draws": stage.viewport.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
	}


func inspect(person: Seedpath.Seed, views: Dictionary) -> void:
	var previous: Variant = {}
	var zero: ArrayMesh
	var signed_map: ArrayMesh
	for view in views:
		var settings: Dictionary = views[view]
		# JSON numbers, including these cast indices, arrive as floats.
		if settings.has("ids") and float(index) not in settings.ids:
			continue
		var controls := BTFaces.Controls.new()
		for key in settings.edits:
			controls.set(key, settings.edits[key])
		if settings.has("detail"):
			if view == "auto-large":
				if previous != {}:
					stage.replace_head(portrait(person))
				present(0)
		elif view.begins_with("contour-"):
			if zero == null:
				controls.set("contour_strength", 0.0)
				zero = generator.generate_mesh(person, controls)
			if previous != {}:
				stage.replace_head(portrait(person))
				previous = {}
			present(0, settings.hidden)
			if settings.has("signed_mm"):
				if signed_map == null:
					signed_map = contour_map(zero, stage.original, settings.signed_mm)
				stage.subject.mesh = signed_map
			else:
				stage.subject.mesh = zero if settings.edits.has("contour_strength") else stage.original
		else:
			if previous != settings.edits or settings.has("magnification"):
				stage.replace_head(portrait(person, controls))
			previous = settings.edits
			present(int(settings.get("mode", 0)), settings.get("hidden", []))
			if settings.has("expression") and not pose(view, settings):
				push_error("Unable to apply pose for ", view, " on this checkout")
				quit(1)
				return
			if settings.has("magnification"):
				displacement(person, controls, settings.magnification)
		stage.camera.size = settings.height_m
		stage.pivot.rotation = Vector3(settings.get("pitch", 0), settings.yaw, 0)
		stage.pivot.position = Vector3(settings.get("shift_x", 0), Studio.CENTER_Y + settings.shift_y, 0)
		stage.key_light.light_color = Color(settings.get("key_color", "ffebd6"))
		stage.key_light.light_energy = settings.get("energy", 1.28)
		stage.camera.environment.ambient_light_energy = settings.get("ambient", .38)
		stage.light_angle(settings.key_degrees)
		if settings.has("detail") and not choose_detail(view, settings):
			push_error("Unable to select detail for ", view, " on this checkout")
			quit(1)
			return
		await shot(view, Vector2i(settings.size[0], settings.size[1]), settings.get("mirror", false))
		if settings.has("detail"):
			record_detail(view, settings.detail)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var diagnostics: Dictionary = JSON.parse_string(args[1]) if args.size() > 1 else {}
	stage = Studio.new()
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	print("Construction ", "generate_portrait" if generator.has_method("generate_portrait") else "generate")
	var people := Seedpath.create(2857927792).child("person")
	for i in 25:
		index = i
		var person := people.child("port/%02d" % i)
		stage.key_light.light_color = Color("ffebd6")
		stage.key_light.light_energy = 1.28
		stage.camera.environment.ambient_light_energy = .38
		stage.light_angle(32)
		stage.replace_head(portrait(person))
		for view in VIEWS:
			var settings: Array = VIEWS[view]
			stage.orient(settings[1], true)
			stage.camera.size = .48
			# Fixed offsets keep the longest neck and the back of the head in frame.
			stage.pivot.position = Vector3([0.0, .029, .062][settings[1]], Studio.CENTER_Y + .038, 0)
			present(settings[2])
			await shot(view, settings[0])
			if diagnostics.has("auto-large"):
				if not stage.subject.has_method("projected_height"):
					push_error("This checkout does not support detail controls")
					quit(1)
					return
				record_detail(view, 0)
		if stage.subject.has_method("sample_at") and stage.subject.get("elapsed") != 0.0:
			push_error("Portrait started moving during the neutral comparison")
			quit(1)
			return
		await inspect(person, diagnostics)
		print("Captured port/%02d" % i)
	for report in [["poses.json", poses], ["detail.json", detail]]:
		if report[1]:
			var file := FileAccess.open(out.path_join(report[0]), FileAccess.WRITE)
			file.store_line(JSON.stringify(report[1], "", true, true))
	stage.queue_free()
	await process_frame
	quit()
