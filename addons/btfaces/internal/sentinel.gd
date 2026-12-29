extends "optical.gd"
## A lighthouse-like instrument stack. A raised bearing separates each pair of decks.
enum Profile { ROUND, OCTAGON, RECTANGLE }
enum Deck { EXHAUST, OPTICAL, BEACON, RADIO, RANGE }
const CENTER := Vector3(0, 0, 64)
var profile: Profile
var radius: float


func assemble() -> void:
	prepare("sentinel")
	profile = choice("section", Profile.size()) as Profile
	radius = 60. + choice("diameter", 22)
	var count := 2 + choice("decks", 4)
	var y := -61.
	drum(CENTER + Vector3.UP * (y-6), 39, 15, SEAL, METAL, UP)
	drum(CENTER + Vector3.UP * y, 48, 6, trim, METAL, UP)
	# Keep the optical tier at the eye line, even on a five-storey head.
	var extras := [Deck.BEACON, Deck.RADIO, Deck.RANGE]
	var decks := [Deck.EXHAUST, Deck.OPTICAL]
	for i in count - 2:
		decks.append(extras.pop_at(choice("order%d" % i, extras.size())))
	var outer := radius
	for i in count:
		var kind: int = decks[i]
		var tall: float = [31., 48., 22., 26., 35.][kind] + choice("thickness%d" % kind, 5)
		var yaw := (choice("turn%d" % kind, 43) - 21.) * PI / 180.
		var r := radius
		if i >= 2:
			r *= .95 - .078 * (i-2) - choice("taper%d" % kind, 14) * .01
		var frame := Basis(Vector3.UP, yaw)
		var p := CENTER + Vector3.UP * (y + tall*.5)
		match kind:
			Deck.EXHAUST:
				vent(p, r, tall, frame)
			Deck.OPTICAL:
				optical_deck(p, r, tall, frame)
			Deck.BEACON:
				hinge("Beacon", p, Vector3.UP, PI, Drive.FOCUS)
				beacon(p, r, tall, frame)
			Deck.RADIO:
				receiver(p, r, tall)
			Deck.RANGE:
				hinge("Rangefinder", p, Vector3.UP, -1.4, Drive.YAW)
				rangefinder(p, r, tall, frame)
		select_joint(0)
		y += tall
		drum(CENTER + Vector3.UP * (y+2.), r*.73, 7, SEAL, METAL, UP)
		drum(CENTER + Vector3.UP * (y+2.), r*.77, 2, trim, METAL, UP)
		y += 5.
		outer = r
	crown(CENTER + Vector3.UP*y, outer)


func section(p: Vector3, frame: Basis, r: float, h: float, color: Color, finish := PAINT):
	match profile:
		Profile.ROUND:
			drum(p, r, h, color, finish, frame * UP)
		Profile.OCTAGON:
			drum(p, r, h, color, finish, frame * Basis(Vector3.UP, PI/8) * UP, 2)
		Profile.RECTANGLE:
			plate(p, Vector3(2*r, 1.67*r, h), r*.29, color, finish, frame * UP)


func apothem(r: float) -> float:
	return r * float([1., cos(PI / 8), .835][profile])


func vent(p: Vector3, r: float, h: float, frame: Basis):
	section(p, frame, r, h, enamel)
	section(p-frame.y*h*.33, frame, r+1., 4., GRAPHITE, METAL)
	section(p+frame.y*h*.38, frame, r+1., 3., trim, METAL)
	var grill := p - frame.z * (apothem(r)-3)
	casting(grill, Vector3(r*1.03, h*.72, 16), 5, SEAL, frame)
	for i in 4:
		var bar := grill + frame.y*(i-1.5)*4 - frame.z*8
		plate(bar, Vector3(r*.71, 1.8, 5), .6, TITANIUM, METAL, frame)
	for side: int in [-1, 1]:
		var ear := p + frame.x * side * (r-5)
		var led := grill+frame.x*side*r*.423-frame.z*8
		plate(led, Vector3(1.5, 5, 1), .45, lamp, LIGHT, frame)
		drum(ear, 13, 17, IRON, METAL, frame * SIDE)
		drum(ear + frame.x * side * 9, 7, 5, trim, METAL, frame * SIDE)
		fastener(ear+frame.x*side*11.5, 4, frame*Basis(Vector3.UP,-side*PI/2))


func optical_deck(p: Vector3, r: float, h: float, frame: Basis):
	var swivel := hinge("Optical", p, Vector3.UP, .75, Drive.YAW)
	section(p, frame, r, h, IRON, METAL)
	section(p+frame.y*(h*.5-4), frame, r+.5, 3., trim, METAL)
	var block := p - frame.z * (apothem(r)-5.)
	var count := 1 + choice("eyes", 3)
	var size := minf(h*.404, r*.74/count)
	casting(block, Vector3(size*2.2*count+13, h*.96, 27), 8, enamel, frame)
	casting(block-frame.z*13, Vector3(size*2.2*count+8, h*.94, 6), 7, GRAPHITE, frame)
	for i in count:
		var pos := block + frame.x * (i-(count-1)*.5)*size*2.2 - frame.z * 16
		collar(pos, size*1.045, size*.92, 4., trim, frame, 8)
		var tint := coating if i == 0 else Color(COATINGS[choice("channel%d"%i, COATINGS.size())])
		camera(pos, size*.95, tint, .68, false, frame)
	if choice("shutter", 2):
		var shade := block + frame.y * (h*.5-1.)
		slide("Shutter", -frame.z * 19., Drive.FOCUS, swivel)
		casting(shade, Vector3(1.74*r, 6, 63), 2, enamel, frame)
		for s: int in [-1, 1]:
			plate(shade+frame.x*s*r*.63+frame.y*3, Vector3(4, 2, 51), .8, IRON, METAL, frame)
		select_joint(swivel)
	for side: int in [-1, 1]:
		for end: int in [-1,1]:
			var bolt := block+frame*Vector3(side*(size*1.1*count-3), end*(h*.47-6), -16)
			fastener(bolt, 2., frame)
		var offset := frame.x * side
		var journal := p + offset * (r-4)
		drum(journal, 20, 15, SEAL, METAL, frame * SIDE)
		drum(journal + offset*8, 15, 7, enamel, PAINT, frame * SIDE)
		drum(journal + offset*12, 8, 3, trim, METAL, frame * SIDE)
		bolt_circle(journal+offset*11.5, 11, 6, 1.6, frame*Basis(Vector3.UP,-side*PI/2))


func beacon(p: Vector3, r: float, h: float, frame: Basis):
	drum(p, r*.86, h, coating.darkened(.61), METAL, UP)
	drum(p, r*.866, 2, lamp, LIGHT, UP)
	for side: int in [-1, 1]:
		section(p + Vector3.UP*side*(h*.5-3), frame, r, 6, enamel)
	var panes := 6 + 2*choice("guards", 5)
	for i in panes:
		var angle := TAU*i/panes
		var bar := p + frame * Vector3(cos(angle), 0, sin(angle))*r*.86
		drum(bar, 2.5, h-4, IRON, METAL, UP, 3)


func receiver(p: Vector3, r: float, h: float):
	drum(p, r*.8, h, SEAL, METAL, UP)
	var fins := 3 + choice("fins", 3)
	for i in fins:
		var shift := (float(i)/(fins-1)-.5)*(h-4)
		drum(p + Vector3.UP*shift, r, 4, trim if i%2 else IRON, METAL, UP)


func rangefinder(p: Vector3, r: float, h: float, frame: Basis):
	section(p, frame, r, h, enamel)
	section(p-frame.y*(h*.5-5), frame, r+1., 4, GRAPHITE, METAL)
	for i in 4:
		var turn := frame * Basis(Vector3.UP, i*PI/2)
		var distance := r if i%2 and profile == Profile.RECTANGLE else apothem(r)
		var port := p - turn.z * (distance-2)
		drum(port, h*.42, 14, SEAL, METAL, turn)
		drum(port-turn.z*7, h*.28, 5, trim, METAL, turn)
		bolt_circle(port-turn.z*7, h*.35, 6, 1.55, turn)
		var corner := frame * Basis(Vector3.UP, PI/4+i*PI/2)
		var edge := p-corner.z*(r if profile == Profile.ROUND else apothem(r))
		if profile == Profile.RECTANGLE:
			edge = p - corner.z*r*1.13
		casting(edge, Vector3(12, h-2, 9), 3., IRON, corner)
		for side: int in [-1,1]:
			fastener(edge-corner.z*4.5+corner.y*side*(h*.5-7), 2.1, corner)
		camera(port-turn.z*9, h*.26, coating, .65, false, turn)


func crown(p: Vector3, r: float):
	drum(p, r*.72, 8, enamel, PAINT, UP)
	bolt_circle(p+Vector3.UP*4, r*.6, 10, 2.3, UP)
	var style := choice("crown", 3)
	if style == 0:
		drum(p+Vector3.UP*6, 20, 8, trim, METAL, UP)
		drum(p+Vector3.UP*13, 13, 12, SEAL, METAL, UP)
		drum(p+Vector3.UP*13, 13.4, 2, lamp, LIGHT, UP)
		drum(p+Vector3.UP*20, 15, 4, IRON, METAL, UP)
		return
	for side: int in [-1, 1]:
		var foot := p + Vector3(side*r*.42, 2, 0)
		var length := 21. + choice("whip%d" % side, 35)
		var tip := foot + Vector3(side*6, length, 0)
		rod(foot, tip, 2, STEEL)
		rod(foot, foot.lerp(tip, .35), 5, IRON)
		rod(foot, foot.lerp(tip,.23), 6., trim)
		drum(tip, 2.5, 8, GRAPHITE, METAL, UP, 4)
	if style == 2:
		drum(p+Vector3.UP*15, 7, 26, trim, METAL, UP)
		plate(p+Vector3.UP*28, Vector3(r*.73, 15, 12), 5, IRON)
		plate(p+Vector3(0, 28, -6), Vector3(r*.62, 1.7, 3), 2, lamp, LIGHT)
