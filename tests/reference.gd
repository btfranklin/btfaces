extends SceneTree

func _initialize() -> void:
	var resource := load("res://addons/btfaces/data/head.res")
	for key in ["shape", "landmarks"]:
		var file := FileAccess.open("user://" + key + (".bin" if key == "shape" else ".json"), FileAccess.WRITE)
		file.store_buffer(resource.get_meta(key))
		file.close()
	var model := preload("reference_model.gd").new()
	if not model.load_model("user://"):
		quit(1)
		return
	var delta := 0.0
	var generator := BTFaces.new()
	var fixture := []
	for i in 25:
		var person := Seedpath.create(2857927792).child("person", "port/%02d" % i)
		fixture.append(Array(model.weights(person)))
		var data := model.build(person)
		var center := (generator._model._eye(data,21451)+generator._model._eye(data,23021))*0.5
		var v := generator.generate_vertices(person)
		for j in 24591:
			delta = maxf(delta,v[j].distance_to((data[j]-center)*Vector3(-.01,.01,-.01)))
	var file := FileAccess.open("res://tests/weights.json", FileAccess.WRITE)
	file.store_line(JSON.stringify(fixture, "", true, true))
	file.close()
	print("Maximum error across 614775 vertices in meters ",delta)
	quit(1 if delta>.000001 else 0)
