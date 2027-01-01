extends "housing.gd"
## Shared finishes and optics. Pick the palette before any layout-specific parts.
const SEAL := Color("101923")
const BLACK := Color("070c14")
const IRON := Color("394553")
const STEEL := Color("9faeb6")
const COPPER := Color("cb8051")
const PAINTS := ["a38957", "c1c0b6", "924932", "54706b", "495c6e", "676b4c", "704642", "354449"]
const LAMPS := ["5afaff", "ffa436", "ff4f33", "66ffb7", "9bacff", "fff697"]
var seed: Seedpath.Seed
var enamel: Color
var trim: Color
var lamp: Color


static func enamel_color(part: Seedpath.Seed) -> Color:
	return Color(PAINTS[part.child("enamel").random().below(PAINTS.size())])


static func finish_colors(robot: Seedpath.Seed) -> Dictionary:
	return {
		"enamel": enamel_color(robot),
		"lamp": Color(LAMPS[robot.child("signal").random().below(LAMPS.size())]),
		"trim": Color("778087") if robot.child("metal").random().below(2) else Color("a98558"),
	}


func configure(person: Seedpath.Seed) -> void:
	seed = person.child("robot")
	var colors := finish_colors(seed)
	enamel = colors.enamel
	lamp = colors.lamp
	trim = colors.trim


func choice(key: String, count: int) -> int:
	return seed.child(key).random().below(count)
