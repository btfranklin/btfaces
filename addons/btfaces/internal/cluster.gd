extends "optical.gd"
## Stabilized objective and an independently indexed multispectral wheel.


func assemble():
	var side := 1 if choice("handedness", 2) else -1
	var count := 2 + choice("rangefinders", 3)
	var width := 174. + choice("span", 25)
	var height := 110. + choice("height", 26)
	var depth := 108. + choice("depth", 31)
	prepare("cluster")
	var size := Vector3(width, height, 28)
	var cut := 13. + choice("chamfer", 15)
	var clearance := height*.5 - width*.198 - 19
	var rise := maxf(choice("offset", 14)-6., -clearance)
	casting(Vector3(0, 0, depth*.54), Vector3(width-12, height-12, depth*.91), cut, GRAPHITE)
	casting(Vector3(0, 0, depth-9), size-Vector3(6, 6, 11), cut, enamel)
	casting(Vector3(0, 0, 14), size, cut, enamel)
	casting(Vector3.ZERO, size-Vector3(8, 8, 17), cut-2, BLACK)
	casting(Vector3(0, 0, -5), size-Vector3(12, 12, 8), cut-3, IRON)
	var main := Vector3(-side*width*.213, 0, -18)
	gimbal("Primary", main, minf(width*.202, (height-18)*.412))
	var wheel := Vector3(side*width*.265, rise, -18)
	carrier(wheel, width*.19, count, side)
	mount(-height*.5+3)
	for end: int in [-1, 1]:
		var p := Vector3(end*(width*.5-6), 0, depth*.59)
		var axes := Basis(Vector3.UP, -end*PI/2)
		casting(p, Vector3(depth*.56, height-27, 12), 10, enamel, axes)
		casting(p-axes.z*6, Vector3(depth*.46, height-39, 6), 9, SEAL, axes)
		for i in 10:
			var fin := p-axes.z*10+Vector3.UP*(i-4.5)*(height-53)/10
			plate(fin, Vector3(depth*.39, 3.2, 8), 1.6, TITANIUM, METAL, axes)
		for j: int in [-1, 1]:
			fastener(Vector3(end*(width*.5-14), j*(height*.5-cut-4), -15), 2.7)
			fastener(Vector3(end*(width*.5-cut-4), j*(height*.5-12), -15), 2.7)
		var rail := Vector3(end*width*.29, height*.5, depth*.5)
		casting(rail, Vector3(20, depth*.78, 13), 5, enamel, UP)
		for j: int in [-1, 1]:
			fastener(rail + Vector3(0, 6.5, j*depth*.31), 3, UP)
	var panel := Vector3(side*width*.203, -height*.5+13, -16)
	var badge := Vector3(-side*4, height*.5-15, -15.6)
	casting(badge, Vector3(34, 10, 2), 1.5, GRAPHITE)
	var serial := choice("serial", 65536)
	for i in 16:
		var bar_width := .5 if (serial >> i) & 1 else 1.1
		plate(badge+Vector3((i-7.5)*1.5, 0, -1), Vector3(bar_width, 5, .35), .2, INK)
	# A sun shield or a raised alignment rail over the primary camera.
	var guard := choice("guard", 3)
	if guard == 1:
		var shade := Vector3(main.x, height*.5+1, 1)
		casting(shade, Vector3(width*.45, 9, 68), 4, enamel)
		casting(shade+Vector3(0, -4, -18), Vector3(width*.4, 4, 29), 1.8, SEAL)
	elif guard == 2:
		for i in 6:
			casting(Vector3(0, height*.5-3, 9+i*14), Vector3(61, 10, 7), 4, IRON)
	plate(panel, Vector3(43, 8, 4), 2, SEAL)
	for i in 6:
		plate(panel+Vector3((i-2.5)*6, 0, -2), Vector3(3, 3, 1), .5,
				lamp if i == 0 else GRAPHITE, LIGHT if i == 0 else METAL)


func carrier(p: Vector3, r: float, count: int, side: int):
	drum(p, r*1.04, 11, SEAL)
	collar(p+Vector3.FORWARD*4, r*1.04, r*.962, 6, trim)
	hinge("Rangefinder", p, Vector3.BACK, side*TAU/count, Drive.FOCUS)
	var face := p + Vector3.FORWARD*9
	drum(p+Vector3.FORWARD*4, r*.945, 10, GRAPHITE, METAL, Basis.IDENTITY, 14)
	var phase := PI/2 if count == 2 else PI/4 if count == 4 else 0.
	var radius: float = r*[.415, .381, .336][count-2]
	var spacing: float = r*[.485, .49, .514][count-2]
	for i in count:
		var a := TAU*i/count+phase
		var pos := face + Vector3(cos(a)*side, sin(a), 0)*spacing
		var coating_id := choice("filter%d"%i, COATINGS.size())
		var tint := Color(COATINGS[coating_id]) if i else Color("eb5528")
		drum(pos, radius*1.05, 3, TITANIUM)
		camera(pos + Vector3.FORWARD, radius, tint, .64 if i else .77)
		var gap := a + PI/count
		fastener(face + Vector3(cos(gap)*side, sin(gap), 0)*r*.815, 1.95)
	fastener(face, 2.3)
	select_joint(0)
