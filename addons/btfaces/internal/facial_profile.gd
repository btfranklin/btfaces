extends RefCounted
## An artistic morph layered over a person's existing measurements.
## Each pair gives the shift at the masculine and feminine ends. The
## neutral model already has a prominent supraorbital ridge and jaw.
const SHAPE := {
	"width": Vector2(.36, -.39), "length": Vector2(.55, -.72),
	"jaw": Vector2(.83, -1.06), "chin": Vector2(.35, .13),
	"cheeks": Vector2(-.26, .24), "opening": Vector2(-.26, .69),
	"tilt": Vector2(-.12, .33), "brow": Vector2(.78, -1.42),
	"nose_length": Vector2(.54, -.67), "nose_width": Vector2(.35, -.68),
	"nose_tip": Vector2(.32, -.25), "lips": Vector2(-.21, .53),
}
const OUTLINE := {
	"forehead_slope": Vector2(.37, -.58), "cheek_fullness": Vector2(-.18, .25),
	"nasal_bridge": Vector2(.25, -.32), "jaw_angle": Vector2(.44, -.34),
	"chin_shape": Vector2(.39, -.36),
}


static func strength(traits: Dictionary) -> float:
	return traits.facial_profile * smoothstep(13., 18., traits.age_years)


# Reduce the shift near each limit so two broad or narrow faces stay distinct.
static func shift(base: float, pair: Vector2, amount: float, limit: float) -> float:
	var delta := (pair.x if amount < 0. else pair.y) * absf(amount)
	return base + delta * (1. - maxf(0., signf(delta) * base / limit))


static func outline(traits: Dictionary) -> Dictionary:
	var amount := strength(traits)
	if amount == 0.:
		return traits
	var result := traits.duplicate()
	for key in OUTLINE:
		result[key] = shift(traits[key], OUTLINE[key], amount, 1.)
	return result


# Smooth transitions between features the linear measurements do not cover.
# Coordinates are mm in the neutral eye frame. Keep lids, ear attachments,
# lips and the neck out of the displacement field.
static func displacement(p: Vector3) -> Vector3:
	var x := absf(p.x)
	var side := signf(p.x)
	var front := 1. - smoothstep(9., 60., p.z)
	if front == 0.:
		return Vector3.ZERO
	var ridge := exp(-pow((p.y - 14.) / 11., 2.)) * smoothstep(6., 13., p.y)
	ridge *= 1. - smoothstep(29., 56., x)
	var pad := exp(-pow((p.y + 50.) / 35., 2.) - pow((x - 38.) / 29., 2.))
	pad *= smoothstep(8., 29., -p.y) * smoothstep(14., 36., x)
	var jaw := smoothstep(49., 96., -p.y) * (1. - smoothstep(95., 131., -p.y))
	var taper := smoothstep(7., 37., x) * smoothstep(72., 113., x - p.y)
	var chin := smoothstep(78., 109., -p.y) * (1. - smoothstep(109., 130., -p.y))
	var angle := smoothstep(23., 56., x)
	return front * Vector3(side * (.35 * pad - 2.3 * jaw * taper),
			.3 * pad + 2.1 * jaw * angle + 1.1 * chin,
			1.5 * ridge - 1.55 * pad)
