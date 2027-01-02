extends MeshInstance3D
## A head with optional, independently visible attachment meshes.

## Independent portrait motion can move mounted equipment between body poses.
signal fittings_changed

const Flow := preload("internal/hair_motion.gd")
var _flow: Flow
var _air := {}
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
	"smile": {"smile": .79, "cheek_lift": .64, "brow_lift": -.06},
	"suspicion": {"brow_lift": -.35, "brow_pinch": .52, "lip_press": .5, "gaze_x": .46,
			"blink_left": .22, "blink_right": .09, "smile": -.18},
	"anger": {"brow_lift": -.82, "brow_pinch": .93, "smile": -.53, "lip_press": .86},
	"concern": {"brow_lift": .72, "brow_pinch": .7, "smile": -.62, "jaw_open": .11},
	"amusement": {"brow_lift": .05, "cheek_lift": .9, "smile": .97, "jaw_open": .42},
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
var _back := Transform3D.IDENTITY
var _depth := 0.
var _collar := Transform3D.IDENTITY
var _radii := Vector2.ZERO

## Base sRGB pigment before local skin shading and lighting.
var skin_color: Color:
	get: return _skin.get_shader_parameter("pigment")


const THRESHOLDS := [240., 72., 32.]
var detail_level: int:
	get: return _level
var _level := -1
var _history := false
var _camera: Camera3D
var _height: float
var _build: Callable
var _shared := false
var _levels := {}
var _fit: Dictionary
var _worn := {}
var _dressed := {}
const Headwear := preload("internal/headwear.gd")
var _markers := {}
var _turn := Transform3D.IDENTITY


## Neutral anatomical fit, unaffected by detail, pose, clothing or temporary grooming.
func get_head_fit() -> Dictionary:
	return _fit.duplicate(true)


## Neutral guide snapshots. A diagnostic cap can show compression and rear routing.
func get_hair_guides() -> Array:
	return _worn.locks.duplicate(true) if _worn else _levels[_level].groom.locks.duplicate(true)


func headwear_block(id: String, options := {}) -> Dictionary:
	return Headwear.block(_fit, id, options)


## Solve candidate stacks in order and prepare the first compatible scalp.
## The worker reads neutral anatomy only. Mesh upload happens in advance().
class Fitting extends RefCounted:
	var _worker := Thread.new()
	var _stop := Semaphore.new()
	var _publish: Callable

	static func _bake(entry: Dictionary, person: Seedpath.Seed, level: int,
			options: Array, worn: Dictionary, stop: Semaphore) -> Dictionary:
		var checks := []
		for option: Dictionary in options:
			if stop.try_wait():
				return {}
			worn = Headwear.solve(entry.fit, entry.groom, option.items, option.get("restyle", false))
			checks.append({"items": option.items, "restyle": option.get("restyle", false), "result": worn})
			if worn.decision != "incompatible":
				break
		var result := {"checks": checks, "level": level}
		if worn.has("floor_y") and not stop.try_wait():
			result.hair = entry.scalp.geometry(entry.points, person, entry.groom.traits,
					level, entry.groom, worn, stop)
		return result

	func advance() -> bool:
		if not _worker:
			return true
		if _worker.is_alive():
			return false
		var result: Dictionary = _worker.wait_to_finish()
		_worker = null
		if _publish.is_valid() and result:
			_publish.call(result)
		_publish = Callable()
		return true

	func request_cancel() -> void:
		if _worker and not _publish.is_null():
			_publish = Callable()
			_stop.post()

	func cancel() -> void:
		if _worker:
			request_cancel()
			_worker.wait_to_finish()
			_worker = null

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and _worker:
			_stop.post()
			_worker.wait_to_finish()


var _prepared := {}
var _pending_fit: WeakRef


## Supply an ordered list of {items: Array, restyle: bool} choices. As for
## set_detail(), prepare the bare level first to avoid a synchronous miss.
func prepare_headwear(options: Array, level := -1) -> Fitting:
	if options.is_empty():
		return null
	for option in options:
		if option is not Dictionary or option.get("items") is not Array or option.get("restyle", false) is not bool:
			return null
	return _start_fitting(options, _level if level == -1 else level)


func prepare_worn_level(level: int) -> Fitting:
	if not _worn or _dressed.has(level):
		return null
	return _start_fitting([], level)


func _start_fitting(options: Array, level: int) -> Fitting:
	if level < 0 or level > THRESHOLDS.size():
		return null
	if not _levels.has(level):
		_levels[level] = _build.call(level)
	var job := Fitting.new()
	var handle := weakref(job)
	job._publish = _receive_fit.bind(handle)
	var task := Fitting._bake.bind(_levels[level], _person, level,
			options.duplicate(true), _worn, job._stop)
	if job._worker.start(task, Thread.PRIORITY_LOW) != OK:
		job._worker = null
		return null
	_pending_fit = handle
	return job


func _receive_fit(result: Dictionary, handle: WeakRef) -> void:
	if handle != _pending_fit:
		return
	_pending_fit = null
	if result.has("hair"):
		result.scalp = result.hair.mesh(result.level) if result.hair else null
		result.erase("hair")
	if result.checks.is_empty():
		_dressed[result.level] = _layers_for(result.level, result)
	else:
		_prepared = result


func _check_fit(items: Array, restyle: bool) -> Dictionary:
	for check in _prepared.get("checks", []):
		if check.restyle == restyle and check.items == items:
			return check.result
	return {}


func inspect_headwear(items: Array, restyle := false) -> Dictionary:
	var ready := _check_fit(items, restyle)
	return ready.duplicate(true) if ready else Headwear.solve(_fit, _levels[_level].groom, items, restyle)


func get_headwear() -> Dictionary:
	return _worn.duplicate(true)


## Commit the arrangement only after the entire stack fits. An empty array
## restores the original cache entry, including its exact mesh objects.
func fit_headwear(items: Array, restyle := false) -> Dictionary:
	var ready := _check_fit(items, restyle)
	var result := ready.duplicate(true) if ready else Headwear.solve(_fit, _levels[_level].groom, items, restyle)
	if result.decision == "incompatible":
		return result
	_pending_fit = null
	_worn = result.duplicate(true) if items else {}
	_flow = null
	_dressed.clear()
	if ready and items:
		_dressed[_prepared.level] = _layers_for(_prepared.level, _prepared)
	_prepared = {}
	_show_level(_level, true)
	return result


func _layers_for(level: int, prepared := {}) -> Dictionary:
	var entry: Dictionary = _levels[level]
	var layers: Dictionary = entry.layers.duplicate()
	if _worn.conceal_beard:
		layers.erase("beard")
	if _worn.has("floor_y"):
		var scalp: ArrayMesh = prepared.scalp if prepared.has("scalp") else entry.scalp.build(
				entry.points, _person, entry.groom.traits, level, entry.groom, _worn)
		if scalp:
			layers.scalp = scalp
		else:
			layers.erase("scalp")
	return layers


func _garment_layers(entry: Dictionary) -> Dictionary:
	if not _worn:
		return entry.layers
	if not _dressed.has(_level):
		_dressed[_level] = _layers_for(_level)
	return _dressed[_level]


## Geometry submitted by this portrait's visible scalp at the current level.
func hair_cost() -> Dictionary:
	var layer := _layers.get("scalp") as MeshInstance3D
	if not layer or not layer.visible or not layer.mesh:
		return {"triangles": 0, "strands": 0}
	return {"triangles": layer.mesh.surface_get_array_index_len(0) / 3,
			"strands": layer.mesh.get_meta("strands")}


func inspect_cap(gap := .012, rear := .022) -> Dictionary:
	return preload("internal/cap_fit.gd").solve(_fit, _levels[_level].groom, gap, rear)


## Current ellipsoid frames, in the same local space as the live attachment markers.
func get_head_colliders() -> Dictionary:
	var shapes: Dictionary = _fit.colliders.duplicate(true)
	for part in shapes.values():
		part.center = _turn * part.center
		part.basis = _turn.basis
	return shapes


func _install_fittings(profile: Dictionary) -> void:
	_fit = profile
	for key in _fit.anchors:
		var marker := Marker3D.new()
		marker.name = key
		marker.transform = _fit.anchors[key]
		if key == "HatAnchor":
			marker.set_meta("hat_size", _fit.band.inner_radii)
			marker.set_meta("crown_height", _fit.crown.height)
		_markers[key] = marker
		add_child(marker)


func _turn_fittings(frame: Transform3D) -> void:
	if frame == _turn:
		return
	_turn = frame
	for key in _markers:
		_markers[key].transform = frame * _fit.anchors[key]
	if _air:
		_apply_air()
	fittings_changed.emit()


## Input vectors and sphere centers are in portrait coordinates, in meters.
## The supplied sample is complete, so a seek never needs the previous draw.
func sample_hair_motion(sample: Dictionary) -> bool:
	if not Flow.valid(sample):
		return false
	_air = sample.duplicate(true)
	_apply_air()
	return true


## Maps diagnostic guides from the neutral scalp into the posed portrait.
func scalp_frame() -> Transform3D:
	return _turn


func get_air_sample() -> Dictionary:
	return _air.duplicate(true)


func get_hair_motion() -> Array:
	return _flow.guides.values().duplicate(true) if _flow and _air else []


func _apply_air():
	var layer := _layers.get("scalp") as MeshInstance3D
	if not layer or not layer.mesh:
		return
	var shader := layer.get_active_material(0) as ShaderMaterial
	if not shader:
		return
	if not _air:
		shader.set_shader_parameter("loose", false)
		return
	if not _flow:
		var groom = _levels[_level].groom
		_flow = Flow.new(_worn.locks if _worn else groom.locks, groom.style,
				_worn.has("floor_y"), groom.traits.curl, groom.mass)
	shader.set_shader_parameter("loose", not _flow.guides.is_empty())
	if _flow.guides:
		_flow.sample(_air, _turn, _worn.has("floor_y"), _level == 3, _back, _depth)
		shader.set_shader_parameter("pack_depth", _air.get("extra_depth", 0.))
		shader.set_shader_parameter("bend", _flow.offsets)
		layer.extra_cull_margin = maxf(.55, layer.extra_cull_margin)


## Optional body contact. Express the chest in portrait space with +Z toward the back.
func fit_back(chest: Transform3D, depth: float) -> bool:
	if not is_finite(depth) or depth <= 0. or not chest.is_finite():
		return false
	if chest.basis.determinant() <= 0. or not chest.basis.is_equal_approx(chest.basis.orthonormalized()):
		return false
	_back = chest
	_depth = depth
	_apply_back()
	return true


func clear_back() -> void:
	_depth = 0.
	_apply_back()


func _apply_back() -> void:
	var layer := _layers.get("scalp") as MeshInstance3D
	if not layer or not layer.mesh:
		return
	var shader := layer.get_active_material(0) as ShaderMaterial
	if shader:
		shader.set_shader_parameter("back_depth", _depth)
		shader.set_shader_parameter("chest", _back)
	# Bound the shader turn separately from neutral head height.
	var reach := layer.mesh.get_aabb().get_longest_axis_size()
	layer.extra_cull_margin = .24 * reach + (.22 if _depth > 0. else 0.)


## Attach the lower neck to an ellipse in the portrait's coordinates (meters).
func fit_neck(collar: Transform3D, radii: Vector2) -> bool:
	if not radii.is_finite() or radii.x <= 0. or radii.y <= 0.:
		return false
	if not collar.is_finite() or collar.basis.determinant() <= 0.:
		return false
	if not collar.basis.is_equal_approx(collar.basis.orthonormalized()):
		return false
	_collar = collar
	_radii = radii
	_apply_collar()
	return true


func clear_collar() -> void:
	_radii = Vector2.ZERO
	_apply_collar()


func _apply_collar() -> void:
	_skin.set_shader_parameter("collar_radii", _radii)
	if _radii != Vector2.ZERO:
		_skin.set_shader_parameter("collar", _collar)


func _init(entry: Dictionary, person: Seedpath.Seed, level: int, build: Callable, shared: bool) -> void:
	_person = person
	_build = build
	_shared = shared
	# Crown and chin in the neutral mesh. Hair, pose and the neck are excluded.
	_height = entry.points[10527].y - entry.points[965].y
	set_process(false)
	visibility_changed.connect(_update_processing)
	for key in CHANNELS:
		_pose[key] = 0.0
	_install_fittings(entry.fit)
	_levels[level] = entry
	_show_level(level)


static func level_for_pixels(pixels: float) -> int:
	if not is_finite(pixels) or pixels < 0:
		return -1
	for i in THRESHOLDS.size():
		if pixels >= THRESHOLDS[i]:
			return i
	return THRESHOLDS.size()


func projected_height(camera: Camera3D) -> float:
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not is_inside_tree():
		return 0.0
	if camera.is_position_behind(global_position):
		return 0.0
	var half := camera.global_basis.y.normalized() * (_height * global_basis.y.length() * .5)
	return camera.unproject_position(global_position + half).distance_to(
			camera.unproject_position(global_position - half))


func set_detail(level: int) -> bool:
	if level < 0 or level > THRESHOLDS.size():
		return false
	set_auto_detail(null)
	_show_level(level)
	return true


func select_detail(pixels: float) -> int:
	if not is_finite(pixels) or pixels < 0:
		return -1
	_camera = null
	_update_processing()
	_select(pixels)
	return _level


func set_auto_detail(camera: Camera3D) -> void:
	_camera = camera
	_history = false
	_update_processing()
	if is_visible_in_tree() and is_instance_valid(_camera) and _camera.is_inside_tree():
		_select(projected_height(_camera))


func _select(pixels: float) -> void:
	var next := level_for_pixels(pixels)
	if _history:
		next = _level
		while next > 0 and pixels >= THRESHOLDS[next - 1] * 1.1:
			next -= 1
		while next < THRESHOLDS.size() and pixels < THRESHOLDS[next] * .9:
			next += 1
	_history = true
	_show_level(next)


## Prepare during loading. All four results stay with this node until disposal.
func prewarm_levels() -> void:
	for level in THRESHOLDS.size() + 1:
		if not _levels.has(level):
			_levels[level] = _build.call(level)


func _install(part: MeshInstance3D, shape: ArrayMesh) -> void:
	part.mesh = shape
	if _shared:
		for i in shape.get_surface_count():
			part.set_surface_override_material(i, shape.surface_get_material(i).duplicate())


func _show_level(level: int, refresh := false) -> void:
	if level == _level and not refresh:
		return
	if not _levels.has(level):
		_levels[level] = _build.call(level)
	# Reset uniforms on the outgoing level before retaining it for reuse.
	if _motion:
		_motion.reset()
	_level = level
	var entry: Dictionary = _levels[level]
	_install(self, entry.mesh)
	_skin = get_surface_override_material(0) if _shared else mesh.surface_get_material(0)
	_apply_collar()
	var layers := _garment_layers(entry)
	for key in _layers:
		if not layers.has(key):
			_layers[key].visible = false
			if _shared and _layers[key].mesh:
				for i in _layers[key].get_surface_override_material_count():
					_layers[key].set_surface_override_material(i, null)
			_layers[key].mesh = null
	for key in layers:
		if not _layers.has(key):
			var node := MeshInstance3D.new()
			node.name = key
			add_child(node)
			_layers[key] = node
		_install(_layers[key], layers[key])
		set_layer(key, _enabled.get(key, true))
	_apply_back()
	_motion = null
	_evaluate()
	_apply_air()


## Restore each layer's own setting after inspecting the bare head.
func set_grooming(enabled: bool) -> void:
	_grooming = enabled
	for key in _layers:
		set_layer(key, _enabled[key])


func set_layer(layer: String, enabled: bool) -> void:
	if layer not in ["brows", "lashes", "scalp", "beard"]:
		return
	_enabled[layer] = enabled
	if not _layers.has(layer) or not _layers[layer].mesh:
		return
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
		_turn_fittings(Transform3D.IDENTITY)
		if _motion:
			_motion.reset()
		return
	if not _motion:
		_motion = Motion.new(self, _levels[_level].centers)
	_turn_fittings(_motion.apply(_pose, _schedule.rotation if _idle else Vector3.ZERO,
			_schedule.rise if _idle else 0.0))


func _update_processing() -> void:
	set_process((_playing or is_instance_valid(_camera)) and is_visible_in_tree())


func _enter_tree() -> void:
	_update_processing()


# Godot enables an overridden _process when a node first becomes ready.
func _ready() -> void:
	_update_processing()


func _process(delta: float) -> void:
	if is_instance_valid(_camera):
		if _camera.is_inside_tree():
			_select(projected_height(_camera))
	elif not _playing:
		set_process(false)
	if _playing:
		sample_at(_elapsed + delta)


func _notification(what: int) -> void:
	# Detach private overrides before Godot destroys the shared mesh users.
	if what == NOTIFICATION_PREDELETE and _shared:
		for part in [self] + _layers.values():
			if is_instance_valid(part) and part.mesh:
				for i in part.get_surface_override_material_count():
					part.set_surface_override_material(i, null)
