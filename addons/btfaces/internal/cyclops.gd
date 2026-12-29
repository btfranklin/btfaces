extends "optical.gd"
## Single long-focus camera in a cut-back, shock-mounted casing.


func assemble():
	var half := 71. + choice("span", 25)*.5
	var depth := 108. + choice("depth", 31)
	var cut := 27. + choice("corners", 21)
	prepare("cyclops")
	var r := half*(.59 + choice("diameter", 10)*.01)
	var body := Vector3(half*2, half*1.92, depth-24)
	casting(Vector3(0, 0, (depth+24)/2), body-Vector3(7, 7, 0), cut, GRAPHITE)
	casting(Vector3(0, 0, depth-8), Vector3(body.x-3, body.y-3, 13), cut, enamel)
	casting(Vector3(0, 0, depth), Vector3(body.x-28, body.y-28, 12), cut*.78, SEAL)
	casting(Vector3(0, 0, 20), Vector3(body.x, body.y, 35), cut, enamel)
	casting(Vector3(0, 0, 3), Vector3(body.x-9, body.y-9, 10), cut-3, SEAL)
	casting(Vector3(0, 0, -2), Vector3(body.x-13, body.y-13, 6), cut-5, GRAPHITE)
	var socket := Vector3(0, 0, -8)
	drum(socket+Vector3.BACK*3, r*1.23, 6, IRON, METAL, Basis.IDENTITY, 16)
	gimbal("Eye", socket, r)
	mount(-half*.94)
	var style := choice("rails", 3)
	if style == 2:
		var guard := Vector3(0, half*.96+1, -5)
		casting(guard, Vector3(half*1.19, 9, 67), 4, enamel)
		casting(guard+Vector3(0, -4, -15), Vector3(half*1.07, 4, 35), 1.8, SEAL)
		for j: int in [-1, 1]:
			fastener(guard+Vector3(j*half*.41, 4.5, 16), 3., UP)
	var hub := 21. + choice("hub", 10)
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			fastener(Vector3(side*(half-13), end*(half-cut-3), -5), 3.1)
			fastener(Vector3(side*(half-cut-4), end*(half*.96-13), -5), 3.1)
		var p := Vector3(side*half, 0, depth*.56)
		var axes := Basis(Vector3.UP, -side*PI/2)
		casting(p, Vector3(64, 70, 18), 14, enamel, axes)
		bearing(p-axes.z*9, hub, side)
		for sign_y: int in [-1, 1]:
			if style == 0 and sign_y < 0:
				continue
			var ledge := Vector3(side*(half-cut*.5), sign_y*(half*.96-cut*.5), 23)
			var slope := Basis(Vector3.BACK, -side*sign_y*PI/4)
			casting(ledge, Vector3(cut*1.15, 11, 57+style*10), 4, enamel, slope)
			plate(ledge+Vector3.FORWARD*(29+style*5), Vector3(cut*.74, 3, 2), 1,
					ACCENT if sign_y > 0 else SEAL, PAINT, slope)
	# Finned heat exchanger running from the top hatch to the rear plug.
	var crown := Vector3(0, half*.96-4, depth*.57)
	var span := half-cut+4
	casting(crown, Vector3(span*2, 62, 9), 6, SEAL, UP)
	for i in 9:
		plate(crown+Vector3((i-4)*span*.19, 4, 0), Vector3(3, 48, 9+style*3), 1.4, IRON, METAL, UP)
	for i in 3:
		plate(Vector3((i-1)*6, -half*.96+12, -5.5), Vector3(4, 1.8, 1.4), .4,
				lamp if i == 0 else TITANIUM, LIGHT if i == 0 else METAL)
