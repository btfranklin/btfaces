extends RefCounted
## The foundation is a subset of Skin, lifted along the skull. Each lock
## starts at a barycentric point on a source triangle, in millimeters.
const Age := preload("hair_age.gd")
const Pigment := preload("hair_color.gd")
const Fibers := preload("scalp.gdshader")

const Guides := preload("hair_guides.gd")
const Locks := preload("locks.gd")
var scalp := PackedInt32Array()
var triangles := PackedInt32Array()
var rest := PackedVector3Array()
var axes := PackedVector3Array()
var counts := PackedInt32Array()
var model
var layouts
var shells := [null, null, null, null]


func _init(data, surfaces, level := 0) -> void:
	model = data
	layouts = surfaces
	var skin = surfaces.at_level(level)[0]
	var lookup := {}
	for i in range(0, skin.indices.size(), 3):
		var a: int = skin.source[skin.indices[i]]
		var p: Vector3 = model.rest[a] * 1000.0
		if _edge(p, 0., 0., 0., 0.) < (-38.0 if level else -18.0):
			continue
		var start := triangles.size()
		for j in 3:
			var id: int = skin.source[skin.indices[i + j]]
			if not lookup.has(id):
				lookup[id] = scalp.size()
				scalp.append(id)
				var q: Vector3 = model.rest[id] * 1000.0
				rest.append(q)
				axes.append(_axis(q))
			triangles.append(lookup[id])
		var b := rest[triangles[start + 1]]
		var c := rest[triangles[start + 2]]
		# Stratify root sampling by reference area, never by deformed area.
		var area := (b - p).cross(c - p).length() * .5
		counts.append(maxi(1, roundi(area / 23.0)))


func plan(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary, fit: Dictionary) -> Guides:
	return Guides.new(points, person.child("face", "hair"), traits, fit, layouts.at_level(0)[0], model.rest)


static func _axis(p: Vector3) -> Vector3:
	return Vector3(p.x * 1.36, maxf(-15, p.y - 19), (p.z - 74) * .91).normalized()


# Forehead, widow's peak, temples, sideburn, upper ear and nape.
static func _edge(p: Vector3, hairline: float, temples: float, crown: float, diffuse: float, whorl := 0., profile := 0.) -> float:
	var x := absf(p.x)
	var temple := smoothstep(12, 46, x)
	var border := 49.0 + 14.0 * hairline + (2.5 + hairline * 10.0) * temple
	border -= (8.0 + 14.0 * hairline) * smoothstep(45, 65, x)
	# Round the front corners without changing the loss clock or cut.
	border -= profile * (1.8 + 6.2 * temple)
	var retreat := 12.0 * hairline
	border = lerpf(border, -21.0, smoothstep(3 + retreat, 42 + retreat, p.z))
	border = lerpf(border, 7.0, smoothstep(51, 70, p.z))
	border -= 64.0 * smoothstep(86, 138, p.z)
	var retreat_mm := (5. + 33.*temple) * temples * (1. - smoothstep(20.,61.,p.z))
	var noise := sin(.18*p.x + .08*p.z) + .74*cos(.22*p.z - .06*p.x)
	var front := p.y - border - retreat_mm + temples * noise
	# A shrinking island at the whorl, independent of the widow's peak.
	var radial := Vector2(p.x-12.*whorl, (p.z-94.-whorl*8.)*(.90+.15*whorl)).length()
	var top := radial + 18. - 81.*crown + 2.7*noise + maxf(0., 49.-p.y)
	var sparse := smoothstep(.38,1.,diffuse)
	return minf(front,top) - sparse * (13. + 6.*noise)


static func _coverage(p: Vector3, t: Dictionary, profile: float) -> float:
	# A wider part exposes the top behind the leading edge. Use the same
	# signed distance for the individual follicles and the distant shell.
	var diffuse: float = t.diffuse_loss * (1. - .84 * t.part_loss)
	var edge := _edge(p,t.hairline,t.temple_loss,t.crown_loss,diffuse,t.whorl,profile)
	if t.part_loss <= 0. or p.y < 45.:
		return edge
	var split: float = t.hair_part * (4. if t.hair_style == "center_part" else 36.)
	var mid := split * (1. - smoothstep(58.,135.,p.z)) + 1.6 * sin(.105*p.z + t.whorl)
	var band := smoothstep(4.,41.,p.z) * (1. - smoothstep(78.,139.,p.z)) * smoothstep(45.,78.,p.y)
	var width: float = t.part_loss * band
	return minf(edge, absf(p.x - mid) + 36. * pow(1. - width, 4.) - 14. * width)


class Batch:
	var strands := 0
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var bindings := PackedVector2Array()
	var binding := Vector2.ZERO

	func vertex(p: Vector3, n: Vector3, color: Color, tex: Vector2, fraction := -1.) -> void:
		positions.append(p * .001)
		normals.append(n)
		colors.append(color)
		uv.append(tex)
		if not bindings.is_empty() or binding.x:
			if bindings.is_empty():
				bindings.resize(uv.size()-1)
			var t := fraction if fraction >= 0. else tex.y - 2.
			var u := 1. if binding.y < 0. else clampf(inverse_lerp(binding.y, 1., t), 0., 1.)
			bindings.append(Vector2(binding.x, u))

	func mesh(level: int) -> ArrayMesh:
		if indices.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		if not bindings.is_empty():
			arrays[Mesh.ARRAY_TEX_UV2] = bindings
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := ShaderMaterial.new()
		mat.shader = Fibers
		mat.set_shader_parameter("detail", level)
		result.set_meta("strands", strands)
		result.surface_set_material(0, mat)
		result.surface_set_name(0, "scalp")
		return result


class Style:
	var crop: bool
	var curly: bool
	var parted: bool
	var side: float
	var curl: float
	var part: float
	var wave: float
	var cut: String
	var fullness: float
	var whorl: float
	var fiber: float
	var comb: float
	var foundation: bool

	func _init(traits: Dictionary, seed_node: Seedpath.Seed) -> void:
		cut = traits.hair_style
		foundation = cut not in ["parted", "swept", "buzz", "crew", "crop", "curly", "slick", "receding", "crown_loss", "horseshoe"]
		crop = cut in ["buzz", "crop", "mohawk", "shaved_sides", "undercut", "cornrows"]
		comb = traits.comb
		whorl = traits.whorl
		fiber = clampf(traits.shaft_width / 73., .6, 1.52)
		fullness = (.67 + .6 * traits.fullness) * (1. - .48*traits.diffuse_loss)
		curly = traits.hair_style == "curly"
		parted = cut in ["center_part", "parted", "bob", "straight", "layered", "wavy", "locs", "coils", "twists", "ringlets", "shag"]
		side = 1.0 if seed_node.child("sweep").random().below(2) else -1.0
		curl = traits.curl
		part = traits.hair_part * (4. if cut == "center_part" else 36.)
		wave = seed_node.child("wave").random().random() * TAU

	func top(p: Vector3) -> float:
		return smoothstep(26, 91, p.y) * (1.0 - smoothstep(78, 152, p.z))

	func boundary(p: Vector3, distance: float) -> float:
		match cut:
			"receding":
				return distance - smoothstep(51., 4., p.z) * (12. + 22. * smoothstep(9., 39., absf(p.x)))
			"horseshoe":
				return minf(distance, minf(34. - p.y, p.z - 36.))
			"crown_loss":
				return minf(distance, Vector2(p.x, p.z - 91.).length() - 46. if p.y > 34. else distance)
			"mohawk":
				return minf(distance, 14. - absf(p.x))
			"shaved_sides":
				return minf(distance, 42. - absf(p.x))
		return distance

	func height(p: Vector3, distance: float) -> float:
		var h := 4.5 + top(p) * 12.0
		if foundation:
			h *= .36
		if crop:
			h = .55 if cut == "buzz" else 1.6
		if cut == "crew":
			h = 1.6 + 9. * top(p)
		if cut == "slick":
			h *= .46
		if curly:
			h *= 1.18
		if parted:
			h *= lerpf(.12 + .88 * smoothstep(0, 20, absf(p.x - part)), 1, smoothstep(76, 112, p.z))
		h *= 1.0 + .17 * sin(.11 * p.x + wave) * cos(.087 * p.z + .075 * p.y)
		return fullness * h * smoothstep(0, 20, distance)

	func direction(p: Vector3, n: Vector3) -> Vector3:
		var split := 0. if cut == "slick" else -side * .87 + .55 * comb
		if parted:
			split = 1.4 * tanh((p.x - part) / 4.0)
		var swirl := Vector3(p.z - 103, 0, -p.x).normalized() * whorl
		var flow := Vector3(0, -1, .17)
		flow = flow.lerp(Vector3(split, .58, .86), top(p))
		flow += swirl * .52 * smoothstep(54, 100, p.y)
		flow += Vector3(0, 0, .4) * smoothstep(8, 55, p.y)
		return flow.slide(n).normalized()


func _lock(batch: Batch, root: Vector3, normal: Vector3, guide: Vector3, height: float,
		style: Style, r: PackedByteArray, color: Color, level: int, vigor: float, gray: float) -> void:
	batch.strands += 1
	var across := normal.cross(guide).normalized()
	var length := (6.0 if style.crop else 18.0 + 1.8 * height) * (.7 + r[2] / 510.0)
	var radius := 1.24 + r[3] / 190.0
	var phase := r[4] * TAU / 256.0
	var step_count := 3 if style.crop else 5
	var width := radius * (.7 if style.crop else 1.0) * style.fiber * vigor
	if style.cut == "buzz":
		length *= .38
	var loft := height + (.2 if style.crop else 1.5) + r[5] / (190.0 if style.crop else 100.0)
	var sway := (r[6] / 255.0 - .5) * (.39+.084*gray)
	if style.curly:
		length *= .40
		loft += 2.0
		step_count = 7
	if style.foundation and not style.crop:
		length *= 1.52
		loft += 2.2
	if style.foundation:
		width *= .82
	if level:
		step_count = 3
		width *= 1.9
	if root.y < .0 and root.z < 110:
		length *= .62
		width *= .65
	if r[7] < 18:
		width *= .19
		loft *= 1.27
	length *= .44 + .56*vigor
	loft *= .67 + .33*vigor
	var seed_u := float(r[8])
	for j in range(step_count + 1):
		var t := float(j) / step_count
		var angle := phase + t * (8.6 if style.curly else 3.0)
		var radius_t := (3.8 if style.curly else 1.4) * (.5 + style.curl) * t
		var along := length * t
		if style.curly:
			along += radius_t * cos(angle)
		var lateral := along * sway + radius_t * sin(angle)
		var lift := loft * (.18 + .85 * sin(t * 2.29)) - along * along / 178.0 + radius_t * cos(angle)
		var center := root + normal * lift + guide * along + across * lateral
		var axis := (normal + guide * (along / 84.0)).normalized()
		var half_width := width * (1.0 - .94 * t * t) * (.30 if j == 0 else 1.0)
		var start := batch.positions.size()
		var spread := across * half_width
		var side := across * .38
		batch.vertex(center - spread, (axis - side).normalized(), color, Vector2(seed_u - .48, t))
		batch.vertex(center + spread, (axis + side).normalized(), color, Vector2(seed_u + .48, t))
		if j > 0:
			batch.indices.append(start - 2)
			batch.indices.append(start - 1)
			batch.indices.append(start)
			batch.indices.append(start)
			batch.indices.append(start - 1)
			batch.indices.append(start + 1)


# At smaller sizes the fitted foundation carries the silhouette and the
# reduced lock set supplies the flow. Derive it directly from this level.
func _shell(batch: Batch, points: PackedVector3Array, traits: Dictionary, style: Style, level: int) -> void:
	var distances := PackedFloat32Array()
	var profile := preload("facial_profile.gd").strength(traits)
	var skin := preload("surfaces.gd").skin_color(traits)
	for i in scalp.size():
		var p := rest[i]
		var d := style.boundary(p, _coverage(p, traits, profile))
		# A coarse triangle can straddle both edges of a thin temple
		# fringe. Cover half a cell so the strip survives interpolation.
		if style.cut in ["horseshoe", "crown_loss"] and level >= 2:
			d += (7. if level == 3 else 2.) * smoothstep(23., 50., absf(p.x))
		var height := style.height(p, d)
		var root := points[scalp[i]] * 1000.0
		var base := Pigment.sample(traits,.34,Age.scalp(traits,p))
		if traits.part_loss > 0. and p.y > 50.:
			var veil: float = smoothstep(10., 0., d) * smoothstep(0., 32., p.z) * traits.part_loss
			base = base.lerp(skin, veil)
		var shade := .13 - .095 * cos(p.x * .14 + style.wave) * sin(p.z * .13)
		var lift := .4 + (height + 1.4) * float([0., .25, 1., 1.07][level])
		if style.foundation and not style.crop:
			lift += 4. * smoothstep(0., 10., d)
		batch.vertex(root + axes[i] * lift, axes[i], base.darkened(shade), Vector2(-d - 8.0, -300. + p.x + p.z * .4 + p.y * .17))
		distances.append(d)
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		if maxf(distances[a], maxf(distances[b], distances[c])) >= 1.0:
			batch.indices.append(a)
			batch.indices.append(b)
			batch.indices.append(c)


func build(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary, level: int, groom: Guides, worn := {}) -> ArrayMesh:
	var batch := geometry(points, person, traits, level, groom, worn)
	return batch.mesh(level) if batch else null


func prepare(level: int) -> void:
	if level and not shells[level]:
		shells[level] = get_script().new(model, layouts, level)


func geometry(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary,
		level: int, groom: Guides, worn: Dictionary, stop: Semaphore = null) -> Batch:
	if not groom.covered:
		return null
	var seed_node := person.child("face", "hair", "scalp")
	var style := Style.new(traits, seed_node)
	var batch := Batch.new()
	var distances := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var roots := PackedVector3Array()
	var grays := PackedFloat32Array()
	if level:
		shells[level]._shell(batch, points, traits, style, level)
		if level >= 2:
			return _finish(batch, groom, level, worn)
	var skin := preload("surfaces.gd").skin_color(traits)
	var exposure := maxf(traits.part_loss, maxf(smoothstep(.12,.5,traits.crown_loss),smoothstep(.32,.78,traits.diffuse_loss)))
	var low_part := 1. - smoothstep(.35, .60, traits.hairline) if style.parted and style.foundation else 0.
	var profile := preload("facial_profile.gd").strength(traits)
	for i in scalp.size():
		var p := rest[i]
		var d := style.boundary(p, _coverage(p, traits, profile))
		var h := style.height(p, d)
		var root := points[scalp[i]] * 1000.0
		roots.append(root)
		distances.append(d)
		heights.append(h)
		grays.append(Age.scalp(traits,p))
		if not level:
			var edge := d + 5. * low_part * (1. - smoothstep(0., 30., p.z))
			# Let scalp pigment show through the hair between receding
			# follicles. Fade the opaque base before it reaches its edge.
			var veil := exposure * smoothstep(43.,84.,p.y)
			var amount := veil * (1.-smoothstep(10.,34.,edge)) * (.85 + .14*sin(.34*p.x)*cos(.45*p.z))
			var pigment := Pigment.sample(traits,.34,grays[i]).darkened(.32).lerp(skin,amount)
			batch.vertex(root + axes[i] * (.26 + h * .12), axes[i], pigment, Vector2(-edge, -2))
	var density: float = (.46 + .54*traits.hair_density)*(1.-.78*traits.diffuse_loss)
	var retreat := maxf(traits.part_loss, maxf(traits.temple_loss, traits.crown_loss))
	var surface = layouts.at_level(level)[0]
	for i in counts.size():
		if stop and i % 128 == 0 and stop.try_wait():
			stop.post()
			return null
		var a := triangles[3 * i]
		var b := triangles[3 * i + 1]
		var c := triangles[3 * i + 2]
		if maxf(distances[a], maxf(distances[b], distances[c])) < -18:
			continue
		if not level:
			batch.indices.append(a)
			batch.indices.append(b)
			batch.indices.append(c)
		if worn and not worn.rear and minf(roots[a].y, minf(roots[b].y, roots[c].y)) > (worn.floor_y + .012) * 1000.:
			continue
		var extra := 2 if rest[a].z < 48 and distances[a] < 16 else 1
		for k in counts[i] * extra:
			if level and (i * 11 + k) % 3:
				continue
			var r := seed_node.child(i * 1024 + k).bytes
			var threshold := r[13] / 256.
			var vigor := smoothstep(threshold,threshold+.095,density)
			if k >= counts[i]:
				vigor *= 1.-smoothstep(4.,16.,distances[a])
			if vigor <= 0.:
				continue
			var u := r[0] / 256.0
			var v := r[1] / 256.0
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var w := 1.0 - u - v
			var distance := distances[a] * u + distances[b] * v + distances[c] * w
			# Miniature fibers linger ahead of the effective hairline.
			# Map the same follicle to its retreat threshold on every cut.
			var interior := smoothstep(38.,77.,rest[a].y)
			var fringe := -2.8 + r[9]/58. - exposure * interior * (r[9]/255.*13.)
			var recession := retreat*interior*(1.-.44*exposure)
			fringe += recession * (r[15] / 255. * 22. - 16.)
			vigor *= smoothstep(fringe,fringe+3.5+12.*recession,distance)
			vigor *= lerpf(1.,.23+.77*smoothstep(-6.,24.,distance),recession)
			if vigor < .002:
				continue
			var p := rest[a] * u + rest[b] * v + rest[c] * w
			var root := roots[a] * u + roots[b] * v + roots[c] * w
			var normal := (axes[a] * u + axes[b] * v + axes[c] * w).normalized()
			if level:
				root = surface.project(p, normal, points, model.rest)
				if root == Vector3.ZERO:
					continue
			var guide := style.direction(p, normal)
			if p.z < 30 and p.y > 18:
				if style.parted and style.foundation:
					# At a low part the split can point down onto the forehead.
					# Lift the roots before they fan out to either side.
					var lift := low_part * (1. - smoothstep(51., 58., p.y)) * (1. - smoothstep(0., 14., distance))
					if lift > 0.:
						var sweep := Vector3(tanh((p.x - style.part) / 7.), .8, .5).slide(normal)
						guide = guide.lerp(sweep.normalized(), lift * .84).normalized()
				else:
					guide = guide.lerp(Vector3(signf(p.x) * .14, 1, .5).slide(normal).normalized(), .66 * (1.0 - smoothstep(0, 20, distance))).normalized()
			var height := heights[a] * u + heights[b] * v + heights[c] * w
			var gray := grays[a]*u + grays[b]*v + grays[c]*w
			var base := Pigment.sample(traits,.34,gray)
			var color := Pigment.sample(traits,r[10]/256.,gray,r[11]/256.).lerp(base,.66 if style.foundation else .38)
			color = color.darkened(r[12] / 1900.0)
			_lock(batch, root, normal, guide, height, style, r, color, level, vigor*(1.-.38*traits.diffuse_loss), gray)
	return _finish(batch, groom, level, worn)


# Foundations and sideburns stay on the skin. Clip the covered portion
# before adding exposed lengths, which can legitimately cross the band.
func _finish(batch: Batch, groom: Guides, level: int, worn: Dictionary) -> Batch:
	if worn:
		var limit: float = worn.floor_y + .002
		var heights := PackedFloat32Array()
		heights.resize(batch.positions.size())
		heights.fill(limit)
		if worn.rear:
			var port: Vector3 = worn.origin + worn.rear.position
			for i in batch.positions.size():
				var p := batch.positions[i]
				if p.z > port.z - .076 and absf(p.x - port.x) < worn.rear.radius + .018:
					heights[i] = port.y + worn.rear.radius + .012
		var visible := PackedInt32Array()
		for i in range(0, batch.indices.size(), 3):
			var a := batch.indices[i]
			var b := batch.indices[i+1]
			var c := batch.indices[i+2]
			if batch.positions[a].y < heights[a] or batch.positions[b].y < heights[b] or batch.positions[c].y < heights[c]:
				visible.append(a)
				visible.append(b)
				visible.append(c)
		batch.indices = visible
		for i in batch.positions.size():
			var point := batch.positions[i]
			if point.y < limit - .015:
				continue
			var delta: Vector3 = (point - worn.origin).slide(Vector3.UP)
			var u := fposmod(atan2(delta.x, -delta.z), TAU) * 32. / TAU
			var index := floori(u)
			var edge: Vector3 = worn.rim[index%32].lerp(worn.rim[(index+1)%32], u-index)
			var radius := maxf(0., edge.length() - .002)
			var amount := smoothstep(limit - .015, limit - .003, point.y)
			point += (delta.limit_length(radius) - delta) * amount
			if heights[i] > limit and point.y > limit:
				var back: Vector3 = groom.fit.band.path[16]
				for ring in groom.fit.crown.rings:
					var next: Vector3 = ring[16]
					if next.y >= point.y:
						back = back.lerp(next, inverse_lerp(back.y, next.y, point.y))
						break
					back = next
				point.z = minf(point.z, back.z + .006 - delta.x * delta.x * 5.)
			point.y = minf(heights[i], point.y)
			batch.positions[i] = point
		Locks.draw(batch, worn, level)
	else:
		Locks.draw(batch, groom, level)
	return batch
