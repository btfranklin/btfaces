extends RefCounted
## Opposed, smooth offsets bound in the neutral sagittal frame.
const PAIRS := preload("probes.gd").PAIRS
const KEYS := ["brow", "opening", "cheek", "nose", "corner", "jaw"]
# Maximum additional movement (mm) at one side. Opening is per lid.
const LIMIT := [.95, .24, 1.25, 1.1, .52, 1.35]
const HEADROOM := [1.5, 1.0, 1.8, 1.6, 1.2, 2.1]

var indices := PackedInt32Array()
var upper := PackedVector3Array()
var lower := PackedVector3Array()


static func _mask(x: float, y: float) -> float:
	return exp(-(x * x + y * y))


func _init(rest: PackedVector3Array) -> void:
	var center := rest[PAIRS[4][0]].x
	for i in 14062:
		var p := rest[i] * 1000.0
		var dx := p.x - center * 1000.0
		var x := absf(dx)
		var y := p.y
		if p.z > 40 or y < -126 or y > 55:
			continue
		# Skin depth and height change in opposite directions. Lateral
		# offsets follow one continuous curve through the midline.
		var falloff := (1.0 - smoothstep(10, 40, p.z)) * smoothstep(-126, -98, y)
		var side := smoothstep(-10, 10, dx) * 2.0 - 1.0
		var brow := _mask((x - 31) / 21, (y - 18) / 10) * smoothstep(6, 16, y)
		var opening := _mask((x - 31) / 11, (absf(y) - 5) / 5) * (smoothstep(-4, 4, y) * 2 - 1)
		var cheek := _mask((x - 37) / 16, (y + 27) / 16) * smoothstep(6, 17, -y)
		var nose := _mask(x / 16, (y + 34) / 19) * (1.0 - smoothstep(-33, -17, p.z))
		var corner := _mask((x - 24) / 12, (y + 69) / 14) * (1.0 - smoothstep(-18, -5, p.z))
		var jaw := _mask((x - 47) / 18, (y + 79) / 22) * smoothstep(24, 39, x)
		var a := Vector3(brow, opening, -cheek) * side * falloff
		var b := Vector3(nose, side * corner, jaw) * falloff
		if a.length_squared() + b.length_squared() > 1e-8:
			indices.append(i)
			upper.append(a)
			lower.append(b)


static func measure(points: PackedVector3Array) -> PackedFloat32Array:
	var delta := PackedVector3Array()
	for pair in PAIRS:
		delta.append((points[pair[0]] - points[pair[1]] * Vector3(-1, 1, 1)) * 1000.0)
	return PackedFloat32Array([delta[0].y, delta[1].y - delta[2].y, -delta[3].z,
			delta[4].x * .5, delta[5].y, delta[6].x * .5])


static func _signed(seed_node: Seedpath.Seed) -> float:
	return seed_node.random().uint32() / 2147483648.0 - 1.0


func apply(points: PackedVector3Array, seed_node: Seedpath.Seed, strength: float, age: float, values: Dictionary) -> void:
	if strength == 0.0:
		return
	var existing := measure(points)
	var common := _signed(seed_node.child("tendency"))
	var shifts := PackedFloat32Array()
	for i in KEYS.size():
		var direction := .55 * common + .45 * _signed(seed_node.child(KEYS[i]))
		var room := 1.0 - .75 * smoothstep(0, HEADROOM[i], absf(existing[i]))
		if i == 1:
			room *= 1.0 - .7 * smoothstep(1.3, 2.1, absf(values.opening))
		if i == 4:
			room *= 1.0 - .65 * smoothstep(1.3, 2.1, maxf(absf(values.lip_gap), absf(values.mouth)))
		if i == 4 or i == 5:
			room *= 1.0 - .25 * smoothstep(50, 85, age)
		shifts.append(direction * strength * room * LIMIT[i] * .001)
	var a := Vector3(shifts[0], shifts[1], shifts[2])
	var b := Vector3(shifts[3], shifts[4], shifts[5])
	for i in indices.size():
		var u := upper[i] * a
		var l := lower[i] * b
		points[indices[i]] += Vector3(l.x + l.z, u.x + u.y + l.y, u.z)
