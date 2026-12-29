extends "optical.gd"
## A sealed pan/tilt unit on a rotary table. Its power banks and wiring
## travel with the table, inside a stationary glass pressure cover.


func assemble():
	var c := Vector3(0, 0, 59)
	var r := (166 + choice("span", 25))*.482
	var rise := 8. + choice("canopy_rise", 21)
	var banks := 3 + choice("coils", 5)
	var twin := choice("dome_eyes", 2) == 0
	var size := 27. + choice("aperture", 5)
	prepare("dome")
	base(c, r)
	var bearing_id := hinge("Turret", c, Vector3.UP, .34 if twin else .55, Drive.YAW)
	drum(c+Vector3.DOWN*19, r*.82, 8, GRAPHITE, METAL, UP, 16)
	drum(c+Vector3.DOWN*15, r*.75, 4, IRON, METAL, UP, 16)
	collar(c+Vector3.DOWN*14, r*.78, r*.735, 3, trim, UP, 16)
	for i in 12:
		var a := i*TAU/12
		fastener(c+Vector3(cos(a)*r*.684, -13, sin(a)*r*.684), 2.2, UP)
	# The bearing must clear the table even at maximum downward tilt.
	var pivot := c+Vector3(0, 28, -12)
	var half := 42. if twin else size+3
	for side: int in [-1, 1]:
		var yoke := pivot + Vector3.RIGHT*side*(half+5)
		casting(yoke+Vector3.DOWN*14, Vector3(10, 59, 27), 4, enamel)
		bearing(yoke+Vector3.RIGHT*side*4, 12, side)
		drum(yoke+Vector3.LEFT*side*6, 7, 12, TITANIUM, METAL, SIDE)
		plate(yoke+Vector3(0, -18, -14), Vector3(5, 21, 3), 1, GRAPHITE)
		var terminal := c+Vector3(side*r*.46, -14, 35)
		bank(terminal, banks, rise, side)
		var top := terminal + Vector3.UP*(50+rise*.4)
		var plug := c+Vector3(side*14, 28, 27)
		var mid := (top+plug)*.5 + Vector3.UP*(18+rise*.6)
		for j in 2:
			var shift := Vector3.BACK*6*j
			cable(top+shift, mid+shift, plug+shift, trim if j else SEAL)
	casting(c+Vector3(0, 6, 30), Vector3(40, 44, 19), 5, IRON)
	hinge("Trunnion", pivot, Vector3.RIGHT, .23, Drive.PITCH, bearing_id)
	casting(pivot, Vector3(half*2, 47, 40), 9, GRAPHITE)
	var front := pivot + Vector3.FORWARD*20
	if twin:
		camera(front+Vector3.LEFT*16, 25, coating, .71)
		camera(front+Vector3(25, 6, 0), 14, Color("dc6732"), .59)
		plate(front+Vector3(25, -13, -1), Vector3(23, 6, 4), 1.5, SEAL)
		plate(front+Vector3(25, -13, -3), Vector3(15, 1, 1), .4, lamp, LIGHT)
	else:
		drum(pivot, size, 39, IRON)
		camera(front, size, coating, .63, true)
	select_joint(0)
	var profile: Array[Vector3] = []
	for k in 25:
		var a := k*PI/48.
		profile.append(Vector3(r*sin(a), -r*cos(a)-rise, a-PI/2))
	profile[0].x = 1.
	profile.append(Vector3(r, 28, 0))
	loft(c, UP, profile, Color.WHITE, GLASS, 20, Vector2.ZERO, true, false)


func base(c: Vector3, r: float):
	mount(-60)
	drum(c+Vector3.DOWN*52, r*.81, 22, GRAPHITE, METAL, UP, 16)
	drum(c+Vector3.DOWN*42, r*1.02, 18, SEAL, METAL, UP, 20)
	drum(c+Vector3.DOWN*49, r*1.04, 4, trim, METAL, UP, 20)
	drum(c+Vector3.DOWN*33, r*1.055, 7, enamel, PAINT, UP, 20)
	drum(c+Vector3.DOWN*28, r*1.025, 6, GRAPHITE, METAL, UP, 20)
	collar(c+Vector3.DOWN*24, r*1.033, r*.96, 3, TITANIUM, UP, 20)
	var clamps := 8 + 2*choice("clamps", 3)
	for i in clamps:
		var axes := Basis(Vector3.UP, (i+.5)*TAU/clamps)
		var pos := c - axes.z*(r+4) + Vector3.DOWN*37
		casting(pos, Vector3(17, 27, 10), 3, enamel, axes)
		fastener(pos-axes.z*5+Vector3.UP*7, 2.6, axes)
		fastener(pos-axes.z*5+Vector3.DOWN*7, 2.6, axes)
		for j in 4:
			var fin := Basis(Vector3.UP, (i+.8+j*.13)*TAU/clamps)
			plate(c-fin.z*(r*1.02)+Vector3.DOWN*42, Vector3(2.5, 10, 4), 1., IRON, METAL, fin)


func bank(p: Vector3, count: int, rise: float, side: int):
	var h := 50 + rise*.4
	drum(p+Vector3.UP*h*.5, 11, h, SEAL, METAL, UP)
	for i in count:
		var pos := p+Vector3.UP*lerpf(5., h-7, float(i)/(count-1))
		drum(pos, 14, 3, trim, METAL, UP)
		if i == count-1:
			drum(pos+Vector3.DOWN*2, 11.5, 1.5, lamp, LIGHT, UP)
	drum(p+Vector3.UP*(h-2), 9, 6, TITANIUM, METAL, UP)
	rod(p+Vector3.RIGHT*side*12, p+Vector3(side*12, h-5, 0), 2, GRAPHITE)


func cable(a: Vector3, control: Vector3, b: Vector3, color: Color):
	var prev := a
	for i in range(1, 10):
		var t := i/9.
		var point := a.lerp(control, t).lerp(control.lerp(b, t), t)
		var pad := prev.direction_to(point)*.65
		rod(prev-pad, point+pad, 2.3, color)
		prev = point
