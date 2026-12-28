extends "housing.gd"
## Shared finishes and optics. Pick the palette before any layout-specific parts.
const SEAL := Color("101923")
const BLACK := Color("070c14")
const IRON := Color("394553")
const STEEL := Color("9faeb6")
const COPPER := Color("cb8051")
const PAINTS := ["f7ad37", "dbe5d9", "e85635", "72b2a5", "5487b3", "bdc745", "93464f", "2b5461"]
const LAMPS := ["5afaff", "ffa436", "ff4f33", "66ffb7", "9bacff", "fff697"]
var seed: Seedpath.Seed
var enamel: Color
var trim: Color
var lamp: Color


func configure(person: Seedpath.Seed) -> void:
	seed = person.child("robot")
	enamel = Color(PAINTS[choice("enamel", PAINTS.size())])
	lamp = Color(LAMPS[choice("signal", LAMPS.size())])
	trim = STEEL if choice("metal", 2) else COPPER


func choice(key: String, count: int) -> int:
	return seed.child(key).random().below(count)


func lens(center: Vector3, r: float, tint: Color, axes := Basis.IDENTITY):
	# The rear barrel intersects its mounting plate. A stack of retaining
	# rings surrounds the illuminated iris and the dark central aperture.
	var front := center - axes.z * (9 + r*.32)
	var barrel := center.distance_to(front)
	drum(center.lerp(front, .5), r, barrel, IRON, METAL, axes)
	drum(front, r*.98, r*.15, trim, METAL, axes)
	drum(front - axes.z*r*.065, r*.90, r*.14, BLACK, METAL, axes)
	if r > 29:
		for i in 12:
			var a := i*TAU/12
			var pos := front + axes * Vector3(cos(a)*.82, sin(a)*.82, -.139) * r
			plate(pos, Vector3(.08, .036, .04)*r, .6, STEEL if i % 3 == 0 else IRON,
					METAL, axes * Basis(Vector3.BACK, a))
	drum(front - axes.z*r*.115, r*.72, r*.09, tint.darkened(.53), LIGHT, axes)
	drum(front - axes.z*r*.15, r*.65, r*.075, tint, LIGHT, axes)
	drum(front - axes.z*r*.18, r*.55, r*.055, tint.darkened(.49), LIGHT, axes)
	drum(front - axes.z*r*.20, r*.47, r*.05, tint.darkened(.79), LIGHT, axes)
	drum(front - axes.z*r*.216, r*.31, r*.05, BLACK, LIGHT, axes)
	drum(front + axes * Vector3(.225, .26, -.256)*r, r*.126, r*.03, Color.WHITE, LIGHT, axes, 5)
	drum(front + axes * Vector3(-.26, -.33, -.25)*r, r*.06, r*.02, tint, LIGHT, axes, 4)
