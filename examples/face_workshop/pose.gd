extends VBoxContainer
## The workshop keeps transient pose choices separate from identity edits.

const CHANNEL_LABELS := {
	"blink_left": "Left blink", "blink_right": "Right blink", "gaze_x": "Gaze X", "gaze_y": "Gaze Y",
	"brow_lift": "Brow lift", "brow_pinch": "Brow pinch", "cheek_lift": "Cheek lift",
	"smile": "Lip corners", "lip_press": "Lip press", "jaw_open": "Jaw open",
}
const SECTIONS := {"blink_left": "EYES", "brow_lift": "BROWS AND CHEEKS", "smile": "MOUTH"}

signal changed

var expression := OptionButton.new()
var playback: Button
var reset_button: Button
var timeline := HSlider.new()
var clock: Label
var sliders: Dictionary[String, HSlider] = {}
var readouts: Dictionary[String, Button] = {}
var overrides := {}
var sampled := false
var playing := false
var seconds := 0.0
var head: BTFaces.Portrait
var studio


func setup(workshop) -> void:
	studio = workshop.studio
	process_priority = 1 # Read the sample after the portrait's own update.
	set_process(false)
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var preset: HBoxContainer = workshop._row(self)
	workshop._label(preset, "Expression", 14)
	for name in BTFaces.Portrait.EXPRESSIONS:
		expression.add_item(name.capitalize())
	expression.size_flags_horizontal = SIZE_EXPAND_FILL
	expression.item_selected.connect(_select)
	preset.add_child(expression)
	var buttons: HBoxContainer = workshop._row(self)
	playback = workshop._button(buttons, "Play", _play_pause, true)
	playback.custom_minimum_size.x = 68
	clock = workshop._label(buttons, "Still", 14, workshop.MUTED)
	clock.size_flags_horizontal = SIZE_EXPAND_FILL
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reset_button = workshop._button(buttons, "Reset pose", reset)
	timeline.max_value = 12
	timeline.step = .01
	timeline.tooltip_text = "Drag to pause and sample idle motion"
	timeline.value_changed.connect(_seek)
	add_child(timeline)
	for key in CHANNEL_LABELS:
		if key in SECTIONS:
			workshop._label(self, SECTIONS[key], 12, workshop.TEAL)
		var row: HBoxContainer = workshop._row(self)
		workshop._label(row, CHANNEL_LABELS[key], 14).custom_minimum_size.x = 92
		var slider := HSlider.new()
		slider.min_value = BTFaces.Portrait.CHANNELS[key][0]
		slider.max_value = BTFaces.Portrait.CHANNELS[key][1]
		slider.step = .01
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.value_changed.connect(_edit.bind(key))
		row.add_child(slider)
		sliders[key] = slider
		var clear: Button = workshop._button(row, "", _restore.bind(key))
		clear.custom_minimum_size.x = 65
		clear.tooltip_text = "Restore the expression's " + CHANNEL_LABELS[key].to_lower()
		readouts[key] = clear
	workshop._label(self, "Left and right follow the person.", 13, workshop.MUTED)


func bind_head(target: BTFaces.Portrait) -> void:
	if is_instance_valid(head) and head != target:
		if head.playing:
			seconds = head.elapsed
		head.reset_pose()
	head = target
	expression.disabled = not head
	playback.disabled = not head
	reset_button.disabled = not head
	timeline.editable = head != null
	for key in sliders:
		sliders[key].editable = head != null
		readouts[key].disabled = not head
	_apply()


func reset() -> void:
	playing = false
	sampled = false
	seconds = 0
	timeline.set_value_no_signal(0)
	timeline.max_value = 12
	expression.select(0)
	overrides.clear()
	_apply()


func _select(index: int) -> void:
	expression.select(index)
	overrides.clear()
	_apply()


func _edit(value: float, key: String) -> void:
	overrides[key] = value
	_apply()


func _restore(key: String) -> void:
	overrides.erase(key)
	_apply()


func _seek(value: float) -> void:
	playing = false
	sampled = true
	seconds = value
	_apply()


func _play_pause() -> void:
	seconds = head.elapsed
	sampled = true
	playing = not playing
	_apply()


func _apply() -> void:
	set_process(playing and head != null)
	if head:
		head.reset_pose()
		if expression.selected or not overrides.is_empty():
			head.set_pose(BTFaces.Portrait.EXPRESSIONS[expression.selected], overrides)
		if sampled:
			head.sample_at(seconds)
		if playing:
			head.play()
		_sync()
		studio.refresh()
	playback.text = "Pause" if playing and head else "Play"
	for key in readouts:
		readouts[key].add_theme_color_override("font_color", Color("80dfc6") if key in overrides else Color("acb8ca"))
	changed.emit()


func _sync() -> void:
	if seconds > timeline.max_value:
		timeline.max_value += 12
	timeline.set_value_no_signal(seconds)
	clock.text = "%.2f s" % seconds if sampled else "Still"
	var values := head.get_pose()
	for key in sliders:
		var value: float = values.get(key, 0.0)
		sliders[key].set_value_no_signal(value)
		readouts[key].text = ("%+.2f" if sliders[key].min_value < 0 else "%.2f") % value


func _process(_delta: float) -> void:
	seconds = head.elapsed
	if is_visible_in_tree():
		_sync()
	studio.refresh()


func example() -> String:
	var snippet := ""
	if expression.selected or not overrides.is_empty():
		var preset: String = BTFaces.Portrait.EXPRESSIONS[expression.selected]
		snippet += 'portrait.set_pose("%s", %s)\n' % [preset, JSON.stringify(overrides)]
	if sampled:
		snippet += "portrait.sample_at(%.9f)\n" % seconds
	if playing:
		snippet += "portrait.play()\n"
	return snippet
