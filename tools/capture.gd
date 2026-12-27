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
	if name == "banner":
		img = img.get_region(Rect2i(0, 0, 1280, 640))
		img.save_jpg("res://docs/images/banner.jpg", .94)
	var data := Marshalls.raw_to_base64(img.save_jpg_to_buffer(.91))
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
	workshop.queue_free()
	await process_frame
	var background := ColorRect.new()
	root.add_child(background)
	background.size = Vector2(1280, 640)
	background.color = Color("111821")
	var generator := BTFaces.new()
	for i in 2:
		var stage := preload("res://examples/face_workshop/studio.gd").new()
		root.add_child(stage)
		stage.size = Vector2(650, 640)
		stage.position = Vector2(715 - 258 * i, 0)
		stage.replace_head(generator.generate(Seedpath.create(2857927792).child("person", ["port/02", "port/19"][i])))
		stage.camera.size = .33
		stage.pivot.rotation.y = [-.98, -.46][i]
		stage.set_mode(2 if i == 0 else 1)
		stage.refresh()
	_title("GODOT   /   GDSCRIPT", Vector2(74, 147), 23, "83e3cf")
	_title("BTFaces", Vector2(65, 186), 108, "f0f4f7")
	_title("Procedural human heads", Vector2(73, 358), 35, "d0d8e4")
	_title("One seed.  Fifteen controls.", Vector2(74, 421), 25, "91a5b8")
	await _shot("banner")
	quit()


func _title(caption: String, pos: Vector2, size: int, color: String) -> void:
	var label := Label.new()
	label.position = pos
	label.text = caption
	label.add_theme_color_override("font_color", Color(color))
	label.add_theme_font_size_override("font_size", size)
	root.add_child(label)
