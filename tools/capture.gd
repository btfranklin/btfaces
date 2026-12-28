extends SceneTree

func _initialize() -> void:
	_capture.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print(name, " ", img.get_size())
	if name == "banner":
		img = img.get_region(Rect2i(0, 0, 1280, 640))
	var path := "res://docs/images/" + name + ".jpg"
	if img.save_jpg(path, .91) != OK:
		push_error("Could not save " + path)
		quit(1)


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
	for kind in [BTFaces.HeadType.SKULL, BTFaces.HeadType.ROBOT]:
		workshop._choose_head(kind)
		while workshop.gallery.pivot.get_child_count() < 25:
			await process_frame
		await _shot("skulls" if kind == BTFaces.HeadType.SKULL else "robots")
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
	_title("BTFaces", Vector2(65, 155), 108, "83e3cf")
	_title("Diverse procedural faces\nfor Godot", Vector2(73, 317), 39, "f0f4f7")
	await _shot("banner")
	quit()


func _title(caption: String, pos: Vector2, size: int, color: String) -> void:
	var label := Label.new()
	label.position = pos
	label.text = caption
	label.add_theme_color_override("font_color", Color(color))
	label.add_theme_font_size_override("font_size", size)
	root.add_child(label)
