extends AcceptDialog
## Matched neutral pair at full silhouette and native directory/call sizes.
const Studio := preload("studio.gd")
var stages: Array[Studio] = []


static func bounds(head: BTFaces.Portrait) -> AABB:
	var box := head.get_aabb()
	var layer := head.get_node_or_null("scalp") as MeshInstance3D
	if layer and layer.mesh:
		box = box.merge(layer.get_aabb())
	return box


static func frame(stage: Studio, box: AABB) -> void:
	var ratio := float(stage.viewport.size.y) / maxi(1, stage.viewport.size.x)
	var width := Vector2(box.size.x, box.size.z).length()
	stage.camera.size = maxf(box.size.y, width * ratio) * 1.08
	stage.subject.position = -box.get_center()
	stage.pivot.position = Vector3.UP * Studio.CENTER_Y
	stage.refresh()


func show_pair(person: Seedpath.Seed, edits: BTFaces.Controls, light: float, natural := false) -> void:
	title = "Natural aging and your edits" if natural else "Generated hair and your edits"
	get_ok_button().text = "Close"
	visibility_changed.connect(func():
		if not visible:
			queue_free()
	)
	var faces := BTFaces.new()
	var controls := BTFaces.Controls.new()
	controls.history = edits.history.duplicate()
	var reset := BTFaces.Hairstyles.OPTIONS + ["hair_style","thinning","curl","hairline"]
	if natural:
		reset = BTFaces.HairAge.FIELDS + ["gray_amount","thinning","brow_density"]
		controls.hair_style = faces.get_traits(person,edits).hair_style
	for key in BTFaces.CONTROLS + BTFaces.TRAITS.keys() + BTFaces.STYLES.keys():
		if key not in reset and (not natural or key != "hair_style"):
			controls.set(key, edits.get(key))
	var pair := HBoxContainer.new()
	add_child(pair)
	var box := AABB()
	for settings in [controls, edits]:
		var column := VBoxContainer.new()
		pair.add_child(column)
		var label := Label.new()
		var traits := faces.get_traits(person, settings)
		label.text = "%s   ·   %s   ·   age %.2f" % [("Natural" if natural else "Seed") if settings == controls else "Edit",
				traits.hair_style.capitalize(), traits.age_years]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		var small := HBoxContainer.new()
		small.alignment = BoxContainer.ALIGNMENT_CENTER
		for size in [Vector2i(410, 380), Vector2i(160, 174), Vector2i(80, 87)]:
			var stage := Studio.new()
			stage.stretch = false
			stage.viewport.size = size
			stage.custom_minimum_size = size
			stage.light_angle(light)
			stage.camera.size = .48
			stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .038, 0)
			if size.x == 410:
				column.add_child(stage)
				column.add_child(small)
				stages.append(stage)
			else:
				small.add_child(stage)
			var level := 0 if size.x == 410 else BTFaces.Portrait.level_for_pixels(.22 * size.y / .48)
			var head := faces.generate_portrait(person, settings, level)
			stage.replace_head(head)
			if level:
				head.select_detail(head.projected_height(stage.camera))
			else:
				box = box.merge(bounds(head))
	for stage in stages:
		frame(stage, box)
		stage.rotated.connect(_sync.bind(stage))
	popup_centered_clamped(Vector2i(860, 660))


func _sync(source: Studio) -> void:
	for stage in stages:
		stage.pivot.rotation = source.pivot.rotation
		stage.camera.size = source.camera.size
		stage.refresh()
