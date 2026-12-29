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


func configure(person: Seedpath.Seed) -> void:
	seed = person.child("robot")
	enamel = Color(PAINTS[choice("enamel", PAINTS.size())])
	lamp = Color(LAMPS[choice("signal", LAMPS.size())])
	trim = Color("778087") if choice("metal", 2) else Color("a98558")


func choice(key: String, count: int) -> int:
	return seed.child(key).random().below(count)
