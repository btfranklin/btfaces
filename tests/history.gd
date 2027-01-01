extends SceneTree
const Editor := preload("res://addons/btfaces/history_editor.gd")
const Pair := preload("res://examples/face_workshop/age_comparison.gd")
const History := BTFaces.History
var faces := BTFaces.new()
var person := Seedpath.create(2857927792).child("person","port/14")


func _initialize():
	run.call_deferred()


func run():
	var paths := History.examples().values()
	var outdoor := History.new(paths[1])
	var recovery := History.new(paths[2])
	assert(outdoor.error.is_empty() and recovery.error.is_empty())
	assert(outdoor.sample(6.) == History.DEFAULTS)
	assert(is_equal_approx(outdoor.sample(45.).sun,.68))
	assert(recovery.sample(54.) == recovery.sample(50.))
	assert(recovery.sample(70.).health > recovery.sample(50.).health)
	assert(recovery.sample(70.).sun == recovery.sample(50.).sun)
	var saved := recovery.sample(55.)
	saved.sun = 0.
	assert(recovery.sample(55.).sun == .48)
	for keys in [[{"age":18},{"age":18}], [{"age":9,"sun":.8},{"age":75,"sun":.3}],
			[{"age":NAN}], [{"age":55.,"weight":-1.1}], [{"age":55.,"health":INF}]]:
		assert(History.new(keys).error)
	var data := {"age":55.,"paired":true,"primary":paths[1],"comparison":paths[2]}
	assert(Editor.validate(data).is_empty())
	assert(Editor.sample(data,1,55.) == recovery.sample(55.))
	check_response(outdoor,recovery)
	await check_workshop(data)
	print("Life history passed")
	quit()


func check_response(outdoor, recovery):
	var e := BTFaces.Controls.new()
	e.age_years = 55.
	var neutral := faces.generate_vertices(person,e)
	var baseline := faces.get_traits(person,e)
	e.history = History.DEFAULTS
	assert(faces.generate_vertices(person,e) == neutral)
	e.history = outdoor.sample(55.)
	var t := faces.get_traits(person,e)
	assert(t.history.tan > .6 and t.history.lines.crow_feet > 0.)
	var base := BTFaces.Surfaces.skin_color(baseline)
	var tanned := History.skin_color(person, base, e.history)
	assert(tanned.r < base.r and tanned == BTFaces.Surfaces.skin_color(t))
	e.history = recovery.sample(55.)
	var lean := faces.generate_vertices(person,e)
	assert(lean != neutral)
	t = faces.get_traits(person,e)
	assert(t.history.tissue.cheek_pad_volume < 0. and t.history.strain > 0.)
	var later := recovery.sample(70.) as Dictionary
	e.history = later
	var restored := faces.get_traits(person,e)
	assert(restored.history.tissue.cheek_pad_volume > t.history.tissue.cheek_pad_volume)
	assert(restored.history.strain < t.history.strain)
	assert(restored.history.lines == t.history.lines)
	t.erase("history")
	assert(t == baseline)
	e.history = JSON.parse_string(JSON.stringify(recovery.sample(55.),"",false,true))
	assert(faces.generate_vertices(person,e) == lean)
	e.skin_tone = .4
	e.crow_feet = .2
	e.cheek_pad_volume = 0.
	t = faces.get_traits(person,e)
	assert(t.skin_tone == .4 and t.history.tan == 0.)
	assert(t.crow_feet == .2 and not t.history.lines.has("crow_feet"))
	assert(t.cheek_pad_volume == 0. and not t.history.tissue.has("cheek_pad_volume"))
	e.history.health = NAN
	assert(faces.generate_vertices(person,e).is_empty() and faces.last_error.contains("health"))


func check_workshop(data: Dictionary):
	var app := preload("res://examples/face_workshop/main.tscn").instantiate()
	root.add_child(app)
	app._select(2857927792,"port/14")
	assert(app.apply_history(data).is_empty())
	await process_frame
	var pair := app.get_child(-1) as Pair
	assert(pair and pair.sliders[1].value == 55.)
	pair.sliders[0].value = 70.
	assert(pair.sliders[1].value == 70. and pair.labels[1].text.contains("70.00"))
	assert(app.edits.history == Editor.sample(data,0,55.))
	preload("workshop.gd").check_example(app)
	pair.hide()
	app._history_dialog()
	var dialog := app.get_child(-1) as Editor
	assert(dialog.read() == data)
	dialog.storage_path = "user://test-history-%s-%s.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	dialog._save()
	dialog.age.value = 36.
	dialog.paired.button_pressed = false
	dialog._load_saved()
	assert(dialog.read() == data)
	assert(DirAccess.remove_absolute(dialog.storage_path) == OK)
	dialog.editors[0].text = "[{}]"
	assert(dialog.read().is_empty() and dialog.notice.text)
	dialog.hide()
	assert(app.apply_history({}).is_empty())
	app.free()
	await process_frame
