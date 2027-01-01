extends SceneTree
## Matched portraits at fixed ages. Use the same driver for the previous pair
## with --reference, which samples the unmodified person once at each age.
const Studio := preload("res://examples/face_workshop/studio.gd")
const AGES := [25,40,55,70,85]
const PARAMETERS := ["sun","hardship","weight","nutrition","training","health","recovery"]
var stage := Studio.new()
var faces := BTFaces.new()
var people := Seedpath.create(2857927792).child("person")
var out: String
var previous := false


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	out = args[0].path_join("paths")
	previous = "--reference" in args
	assert(DirAccess.make_dir_recursive_absolute(out) == OK)
	stage.stretch = false
	stage.viewport.transparent_bg = false
	stage.camera.environment.background_color = Color("232d3a")
	root.add_child(stage)
	await process_frame
	stage.viewport.size = Vector2i(384,424)
	stage.orient(1)
	stage.camera.size = .435
	stage.pivot.position = Vector3(.029, Studio.CENTER_Y + .035, 0)
	var timeline := []
	if not previous:
		var script = load("res://addons/btfaces/internal/history.gd")
		for keys in script.examples().values():
			timeline.append(script.new(keys))
	for id in range(int(args[1]),25,int(args[2])):
		for age in AGES:
			if previous:
				await shoot(id,age,"prior",{})
			else:
				await shoot(id,age,"off",{})
				for i in timeline.size():
					await shoot(id,age,["shelter","outdoor","recovery"][i],timeline[i].sample(age))
		if "--pilot" in args:
			break
	if not previous and int(args[1]) == 0:
		for field in PARAMETERS:
			for step in 5:
				var values := {}
				values[field] = step*.5-1. if field in ["weight","training"] else step*.25
				if field == "recovery":
					values.health = .12
				await shoot(14,55,"%s-%d" % [field,step],values)
	stage.free()
	quit()


func shoot(id: int, years: int, name: String, input: Dictionary):
	var path := out.path_join("%02d-%d-%s" % [id,years,name])
	if FileAccess.file_exists(path+".json"):
		return
	var person := people.child("port/%02d" % id)
	var edits := BTFaces.Controls.new()
	edits.age_years = years
	edits.hair_style = "crew"
	edits.hair_length = .12
	edits.beard_style = "clean"
	if not previous:
		edits.set("history",input)
	var head := faces.generate_portrait(person,edits,0)
	assert(head != null,faces.last_error)
	stage.replace_head(head)
	stage.refresh()
	await RenderingServer.frame_post_draw
	assert(stage.viewport.get_texture().get_image().save_png(path+".png") == OK)
	var data := FileAccess.open(path+".json",FileAccess.WRITE)
	data.store_line(JSON.stringify({"id":id,"age":years,"person":person.hex,"input":input,
			"pigment":head.skin_color.to_html(false),"traits":faces.get_traits(person,edits)}))
	data.close()
	print(path.get_file())
