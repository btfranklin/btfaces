extends RefCounted
## Artistic soft-tissue changes in the neutral, eye-centered frame.
## Adult masks bind once to the reference. Childhood reshapes the fitted face.

# Reuse the sparse, reference-bound displacement representation of contours.
const Field := preload("contours.gd").Field
var volume := {}
var gum := Field.new()
var indices := PackedInt32Array()
var cheeks := PackedVector3Array()
var eyes := PackedVector3Array()
var lower := PackedVector3Array()
var late_eyes := PackedVector3Array()
var late_mid := PackedVector3Array()
var late_jaw := PackedVector3Array()


static func bell(x: float, y: float) -> float:
	return exp(-(x * x + y * y))


func _init(rest: PackedVector3Array) -> void:
	for key in BTFaces.VOLUME_REGIONS:
		volume[key] = Field.new()
	# The upper gum extends into the cheek beside the molars. Tuck its
	# outer rim inward as the soft tissue recedes, above the tooth line.
	for i in range(14062, 17039):
		var p := rest[i] * 1000.
		var rim := smoothstep(11., 25., absf(p.x)) * smoothstep(-62., -50., p.y)
		rim *= 1. - smoothstep(-3., 7., p.z)
		gum.bind(i, Vector3(-signf(p.x) * 4.2, 0., 3.1) * rim)
	for i in 9409:
		var p := rest[i] * 1000.0
		var x := absf(p.x)
		var y := p.y
		var side := signf(p.x)
		var skin := 1.0 - smoothstep(12, 40, p.z)
		if skin == 0.0 or y > 58 or y < -145:
			continue
		# Malar pad descends. The fold follows the slant from ala to mouth.
		var pad := bell((x - 38) / 17, (y + 30) / 19)
		var hollow := bell((x - 48) / 14, (y + 49) / 21)
		var temple := bell((x - 63) / 12, (y - 13) / 24)
		var u := x - (19.5 - .38 * (y + 40))
		var fold := bell(u / 3.8, (y + 53) / 17)
		var ridge := bell((u - 5) / 6.5, (y + 51) / 17)
		var mid := Vector3(-side * (2.1 * temple + 2.3 * hollow), -3.4 * pad,
				2.9 * pad + 1.6 * hollow + 1.55 * fold - 1.85 * ridge)
		var bag := bell((x - 30) / 14, (y + 10) / 4)
		var trough := bell((x - 26) / 13, (y + 15 + .22 * (x - 25)) / 4)
		var hood := bell((x - 34) / 14, (y - 13) / 7.5)
		var orbital := Vector3(0, -.55 * bag - .85 * hood, -1.15 * bag + trough - .58 * hood)
		# Thin the exposed vermilion without translating either lip edge vertically.
		var lip := bell(x / 21, (y + 68) / 11) * (1.0 - smoothstep(-35, -29, p.z))
		var jowl := bell((x - 38) / 15, (y + 83) / 17)
		var throat := bell(x / 34, (y + 113) / 19) * smoothstep(-15, 5, p.z)
		var jaw := Vector3(side * 1.9 * jowl, -4.1 * jowl - 2 * throat,
				-2.35 * jowl - 3.2 * throat)
		# Protect the projecting nose, inner mouth and thin eyelid lining.
		var nose := smoothstep(8, 21, x) + smoothstep(7, 21, absf(y + 34))
		var mouth := maxf(smoothstep(24, 33, x), smoothstep(7, 16, absf(y + 69)))
		var rim := maxf(smoothstep(9.7, 16, y) if y >= 0 else smoothstep(7, 13, -y), smoothstep(15, 22, absf(x - 31)))
		skin *= minf(nose, 1.0) * rim
		mid *= mouth
		orbital *= mouth
		jaw = jaw * mouth + Vector3.BACK * 1.45 * lip
		# Late volume loss exposes the orbital rim and the cheekbone. Keep
		# the highest part of the cheek, and carry soft tissue down past it.
		var brow := bell((x - 43) / 18, (y - 17) / 10)
		var socket := bell((x - 33) / 20, (y - 10) / 6)
		var valley := bell((x - 29) / 19, (y + 18 - .24 * (x - 28)) / 5.5)
		var upper := Vector3(-side * 1.8 * temple, -2.9 * brow - 1.5 * bag,
				2.1 * socket - 1.7 * brow - 1.5 * bag + 1.6 * valley)
		var drape := bell((x - 36) / 18, (y + 59) / 25)
		var notch := bell((x - 26) / 6, (y + 86) / 13)
		var mid_loss := Vector3(-side * 2.1 * hollow, -3.0 * drape, 2.3 * hollow + 1.1 * fold - 1.6 * ridge)
		var sag := Vector3(side * 2.4 * jowl, -3.3 * jowl - 1.6 * throat, 1.9 * notch - 2.0 * jowl - 1.7 * throat)
		var scale := skin * smoothstep(-145, -120, y) * (1.0 - smoothstep(35, 58, y)) * .001
		# Signed fullness around the cheeks follows the turn of the face. Limit
		# overlap at the lip, orbit, alar base and underside of the chin.
		var lip_distance := Vector2(maxf(0., x - 14.), y + 69.).length()
		var tissue := skin * smoothstep(13., 33., lip_distance)
		tissue *= smoothstep(-141, -119, y) * (1. - smoothstep(32, 53, y))
		var outer := smoothstep(13, 27, x)
		var turn := smoothstep(25, 68, x)
		var normal := Vector3(side * (.18 + .82 * turn), 0., -.98 + .73 * turn)
		var pouch := bell((x - 33) / 15, (y + 14 - .15 * (x - 30)) / 6)
		var buccal := bell((x - 45) / 19, (y + 54) / 21)
		var mental := bell(x / 22, (y + 97) / 13) * (1. - smoothstep(-16, 1, p.z))
		var neck := bell(x / 29, (y + 120) / 17) * smoothstep(-21, -2, p.z)
		volume.temple_volume.bind(i, Vector3(side * 4.1, 0., -.8) * temple * tissue)
		volume.under_eye_volume.bind(i, Vector3(side * .2, -.25, -1.9) * pouch * outer * tissue)
		volume.cheek_pad_volume.bind(i, normal * 4.2 * pad * outer * tissue)
		volume.lower_cheek_volume.bind(i, normal * 4.8 * buccal * outer * tissue)
		# Move the high pad down, taking projection from above and adding it
		# below. Descent can coexist with either a full or a hollow cheek.
		var drop := Vector3.DOWN * (2.9 * pad + 2.0 * drape) + normal * (2.4 * drape - 1.8 * pad)
		volume.cheek_descent.bind(i, drop * outer * tissue)
		volume.jowl_volume.bind(i, Vector3(side * 2.9, -2.8, -2.5) * jowl * tissue)
		volume.chin_volume.bind(i, Vector3(side * smoothstep(0, 15, x), -1.4, -2.7) * mental * tissue)
		volume.throat_volume.bind(i, Vector3(side * smoothstep(0, 25, x), -2., -4.5) * neck * tissue)
		var base := mid.length_squared() + orbital.length_squared() + jaw.length_squared()
		var late := upper.length_squared() + mid_loss.length_squared() + sag.length_squared()
		if (base + late * mouth * mouth) * scale * scale > 1e-14:
			indices.append(i)
			cheeks.append(mid * scale)
			eyes.append(orbital * scale)
			lower.append(jaw * scale)
			late_eyes.append(upper * mouth * scale)
			late_mid.append(mid_loss * mouth * scale)
			late_jaw.append(sag * mouth * scale)


## Sample resolved traits without constructing a head. Channels match AGING_REGIONS.
static func progress(traits: Dictionary, years: float) -> Vector4:
	var result := Vector4.ZERO
	for i in BTFaces.AGING_REGIONS.size():
		var region: String = BTFaces.AGING_REGIONS[i]
		var start: float = traits[region + "_onset"]
		var end: float = start + traits[region + "_duration"]
		result[i] = traits[region + "_strength"] * smoothstep(start, end, years)
	return result


func apply(points: PackedVector3Array, age: Seedpath.Seed, traits: Dictionary, values: Dictionary) -> void:
	var years: float = traits.age_years
	var tissue: Dictionary = traits.get("history",{}).get("tissue",{})
	if years == 35.0 and not tissue:
		return
	var mid := _progress(age, "cheeks", years, 1.0)
	var orbit := _progress(age, "eyes", years, .8)
	var jaw := _progress(age, "lower", years, 1.4)
	var late := progress(traits, years)
	for i in indices.size():
		points[indices[i]] += cheeks[i] * mid + eyes[i] * orbit + lower[i] * jaw
		if years > 35.0:
			points[indices[i]] += late_eyes[i] * late.x + late_mid[i] * late.y + late_jaw[i] * late.z

	if years > 35.:
		gum.apply(points, .35 * smoothstep(35., 75., years) + .65 * late.y)
		volume.temple_volume.apply(points, late.x * traits.temple_volume)
		volume.under_eye_volume.apply(points, late.x * traits.under_eye_volume)
		# At the upper molars both pads overlap and lifting the cheek
		# removes some projection too. Share the clearance in that direction.
		var hollow: float = maxf(-traits.cheek_pad_volume, 0.) + maxf(-traits.lower_cheek_volume, 0.)
		hollow += .6 * maxf(-traits.cheek_descent, 0.)
		var inward := minf(late.y, 1.6 / maxf(hollow, .001))
		var fullness: float = values.cheeks / 2.1
		var pad := _weight(traits.cheek_pad_volume, fullness)
		var lower_pad := _weight(traits.lower_cheek_volume, fullness)
		var drop: float = traits.cheek_descent
		volume.cheek_pad_volume.apply(points, pad * (inward if pad < 0. else late.y))
		volume.lower_cheek_volume.apply(points, lower_pad * (inward if lower_pad < 0. else late.y))
		volume.cheek_descent.apply(points, drop * (inward if drop < 0. else late.y))
		volume.jowl_volume.apply(points, late.z * _weight(traits.jowl_volume, values.jaw / 2.1))
		volume.chin_volume.apply(points, late.z * _weight(traits.chin_volume, values.chin / 2.1))
		volume.throat_volume.apply(points, late.z * traits.throat_volume)

	# Keep the existing age displacement. Apply a bounded change against
	# the remaining tissue, including on the neutral adult at 35.
	for key in tissue:
		var region: float = late.x if key == "temple_volume" else (late.z if key in ["jowl_volume","chin_volume"] else late.y)
		var used: float = region * traits[key]
		var change: float = tissue[key] * (1. - maxf(0., used * signf(tissue[key])))
		if key in ["cheek_pad_volume","lower_cheek_volume"] and change < 0.:
			# Reserve space for the gum and the other overlapping pad.
			change *= .72 * (1. - late.y * .88)
		volume[key].apply(points,change)

	# Grow the face around the eye midpoint. Work on the resolved shape
	# so nearby skin, lip, gum and tooth vertices move together.
	if years < 18.0:
		_childhood(points, smoothstep(18.0, 6.0, years), 1.0 - smoothstep(13.0, 18.0, years))


func _weight(amount: float, contour: float) -> float:
	return amount * (1. - .35 * maxf(0., contour * signf(amount)))


func _childhood(points: PackedVector3Array, youth: float, immature: float) -> void:
	# The final two components are the rigid globes. Preserve their sockets
	# and the collar seam, and let the regular lid pass finish the eye rims.
	for i in preload("lids.gd").START[0]:
		var p := points[i] * 1000.0
		if p.y > 55.0 or p.y < -155.0 or p.z > 62.0:
			continue
		var x := absf(p.x)
		var down := -p.y
		var front := 1.0 - smoothstep(8.0, 62.0, p.z)
		var lower := smoothstep(8.0, 100.0, down) * (1.0 - smoothstep(110.0, 155.0, down))
		var jaw := lower * front
		var orbit := Vector2((x - 31.0) / 21.0, p.y / 14.0)
		var surface := front * smoothstep(.75, 1.75, orbit.length_squared())
		var center := (1.0 - smoothstep(15.0, 45.0, x)) * surface
		var nose := bell(x / 21.0, (down - 43.0) / 17.0) * center
		var chin := smoothstep(74.0, 122.0, down) * (1.0 - smoothstep(125.0, 155.0, down)) * front
		# Shorten the midface first, then round the jaw below the mouth.
		p.y += jaw * (10.0 * youth + 4.0 * immature) + chin * (6.0 * youth + 2.0 * immature)
		p.y += nose * (1.6 * youth + .6 * immature)
		p.x *= 1.0 - center * smoothstep(12.0, 37.0, down) * (.09 * youth + .045 * immature)
		p.x *= 1.0 - jaw * (.04 * youth + .04 * immature)
		p.z += jaw * (3.0 * youth + 1.8 * immature) + chin * (1.3 * youth + 1.0 * immature)
		# Fill the hollow below the cheekbone. Turn the pad outward toward
		# the ears, fading its influence across the mouth and the nose.
		var pad := bell((x - 40.0) / 34.0, (down - 60.0) / 36.0) * smoothstep(13.0, 34.0, x)
		var turn := smoothstep(30.0, 65.0, x)
		var fullness := surface * pad * (5.8 * youth + 3.8 * immature)
		p.x += signf(p.x) * fullness * (.16 + .67 * turn)
		p.z -= fullness * (1.0 - .65 * turn)
		var bridge := bell(x / 15.0, (down - 35.0) / 26.0)
		var brow := bell((x - 29.0) / 30.0, (p.y - 21.0) / 12.0)
		p.z += surface * (4.2 * bridge * youth + (2.4 * brow + bridge) * immature)
		var throat := smoothstep(66.0, 115.0, down) * smoothstep(-12.0, 23.0, p.z)
		p.x *= 1.0 - throat * (1.0 - smoothstep(130.0, 155.0, down)) * (.11 * youth + .06 * immature) * front
		points[i] = p * .001


func _progress(age: Seedpath.Seed, key: String, years: float, power: float) -> float:
	var rate := .75 + .5 * age.child(key).random().uint32() / 4294967296.0
	var neutral := pow(smoothstep(18, 85, 35), power)
	return rate * (pow(smoothstep(18, 85, years), power) - neutral) / (1.0 - neutral)
