extends RefCounted
## Artistic soft-tissue changes in the neutral, eye-centered frame.
## Bind once to the reference so edits and ageing cannot move the masks.

var indices := PackedInt32Array()
var cheeks := PackedVector3Array()
var eyes := PackedVector3Array()
var lower := PackedVector3Array()


static func bell(x: float, y: float) -> float:
	return exp(-(x * x + y * y))


func _init(rest: PackedVector3Array) -> void:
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
		var scale := skin * smoothstep(-145, -120, y) * (1.0 - smoothstep(35, 58, y)) * .001
		if (mid.length_squared() + orbital.length_squared() + jaw.length_squared()) * scale * scale > 1e-14:
			indices.append(i)
			cheeks.append(mid * scale)
			eyes.append(orbital * scale)
			lower.append(jaw * scale)


func apply(points: PackedVector3Array, age: Seedpath.Seed, years: float) -> void:
	if years == 35.0:
		return
	var mid := _progress(age, "cheeks", years, 1.0)
	var orbit := _progress(age, "eyes", years, .8)
	var jaw := _progress(age, "lower", years, 1.4)
	for i in indices.size():
		points[indices[i]] += cheeks[i] * mid + eyes[i] * orbit + lower[i] * jaw


func _progress(age: Seedpath.Seed, key: String, years: float, power: float) -> float:
	var rate := .75 + .5 * age.child(key).random().uint32() / 4294967296.0
	var neutral := pow(smoothstep(18, 85, 35), power)
	return rate * (pow(smoothstep(18, 85, years), power) - neutral) / (1.0 - neutral)
