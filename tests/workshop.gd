extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var workshop := preload("res://examples/face_workshop/main.tscn").instantiate()
	root.add_child(workshop)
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
	workshop.slider_list[15].value = 76
	workshop._mode(1)
	assert(workshop.studio.subject.material_override != null)
	workshop._mode(2)
	assert(workshop.studio.lines != null)
	workshop._orient(2)
	workshop._reset()
	workshop._toggle_gallery()
	for i in 30:
		await process_frame
	assert(workshop.gallery.pivot.get_child_count() == 25)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = workshop.gallery_layer.size * 0.5
	workshop._pick(click)
	assert(workshop.edits.age_years == null)
	assert(workshop.identity == "port/12" and not workshop.gallery_layer.visible)
	workshop._move(1)
	assert(workshop.identity == "port/13")
	print("Workshop checks passed")
	quit()
