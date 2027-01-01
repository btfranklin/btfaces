extends RefCounted
## Natural pigment shared by scalp, beard and brows, in sRGB.
const Age := preload("hair_age.gd")
const PIGMENT := ["180f0c", "352116", "563222", "825237", "b98554", "dec496"]


static func sample(traits: Dictionary, fraction: float, amount: float, threshold := -1.) -> Color:
	var t := clampf(traits.hair_color + (fraction - .5) * .15, 0, 1) * (PIGMENT.size() - 1)
	var i := mini(int(t), PIGMENT.size() - 2)
	var pigment := Color(PIGMENT[i]).lerp(Color(PIGMENT[i + 1]), t - i)
	var gray := Color("827d79").lerp(Color("e6e1d8"), fraction)
	return pigment.lerp(gray, amount if threshold < 0. else Age.silver(amount,threshold))
