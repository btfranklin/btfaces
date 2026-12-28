extends "instrument.gd"
## A lighthouse-like instrument stack. A raised bearing separates each pair of decks.
enum Profile { ROUND, OCTAGON, RECTANGLE }
enum Deck { EXHAUST, OPTICAL, BEACON, RADIO, RANGE }
const CENTER := Vector3(0, 0, 64)
var profile: Profile
var radius: float


func assemble() -> void:
	seed = seed.child("sentinel")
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
				camera(p, r, tall, frame)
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
	var grill := p - frame.z * (apothem(r)-2)
	plate(grill, Vector3(r*1.05, h*.74, 16), 5, SEAL, METAL, frame)
	for i in 9:
		var bar := grill + frame.x * (i-4)*r*.10 - frame.z * 8
		plate(bar, Vector3(3, h*.53, 4), 1, trim, METAL, frame)
	for side: int in [-1, 1]:
		var ear := p + frame.x * side * (r-5)
		drum(ear, 13, 17, IRON, METAL, frame * SIDE)
		drum(ear + frame.x * side * 9, 7, 5, trim, METAL, frame * SIDE)


func camera(p: Vector3, r: float, h: float, frame: Basis):
	var bearing := hinge("Optical", p, Vector3.UP, .75, Drive.YAW)
	section(p, frame, r, h, IRON, METAL)
	var mount := p - frame.z * (apothem(r)-5.)
	var count := 1 + choice("eyes", 3)
	var size := minf(h*.45, r*.74/count)
	plate(mount, Vector3(size*2.2*count+9, h*.96, 27), 10, enamel, PAINT, frame)
	for i in count:
		var pos := mount + frame.x * (i-(count-1)*.5)*size*2.2 - frame.z * 12
		lens(pos, size, lamp, frame)
	if choice("shutter", 2):
		var shade := mount + frame.y * (h*.5-2.)
		slide("Shutter", -frame.z * 19., Drive.FOCUS, bearing)
		plate(shade, Vector3(1.74*r, 6, 63), 2, trim, METAL, frame)
		select_joint(bearing)
	for side: int in [-1, 1]:
		var offset := frame.x * side
		var journal := p + offset * (r-4)
		drum(journal, 20, 15, SEAL, METAL, frame * SIDE)
		drum(journal + offset*8, 15, 7, enamel, PAINT, frame * SIDE)
		drum(journal + offset*12, 8, 3, trim, METAL, frame * SIDE)


func beacon(p: Vector3, r: float, h: float, frame: Basis):
	drum(p, r*.86, h, lamp, LIGHT, UP)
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
	for i in 4:
		var turn := frame * Basis(Vector3.UP, i*PI/2)
		var distance := r if i%2 and profile == Profile.RECTANGLE else apothem(r)
		var port := p - turn.z * (distance-2)
		drum(port, h*.42, 14, SEAL, METAL, turn)
		drum(port-turn.z*7, h*.28, 5, trim, METAL, turn)
		drum(port-turn.z*10, h*.2, 3, lamp, LIGHT, turn)


func crown(p: Vector3, r: float):
	drum(p, r*.72, 8, enamel, PAINT, UP)
	var style := choice("crown", 3)
	if style == 0:
		drum(p+Vector3.UP*6, 20, 8, trim, METAL, UP)
		drum(p+Vector3.UP*13, 13, 12, lamp, LIGHT, UP)
		drum(p+Vector3.UP*20, 15, 4, IRON, METAL, UP)
		return
	for side: int in [-1, 1]:
		var foot := p + Vector3(side*r*.42, 2, 0)
		var length := 21. + choice("whip%d" % side, 35)
		var tip := foot + Vector3(side*6, length, 0)
		rod(foot, tip, 2, STEEL)
		rod(foot, foot.lerp(tip, .35), 5, IRON)
		drum(tip, 4, 8, lamp, LIGHT, UP, 4)
	if style == 2:
		drum(p+Vector3.UP*15, 7, 26, trim, METAL, UP)
		plate(p+Vector3.UP*28, Vector3(r*.73, 15, 12), 5, IRON)
		plate(p+Vector3(0, 28, -6), Vector3(r*.62, 5, 3), 2, lamp, LIGHT)
