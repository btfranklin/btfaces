extends SceneTree
## Signed motion projected onto the sparse fullness fields, in millimeters.
const REGIONS := ["temple_volume","cheek_pad_volume","jowl_volume"]
const STRESS := {"weight":-1.,"nutrition":0.,"health":0.,"sun":1.,"hardship":1.}
var faces := BTFaces.new()
var controls := BTFaces.Controls.new()
var report: FileAccess
var failures := 0


func _initialize():
	var people := Seedpath.create(2857927792).child("person")
	report = FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_csv_line(["person","age","path","temple_mm","pad_mm","jowl_mm","max_mm","color","folds"])
	faces.generate_mesh(people.child("port/00"))
	var keys := BTFaces.History.examples()
	for i in 125:
		var name := "port/%02d" % i if i < 25 else "check/%03d" % (i-25)
		var seed := people.child(name)
		for age in [6,55,70,85] if i < 25 else [85]:
			controls.age_years = age
			controls.history = {}
			var base := faces.generate_vertices(seed,controls)
			if i < 25:
				for key in keys:
					controls.history = BTFaces.History.new(keys[key]).sample(age)
					measure(seed,name,key,base)
			controls.history = STRESS
			measure(seed,name,"Lean limit",base)
			controls.history = {"weight":1.,"sun":1.}
			measure(seed,name,"Full limit",base)
		if i%10 == 0:
			print(name," · ",failures," folds")
	report.close()
	print("History measurements · ",failures," reversed triangles")
	quit(1 if failures else 0)


func measure(seed: Seedpath.Seed, id: String, path: String, base: PackedVector3Array):
	var points := faces.generate_vertices(seed,controls)
	var row := [id,str(controls.age_years),path]
	for key in REGIONS:
		var field = faces._aging.volume[key]
		var total := 0.
		var weight := 0.
		for j in field.indices.size():
			var index: int = field.indices[j]
			var offset: Vector3 = field.offsets[j]
			total += offset.dot(points[index]-base[index])
			weight += offset.length()
		row.append(str(total*1000./weight))
	var biggest := 0.
	for j in points.size():
		biggest = maxf(biggest,points[j].distance_to(base[j]))
	var skin = faces._surfaces.surfaces[0]
	var indices: PackedInt32Array = skin.indices
	var source: PackedInt32Array = skin.source
	var folds := 0
	for j in range(0,indices.size(),3):
		var a := source[indices[j]]
		var b := source[indices[j+1]]
		var c := source[indices[j+2]]
		var before := (base[b]-base[a]).cross(base[c]-base[a])
		var after := (points[b]-points[a]).cross(points[c]-points[a])
		if not after.is_finite() or before.dot(after) <= 0.:
			if failures < 12:
				print(id," ",controls.age_years," ",path," ",[a,b,c])
			folds += 1
			failures += 1
	var color := BTFaces.Surfaces.skin_color(faces.get_traits(seed,controls))
	report.store_csv_line(row+[str(biggest*1000.),color.to_html(false),str(folds)])
