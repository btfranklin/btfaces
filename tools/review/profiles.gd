extends "res://tools/review/render.gd"
## Isolate the profile with matching age, short hair and a clean jaw.
const PROFILES := {"masculine": -1., "base": 0., "feminine": 1.}


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	stage = Studio.new()
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	var people := Seedpath.create(2857927792).child("person")
	var controls := BTFaces.Controls.new()
	controls.hair_style = "crop"
	controls.hair_length = .05
	controls.beard_style = "clean"
	for i in 25:
		index = i
		var person := people.child("port/%02d" % i)
		for key in PROFILES:
			controls.facial_profile = PROFILES[key]
			var head := generator.generate_portrait(person, controls)
			if not head:
				printerr(generator.last_error)
				quit(1)
				return
			stage.replace_head(head)
			for angle in 3:
				stage.orient(angle, true)
				stage.pivot.position = Vector3([0., .029, .062][angle], Studio.CENTER_Y + .028, 0.)
				await shot(["front-", "quarter-", "side-"][angle] + key, Vector2i(320, 348))
		print("Captured port/%02d" % i)
	stage.queue_free()
	await process_frame
	quit()
