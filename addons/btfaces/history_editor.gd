extends ConfirmationDialog
## Optional inspector shared by both workshops. The generated add-on never
## instantiates this dialog. Callers keep the two input curves, not the meshes.
const History := preload("internal/history.gd")
const SIDES := ["primary","comparison"]
var storage_path := "user://life-history.json"
var age := SpinBox.new()
var paired := CheckBox.new()
var editors: Array[TextEdit] = []
var notice := Label.new()
var commit: Callable


static func validate(data: Variant) -> String:
	if data is not Dictionary:
		return "Supply a history object."
	if data.is_empty():
		return ""
	if data.size() != 4 or data.get("paired") is not bool or typeof(data.get("age")) not in [TYPE_FLOAT,TYPE_INT] \
			or not is_finite(data.age) or data.age < 6. or data.age > 85.:
		return "Choose an age from 6 to 85 and a comparison setting."
	for side in SIDES:
		if data.get(side) is not Array or data[side].is_empty():
			return "Supply at least one age for " + side + "."
		var timeline := History.new(data[side])
		if timeline.error:
			return side.capitalize() + " · " + timeline.error
	return ""


static func sample(data: Dictionary, index: int, years: float) -> Dictionary:
	if not data:
		return {}
	return History.new(data[SIDES[index if data.paired else 0]]).sample(years)


func open(data: Dictionary, years: float, apply: Callable, task_age: Variant = null):
	commit = apply
	title = "Life history"
	dialog_hide_on_ok = false
	get_ok_button().text = "Apply"
	confirmed.connect(_apply)
	canceled.connect(queue_free)
	var box := VBoxContainer.new()
	add_child(box)
	var options := HBoxContainer.new()
	box.add_child(options)
	var caption := Label.new()
	caption.text = "Shared age" if task_age == null else "Base age"
	options.add_child(caption)
	age.min_value = 6.
	age.max_value = 85.
	age.step = .01
	age.value = years
	options.add_child(age)
	paired.text = "Compare both"
	paired.button_pressed = data.get("paired",true)
	options.add_child(paired)
	for entry in [["Save",_save],["Load",_load_saved],["Clear history",_clear]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		options.add_child(button)
	var help := Label.new()
	help.text = "Choose examples or edit the keys below. Unchanged values carry forward.\nSun and hardship accumulate. Nutrition and health start at 1. Recovery starts at 0.\nUse 0 to 1 for each field, except weight and training (−1 to 1)."
	if task_age != null:
		help.text += "\nThe condition timeline sets the current age to %.2f. Base age applies when that key is absent." % task_age
	box.add_child(help)
	var pair := HBoxContainer.new()
	box.add_child(pair)
	pair.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var choices := History.examples()
	for i in 2:
		var column := VBoxContainer.new()
		pair.add_child(column)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var menu := OptionButton.new()
		menu.add_item("Choose " + SIDES[i] + " history")
		menu.set_item_disabled(0,true)
		for key in choices:
			menu.add_item(key)
		column.add_child(menu)
		var input := TextEdit.new()
		editors.append(input)
		column.add_child(input)
		input.size_flags_vertical = Control.SIZE_EXPAND_FILL
		input.text = JSON.stringify(data.get(SIDES[i],choices.values()[i+1]),"  ",false,true)
		menu.item_selected.connect(func(index):
			input.text = JSON.stringify(choices.values()[index-1],"  ",false,true)
			menu.select(0)
		)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.y = 46
	box.add_child(notice)
	notice.text = "A single key holds a fixed sample. Keys interpolate by age."
	popup_centered_clamped(Vector2i(824,587))


func read() -> Dictionary:
	var data := {"age":age.value,"paired":paired.button_pressed}
	for i in 2:
		var parser := JSON.new()
		if parser.parse(editors[i].text) != OK:
			notice.text = "%s, line %d · %s" % [SIDES[i].capitalize(), parser.get_error_line()+1, parser.get_error_message()]
			return {}
		data[SIDES[i]] = parser.data
	notice.text = validate(data)
	return {} if notice.text else data


func _save():
	var data := read()
	if not data:
		return
	var file := FileAccess.open(storage_path,FileAccess.WRITE)
	if not file:
		notice.text = "Cannot save " + storage_path
		return
	file.store_line(JSON.stringify(data,"  ",false,true))
	file.close()
	notice.text = "Saved both histories and age in " + storage_path


func _load_saved():
	if not FileAccess.file_exists(storage_path):
		notice.text = "Save a history first."
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(storage_path))
	notice.text = validate(data)
	if notice.text or not data:
		return
	paired.button_pressed = data.paired
	age.value = data.age
	for i in 2:
		editors[i].text = JSON.stringify(data[SIDES[i]],"  ",false,true)
	notice.text = "Loaded both histories. Apply to preview."


func _clear():
	_finish({})


func _apply():
	var data := read()
	if data:
		_finish(data)


func _finish(data: Dictionary):
	notice.text = commit.call(data)
	if not notice.text:
		hide()
		queue_free()
