extends "instrument.gd"
## A split rangefinder. The two optical pods share a baseline across the bridge.


func assemble() -> void:
	seed = seed.child("hammerhead")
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
		lens(chin - axis.z * 16, 14, lamp, axis)


func hub(p: Vector3, half: float, frame: int):
	var foot := Vector3(0, -61, 65)
	drum(foot, 35, 18, SEAL, METAL, UP)
	drum(foot + Vector3.DOWN * 9, 32, 6, trim, METAL, UP)
	drum(foot + Vector3.UP * 11, 30, 9, IRON, METAL, UP)
	var top := p.y + 23
	plate(Vector3(0, (top-47)*.5, 57), Vector3(half*1.75, top+50, 63), 12, IRON, METAL)
	plate(p, Vector3(half*2, 52, 84), 10, enamel)
	plate(p + Vector3.FORWARD * 41, Vector3(half*1.62, 37, 9), 7, SEAL)
	if frame == 0:
		for i in 5:
			plate(p + Vector3(0, (i-2)*6, -46), Vector3(half*1.25, 3, 4), 1, trim, METAL)
	else:
		drum(p + Vector3.FORWARD * 46, 16, 6, trim)
		drum(p + Vector3.FORWARD * 50, 12, 4, IRON)
		for i in 3:
			drum(p + Vector3((i-1)*6, 0, -53), 2, 3, lamp, LIGHT, Basis.IDENTITY, 3)
	for side: int in [-1, 1]:
		for j: int in [-1, 1]:
			drum(p + Vector3(side*(half-6), j*19, -42), 2.5, 3, STEEL, METAL, Basis.IDENTITY, 2)
	var cap := choice("crown", 3)
	if cap == 1:
		drum(p + Vector3.UP*29, 19, 9, SEAL, METAL, UP)
		drum(p + Vector3.UP*36, 17, 7, lamp, LIGHT, UP)
		drum(p + Vector3.UP*41, 20, 7, trim, METAL, UP)
	elif cap == 2:
		for side: int in [-1, 1]:
			var base := p + Vector3(14*side, 20, 7)
			var tip := base + Vector3(8*side, 38, 3)
			rod(base, tip, 2.5, trim)
			drum(tip, 4, 9, lamp, LIGHT, UP)


func bridge(a: Vector3, b: Vector3, frame: int):
	var path := a.direction_to(b)
	var normal := path.cross(Vector3.UP).normalized() * signf(path.x)
	var crossbar := path * signf(path.x)
	var axes := Basis(crossbar, normal.cross(crossbar), normal)
	var center := (a+b)*.5
	var reach := a.distance_to(b)
	for j: int in [-1, 1]:
		var offset := axes.y * j * 13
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
		plate(center-normal*18, Vector3(reach*.48, 3, 2), 1, lamp, LIGHT, axes)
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
	elif shape == 1:
		plate(p, Vector3(r*2, r*2.38, length), r*.52, enamel)
		plate(face, Vector3(r*1.83, r*2.13, 8), r*.41, SEAL)
	else:
		drum(p, r, length, enamel, PAINT, Basis(Vector3.BACK, PI/8), 2)
		plate(face + Vector3(0, r*.88, 4), Vector3(r*1.5, 6, 44), 2, IRON, METAL)
	drum(rear, r*.78, 13, IRON)
	drum(rear + Vector3.BACK*7, r*.52, 5, trim)
	drum(face, r*.86, 11, SEAL)
	var mount := face + Vector3.FORWARD * 5
	if optics == 0:
		for i in [-1, 1]:
			lens(mount + Vector3.UP * i * r*.4, r*.38, lamp)
	elif optics == 1:
		for j in 3:
			var angle := TAU*j/3.
			lens(mount + Vector3(sin(angle), cos(angle), 0)*r*.46, r*.35, lamp)
	else:
		lens(mount, r*.785, lamp)
