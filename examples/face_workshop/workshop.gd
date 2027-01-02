extends Control

const Studio := preload("studio.gd")
const WORLD := 2857927792
# Ordinary portrait framing. Full outline mode fits the complete hairstyle.
const PORTRAIT_HEIGHT := .48
const EYE_SHIFT := .038
const RIGID_HEIGHT := .34
const DETAIL := ["Full", "Medium", "Low", "Distant", "Automatic"]
const AUTOMATIC := 4
const DARK := Color("10151d")
const PANEL := Color("1b222e")
const INK := Color("edf1f5")
const MUTED := Color("acb8ca")
const TEAL := Color("80dfc6")
const ANATOMY := {
	"width": "Face width", "length": "Face length", "jaw": "Jaw width", "chin": "Chin", "cheeks": "Cheeks",
	"spacing": "Eye spacing", "opening": "Opening", "tilt": "Tilt", "brow": "Brow ridge",
	"nose_length": "Nose length", "nose_width": "Nose width", "nose_tip": "Nose tip",
	"mouth": "Mouth width", "lips": "Lip height", "lip_gap": "Lip gap",
	"age_years": "Age (years)", "facial_profile": "Facial profile", "asymmetry": "Asymmetry", "skin_tone": "Skin tone",
}
const CONTOURS := {
	"contour_strength": "Strength", "skull_depth": "Skull depth", "forehead_slope": "Forehead slope",
	"cheek_fullness": "Cheek fullness", "nasal_bridge": "Nasal bridge", "nose_shape": "Tip shape",
	"ear_projection": "Ear projection", "ear_lobe": "Ear lobe", "jaw_angle": "Jaw angle", "chin_shape": "Chin shape",
}
const VOLUME := {
	"temple_volume": "Temples", "under_eye_volume": "Under eyes", "cheek_pad_volume": "Cheek pads",
	"lower_cheek_volume": "Lower cheek", "cheek_descent": "Descent", "jowl_volume": "Jowls",
	"chin_volume": "Chin", "throat_volume": "Throat",
}
const CREASES := {
	"forehead_lines": "Forehead", "brow_furrows": "Furrows", "crow_feet": "Crow’s feet",
	"under_eye_lines": "Lower lids", "smile_folds": "Smile folds", "corner_folds": "Corners", "lip_lines": "Lip lines",
}
const GROOMING := {
	"brow_density": "Brow density", "brow_arch": "Brow arch", "lash_length": "Lash length",
	"hair_color": "Hair color", "gray_amount": "Gray", "thinning": "Thinning",
	"hairline": "Hairline", "curl": "Curl",
	"hair_length": "Length (m)", "hair_density": "Hair density", "shaft_width": "Shaft (µm)",
	"hair_part": "Part", "whorl": "Whorl", "comb": "Comb", "fullness": "Fullness",
	"hair_width": "Width", "hair_rise": "Rise", "hair_drop": "Drop",
	"pigment_age": "Color age", "density_age": "Loss age", "scalp_gray": "Scalp gray",
	"beard_gray": "Beard gray", "mustache_gray": "Stache gray", "brow_gray": "Brow gray",
	"temple_loss": "Temples", "crown_loss": "Crown loss", "diffuse_loss": "Diffuse loss", "part_loss": "Part width",
	"beard_density": "Density", "beard_length": "Length",
}
const SECTIONS := {
	"width": "STRUCTURE", "spacing": "EYES", "nose_length": "NOSE", "mouth": "MOUTH",
	"age_years": "TRAITS", "brow_density": "BROWS AND LASHES", "hair_color": "HAIR",
	"pigment_age": "HAIR AGING", "beard_density": "FACIAL HAIR", "skull_depth": "SKULL", "cheek_fullness": "CHEEKS AND NOSE",
	"ear_projection": "EARS", "jaw_angle": "JAW AND CHIN",
}
var keys: Array[String] = []

const Prop := preload("prop.gd")
const Fittings := preload("fittings.gd")
const HairPair := preload("hair_comparison.gd")
var family := OptionButton.new()
var keep_person := CheckBox.new()
var keep_cut := CheckBox.new()
var outline := CheckBox.new()
var spin := CheckBox.new()
var paths := CheckBox.new()
var cap := CheckBox.new()
var breeze := OptionButton.new()
var gusts := CheckBox.new()
var wind_time := -1.
var prop := OptionButton.new()
var restyle := CheckBox.new()
var fit_message := Label.new()
var fitted := 0
var hair_age := HSlider.new()
var hair_status := Label.new()
var props := CheckBox.new()
var axes := CheckBox.new()
var colliders := CheckBox.new()
var measurements := Label.new()
var studio := Studio.new()
var gallery := Studio.new(true)
var faces := BTFaces.new()
var edits := BTFaces.Controls.new()
var person: Seedpath.Seed
var world := WORLD
var identity := "port/00"
var seed_box := LineEdit.new()
var id_box := LineEdit.new()
var status := Label.new()
var info := Label.new()
var code := TextEdit.new()
var head_type := OptionButton.new()
var robot_layout := OptionButton.new()
var layout_menu: HBoxContainer
var human_panel: Control
var export_button: Button
var detail_menu: HBoxContainer
var detail := OptionButton.new()
var detail_info: Label
var build_ms := 0.0
var gallery_size := Vector2i.ZERO
var slider_list: Array[HSlider] = []
var readouts: Array[Button] = []
var modes: Array[Button] = []
var layers: Dictionary[String, CheckBox] = {}
var uncovered := CheckBox.new()
var styles: Dictionary[String, OptionButton] = {}
var tabs: Array[Button] = []
var pages: Array[ScrollContainer] = []
var age_plot := preload("age_plot.gd").new()
const HistoryEditor := preload("res://addons/btfaces/history_editor.gd")
var history := {}
var history_status := Label.new()
var age_slider := HSlider.new()
var age_label := Label.new()
var pose := preload("pose.gd").new()
var motion := preload("motion_panel.gd").new()
var gallery_button: Button
var gallery_layer := Control.new()
var gallery_hint: Label
var lighting := HSlider.new()
var dialog := FileDialog.new()
var dirty := false
var portrait_valid := false


func _ready() -> void:
	DisplayServer.window_set_min_size(Vector2i(1080, 700))
	var bg := ColorRect.new()
	bg.color = DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	page.add_theme_constant_override("separation", 16)
	var header := _row(page)
	_label(header, "BTFaces", 28, TEAL)
	_label(header, "   /   Face Workshop", 20).size_flags_horizontal = SIZE_EXPAND_FILL
	layout_menu = _row(header)
	layout_menu.hide()
	_label(layout_menu, "Optics", 14, MUTED)
	for key in BTFaces.RobotLayout:
		robot_layout.add_item(key.capitalize())
	robot_layout.item_selected.connect(_choose_layout)
	layout_menu.add_child(robot_layout)
	detail_menu = _row(header)
	_label(detail_menu, "Detail", 14, MUTED)
	for level in DETAIL:
		detail.add_item(level)
	detail.item_selected.connect(_choose_detail)
	detail.tooltip_text = "Automatic follows the projected height of the head. Clay and wire use full detail."
	detail_menu.add_child(detail)
	detail_info = _label(detail_menu, "", 14, MUTED)
	detail_info.custom_minimum_size.x = 140
	gallery_button = _button(header, "Reference gallery   ·   25", _toggle_gallery)
	export_button = _button(header, "Export OBJ", _export, true)
	export_button.tooltip_text = "Export the neutral head without grooming"
	var body := _row(page)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	_identity_panel(_panel(body, 276))
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 12)
	body.add_child(middle)
	_stage(middle)
	var controls := _panel(body, 334)
	human_panel = controls.get_parent()
	_controls(controls)
	add_child(dialog)
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.obj ; Wavefront OBJ"])
	dialog.file_selected.connect(_save)
	_select(world, identity)


func _style(color: Color, padding := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	style.set_content_margin_all(padding)
	return style


func _row(parent: Node) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	return box


func _panel(parent: Node, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(PANEL, 16))
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	return column


func _label(parent: Node, caption: String, size := 15, color := INK) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, caption: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _style(TEAL if primary else Color("2c3749")))
	button.add_theme_stylebox_override("hover", _style(Color("b6f3df") if primary else Color("41536a")))
	button.add_theme_stylebox_override("pressed", _style(Color("506578")))
	button.add_theme_color_override("font_color", DARK if primary else INK)
	button.add_theme_color_override("font_hover_color", DARK if primary else TEAL)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _identity_panel(column: VBoxContainer) -> void:
	var top := _row(column)
	_label(top, "Identity", 20).size_flags_horizontal = SIZE_EXPAND_FILL
	for key in BTFaces.HeadType:
		head_type.add_item(key.capitalize(), BTFaces.HeadType[key])
	head_type.tooltip_text = "Head type for the preview and reference gallery"
	head_type.item_selected.connect(_choose_head)
	top.add_child(head_type)
	for field in [seed_box, id_box]:
		_label(column, "World seed" if field == seed_box else "Person ID", 14, MUTED)
		column.add_child(field)
		field.add_theme_stylebox_override("normal", _style(DARK, 10))
		field.text_submitted.connect(func(_text): _apply())
	_button(column, "Generate", _apply, true)
	var nav := _row(column)
	_button(nav, "Previous", _move.bind(-1)).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(nav, "Next", _move.bind(1)).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(nav, "Random", _random)
	_label(column, "Seedpath", 15, MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	info.add_theme_font_size_override("font_size", 13)
	column.add_child(info)
	_button(column, "Copy identity hash", _copy_hash)
	_label(column, "GDScript", 15, MUTED)
	code.editable = false
	code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	code.size_flags_vertical = SIZE_EXPAND_FILL
	code.add_theme_stylebox_override("normal", _style(DARK))
	code.add_theme_font_size_override("font_size", 13)
	column.add_child(code)
	_button(column, "Copy example", _copy_code)
	status.add_theme_color_override("font_color", TEAL)
	status.add_theme_font_size_override("font_size", 13)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)


func _stage(column: VBoxContainer) -> void:
	var top := _row(column)
	for i in 3:
		modes.append(_button(top, ["Shaded", "Clay", "Wireframe"][i], _mode.bind(i)))
	_mode(0)
	_label(top, "", 14).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(top, "Reset view", _reset)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", _style(Color("252e3b"), 0))
	column.add_child(frame)
	frame.add_child(studio)
	studio.pivot.position.y = Studio.CENTER_Y + EYE_SHIFT
	studio.camera.size = _height()
	frame.add_child(gallery_layer)
	gallery_layer.hide()
	gallery_layer.add_child(gallery)
	gallery.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	gallery.mouse_filter = MOUSE_FILTER_IGNORE
	gallery_layer.gui_input.connect(_pick)
	gallery_layer.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	column.add_child(motion)
	motion.setup(self)
	motion.changed.connect(_example)
	gallery_hint = _label(column, "Drag to orbit    /    Scroll to zoom", 14, MUTED)
	gallery_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var views := _row(column)
	views.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 5:
		_button(views, ["Front", "Three-quarter", "Profile", "Back", "Crown"][i], _orient.bind(i))
	var light := _row(column)
	_label(light, "Key light", 14, MUTED)
	lighting.min_value = -95
	lighting.max_value = 95
	lighting.value = 32
	lighting.size_flags_horizontal = SIZE_EXPAND_FILL
	lighting.value_changed.connect(studio.light_angle)
	lighting.value_changed.connect(gallery.light_angle)
	light.add_child(lighting)


func _page(column: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	pages.append(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	return list


func _tab(index: int) -> void:
	for i in pages.size():
		pages[i].visible = i == index
		tabs[i].add_theme_color_override("font_color", TEAL if i == index else MUTED)


func _grooming(list: VBoxContainer) -> void:
	list.add_theme_constant_override("separation", 6)
	uncovered.text = "Uncovered head"
	uncovered.tooltip_text = "Hide all hair while keeping each layer selection"
	uncovered.toggled.connect(_toggle_grooming)
	list.add_child(uncovered)
	var visibility := GridContainer.new()
	visibility.columns = 2
	list.add_child(visibility)
	for layer in ["brows", "lashes", "scalp", "beard"]:
		var box := CheckBox.new()
		box.text = {"scalp": "Scalp hair", "beard": "Facial hair"}.get(layer, layer.capitalize())
		box.button_pressed = true
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.tooltip_text = "Toggle %s in the shaded portrait" % box.text.to_lower()
		box.toggled.connect(_toggle_layer.bind(layer))
		visibility.add_child(box)
		layers[layer] = box
	_label(list, "HEAD FIT", 12, TEAL)
	for toggle in [props, axes, colliders]:
		toggle.text = "Glasses and earrings" if toggle == props else ("Attachment axes" if toggle == axes else "Contact shapes")
		list.add_child(toggle)
		toggle.toggled.connect(_show_fit)
	measurements.add_theme_font_size_override("font_size", 13)
	list.add_child(measurements)
	_label(list, "HAIR STUDIO", 12, TEAL)
	var family_row := _row(list)
	_label(family_row, "Family", 14).custom_minimum_size.x = 92
	family.add_item("All")
	for name in BTFaces.Hairstyles.FAMILIES:
		family.add_item(name.capitalize())
	family.size_flags_horizontal = SIZE_EXPAND_FILL
	family.item_selected.connect(_filter)
	family_row.add_child(family)
	for key in BTFaces.STYLES:
		var row := _row(list)
		_label(row, {"hair_style":"Scalp","beard_style":"Facial hair","gray_pattern":"Graying","loss_pattern":"Hair loss"}[key], 14).custom_minimum_size.x = 92
		var picker := OptionButton.new()
		picker.size_flags_horizontal = SIZE_EXPAND_FILL
		picker.fit_to_longest_item = false
		picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		picker.add_theme_font_size_override("font_size", 14)
		picker.add_item("Generated")
		for style in BTFaces.STYLES[key]:
			picker.add_item(style.capitalize())
		picker.item_selected.connect(_edit_style.bind(key))
		row.add_child(picker)
		styles[key] = picker
	hair_status.add_theme_font_size_override("font_size", 13)
	hair_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(hair_status)
	var choices := HBoxContainer.new()
	list.add_child(choices)
	for title in ["No prop", "Open cap", "Closed cap", "Narrow cap"]:
		prop.add_item(title)
	prop.item_selected.connect(_try_prop)
	choices.add_child(prop)
	restyle.text = "Allow restyle"
	restyle.toggled.connect(func(_v): _try_prop(fitted))
	choices.add_child(restyle)
	fit_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fit_message.add_theme_font_size_override("font_size", 13)
	list.add_child(fit_message)
	var wind := _row(list)
	for title in ["Motion off", "Still air", "Left 5 m/s", "Right 5 m/s", "Left 12 m/s", "Right 12 m/s", "From front 10 m/s"]:
		breeze.add_item(title)
	wind.add_child(breeze)
	gusts.text = "Gusts"
	wind.add_child(gusts)
	breeze.item_selected.connect(func(_i): _air())
	gusts.toggled.connect(func(_v): _air())
	breeze.tooltip_text = "Use Pose playback or seek to sample moving air."
	var switches := GridContainer.new()
	switches.columns = 2
	list.add_child(switches)
	for pair in [[keep_person, "Lock identity"], [keep_cut, "Lock cut"], [outline, "Full outline"],
			[spin, "Turntable"], [paths, "Guides"], [cap, "Cap guides"]]:
		pair[0].text = pair[1]
		pair[0].add_theme_font_size_override("font_size", 14)
		switches.add_child(pair[0])
	outline.toggled.connect(_frame)
	paths.toggled.connect(_show_fit)
	cap.toggled.connect(_show_fit)
	var buttons := _row(list)
	_button(buttons, "Regenerate", _regenerate)
	_button(buttons, "Seed hair", _seed_hair)
	_button(buttons, "Compare", _compare_hair)
	var age := _row(list)
	_label(age, "Age", 14)
	hair_age.min_value = 6.
	hair_age.max_value = 85.
	hair_age.step = .01
	hair_age.size_flags_horizontal = SIZE_EXPAND_FILL
	hair_age.value_changed.connect(_edit.bind(keys.find("age_years")))
	age.add_child(hair_age)
	var clocks := _row(list)
	_button(clocks,"Hold color",_hold.bind("pigment_age"))
	_button(clocks,"Hold density",_hold.bind("density_age"))
	_button(clocks,"Link ages",_hold.bind(""))
	var compare := _row(list)
	_button(compare,"Compare with natural aging",_compare_hair.bind(true))


func _hold(key: String):
	if key.is_empty():
		edits.pigment_age = null
		edits.density_age = null
	else:
		edits.set(key,faces.get_traits(person,edits).age_years)
	_render()


func _filter(index: int) -> void:
	family.select(index)
	var picker := styles.hair_style
	picker.clear()
	picker.add_item("Generated", 0)
	var allowed: Array = BTFaces.STYLES.hair_style if index == 0 else BTFaces.Hairstyles.FAMILIES.values()[index - 1]
	for cut in allowed:
		picker.add_item(cut.capitalize(), BTFaces.STYLES.hair_style.find(cut) + 1)
	if index and edits.hair_style not in allowed:
		_edit_style(1, "hair_style")
	else:
		dirty = true


func _regenerate() -> void:
	var current := faces.get_traits(person, edits)
	var next_world: int = world if keep_person.button_pressed else randi()
	var next := Seedpath.create(next_world).child("person", identity)
	if keep_cut.button_pressed:
		edits.hair_style = current.hair_style
		edits.hair_length = current.hair_length
	else:
		var group: String = "" if family.selected == 0 else BTFaces.Hairstyles.FAMILIES.keys()[family.selected - 1]
		var choices := BTFaces.Hairstyles.feasible(faces.get_traits(next, edits).hair_length, group)
		if choices.size() > 1:
			choices.erase(current.hair_style)
		if choices.is_empty():
			hair_status.text = "Increase Length for this family."
			return
		edits.hair_style = choices.pick_random()
	world = next_world
	person = next
	seed_box.text = str(world)
	info.text = person.hex
	_render()


func _seed_hair() -> void:
	for key in BTFaces.Hairstyles.OPTIONS + BTFaces.HairAge.FIELDS + ["hair_style", "hairline", "thinning", "curl", "gray_amount", "hair_color"]:
		edits.set(key, null)
	_filter(0)
	_render()


func _frame(full: bool) -> void:
	if studio.subject is BTFaces.Portrait:
		if full:
			HairPair.frame(studio, HairPair.bounds(studio.subject))
		else:
			studio.subject.position = Vector3.DOWN * Studio.CENTER_Y
			studio.pivot.position = Vector3.UP * (Studio.CENTER_Y + EYE_SHIFT)
			studio.camera.size = _height()
			studio.refresh()


func _can_compare() -> bool:
	if dirty:
		_render()
	return portrait_valid


func _compare_hair(natural := false) -> void:
	if _can_compare():
		var pair := HairPair.new()
		add_child(pair)
		pair.show_pair(person, edits, lighting.value, natural)


func _controls(column: VBoxContainer) -> void:
	var top := _row(column)
	top.add_theme_constant_override("separation", 4)
	for caption in ["Anatomy", "Contours", "Grooming", "Pose", "Aging"]:
		var tab := _button(top, caption, _tab.bind(tabs.size()))
		tab.add_theme_font_size_override("font_size", 13)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.append(tab)
	_sliders(_page(column), ANATOMY)
	var contours := _page(column)
	var hint := _label(contours, "Set strength to zero to compare the base anatomy without losing your edits.", 14, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sliders(contours, CONTOURS)
	var grooming := _page(column)
	_grooming(grooming)
	_sliders(grooming, GROOMING)
	_page(column).add_child(pose)
	pose.setup(self)
	_aging(_page(column))
	pose.changed.connect(_example)
	studio.visibility_changed.connect(_bind_pose)
	var bottom := _row(column)
	_label(bottom, "Click a value to reset it.", 13, MUTED).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(bottom, "Reset all", _clear)
	_tab(0)


func _aging(list: VBoxContainer) -> void:
	var row := _row(list)
	row.add_child(age_label)
	age_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(row, "Compare ages", _compare_ages)
	age_slider.min_value = 6.
	age_slider.max_value = 85.
	age_slider.step = .01
	age_slider.value_changed.connect(_edit.bind(keys.find("age_years")))
	list.add_child(age_slider)
	list.add_child(age_plot)
	var life := _row(list)
	_button(life,"Life history",_history_dialog)
	history_status.add_theme_font_size_override("font_size",13)
	life.add_child(history_status)
	var heading := _row(list)
	_label(heading, "FACIAL VOLUME", 13, TEAL).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(heading, "Clay", _mode.bind(1))
	_button(heading, "Shaded", _mode.bind(0))
	var hint := _label(list, "Negative values hollow, positive values fill. Descent moves fullness down. Zero keeps the base aging curve.", 14, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sliders(list, VOLUME)
	_label(list, "CREASES", 13, TEAL)
	var note := _label(list, "Use Shaded and try a smile or brow raise. Zero softens the region to its underlying form.", 14, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sliders(list, CREASES)
	for i in BTFaces.AGING_REGIONS.size():
		var region: String = BTFaces.AGING_REGIONS[i]
		_label(list, ["EYES", "MIDFACE", "LOWER FACE", "SKIN"][i], 13, age_plot.COLORS[i])
		_sliders(list, {region + "_onset": "Start (yr)", region + "_duration": "Span (yr)",
				region + "_strength": "Strength"})


func _history_dialog():
	var dialog_box := HistoryEditor.new()
	add_child(dialog_box)
	dialog_box.open(history,age_slider.value,apply_history)


func apply_history(data: Dictionary) -> String:
	var error := HistoryEditor.validate(data)
	if error:
		return error
	history = data.duplicate(true)
	if data:
		edits.age_years = data.age
	_render()
	if data.get("paired",false):
		_compare_ages()
	return ""


func _compare_ages() -> void:
	if not _can_compare():
		return
	var pair := preload("age_comparison.gd").new()
	add_child(pair)
	pair.path_data = history.duplicate(true)
	if fitted:
		pair.fit_prop = _fit_prop.bind(fitted)
	pair.show_pair(person, edits, lighting.value, layers, uncovered.button_pressed, studio.mode == 1)


func _sliders(list: VBoxContainer, labels: Dictionary) -> void:
	for key in labels:
		var i := keys.size()
		keys.append(key)
		if key in SECTIONS:
			_label(list, SECTIONS[key], 12, TEAL)
		var row := _row(list)
		var caption: String = labels[key]
		_label(row, caption, 14).custom_minimum_size.x = 110 if key in CONTOURS else 92
		var slider := HSlider.new()
		var bounds: Array = BTFaces.TRAITS.get(key, [-2.1, 2.1])
		slider.min_value = bounds[0]
		slider.max_value = bounds[1]
		slider.step = 0.01
		if key == "facial_profile":
			slider.tooltip_text = "−1 masculine   ·   0 original   ·   +1 feminine\nBlends in from age 13 to 18."
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.value_changed.connect(_edit.bind(i))
		row.add_child(slider)
		slider_list.append(slider)
		var reset := _button(row, "", _restore.bind(i))
		reset.custom_minimum_size.x = 65
		reset.tooltip_text = "Restore generated " + caption.to_lower()
		readouts.append(reset)


func _human() -> bool:
	return head_type.get_selected_id() == BTFaces.HeadType.HUMAN


func _height() -> float:
	return PORTRAIT_HEIGHT if _human() else RIGID_HEIGHT


func _choose_head(index: int) -> void:
	head_type.select(index)
	human_panel.visible = _human()
	export_button.visible = _human()
	detail_menu.visible = _human()
	layout_menu.visible = head_type.get_selected_id() == BTFaces.HeadType.ROBOT
	for stage in [studio, gallery]:
		stage.bone_lighting(head_type.get_selected_id() == BTFaces.HeadType.SKULL)
	studio.pivot.position.y = Studio.CENTER_Y + (EYE_SHIFT if _human() else 0.)
	studio.camera.size = _height()
	_rebuild()


func _choose_layout(index: int) -> void:
	robot_layout.select(index)
	_rebuild()


func _rebuild() -> void:
	for head in gallery.pivot.get_children():
		head.free()
	_render()


func _articulated_head(seed: Seedpath.Seed) -> BTFaces.Articulated:
	if layout_menu.visible and robot_layout.selected > 0:
		return faces.generate_robot(seed, BTFaces.RobotLayout.values()[robot_layout.selected])
	return faces.generate_head(seed, head_type.get_selected_id()) as BTFaces.Articulated


func _apply() -> void:
	if not seed_box.text.is_valid_int() or id_box.text.strip_edges().is_empty():
		status.text = "Enter an integer seed and a person ID."
		return
	_select(seed_box.text.to_int(), id_box.text)


func _move(direction: int) -> void:
	var index := identity.trim_prefix("port/").to_int() if identity.begins_with("port/") else -1
	_select(world, "port/%02d" % posmod(index + direction, 25))


func _random() -> void:
	_select(randi(), identity)


func _select(value: int, id: String) -> void:
	world = value
	identity = id
	person = Seedpath.create(world).child("person", id)
	seed_box.text = str(world)
	id_box.text = id
	info.text = person.hex
	if gallery_layer.visible:
		_toggle_gallery()
	_clear()


func _try_prop(index: int) -> void:
	if not studio.subject is BTFaces.Portrait:
		return
	if _fit_prop(studio.subject, index):
		fitted = index
	else:
		if index == fitted:
			restyle.set_pressed_no_signal(not restyle.button_pressed)
	prop.select(fitted)
	_example()
	_show_fit()
	_geometry_info()
	studio.refresh()


func _fit_prop(head: BTFaces.Portrait, index: int) -> bool:
	var items := []
	if index:
		items.append(Prop.cap(head, [0., .022, 0., .008][index]))
	var answer := Prop.apply(head, items, restyle.button_pressed)
	fit_message.text = "%s · %s" % [answer.decision.capitalize(), answer.reason] if index else ""
	return answer.decision != "incompatible"


func _clear() -> void:
	history.clear()
	fitted = 0
	breeze.select(0)
	gusts.set_pressed_no_signal(false)
	prop.select(0)
	fit_message.text = ""
	restyle.set_pressed_no_signal(false)
	edits = BTFaces.Controls.new()
	_filter(0)
	for toggle in [keep_person, keep_cut, spin, paths, cap, axes, props, colliders]:
		toggle.set_pressed_no_signal(false)
	outline.button_pressed = false
	pose.reset()
	uncovered.set_pressed_no_signal(false)
	for box in layers.values():
		box.set_pressed_no_signal(true)
	_visibility()
	_render()


func _edit(value: float, i: int) -> void:
	edits.set(keys[i], value)
	dirty = true


func _edit_style(index: int, key: String) -> void:
	var id := styles[key].get_item_id(index)
	var value: Variant = null if id == 0 else BTFaces.STYLES[key][id - 1]
	edits.set(key, value)
	dirty = true


func _restore(i: int) -> void:
	edits.set(keys[i], null)
	_render()


func _render() -> void:
	dirty = false
	portrait_valid = false
	var start := Time.get_ticks_usec()
	if not _human():
		var rigid := _articulated_head(person)
		if not rigid:
			status.text = "Head generation failed."
			return
		build_ms = (Time.get_ticks_usec() - start) / 1000.0
		pose.bind_head(null)
		studio.replace_head(rigid)
		rigid.position = -studio.original.get_aabb().get_center()
		motion.bind_head(rigid, head_type.get_selected_id() == BTFaces.HeadType.SKULL)
		_example()
		_geometry_info()
		return
	var level := detail.selected if studio.mode == 0 else 0
	if level == AUTOMATIC:
		level = _estimated_level(studio)
	if history:
		history.age = faces.get_traits(person,edits).age_years
		edits.history = HistoryEditor.sample(history,0,history.age)
		history_status.text = "Primary at %.2f" % history.age
	else:
		edits.history = {}
		history_status.text = "No history"
	var head := faces.generate_portrait(person, edits, level)
	if not head:
		status.text = "Check the hair studio."
		hair_status.text = faces.last_error
		code.text = faces.last_error
		return
	build_ms = (Time.get_ticks_usec() - start) / 1000.0
	if fitted and not _fit_prop(head, fitted):
		status.text = "Fit conflict. Previous portrait retained."
		head.free()
		return
	portrait_valid = true
	for layer in layers:
		head.set_layer(layer, layers[layer].button_pressed)
	head.set_grooming(studio.mode == 0 and not uncovered.button_pressed)
	motion.bind_head(null, false)
	studio.replace_head(head)
	if outline.button_pressed:
		_frame(true)
	_show_fit()
	var positions := faces.get_control_values(person, edits)
	positions.merge(faces.get_traits(person, edits))
	age_plot.update_curves(positions)
	age_slider.set_value_no_signal(positions.age_years)
	age_label.text = "Age %.2f" % positions.age_years
	hair_age.set_value_no_signal(positions.age_years)
	var hair: Dictionary = head.get_head_fit().hair
	hair_status.text = "%s  ·  age %.2f\n%.1f cm available  ·  %.1f cm minimum\n%.1f cm longest guide" % [
			hair.family.capitalize(), positions.age_years, hair.available_length * 100., hair.minimum_length * 100., hair.used_length * 100.]
	hair_status.text += "\nColor %.1f%s   ·   Density %.1f%s" % [positions.pigment_age,
			" held" if edits.pigment_age != null else "", positions.density_age,
			" held" if edits.density_age != null else ""]
	if hair.limitation:
		hair_status.text += "\n" + hair.limitation
	for key in styles:
		var picker := styles[key]
		picker.set_item_text(0, "Generated")
		var id: int = 0 if edits.get(key) == null else BTFaces.STYLES[key].find(edits.get(key)) + 1
		picker.select(picker.get_item_index(id))
		if id == 0:
			picker.set_item_text(0, "Generated · " + positions[key].capitalize())
		picker.add_theme_color_override("font_color", TEAL if picker.selected else INK)
	for i in keys.size():
		var key: String = keys[i]
		var changed: bool = edits.get(key) != null
		slider_list[i].set_value_no_signal(positions[key])
		readouts[i].text = ("%+.2f" if slider_list[i].min_value < 0 else "%.2f") % positions[key]
		readouts[i].add_theme_color_override("font_color", TEAL if changed else MUTED)
		if key in CONTOURS and key != "contour_strength":
			slider_list[i].tooltip_text = "At current strength    %+.2f" % (positions[key] * positions.contour_strength)
	_bind_pose()
	_geometry_info()


func _wind() -> Vector3:
	var speed: float = [0.,0.,-5.,5.,-12.,12.,0.][breeze.selected]
	return Vector3(speed, 0., 10. if breeze.selected == 6 else 0.)


func _air() -> void:
	if studio.subject is BTFaces.Portrait:
		wind_time = studio.subject.elapsed
		var gust := .66*sin(3.1*wind_time) + .34*sin(7.4*wind_time)
		var wind := _wind() * (1. + .75 * gust if gusts.button_pressed else 1.)
		studio.subject.sample_hair_motion({"time":wind_time, "wind":wind} if breeze.selected else {})
		studio.refresh()
		if not pose.playing:
			_example()


func _show_fit(_checked := false) -> void:
	if studio.subject is BTFaces.Portrait:
		var fit: Dictionary = studio.subject.get_head_fit()
		measurements.text = "Band %.1f cm  ·  Crown %.1f cm\nEye spacing %.1f mm  ·  Bridge %.1f mm" % [
				fit.band.circumference * 100, fit.crown.height * 100,
				fit.eyewear.spacing * 1000, fit.eyewear.bridge_width * 1000]
		Fittings.display(studio.subject, props.button_pressed, axes.button_pressed, colliders.button_pressed, paths.button_pressed, cap.button_pressed)


func _geometry_info() -> void:
	var vertices := 0
	var indices := 0
	for i in studio.original.get_surface_count():
		var count := studio.original.surface_get_array_len(i)
		var indexed := studio.original.surface_get_array_index_len(i)
		vertices += count
		indices += indexed if indexed > 0 else count
	var label := studio.original.resource_name if layout_menu.visible else "Head mesh"
	status.text = "%.1f ms   /   %s\n%d vertices   ·   %d triangles" % [build_ms, label, vertices, indices / 3]
	if studio.subject is BTFaces.Portrait:
		var cost: Dictionary = studio.subject.hair_cost()
		status.text += "\nScalp   ·   %d triangles   ·   %d strands" % [cost.triangles, cost.strands]


func _estimated_level(stage: Studio) -> int:
	# Start near the final level before the neutral crown and chin are known.
	return BTFaces.Portrait.level_for_pixels(.22 * stage.viewport.size.y / stage.camera.size)


func _choose_detail(index: int) -> void:
	detail.select(index)
	_apply_detail()
	_example()


func _apply_detail() -> void:
	var head := studio.subject as BTFaces.Portrait
	if not head:
		return
	if not studio.is_visible_in_tree():
		head.set_auto_detail(null)
		detail_info.text = "Automatic gallery"
	elif studio.mode != 0:
		detail_info.text = "Full geometry"
	else:
		if detail.selected == AUTOMATIC:
			head.set_auto_detail(studio.camera)
		else:
			head.set_detail(detail.selected)
		_sync_detail()


func _sync_detail() -> void:
	var head := studio.subject as BTFaces.Portrait
	if studio.original != head.mesh:
		studio.original = head.mesh
		_geometry_info()
		_example()
		studio.refresh()
	var pixels := roundi(head.projected_height(studio.camera))
	detail_info.text = "%s   ·   %d px" % [DETAIL[head.detail_level], pixels]


func _visibility() -> void:
	uncovered.disabled = gallery_layer.visible or studio.mode != 0
	detail.disabled = uncovered.disabled
	for box in layers.values():
		box.disabled = uncovered.disabled or uncovered.button_pressed


func _toggle_grooming(hidden: bool) -> void:
	_visibility()
	studio.subject.set_grooming(not hidden and studio.mode == 0)
	_geometry_info()
	studio.refresh()
	_example()


func _toggle_layer(enabled: bool, layer: String) -> void:
	studio.subject.set_layer(layer, enabled)
	_geometry_info()
	studio.refresh()
	_example()


func _example() -> void:
	var snippet := "var faces := BTFaces.new()\nvar person := Seedpath.create(%d).child(\"person\", %s)\n" % [world, JSON.stringify(identity)]
	if not _human():
		var type_key: String = BTFaces.HeadType.find_key(head_type.get_selected_id())
		if layout_menu.visible and robot_layout.selected > 0:
			var key: String = BTFaces.RobotLayout.keys()[robot_layout.selected]
			snippet += "var head := faces.generate_robot(person, BTFaces.RobotLayout.%s)\n" % key
		else:
			snippet += "var head := faces.generate_head(person, BTFaces.HeadType.%s) as BTFaces.Articulated\n" % type_key
		code.text = snippet + motion.example() + "add_child(head)"
		return
	snippet += "var controls := BTFaces.Controls.new()\n"
	if history:
		snippet += "controls.history = BTFaces.History.new(%s).sample(%s)\n" % [
				JSON.stringify(history.primary,"",false,true),var_to_str(history.age)]
	for key in keys:
		if edits.get(key) != null:
			var value: float = edits.get(key)
			var literal := "%.2f" % value
			if literal.to_float() != value and key == "hair_length":
				literal = var_to_str(value)
			snippet += "controls.%s = %s\n" % [key, literal]
	for key in styles:
		if edits.get(key) != null:
			snippet += "controls.%s = %s\n" % [key, JSON.stringify(edits.get(key))]
	var level := detail.selected
	if level == AUTOMATIC:
		level = studio.subject.detail_level
	var argument := ", %d" % level if level > 0 else ""
	snippet += "var portrait := faces.generate_portrait(person, controls%s)\n" % argument
	for layer in layers:
		if not layers[layer].button_pressed:
			snippet += 'portrait.set_layer("%s", false)\n' % layer
	if fitted:
		var radius: float = [0., .022, 0., .008][fitted]
		snippet += 'var cap := portrait.headwear_block("cap", {"rear": %s, "stretch": .003})\n' % str(radius)
		snippet += "var fit := portrait.fit_headwear([cap], %s)\n" % str(restyle.button_pressed)
		snippet += "# Mount your prop under HatAnchor using fit.items[0].panel.\n"
	if uncovered.button_pressed:
		snippet += "portrait.set_grooming(false)\n"
	if breeze.selected:
		var sample: Dictionary = studio.subject.get_air_sample()
		if sample:
			snippet += 'portrait.sample_hair_motion({"time": %s, "wind": Vector3%s})\n' % [sample.time, sample.wind]
	code.text = snippet + pose.example() + "add_child(portrait)"
	if detail.selected == AUTOMATIC:
		code.text += "\nportrait.set_auto_detail(get_viewport().get_camera_3d())"


func _copy_hash() -> void:
	DisplayServer.clipboard_set(person.hex)
	status.text = "Identity hash copied."


func _copy_code() -> void:
	_example()
	DisplayServer.clipboard_set(code.text)
	status.text = "Example copied."


func _export() -> void:
	dialog.current_file = identity.validate_filename() + ".obj"
	dialog.popup_centered_ratio(0.7)


func _save(path: String) -> void:
	var result := faces.export_obj(path, person, edits)
	status.text = "Saved " + path.get_file() if result == OK else error_string(result)


func _bind_pose() -> void:
	_apply_detail()
	pose.bind_head(studio.subject as BTFaces.Portrait if studio.mode == 0 and studio.is_visible_in_tree() else null)


func _mode(index: int) -> void:
	if studio.subject is BTFaces.Portrait and studio.mode == 0 and index != 0:
		# Inspection uses the original topology even after a distant preview.
		studio.subject.set_detail(0)
		studio.original = studio.subject.mesh
		_geometry_info()
	studio.set_mode(index)
	if studio.subject is BTFaces.Portrait:
		studio.subject.set_grooming(index == 0 and not uncovered.button_pressed)
		_geometry_info()
		_bind_pose()
	_visibility()
	for i in 3:
		modes[i].add_theme_color_override("font_color", TEAL if i == index else MUTED)


func _orient(index: int) -> void:
	if index < Studio.VIEWS.size():
		studio.orient(index)
	else:
		studio.pivot.rotation = Vector3(0, PI, 0) if index == 3 else Vector3(-PI / 2.0, 0, 0)
		studio.refresh()


func _reset() -> void:
	spin.button_pressed = false
	outline.button_pressed = false
	studio.orient(1)
	studio.camera.size = _height()
	lighting.value = 32


func _toggle_gallery() -> void:
	var showing := not gallery_layer.visible
	gallery_layer.visible = showing
	studio.visible = not showing
	motion.set_stage_visible(not showing)
	gallery_button.text = "Return to head" if showing else "Reference gallery   ·   25"
	gallery_hint.text = "Choose a reference head to inspect" if showing else "Drag to orbit    /    Scroll to zoom"
	for field in slider_list + readouts + modes:
		if field is HSlider:
			field.editable = not showing
		else:
			field.disabled = showing
	for picker in styles.values():
		picker.disabled = showing
	_visibility()
	gallery.refresh()
	studio.refresh()


func _pick(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position - gallery_layer.size * 0.5) / gallery_layer.size.y * gallery.camera.size / _height()
		var col := roundi(p.x / Studio.GALLERY_RATIO) + 2
		var row := roundi(p.y) + 2
		var i := row * 5 + col
		if col in range(5) and row in range(5) and i < gallery.pivot.get_child_count():
			_select(WORLD, "port/%02d" % i)


func _process(delta: float) -> void:
	if spin.button_pressed and _human() and studio.is_visible_in_tree():
		studio.pivot.rotation.y += delta * .76
		studio.refresh()
	if dirty:
		_render()
	if studio.subject is BTFaces.Portrait and studio.mode == 0 and studio.is_visible_in_tree():
		if breeze.selected and (wind_time != studio.subject.elapsed or studio.subject.get_air_sample().is_empty()):
			_air()
		_sync_detail()
	if gallery_layer.visible:
		var span := 5.0 * _height() * maxf(1.0, Studio.GALLERY_RATIO * gallery_layer.size.y / maxf(1.0, gallery_layer.size.x))
		if gallery_size != gallery.viewport.size or not is_equal_approx(gallery.camera.size, span):
			gallery_size = gallery.viewport.size
			gallery.camera.size = span
			if _human():
				for portrait in gallery.pivot.get_children():
					portrait.select_detail(portrait.projected_height(gallery.camera))
			gallery.refresh()
		var i := gallery.pivot.get_child_count()
		if i < 25:
			var p := Seedpath.create(WORLD).child("person", "port/%02d" % i)
			var head: MeshInstance3D = (
				faces.generate_portrait(p, null, _estimated_level(gallery))
				if _human() else _articulated_head(p)
			)
			head.position.x = (2 - i % 5) * _height() * Studio.GALLERY_RATIO
			head.position.y = (2 - floori(i / 5.0)) * _height()
			head.rotation.y = Studio.VIEWS[1]
			gallery.pivot.add_child(head)
			if head is BTFaces.Portrait:
				var box := HairPair.bounds(head)
				var scale_factor := minf(1., .93 * _height() / box.size.y)
				head.scale = Vector3.ONE * scale_factor
				head.position -= head.basis * box.get_center()
				head.select_detail(head.projected_height(gallery.camera))
			else:
				head.position -= head.basis * head.mesh.get_aabb().get_center()
			gallery.refresh()
