extends SceneTree


func _initialize() -> void:
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var generator := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	var first := generator.generate_mesh(people.child("port/00"))
	print("First mesh including model load (ms) ", (Time.get_ticks_usec() - start) / 1000.0)
	print("Static allocator delta with first mesh (bytes) ", OS.get_static_memory_usage() - before)
	var samples := []
	for i in 25:
		start = Time.get_ticks_usec()
		var mesh := generator.generate_mesh(people.child("port/%02d" % i))
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
		if mesh == null or first == null:
			quit(1)
			return
	samples.sort()
	print("Median warm mesh (ms) ", samples[12])
	quit()
