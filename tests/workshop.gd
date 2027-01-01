extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _check_example(workshop: Control) -> void:
	# Run the exact code copied into a consumer's node.
	var example := GDScript.new()
	example.source_code = "extends Node\nfunc build():\n" + workshop.code.text.indent("\t")
	var result := example.reload()
	assert(result == OK)
	var sample := Node.new()
	sample.set_script(example)
	# Automatic examples choose the active camera in their own viewport.
	workshop.studio.viewport.add_child(sample)
	sample.call("build")
	var portrait := sample.get_child(0) as MeshInstance3D
	assert(portrait.mesh.get_faces() == workshop.studio.original.get_faces())
	if portrait is BTFaces.Articulated:
		var source: BTFaces.Articulated = workshop.studio.subject
		assert(portrait.playing == source.playing)
		assert(is_equal_approx(portrait.time_seconds, source.time_seconds))
		assert(is_equal_approx(portrait.jaw_open, source.jaw_open))
	if not portrait is BTFaces.Portrait:
		sample.free()
		return
	assert(portrait.detail_level == workshop.studio.subject.detail_level)
	assert(portrait.playing == workshop.studio.subject.playing)
	assert(is_equal_approx(portrait.elapsed, workshop.studio.subject.elapsed))
	var expected: Dictionary = workshop.studio.subject.get_pose()
	var sample_pose: Dictionary = portrait.get_pose()
	for key in expected:
		assert(is_equal_approx(sample_pose[key], expected[key]))
	for layer in workshop.layers:
		var copy := portrait.get_node_or_null(layer) as MeshInstance3D
		var source := workshop.studio.subject.get_node_or_null(layer) as MeshInstance3D
		if source and not source.mesh:
			assert(not source.visible)
			source = null
		assert((copy == null) == (source == null))
		if copy:
			assert(copy.visible == source.visible)
			assert(copy.mesh.get_faces() == source.mesh.get_faces())
	sample.free()


func _check_detail(workshop: Control) -> void:
	var studio = workshop.studio
	var head = studio.subject
	assert(workshop.detail.selected == 0 and head.detail_level == 0)
	var full: ArrayMesh = studio.original
	workshop.pose.sliders.blink_left.value = .75
	for level in [1, 2, 3]:
		workshop.detail.item_selected.emit(level)
		assert(head.detail_level == level and studio.original == head.mesh)
		assert(workshop.status.text.contains("Scalp   ·   %d triangles" % head.hair_cost().triangles))
		assert(head.get_pose().blink_left == .75)
		assert(workshop.code.text.contains("generate_portrait(person, controls, %d)" % level))
		_check_example(workshop)
	workshop._mode(2)
	assert(workshop.detail.disabled and studio.original == full and head.mesh == studio.lines)
	workshop._mode(0)
	assert(not workshop.detail.disabled and head.detail_level == 3 and head.get_pose().blink_left == .75)
	workshop.detail.item_selected.emit(workshop.AUTOMATIC)
	var scale: float = studio.camera.size * head.projected_height(studio.camera)
	assert(scale > 0.0)
	for pixels in [300, 150, 60, 28, 310]:
		studio.camera.size = scale / pixels
		await process_frame
		await process_frame
		assert(head.detail_level == BTFaces.Portrait.level_for_pixels(pixels))
		assert(studio.original == head.mesh and head.get_pose().blink_left == .75)
		assert(workshop.detail_info.text.begins_with(workshop.DETAIL[head.detail_level]))
	assert(workshop.code.text.contains("set_auto_detail("))
	_check_example(workshop)
	workshop._toggle_gallery()
	assert(not head.is_processing() and workshop.detail.disabled)
	workshop._toggle_gallery()
	assert(head.is_processing() and not workshop.detail.disabled)
	workshop.detail.item_selected.emit(0)
	assert(not head.is_processing() and studio.original == full)
	workshop._reset()
	workshop.pose.reset()


func _check_contours(workshop: Control) -> void:
	workshop.tabs[1].pressed.emit()
	assert(workshop.pages[1].visible and not workshop.pages[0].visible)
	var strength: int = workshop.keys.find("contour_strength")
	var cheek: int = workshop.keys.find("cheek_fullness")
	assert(workshop.slider_list[strength].value == 1.0)
	var generated: Dictionary = workshop.faces.get_traits(workshop.person)
	for key in workshop.CONTOURS:
		var i: int = workshop.keys.find(key)
		assert(absf(workshop.readouts[i].text.to_float() - generated[key]) <= 0.0051)
	workshop.slider_list[cheek].value = -0.8
	workshop.slider_list[strength].value = 0.5
	workshop._render()
	assert(workshop.readouts[cheek].text == "-0.80")
	assert(workshop.slider_list[cheek].tooltip_text.contains("-0.40"))
	assert(workshop.code.text.contains("controls.contour_strength = 0.50"))
	_check_example(workshop)
	workshop.slider_list[strength].value = 0.0
	workshop._render()
	assert(workshop.code.text.contains("controls.contour_strength = 0.00"))
	assert(workshop.code.text.contains("controls.cheek_fullness = -0.80"))
	workshop.readouts[strength].pressed.emit()
	assert(workshop.edits.contour_strength == null and workshop.readouts[cheek].text == "-0.80")
	workshop._clear()
	assert(workshop.edits.cheek_fullness == null)


func _check_grooming(workshop: Control) -> void:
	workshop.tabs[2].pressed.emit()
	assert(workshop.pages[2].visible and not workshop.pages[1].visible)
	workshop.styles.hair_style.item_selected.emit(BTFaces.STYLES.hair_style.find("swept") + 1)
	workshop.styles.beard_style.item_selected.emit(BTFaces.STYLES.beard_style.find("full") + 1)
	workshop.slider_list[workshop.keys.find("thinning")].value = 0.1
	workshop._render()
	assert(workshop.code.text.contains('controls.hair_style = "swept"'))
	assert(workshop.code.text.contains('controls.beard_style = "full"'))
	workshop.layers.scalp.button_pressed = false
	var portrait: MeshInstance3D = workshop.studio.subject
	assert(not portrait.get_node("scalp").visible and portrait.get_node("beard").visible)
	workshop.uncovered.button_pressed = true
	assert(not portrait.get_node("beard").visible and workshop.layers.beard.disabled)
	_check_example(workshop)
	workshop.uncovered.button_pressed = false
	assert(not portrait.get_node("scalp").visible and portrait.get_node("beard").visible)
	workshop._mode(1)
	assert(not portrait.get_node("beard").visible and workshop.uncovered.disabled)
	workshop._mode(0)
	assert(not portrait.get_node("scalp").visible and portrait.get_node("beard").visible)
	for key in BTFaces.STYLES:
		workshop.styles[key].item_selected.emit(1)
	workshop._render()
	assert(not workshop.studio.subject.has_node("scalp"))
	assert(not workshop.studio.subject.has_node("beard"))
	_check_example(workshop)
	workshop.styles.hair_style.item_selected.emit(0)
	workshop._render()
	assert(workshop.edits.hair_style == null and workshop.edits.beard_style == "clean")
	assert(workshop.styles.hair_style.selected == 0)
	workshop._clear()
	assert(workshop.styles.beard_style.selected == 0 and workshop.edits.beard_style == null)
	assert(workshop.layers.scalp.button_pressed and not workshop.uncovered.button_pressed)
	var previous_head = workshop.studio.subject
	workshop.edits.hair_length = .08
	workshop._filter(4)
	assert(not workshop._can_compare())
	assert(workshop.studio.subject == previous_head and workshop.hair_status.text.contains("hair_length"))
	workshop.edits.hair_length = 1.2
	workshop.edits.thinning = 0.
	workshop._filter(4)
	workshop._render()
	assert(workshop.edits.hair_style == "high_tail")
	workshop.breeze.select(4)
	workshop.breeze.item_selected.emit(4)
	workshop.gusts.button_pressed = true
	assert(workshop.studio.subject.get_air_sample().wind.x < 0.)
	assert("sample_hair_motion" in workshop.code.text)
	_check_example(workshop)
	workshop.breeze.select(0)
	workshop.breeze.item_selected.emit(0)
	workshop.keep_cut.button_pressed = true
	workshop._regenerate()
	assert(workshop.edits.hair_style == "high_tail" and workshop.edits.hair_length == 1.2)
	workshop.outline.button_pressed = true
	var full: AABB = workshop.studio.subject.transform * workshop.HairPair.bounds(workshop.studio.subject)
	assert(full.end.y < workshop.studio.camera.size * .5 and full.position.y > -workshop.studio.camera.size * .5)
	workshop.cap.button_pressed = true
	assert(workshop.studio.subject.has_node("HatAnchor/Example"))
	workshop.prop.item_selected.emit(1)
	var garment := workshop.studio.subject.get_node("HatAnchor/TestProp") as Node3D
	assert("fit_headwear" in workshop.code.text)
	workshop.prop.item_selected.emit(2)
	assert("Incompatible" in workshop.fit_message.text)
	assert(garment == workshop.studio.subject.get_node("HatAnchor/TestProp"))
	workshop.restyle.button_pressed = true
	workshop.prop.item_selected.emit(2)
	assert(workshop.studio.subject.get_headwear().adjustment == "lower_tie")
	workshop.prop.item_selected.emit(0)
	assert(workshop.studio.subject.get_headwear().is_empty())
	workshop.keep_person.button_pressed = true
	workshop.keep_cut.button_pressed = false
	var stable = workshop.person.hex
	workshop._regenerate()
	assert(workshop.person.hex == stable and workshop.edits.hair_style != "high_tail")
	workshop._compare_hair()
	var pair = workshop.get_child(-1)
	assert(pair.stages.size() == 2 and pair.stages[0].camera.size == pair.stages[1].camera.size)
	pair.free()
	workshop._hold("pigment_age")
	workshop._hold("density_age")
	var fixed: float = workshop.edits.pigment_age
	workshop.hair_age.value = 85.
	workshop._render()
	assert(workshop.edits.density_age == fixed and workshop.edits.pigment_age == fixed)
	workshop._compare_hair(true)
	pair = workshop.get_child(-1)
	assert(pair.stages.size() == 2 and "Natural" in pair.title)
	pair.free()
	workshop._hold("")
	assert(workshop.edits.pigment_age == null and workshop.edits.density_age == null)
	workshop._seed_hair()
	assert(workshop.edits.hair_length == null and workshop.edits.hair_style == null)
	workshop._select(2857927792, "demo")
	workshop.tabs[0].pressed.emit()
	assert(workshop.pages[0].visible)


func _check_pose(workshop: Control) -> void:
	var pose = workshop.pose
	workshop.tabs[3].pressed.emit()
	assert(workshop.pages[3].visible)
	var head = workshop.studio.subject
	var identity: String = workshop.person.hex
	var neutral: Dictionary = head.get_pose()
	assert(not head.playing and not pose.is_processing())
	await process_frame
	assert(not head.is_processing() and head.elapsed == 0 and head._motion == null)
	for key in BTFaces.Portrait.CHANNELS:
		assert(pose.sliders.has(key))
	pose.expression.item_selected.emit(BTFaces.Portrait.EXPRESSIONS.find("smile"))
	var smile: float = head.get_pose().smile
	assert(smile > 0.0)
	pose.sliders.smile.value = 0.0
	assert(head.get_pose().smile == 0.0)
	pose.readouts.smile.pressed.emit()
	assert(head.get_pose().smile == smile)
	pose.sliders.gaze_x.value = -0.5
	pose.sliders.blink_left.value = 1.0
	pose.timeline.value = 1.25
	assert(workshop.studio.subject == head and workshop.person.hex == identity)
	assert(not head.playing and head.elapsed == 1.25)
	assert(head.get_pose().blink_left == 1.0 and head.get_pose().gaze_x == -0.5)
	assert(workshop.code.text.contains('portrait.set_pose("smile"'))
	assert(not workshop.code.text.contains("controls.gaze_x"))
	_check_example(workshop)
	pose.playback.pressed.emit()
	assert(head.playing and pose.is_processing())
	head.hide()
	await process_frame
	assert(not head.is_processing() and head.elapsed == 1.25)
	head.show()
	assert(head.is_processing())
	await process_frame
	await process_frame
	pose.playback.pressed.emit()
	var paused: float = head.elapsed
	assert(paused > 1.25 and not head.playing and not pose.is_processing())
	await process_frame
	assert(head.elapsed == paused)
	pose.playback.pressed.emit()
	assert(head.elapsed == paused and head.playing)
	workshop._toggle_gallery()
	assert(not pose.is_processing() and not head.playing and pose.playback.disabled)
	workshop._toggle_gallery()
	assert(head.playing and head.elapsed == paused)
	pose.timeline.value = 2.75
	assert(not head.playing and head.elapsed == 2.75)
	workshop._mode(2)
	assert(head.get_pose() == neutral and pose.expression.disabled)
	workshop._mode(0)
	assert(head.elapsed == 2.75 and head.get_pose().blink_left == 1.0)
	var frozen: Dictionary = head.get_pose()
	workshop._render()
	assert(workshop.studio.subject.get_pose() == frozen)
	pose.reset_button.pressed.emit()
	assert(workshop.studio.subject.get_pose() == neutral)
	assert(not workshop.code.text.contains("set_pose") and not workshop.code.text.contains("sample_at"))
	pose.playback.pressed.emit()
	workshop._move(1)
	assert(not workshop.studio.subject.playing and not pose.is_processing())
	assert(pose.expression.selected == 0 and pose.timeline.value == 0)


func _check_head_types(workshop: Control) -> void:
	var studio = workshop.studio
	var original_id: String = workshop.person.hex
	workshop.slider_list[2].value = 1.25
	workshop._render()
	workshop.pose._play_pause()
	workshop.head_type.item_selected.emit(BTFaces.HeadType.SKULL)
	assert(workshop.person.hex == original_id and not workshop.human_panel.visible)
	assert(workshop.pose.head == null and not workshop.pose.is_processing())
	assert(workshop.code.text.contains("HeadType.SKULL"))
	_check_example(workshop)
	workshop._orient(2)
	assert(is_equal_approx(studio.pivot.rotation.y, -PI / 2))
	workshop.head_type.item_selected.emit(BTFaces.HeadType.HUMAN)
	assert(workshop.human_panel.visible and studio.subject.playing)
	assert(workshop.edits.jaw == 1.25 and workshop.person.hex == original_id)
	workshop._toggle_gallery()
	for kind in [BTFaces.HeadType.SKULL, BTFaces.HeadType.ROBOT]:
		workshop.head_type.item_selected.emit(kind)
		assert(workshop.layout_menu.visible == (kind == BTFaces.HeadType.ROBOT))
		for i in 28:
			await process_frame
		assert(workshop.gallery.pivot.get_child_count() == 25)
		var item: MeshInstance3D = workshop.gallery.pivot.get_child(12)
		var reference: MeshInstance3D = workshop.faces.generate_head(
			Seedpath.create(workshop.WORLD).child("person", "port/12"), kind)
		assert(item.mesh.get_faces() == reference.mesh.get_faces())
		reference.free()
	workshop.robot_layout.item_selected.emit(BTFaces.RobotLayout.keys().find("DOME"))
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	var spacing: float = workshop.gallery_layer.size.y / workshop.gallery.camera.size * workshop.RIGID_HEIGHT
	click.position = workshop.gallery_layer.size * .5 - spacing * Vector2(2 * workshop.Studio.GALLERY_RATIO, 2)
	workshop._pick(click)
	assert(workshop.identity == "port/00" and not workshop.gallery_layer.visible)
	assert(workshop.code.text.contains("RobotLayout.DOME"))
	assert(studio.original.get_faces() == workshop.gallery.pivot.get_child(0).mesh.get_faces())
	_check_example(workshop)
	workshop._mode(1)
	assert(studio.subject.material_override == studio.clay)
	assert(studio.subject.mesh.get_surface_count() + 1 == studio.original.get_surface_count())
	workshop._mode(2)
	assert(studio.subject.mesh == studio.lines)
	workshop._mode(0)
	assert(studio.subject.mesh == studio.original)
	for key in ["HAMMERHEAD", "GYROSCOPE", "PERISCOPE", "RESONATOR", "SENTINEL"]:
		var index := BTFaces.RobotLayout.keys().find(key)
		assert(workshop.robot_layout.get_item_text(index) == key.capitalize())
		workshop.robot_layout.item_selected.emit(index)
		assert(studio.original.resource_name == key.to_pascal_case())
		assert(workshop.code.text.contains("RobotLayout." + key))
	_check_example(workshop)
	workshop.robot_layout.item_selected.emit(0)
	assert(workshop.code.text.contains("HeadType.ROBOT"))
	_check_example(workshop)
	workshop.head_type.item_selected.emit(BTFaces.HeadType.HUMAN)
	assert(workshop.studio.subject is BTFaces.Portrait and workshop.export_button.visible)


func _check_head_motion(workshop: Control) -> void:
	var motion = workshop.motion
	workshop.head_type.item_selected.emit(BTFaces.HeadType.SKULL)
	var skull: BTFaces.Articulated = workshop.studio.subject
	assert(motion.visible and motion.jaw_row.visible and not skull.playing)
	motion.timeline.value = 1.25
	assert(is_equal_approx(skull.time_seconds, 1.25) and skull.jaw_open > 0.0)
	_check_example(workshop)
	motion.jaw.value = .8
	assert(is_equal_approx(skull.jaw_open, .8) and not skull.playing)
	assert(workshop.code.text.contains("head.set_jaw("))
	_check_example(workshop)
	workshop._mode(2)
	var wire_arrays := skull.mesh.surface_get_arrays(0)
	assert(wire_arrays[Mesh.ARRAY_BONES].has(skull.rig.find_bone("Mandible")))
	assert(is_equal_approx(skull.jaw_open, .8))
	workshop._mode(0)
	motion.reset_button.pressed.emit()
	assert(skull.jaw_open == 0.0 and skull.time_seconds == 0.0)
	_check_example(workshop)

	workshop.head_type.item_selected.emit(BTFaces.HeadType.ROBOT)
	workshop.robot_layout.item_selected.emit(BTFaces.RobotLayout.keys().find("SENTINEL"))
	var robot: BTFaces.Articulated = workshop.studio.subject
	assert(motion.visible and not motion.jaw_row.visible)
	motion.timeline.value = 1.6
	motion.playback.pressed.emit()
	assert(robot.playing and motion.is_processing())
	await process_frame
	await process_frame
	var elapsed := robot.time_seconds
	assert(elapsed > 1.6)
	workshop._example()
	_check_example(workshop)
	workshop._toggle_gallery()
	await process_frame
	assert(not motion.visible and not motion.is_processing() and not robot.playing)
	assert(robot.time_seconds == elapsed)
	workshop._toggle_gallery()
	assert(motion.visible and robot.playing)
	workshop._move(1)
	assert(workshop.studio.subject.time_seconds == 0 and not workshop.studio.subject.playing)
	workshop.head_type.item_selected.emit(BTFaces.HeadType.HUMAN)
	assert(not motion.visible and not motion.is_processing())


func _run() -> void:
	var workshop := preload("res://examples/face_workshop/main.tscn").instantiate()
	root.add_child(workshop)
	assert(is_equal_approx(workshop.studio.camera.size, .48))
	workshop._select(2857927792, "demo")
	workshop.slider_list[2].value = 1.5
	await process_frame
	await process_frame
	assert(workshop.code.text.contains("controls.jaw = 1.50"))
	workshop._restore(2)
	assert(workshop.edits.jaw == null)
	var identity: String = workshop.person.hex
	for key in BTFaces.TRAITS:
		var i: int = workshop.keys.find(key)
		assert(i >= 0)
		var slider: HSlider = workshop.slider_list[i]
		var original := slider.value
		slider.value = slider.min_value
		slider.value = slider.max_value
		workshop._render()
		assert(workshop.code.text.contains("controls.%s = %.2f" % [key, slider.max_value]))
		assert(workshop.person.hex == identity)
		workshop._restore(i)
		assert(workshop.edits.get(key) == null and slider.value == original)
		slider.value = slider.min_value
		workshop._clear()
		assert(workshop.edits.get(key) == null and slider.value == original)
	workshop.tabs[4].pressed.emit()
	workshop.age_slider.value = 64.25
	workshop._render()
	assert(workshop.age_plot.traits.age_years == 64.25)
	workshop.slider_list[workshop.keys.find("cheek_descent")].value = .8
	workshop._mode(1)
	workshop._render()
	assert(is_equal_approx(workshop.edits.cheek_descent, .8))
	workshop._compare_ages()
	var pair = workshop.get_child(-1)
	assert(pair.sliders[0].value == 64.25 and pair.sliders[1].value == 85.)
	assert(pair.stages[0].mode == 1 and pair.stages[1].mode == 1)
	var left := pair.stages[0].subject.mesh.get_faces() as PackedVector3Array
	assert(left == workshop.studio.original.get_faces())
	pair.sliders[1].drag_started.emit()
	pair.sliders[1].value = 25.
	assert(pair.labels[1].text == "Preview age 25.00 on release")
	pair.sliders[1].drag_ended.emit(true)
	assert(pair.labels[1].text == "Age 25.00")
	assert(left != pair.stages[1].subject.mesh.get_faces())
	assert(workshop.edits.age_years == 64.25 and left == pair.stages[0].subject.mesh.get_faces())
	pair.hide()
	workshop._mode(0)
	workshop._clear()
	workshop.tabs[0].pressed.emit()
	_check_contours(workshop)
	_check_grooming(workshop)
	var portrait: MeshInstance3D = workshop.studio.subject
	workshop.layers.brows.button_pressed = false
	assert(not portrait.get_node("brows").visible and portrait.get_node("lashes").visible)
	assert(workshop.code.text.contains('portrait.set_layer("brows", false)'))
	assert(workshop.edits.brow_density == null and workshop.person.hex == identity)
	workshop.slider_list[workshop.keys.find("brow_arch")].value = 0.75
	workshop.slider_list[15].value = 76
	workshop._render()
	portrait = workshop.studio.subject
	assert(not portrait.get_node("brows").visible and portrait.get_node("lashes").visible)
	_check_example(workshop)
	workshop._mode(1)
	assert(portrait.material_override != null and workshop.layers.lashes.disabled)
	assert(not portrait.get_node("lashes").visible)
	workshop._mode(2)
	assert(workshop.studio.lines != null and not portrait.get_node("lashes").visible)
	workshop._mode(0)
	assert(not portrait.get_node("brows").visible and portrait.get_node("lashes").visible)
	workshop.layers.lashes.button_pressed = false
	assert(not portrait.get_node("lashes").visible)
	workshop._clear()
	assert(workshop.layers.brows.button_pressed and workshop.layers.lashes.button_pressed)
	assert(not workshop.code.text.contains("set_layer"))
	workshop.layers.lashes.button_pressed = false
	workshop._mode(2)
	workshop.slider_list[15].value = 76
	workshop._render()
	assert(not workshop.studio.subject.get_node("brows").visible)
	workshop._orient(2)
	workshop._orient(3)
	assert(is_equal_approx(absf(workshop.studio.pivot.rotation.y), PI))
	workshop._orient(4)
	assert(is_equal_approx(workshop.studio.pivot.rotation.x, -PI / 2.0))
	workshop.studio.camera.size = .2
	workshop._reset()
	assert(is_equal_approx(workshop.studio.camera.size, .48))
	workshop._toggle_gallery()
	for i in 30:
		await process_frame
	assert(workshop.gallery.pivot.get_child_count() == 25)
	for head in workshop.gallery.pivot.get_children():
		var pixels: float = head.projected_height(workshop.gallery.camera)
		assert(pixels > 0 and head.detail_level == BTFaces.Portrait.level_for_pixels(pixels))
		assert(not head.is_processing())
		var scalp: MeshInstance3D = head.get_node_or_null("scalp")
		if scalp and scalp.mesh:
			var box: AABB = head.transform * scalp.mesh.get_aabb()
			var cell_y: float = (2 - floori(head.get_index() / 5.0)) * workshop.PORTRAIT_HEIGHT
			assert(box.end.y < cell_y + workshop.PORTRAIT_HEIGHT / 2.)
			assert(box.position.y > cell_y - workshop.PORTRAIT_HEIGHT / 2.)
	assert(workshop.layers.brows.disabled and workshop.styles.beard_style.disabled)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = workshop.gallery_layer.size * 0.5
	workshop._pick(click)
	assert(workshop.edits.age_years == null)
	assert(workshop.identity == "port/12" and not workshop.gallery_layer.visible)
	assert(workshop.layers.lashes.button_pressed and workshop.layers.lashes.disabled)
	workshop._mode(0)
	assert(workshop.studio.subject.get_node("lashes").visible)
	assert(not workshop.layers.lashes.disabled)
	workshop._move(1)
	assert(workshop.identity == "port/13")
	await _check_pose(workshop)
	await _check_detail(workshop)
	await _check_head_types(workshop)
	await _check_head_motion(workshop)
	print("Workshop checks passed")
	quit()
