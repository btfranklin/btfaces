extends RefCounted
## Natural pigment shared by scalp, beard and brows, in sRGB.
const Age := preload("hair_age.gd")
const PIGMENT := [Color("180f0c"), Color("352116"), Color("563222"), Color("825237"), Color("b98554"), Color("dec496")]


static func sample(traits: Dictionary, fraction: float, amount: float, threshold := -1.) -> Color:
	var t := clampf(traits.hair_color + (fraction - .5) * .15, 0, 1) * (PIGMENT.size() - 1)
	var i := mini(int(t), PIGMENT.size() - 2)
	var pigment: Color = PIGMENT[i].lerp(PIGMENT[i + 1], t - i)
	var gray := Color("827d79").lerp(Color("e6e1d8"), fraction)
	return pigment.lerp(gray, amount if threshold < 0. else Age.silver(amount,threshold))
