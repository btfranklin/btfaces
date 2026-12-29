extends "optical.gd"
## A split rangefinder. The two optical pods share a baseline across the bridge.


func assemble() -> void:
	prepare("hammerhead")
	var span := 91. + choice("span", 30)
	var bend := choice("bend", 3)
	var sweep := 22. + choice("setback", 30) if bend == 1 else 0.
	var drop := 17. + choice("droop", 25) if bend == 2 else 0.
	var frame := choice("frame", 3)
	var half := 24. + choice("bearing", 14)
	var size := minf(154. - span, 26. + choice("barrel", 14))
	var housing := choice("shell", 3)
	var joint := Vector3(0, drop, 44)
	hub(joint, half, frame)
	for side: int in [-1, 1]:
		var end := Vector3(side * span, 0, 44 + sweep)
		var start := joint + Vector3.RIGHT * side * (half - 5)
		bridge(start, end, frame)
		var optics := choice("pod%d" % side, 4)
		var suffix := "Left" if side < 0 else "Right"
		var pan := hinge("Pod" + suffix, end, Vector3.UP, .31, Drive.YAW)
		var converge := hinge("Range" + suffix, end, Vector3.UP, side * .16, Drive.FOCUS, pan)
		hinge("Elevation" + suffix, end, Vector3.RIGHT, .26, Drive.PITCH, converge)
		pod(end, size, housing, optics, sweep)
		select_joint(0)
	if choice("survey", 3):
		var axis := Basis(Vector3.RIGHT, -.55)
		var chin := Vector3(0, -35, 31)
		hinge("Survey", chin, Vector3.RIGHT, -.35, Drive.FOCUS)
		drum(chin, 18, 35, IRON, METAL, axis)
		collar(chin - axis.z*16, 19, 14, 6, trim, axis)
		camera(chin - axis.z*17, 14, coating, .68, false, axis)


func hub(p: Vector3, half: float, frame: int):
	var foot := Vector3(0, -61, 65)
	drum(foot, 35, 18, SEAL, METAL, UP)
	drum(foot + Vector3.DOWN * 9, 32, 6, trim, METAL, UP)
	drum(foot + Vector3.UP * 11, 30, 9, IRON, METAL, UP)
	var top := p.y + 23
	plate(Vector3(0, (top-47)*.5, 57), Vector3(half*1.75, top+50, 63), 12, IRON, METAL)
	casting(p, Vector3(half*2, 52, 84), 10, enamel)
	casting(p+Vector3.BACK*15, Vector3(half*2+2, 54, 7), 11, GRAPHITE)
	casting(p+Vector3.UP*25, Vector3(half*1.56, 5, 65), 2, GRAPHITE)
	plate(p + Vector3.FORWARD * 41, Vector3(half*1.62, 37, 9), 5, SEAL)
	if frame == 0:
		plate(p + Vector3(0, 0, -48.2), Vector3(half*.44, 2, 1), .45, lamp, LIGHT)
		for i in 5:
			plate(p + Vector3(0, (i-2)*6, -46), Vector3(half*1.25, 3, 4), 1, trim, METAL)
	else:
		drum(p + Vector3.FORWARD * 46, 16, 6, trim)
		drum(p + Vector3.FORWARD * 50, 12, 4, IRON)
		for i in 3:
			drum(p + Vector3((i-1)*6, 0, -53), 2, 3, lamp, LIGHT, Basis.IDENTITY, 3)
	for side: int in [-1, 1]:
		for j: int in [-1, 1]:
			fastener(p + Vector3(side*(half-7), j*17, -42), 2.4)
	var cap := choice("crown", 3)
	if cap == 1:
		drum(p + Vector3.UP*29, 19, 9, SEAL, METAL, UP)
		drum(p + Vector3.UP*36, 17, 7, GRAPHITE, METAL, UP)
		drum(p + Vector3.UP*36, 17.1, 1.6, lamp, LIGHT, UP)
		drum(p + Vector3.UP*41, 20, 7, trim, METAL, UP)
	elif cap == 2:
		for side: int in [-1, 1]:
			var base := p + Vector3(14*side, 20, 7)
			var tip := base + Vector3(3*side, 28, 3)
			rod(base, tip, 2.5, trim)
			rod(base, base.lerp(tip, .51), 5, SEAL)
			drum(tip, 3, 7, IRON, METAL, UP)


func bridge(a: Vector3, b: Vector3, frame: int):
	var path := a.direction_to(b)
	var normal := path.cross(Vector3.UP).normalized() * signf(path.x)
	var crossbar := path * signf(path.x)
	var axes := Basis(crossbar, normal.cross(crossbar), normal)
	var center := (a+b)*.5
	var reach := a.distance_to(b)
	for j: int in [-1, 1]:
		var offset := axes.y * j * 13
		rod(a+offset, a.lerp(b,.28)+offset, 6, GRAPHITE)
		rod(a.lerp(b,.22)+offset, a.lerp(b,.28)+offset, 6.4, TITANIUM)
		rod(a + offset, b + offset, 4.5, trim)
	if frame == 0:
		var count := roundi(reach/15.)
		var start := a + axes.y * 13
		for i in count:
			var next := a.lerp(b, float(i+1)/count) + axes.y * (13 if i%2 else -13)
			rod(start, next, 3.2, enamel, PAINT)
			start = next
		rod(a + normal*13, b + normal*13, 3.5, IRON)
	elif frame == 1:
		plate(center, Vector3(reach+4, 29, 32), 5, enamel, PAINT, axes)
		plate(center-normal*16, Vector3(reach*.72, 10, 3), 3, SEAL, METAL, axes)
		plate(center-normal*18, Vector3(reach*.48, 2, 2), .6, ACCENT, PAINT, axes)
	else:
		rod(a, b, 8, SEAL)
		for i in 5:
			drum(a.lerp(b, .12+i*.125), 10, 4, enamel, PAINT, axes * SIDE)


func pod(center: Vector3, r: float, shape: int, optics: int, sweep: float):
	var length := 65. + sweep * .52 + choice("reach", 24)
	var face := center - Vector3.BACK * length * .56
	var rear := face + Vector3.BACK * length
	var p := (face+rear)*.5
	if shape == 0:
		drum(p, r, length, enamel, PAINT)
		drum(face + Vector3.BACK * 9, r+1, 7, trim)
		drum(face + Vector3.BACK * 13, r+1, 3, SEAL)
		for i in 4:
			drum(rear - Vector3.BACK * (5+5*i), r+1.5, 2, IRON)
	elif shape == 1:
		casting(p, Vector3(r*2, r*2.38, length), r*.52, enamel)
		for side: int in [-1,1]:
			for j: int in [-1,1]:
				fastener(face+Vector3(side*r*.54, j*r*.87, -4), 2)
		plate(face, Vector3(r*1.83, r*2.13, 8), r*.41, SEAL)
	else:
		drum(p, r, length, enamel, PAINT, Basis(Vector3.BACK, PI/8), 2)
		plate(face + Vector3(0, r*.88, 4), Vector3(r*1.5, 6, 44), 2, IRON, METAL)
	# A rear service band and longitudinal guards tie the end caps together.
	if shape == 1:
		casting(rear-Vector3.BACK*8, Vector3(2*r+2, 2.38*r+2, 6), r*.52, GRAPHITE)
	else:
		var turn := Basis(Vector3.BACK, PI/8) if shape == 2 else Basis.IDENTITY
		drum(rear-Vector3.BACK*8, r+1.5, 6, GRAPHITE, METAL, turn, 2 if shape == 2 else 8)
	for side: int in [-1, 1]:
		var x := r*(.91 if shape == 2 else 1.)
		var frame := Basis(Vector3.UP, -side*PI/2)
		var panel := p-frame.z*x
		casting(panel, Vector3(length*.55, 18, 6), 3, GRAPHITE, frame)
		for i in 5:
			plate(panel-frame.z*3+frame.x*(i-2)*5, Vector3(2.7, 11, 3), .9, TITANIUM, METAL, frame)
	drum(rear, r*.78, 13, IRON)
	var hinge_point := p+Vector3.UP*(r if shape != 1 else r*1.18)
	drum(hinge_point, r*.46, 7, GRAPHITE, METAL, UP)
	drum(hinge_point+Vector3.UP*3, r*.38, 4, trim, METAL, UP)
	fastener(hinge_point+Vector3.UP*5, 3., UP)
	collar(face + Vector3.FORWARD*4, r*.895, r*.825, 6., trim)
	bolt_circle(face + Vector3.FORWARD*7, r*.86, 8, r*.035)
	drum(rear + Vector3.BACK*7, r*.52, 5, trim)
	drum(face, r*.86, 11, SEAL)
	var port := face + Vector3.FORWARD * 5
	if optics == 0:
		for i in [-1, 1]:
			camera(port + Vector3.UP*i*r*.4, r*.38, coating if i > 0 else Color("cd6a37"), .68)
	elif optics == 1:
		for j in 3:
			var angle := TAU*j/3.
			var pos := port + Vector3(sin(angle), cos(angle), 0)*r*.46
			camera(pos, r*.35, coating if j else Color("cd6a37"), .68)
	else:
		camera(port, r*.785, coating, .67, true)
