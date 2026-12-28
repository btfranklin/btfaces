extends SceneTree
## Wall time between completed draws, including the host and renderer.
const Studio := preload("res://examples/face_workshop/studio.gd")
const SIZE := Vector2i(800, 870)
const WARMUP := 5
const SAMPLES := 12

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var generator := BTFaces.new()
	var people := Seedpath.create(2857927792).child("person")
	var method := "generate_portrait" if generator.has_method("generate_portrait") else "generate"
	print("Rendering with ", method)
	for count in [1, 25]:
		var stage := Studio.new(count > 1)
		stage.stretch = false
		stage.viewport.size = SIZE
		stage.viewport.transparent_bg = false
		stage.camera.environment.background_color = Color("232d3a")
		root.add_child(stage)
		if count > 1:
			# Fit the workshop's five columns in a portrait viewport.
			stage.camera.size = Studio.CELL * Studio.GALLERY_RATIO * 5.0 * SIZE.y / SIZE.x
		else:
			stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .046, 0)
		var triangles := 0
		var extra_triangles := 0
		var surfaces := 0
		for i in count:
			var head: MeshInstance3D = generator.call(method, people.child("port/%02d" % i))
			triangles += _triangles(head.mesh)
			surfaces += head.mesh.get_surface_count()
			for child in head.get_children():
				if child is MeshInstance3D and child.visible:
					extra_triangles += _triangles(child.mesh)
					surfaces += child.mesh.get_surface_count()
			if count > 1:
				stage.add_portrait(head, i)
			else:
				stage.replace_head(head)
		var elapsed: Array[int] = []
		for i in WARMUP + SAMPLES:
			var start := Time.get_ticks_usec()
			stage.refresh()
			await RenderingServer.frame_post_draw
			if i >= WARMUP:
				elapsed.append(Time.get_ticks_usec() - start)
		elapsed.sort()
		var median := (elapsed[SAMPLES / 2 - 1] + elapsed[SAMPLES / 2]) / 2000.0
		var label := "One head" if count == 1 else "25 heads"
		print("%s, %s, median wall time %.3f ms (%d draws)" % [label, SIZE, median, SAMPLES])
		print("Head triangles ", triangles, ", attachments ", extra_triangles, ", surfaces ", surfaces)
		stage.queue_free()
		await process_frame
	quit()


func _triangles(mesh: ArrayMesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		var count := mesh.surface_get_array_index_len(i)
		total += (count if count > 0 else mesh.surface_get_array_len(i)) / 3
	return total
