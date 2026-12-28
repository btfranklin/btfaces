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
	sample.call("build")
	var portrait := sample.get_child(0) as MeshInstance3D
	assert(portrait.mesh.get_faces() == workshop.studio.original.get_faces())
	for layer in workshop.layers:
		var copy := portrait.get_node(layer) as MeshInstance3D
		var source := workshop.studio.subject.get_node(layer) as MeshInstance3D
		assert(copy.visible == source.visible)
		assert(copy.mesh.get_faces() == source.mesh.get_faces())
	sample.free()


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
	workshop._reset()
	workshop._toggle_gallery()
	for i in 30:
		await process_frame
	assert(workshop.gallery.pivot.get_child_count() == 25)
	assert(workshop.gallery.pivot.get_child(0).get_node("lashes").visible)
	assert(workshop.layers.brows.disabled)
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
	print("Workshop checks passed")
	quit()
