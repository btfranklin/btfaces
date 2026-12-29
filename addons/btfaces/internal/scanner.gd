extends "optical.gd"
## A line scanner on a linear bearing, with a collimator on the moving shoe.


func assemble():
	var width := 178. + choice("span", 25)
	var height := 91. + choice("height", 26)
	var depth := 108. + choice("depth", 31)
	var band := 18. + choice("band", 14)
	var count := 23 + 2*choice("pixels", 7)
	var offset := choice("hotspot", 5) - 2
	prepare("scanner")
	var cut := 12. + choice("chamfer", 11)
	var mid := Vector3(0, 0, depth*.5)
	casting(mid, Vector3(width-12, height-9, depth), cut, GRAPHITE)
	casting(Vector3(0, 0, depth-13), Vector3(width-4, height-3, 20), cut, enamel)
	casting(Vector3(0, 0, 18), Vector3(width, height, 37), cut, enamel)
	casting(Vector3.ZERO, Vector3(width-7, height-8, 11), cut-2, BLACK)
	casting(Vector3(0, 0, -6), Vector3(width-11, height-13, 7), cut-3, IRON)
	mount(-height*.5+3)
	var hood := 31. + choice("shade", 20)
	var crown := Vector3(0, height*.5-3, 29-hood*.5)
	casting(crown, Vector3(width-cut*2, 11, hood+34), 5, enamel)
	casting(crown+Vector3(0, -5, -17), Vector3(width-cut*2-8, 4, hood), 1.5, SEAL)
	for side: int in [-1, 1]:
		var p := Vector3(side*width*.485, 0, depth*.57)
		var frame := Basis(Vector3.UP, -side*PI/2)
		casting(p, Vector3(depth*.49, height*.7, 13), 12, enamel, frame)
		bearing(p-frame.z*6, height*.235, side)
		for j: int in [-1, 1]:
			fastener(Vector3(side*(width*.5-cut-5), j*(height*.5-14), -9.5), 2.8)
			fastener(crown+Vector3(side*(width*.5-cut-9), 5.5, j*hood*.39), 2.6, UP)
	var fins := 9 + choice("cooling", 6)
	for i in fins:
		var x := (i-(fins-1)*.5)*7
		plate(Vector3(x, height*.5-3, depth*.6), Vector3(4, 49, 13), 1.6, TITANIUM, METAL, UP)
	_track(width-31, band, count, offset)
	for i in 15:
		plate(Vector3((i-7)*6, -height*.5+14, -10), Vector3(3.5, 6, 2), .9, SEAL)


func _track(length: float, band: float, count: int, offset: int):
	var p := Vector3(0, 1, -12)
	var pitch := (length-12)/count
	casting(p, Vector3(length+11, band+18, 9), 7, GRAPHITE)
	casting(p+Vector3.FORWARD*4, Vector3(length, band+6, 7), 5, BLACK)
	for edge: int in [-1, 1]:
		var rail := p + Vector3(0, edge*(band*.5+2), -8)
		rod(rail+Vector3.LEFT*length*.48, rail+Vector3.RIGHT*length*.48, 1.3, trim)
		for end: int in [-1, 1]:
			fastener(rail+Vector3(end*(length*.5+1), 0, 3.5), 2.)
	for i in count:
		var cell := p + Vector3((i-(count-1)*.5)*pitch, 0, -8)
		plate(cell, Vector3(.86*pitch, band-3, 2), .65, coating.darkened(.71), METAL)
		plate(cell+Vector3.FORWARD*1.1, Vector3(.89*pitch, 1., .5), .16, lamp*.52, LIGHT)
		var tick := cell + Vector3(0, band*.5+5, 3.4)
		plate(tick, Vector3(.7, 3.4 if i%5 == 0 else 1.5, .5), .2, INK)
	var r := band*.36
	var stroke := length*.5 - r - 7. - absf(offset*pitch)
	slide("Sweep", Vector3.LEFT*stroke, Drive.YAW)
	var shoe := p + Vector3(offset*pitch, 0, -11)
	casting(shoe, Vector3(r*2+6, band+8, 6), 3, trim)
	casting(shoe+Vector3.FORWARD*3, Vector3(r*2+4, band+4, 5), 3, GRAPHITE)
	camera(shoe+Vector3.FORWARD*6, r, coating, .74)
	for side: int in [-1, 1]:
		plate(shoe+Vector3(0, side*band*.47, -6), Vector3(r, 1.6, 2), .6, lamp, LIGHT)
	select_joint(0)
