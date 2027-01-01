extends SceneTree
## Keep the same close crop and grooming controls across revisions.
const Studio := preload("res://examples/face_workshop/studio.gd")
const AGES := [25, 40, 55, 70, 85]
var studio := Studio.new()
var api := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var out: String
var held := false


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	held = "--hold" in args
	out = args[0].path_join("held" if held else "pigment")
	assert(DirAccess.make_dir_recursive_absolute(out) == OK)
	studio.stretch = false
	studio.viewport.transparent_bg = false
	studio.camera.environment.background_color = Color("232d3a")
	root.add_child(studio)
	await process_frame
	for i in range(int(args[1]), 25, int(args[2])):
		for age in AGES:
			await capture(i, age, false)
		if i == 7:
			for age in range(25,86):
				await capture(i, age, true)
	studio.free()
	quit()


func capture(i: int, age: int, braid: bool):
	var person := people.child("port/%02d" % i)
	var path := out.path_join(("braid" if braid else "%02d" % i) + "-%02d" % age)
	if FileAccess.file_exists(path + ".json"):
		return
	var edits := BTFaces.Controls.new()
	edits.age_years = age
	edits.hair_style = "braid" if braid else "crew"
	edits.beard_style = "clean" if braid else "full"
	if braid:
		edits.hair_length = .65
	if held:
		edits.set("pigment_age",25.)
		edits.set("density_age",25.)
	var traits := api.get_traits(person,edits)
	var head := api.generate_portrait(person,edits,0)
	assert(head != null, api.last_error)
	studio.replace_head(head)
	studio.viewport.size = Vector2i(384,448) if braid else Vector2i(384,400)
	studio.camera.size = .72 if braid else .36
	for view in (["plait"] if braid else ["front","side","top"]):
		studio.pivot.rotation = {"plait":Vector3(0.,-2.47,0.),"front":Vector3.ZERO,
				"side":Vector3(0.,-PI*.5,0.),"top":Vector3(-PI*.5,0.,0.)}[view]
		var center := Vector3(0.,-.134 if braid else -.005,.071)
		studio.pivot.position = Vector3.UP * Studio.CENTER_Y - studio.pivot.basis * center
		studio.refresh()
		await RenderingServer.frame_post_draw
		assert(studio.viewport.get_texture().get_image().save_png(path + "-" + view + ".png") == OK)
	var record := FileAccess.open(path+".json",FileAccess.WRITE)
	record.store_line(JSON.stringify({"person":person.hex,"traits":traits,"held":held}))
	record.close()
	print(path.get_file())
