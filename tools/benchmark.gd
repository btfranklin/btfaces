extends SceneTree


func _initialize() -> void:
	# Keep the cold mesh measurement separate from the optional grooming setup.
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var generator := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	if not _measure(generator, people, "generate_mesh", "mesh", start, before):
		quit(1)
		return
	if generator.has_method("generate_portrait"):
		before = OS.get_static_memory_usage()
		start = Time.get_ticks_usec()
		if not _measure(generator, people, "generate_portrait", "portrait", start, before):
			quit(1)
			return
	quit()


func _measure(generator: BTFaces, people: Seedpath.Seed, method: String, label: String,
		start: int, before: int) -> bool:
	var first: Variant = generator.call(method, people.child("port/00"))
	if first == null:
		return false
	var setup := "including model load" if label == "mesh" else "with model loaded"
	print("First ", label, " ", setup, " (ms) ", (Time.get_ticks_usec() - start) / 1000.0)
	print("Static allocator delta with first ", label, " (bytes) ", OS.get_static_memory_usage() - before)
	if first is Node:
		first.free()
	var samples: Array[int] = []
	for i in 25:
		start = Time.get_ticks_usec()
		var sample: Variant = generator.call(method, people.child("port/%02d" % i))
		samples.append(Time.get_ticks_usec() - start)
		if sample == null:
			return false
		if sample is Node:
			sample.free()
	samples.sort()
	print("Median warm ", label, " (ms) ", samples[12] / 1000.0)
	return true
