extends SceneTree
## Export base measurements separately from graphical review. Never rewrite fixtures.

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var generator := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	var values := []
	var weights := []
	var traits := {}
	var ids := {}
	var vertices := FileAccess.open(out.path_join("vertices.bin"), FileAccess.WRITE)
	var without_contours: FileAccess
	var controls := BTFaces.Controls.new()
	if "--contours" in OS.get_cmdline_user_args():
		if not (generator.has_method("get_traits")
			and generator.call("get_traits", people.child("port/00")).has("contour_strength")):
			push_error("This checkout does not support contour controls")
			quit(1)
			return
		controls.set("contour_strength", 0.0)
		without_contours = FileAccess.open(out.path_join("zero.bin"), FileAccess.WRITE)
	generator._load_human()
	var neutral := FileAccess.open(out.path_join("reference.bin"), FileAccess.WRITE)
	var zeros := PackedFloat32Array()
	zeros.resize(BTFaces.FIELD_COUNT)
	neutral.store_buffer(generator._model.vertices(zeros).to_byte_array())
	for i in 125:
		var id := "port/%02d" % i if i < 25 else "check/%03d" % (i - 25)
		var person := people.child(id)
		var points := generator.generate_vertices(person)
		assert(points.size() == 24591)
		vertices.store_buffer(points.to_byte_array())
		if without_contours:
			without_contours.store_buffer(generator.generate_vertices(person, controls).to_byte_array())
		if generator.has_method("get_traits"):
			traits[id] = generator.call("get_traits", person)
		values.append(generator.get_control_values(person))
		if i < 25:
			ids[id] = person.hex
			weights.append(Array(generator.get_weights(person)))
	for item in [["traits", traits], ["identities", ids], ["values", values], ["weights", weights]]:
		var file := FileAccess.open(out.path_join(item[0] + ".json"), FileAccess.WRITE)
		file.store_line(JSON.stringify(item[1], "", true, true))
	print("Sampled 125 heads")
	quit()
