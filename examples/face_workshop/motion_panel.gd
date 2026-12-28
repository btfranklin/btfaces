extends VBoxContainer
## Play and inspect a head's built-in demonstration motion.

signal changed

var playback: Button
var reset_button: Button
var timeline := HSlider.new()
var clock: Label
var jaw_row: HBoxContainer
var jaw := HSlider.new()
var aperture: Label
var head: BTFaces.Articulated
var studio
var _resume := false
var _manual_jaw := false
var _sampled := false


func setup(workshop) -> void:
	studio = workshop.studio
	process_priority = 1
	set_process(false)
	hide()
	add_theme_constant_override("separation", 8)
	var controls: HBoxContainer = workshop._row(self)
	playback = workshop._button(controls, "Play", _play_pause, true)
	playback.custom_minimum_size.x = 72
	playback.tooltip_text = "Play the motion demonstration"
	timeline.step = .01
	timeline.max_value = BTFaces.Articulated.PERIOD - timeline.step
	timeline.size_flags_horizontal = SIZE_EXPAND_FILL
	timeline.size_flags_vertical = SIZE_SHRINK_CENTER
	timeline.tooltip_text = "Scrub the motion loop"
	timeline.value_changed.connect(_seek)
	controls.add_child(timeline)
	clock = workshop._label(controls, "0.00 s", 14, workshop.MUTED)
	clock.custom_minimum_size.x = 56
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reset_button = workshop._button(controls, "Reset motion", _reset)
	jaw_row = workshop._row(self)
	workshop._label(jaw_row, "Jaw opening", 14, workshop.MUTED)
	jaw.max_value = 1.0
	jaw.step = .01
	jaw.tooltip_text = "Pause the demonstration and move the jaw"
	jaw.size_flags_horizontal = SIZE_EXPAND_FILL
	jaw.size_flags_vertical = SIZE_SHRINK_CENTER
	jaw.value_changed.connect(_set_jaw)
	jaw_row.add_child(jaw)
	aperture = workshop._label(jaw_row, "0%", 14, workshop.MUTED)
	aperture.custom_minimum_size.x = 44
	aperture.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func bind_head(target: BTFaces.Articulated, skull: bool) -> void:
	head = target
	_resume = false
	_manual_jaw = false
	_sampled = false
	jaw_row.visible = skull
	set_stage_visible(studio.is_visible_in_tree())


func set_stage_visible(active: bool) -> void:
	var was_visible := visible
	visible = is_instance_valid(head) and active
	if not is_instance_valid(head):
		set_process(false)
		return
	if not visible and was_visible:
		_resume = head.playing
		head.pause()
	elif visible and _resume:
		head.play()
		_resume = false
	_apply()


func _play_pause() -> void:
	if head.playing:
		head.pause()
	else:
		if _manual_jaw:
			head.sample_at(0.0)
		head.play()
	_manual_jaw = false
	_sampled = true
	_apply()


func _seek(seconds: float) -> void:
	head.pause()
	head.sample_at(seconds)
	_manual_jaw = false
	_sampled = true
	_apply()


func _set_jaw(opening: float) -> void:
	if not _manual_jaw:
		head.reset_pose()
	head.set_jaw(opening)
	_manual_jaw = true
	_apply()


func _reset() -> void:
	head.reset_pose()
	_manual_jaw = false
	_sampled = false
	_apply()


func _apply() -> void:
	playback.text = "Pause" if head.playing else "Play"
	set_process(head.playing and visible)
	_sync()
	studio.refresh()
	changed.emit()


func _sync() -> void:
	timeline.set_value_no_signal(head.time_seconds)
	clock.text = "Manual" if _manual_jaw else "%.2f s" % head.time_seconds
	if jaw_row.visible:
		jaw.set_value_no_signal(head.jaw_open)
		aperture.text = "%d%%" % roundi(head.jaw_open * 100.0)


func _process(_delta: float) -> void:
	_sync()
	studio.refresh()


func example() -> String:
	if not is_instance_valid(head):
		return ""
	if _manual_jaw:
		return "head.set_jaw(%.9f)\n" % head.jaw_open
	var snippet := "head.sample_at(%.9f)\n" % head.time_seconds if _sampled else ""
	if head.playing or _resume:
		snippet += "head.play()\n"
	return snippet
