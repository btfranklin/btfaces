extends "optical.gd"
## Coupled barrels on a common rangefinding bridge.


func assemble():
	var width := 166. + choice("span", 25)
	var height := 100. + choice("height", 26)
	var depth := 108. + choice("depth", 31)
	prepare("binocular")
	var spacing := width*.243
	var r := minf(height*.345, width*.19)
	var cut := 13. + choice("cut", 9)
	var shade := choice("visor", 3)
	mount(-height*.5+2)
	casting(Vector3(0, 0, depth*.56), Vector3(width-13, height-12, depth*.88), cut, GRAPHITE)
	casting(Vector3(0, 0, depth-8), Vector3(width-6, height-8, 18), cut, enamel)
	casting(Vector3(0, 0, 24), Vector3(width-7, height-9, 31), cut, SEAL)
	var bridge := Vector3(0, height*.32, 29)
	casting(bridge, Vector3(width*.64, height*.37, 42), 9, IRON)
	for side: int in [-1, 1]:
		var p := Vector3(side*spacing, 0, 0)
		var span := width*.48
		casting(p+Vector3.BACK*19, Vector3(span, height, 45), cut, enamel)
		casting(p, Vector3(span-4, height-5, 14), cut-2, BLACK)
		casting(p+Vector3.FORWARD*6, Vector3(span-8, height-9, 8), cut-4, GRAPHITE)
		for i: int in [-1, 1]:
			for j: int in [-1, 1]:
				fastener(p+Vector3(i*(span*.5-cut-2), j*(height*.5-11), -10), 2.75)
		gimbal("Left" if side < 0 else "Right", p+Vector3.FORWARD*14, r, side)
		var pod := Vector3(side*(width*.5-5), 0, depth*.6)
		var axes := Basis(Vector3.UP, -side*PI/2)
		casting(pod, Vector3(depth*.44, height*.66, 15), 10, enamel, axes)
		bearing(pod-axes.z*7, 22, side)
		for i in 6:
			var x := p.x+(i-2.5)*7
			plate(Vector3(x, height*.5-4, depth*.6), Vector3(4, 45, 10), 1.6, IRON, METAL, UP)
		if shade:
			var guard := p + Vector3(0, height*.5, -4)
			casting(guard, Vector3(span-2*cut+7, 8, 42+23*shade), 3, enamel)
			plate(guard+Vector3(0, -4, -13), Vector3(span-2*cut, 2, 39), .7, SEAL)
	# A knurled collimation drum sits astride the optical baseline.
	var hub := Vector3(0, height*.5, 26)
	drum(hub, 16, 15, SEAL, METAL, UP)
	drum(hub+Vector3.UP*7, 14, 6, trim, METAL, UP)
	drum(hub+Vector3.UP*10, 11, 4, GRAPHITE, METAL, UP)
	for i in 20:
		var frame := Basis(Vector3.UP, TAU*i/20)
		plate(hub+frame.x*15+Vector3.UP*3, Vector3(3, 8, 2.5), .8, IRON, METAL, frame)
	fastener(hub+Vector3.UP*12, 3, UP)
	var signal_plate := Vector3(0, -height*.41, -11)
	casting(signal_plate, Vector3(28, 11, 6), 3, SEAL)
	for i in 3:
		plate(signal_plate+Vector3((i-1)*6, 0, -3), Vector3(3, 2, 1), .35,
				lamp if i == 0 else TITANIUM, LIGHT if i == 0 else METAL)
