extends SceneTree

func _initialize() -> void:
	_capture.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print(name, " ", img.get_size())
	img.save_jpg("res://docs/images/" + name + ".jpg", .94)
	img.resize(840, 525, Image.INTERPOLATE_LANCZOS)
	var data := Marshalls.raw_to_base64(img.save_jpg_to_buffer(.8))
	for i in range(0, data.length(), 3000):
		print("Preview-", name, " ", data.substr(i, 3000))


func _capture() -> void:
	var workshop := preload("res://examples/face_workshop/main.tscn").instantiate()
	root.add_child(workshop)
	workshop._select(2857927792, "port/08")
	await _shot("workshop")
	workshop._mode(2)
	await _shot("wire")
	workshop._mode(0)
	workshop._toggle_gallery()
	for i in 30:
		await process_frame
	await _shot("gallery")
	quit()
