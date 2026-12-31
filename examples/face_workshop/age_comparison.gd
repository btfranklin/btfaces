extends AcceptDialog
## A temporary pair of neutral portraits. Inspection leaves the source edits intact.
const Studio := preload("studio.gd")
var sliders: Array[HSlider] = []
var stages: Array[Studio] = []
var labels: Array[Label] = []
var faces := BTFaces.new()
var person: Seedpath.Seed
var controls := BTFaces.Controls.new()
var dragging := -1


func show_pair(seed: Seedpath.Seed, edits: BTFaces.Controls, light: float, layers: Dictionary, bare: bool, clay := false) -> void:
	title = "Compare ages"
	get_ok_button().text = "Close"
	visibility_changed.connect(func():
		if not visible:
			queue_free()
	)
	person = seed
	for key in BTFaces.CONTROLS + BTFaces.TRAITS.keys() + BTFaces.STYLES.keys():
		controls.set(key, edits.get(key))
	var years: float = faces.get_traits(person, controls).age_years
	var row := HBoxContainer.new()
	add_child(row)
	for i in 2:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var stage := Studio.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.camera.size = .48
		stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .038, 0)
		stage.orient(1)
		stage.light_angle(light)
		stage.set_mode(1 if clay else 0)
		column.add_child(stage)
		stages.append(stage)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		labels.append(label)
		var slider := HSlider.new()
		slider.min_value = 6.
		slider.max_value = 85.
		slider.step = .01
		slider.value = years if i == 0 else (85. if years < 65. else 35.)
		column.add_child(slider)
		sliders.append(slider)
		slider.drag_started.connect(func(): dragging = i)
		slider.value_changed.connect(func(value: float):
			if dragging == i:
				label.text = "Preview age %.2f on release" % value
			else:
				update_age(value, i, layers, bare)
		)
		slider.drag_ended.connect(func(_changed: bool):
			dragging = -1
			update_age(slider.value, i, layers, bare)
		)
		update_age(years if i == 0 else slider.value, i, layers, bare)
	popup_centered_clamped(Vector2i(930, 620))


func update_age(years: float, i: int, layers: Dictionary, bare: bool) -> void:
	controls.age_years = years
	var portrait := faces.generate_portrait(person, controls)
	portrait.set_grooming(not bare and stages[i].mode == 0)
	for key in layers:
		portrait.set_layer(key, layers[key].button_pressed)
	stages[i].replace_head(portrait)
	labels[i].text = "Age %.2f" % years
