extends RefCounted
## Two coefficients per side of each reference-space family. Only the
## history vector depends on age. Local expression stays on the material.

const CLOCKS := ["skin", "skin", "eyes", "eyes", "midface", "lower", "lower"]


static func bind(material: ShaderMaterial, skin: Seedpath.Seed, traits: Dictionary) -> void:
	var paths := PackedVector4Array()
	var depths := PackedVector4Array()
	for i in BTFaces.CREASE_REGIONS.size():
		var name: String = BTFaces.CREASE_REGIONS[i]
		var region := skin.child("creases", name)
		var shared := _shape(region.random())
		var clock: String = CLOCKS[i]
		var start: float = traits[clock + "_onset"]
		var duration: float = traits[clock + "_duration"]
		var progress := smoothstep(start, start + duration, traits.age_years)
		for side in ["left", "right"]:
			var stream := region.child(side).random()
			paths.append(shared.lerp(_shape(stream), .38))
			var branch := stream.random()
			var phase := TAU * stream.random()
			var offset := stream.random()
			var weight: float = traits[name] * (.86 + .28 * stream.random())
			# Early fine lines precede the deeper folds. Delay the rise within
			# each regional clock while preserving its selected endpoint.
			var early := smoothstep(24. + 17. * offset, 71., traits.age_years)
			var late := smoothstep(.19 * offset, 1., progress) * float(traits[clock + "_strength"])
			var history := weight * (.36 * early + .88 * late)
			if traits.has("history"):
				var depth: float = traits.history.lines.get(name,0.)
				history += depth * (1. - minf(1.,history*.52))
			var motion := weight * smoothstep(9., 32., traits.age_years) * (.47 + .13 * early)
			depths.append(Vector4(branch, phase, history, motion))
	material.set_shader_parameter("crease_path", paths)
	material.set_shader_parameter("crease_depth", depths)


static func _shape(stream: Seedpath.RandomStream) -> Vector4:
	# Cross-track offset, bend, length and spacing.
	return Vector4(stream.random() * 2. - 1., stream.random() * 2. - 1.,
			.67 + stream.random() * .55, .72 + stream.random() * .62)
