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
		for i in count:
			var head := generator.generate(people.child("port/%02d" % i))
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
		stage.queue_free()
		await process_frame
	quit()
