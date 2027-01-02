extends RefCounted
## One set of scalp bindings, comb paths and section lengths for every view.
## All coordinates here are in meters. The existing fiber batch uses millimeters.
const Rules := preload("hairstyles.gd")
const Age := preload("hair_age.gd")
const Pigment := preload("hair_color.gd")
const CENTER := Vector3(0., .019, .074)
const UP := Vector3.UP
const BACK := Vector3.BACK
const SIDE := Vector3.RIGHT

var style: String
var family: String
var covered: bool
var mass: float
var locks: Array[Dictionary] = []
var approach := .0
var ties := PackedVector3Array()
var seeds: Seedpath.Seed
var traits: Dictionary
var fit: Dictionary
var origin: Vector3
var size: Vector3
var part: float
var _skin
var _reference: PackedVector3Array
var _points: PackedVector3Array


func _init(points: PackedVector3Array, hair: Seedpath.Seed, values: Dictionary, anatomy: Dictionary,
		skin, rest: PackedVector3Array) -> void:
	style = values.hair_style
	family = Rules.family(style)
	covered = style != "bare" and Age.viable(values)
	mass = Age.volume(values) if covered else 0.
	traits = values
	fit = anatomy
	seeds = hair.child("guides")
	origin = anatomy.colliders.skull.center
	size = anatomy.colliders.skull.radii
	part = .036 * values.hair_part
	if style == "center_part":
		part *= .12
	if covered:
		_skin = skin
		_reference = rest
		_points = points
		match family:
			"medium":
				if style in ["shag", "bob", "center_part"]:
					_curtain()
			"long", "textured":
				_curtain()
			"gathered", "pinned", "braided":
				_gather()
			"voluminous", "sculpted":
				_sculpt()
		_points = PackedVector3Array()
		_skin = null
		_reference = PackedVector3Array()


func profile() -> Dictionary:
	var info := Rules.treatment(style)
	info.worn_style = style if covered else "bare"
	info.limitation = "No usable scalp hair. Showing bare." if not covered and style != "bare" else ""
	var regions := {}
	var volume := 0.
	var lengths := PackedFloat32Array()
	var used := 0.
	var beard := 0.
	if traits.beard_style != "clean" and traits.beard_density > 0.:
		beard = .001 if traits.beard_style == "stubble" else .004 + traits.beard_length * .022
	var shell := .0
	if covered:
		shell = .003 if style in ["buzz", "crop"] else .006 + .012 * traits.fullness
		shell *= mass
		volume = fit.band.circumference * fit.crown.height * shell
		for i in 8:
			var a := TAU * i / 8.
			var key: String = ["front", "right_temple", "right_side", "right_rear",
					"nape", "left_rear", "left_side", "left_temple"][i]
			var foot := _rim(a)
			regions[key] = AABB(foot - Vector3.ONE * shell, Vector3.ONE * 2. * shell)
		regions.crown = AABB(fit.crown.top, Vector3.ONE * shell)
	for lock in locks:
		var path: PackedVector3Array = lock.path
		var bound := AABB(path[0], Vector3.ZERO)
		var length := _length(path)
		for i in range(1, path.size()):
			bound = bound.expand(path[i])
		var envelope := bound.grow(lock.radius)
		regions[lock.region] = regions[lock.region].merge(envelope) if regions.has(lock.region) else envelope
		volume += PI * lock.radius * lock.radius * length * .54
		if lock.kind in ["hair", "plait"]:
			lengths.append(length)
			used = maxf(used, length + lock.approach)
	info.merge({"available_length": traits.hair_length, "regions": regions, "volume": volume,
			"used_length": used if not lengths.is_empty() else (info.minimum_length if covered else 0.), "shell": shell, "beard_clearance": beard, "ties": ties, "free_lengths": lengths})
	return info


func _rim(angle: float) -> Vector3:
	return origin + Vector3(size.x * sin(angle), 0., -size.z * cos(angle))


# Locate the root once on the undeformed skin. All subsequent shaping starts
# at the exact interpolation of these same vertices on this person's head.
func _root(key: String, direction: Vector3) -> Dictionary:
	var end := CENTER * 1000.
	var hit: Dictionary = _skin.binding(end + direction.normalized() * 240., end, _reference)
	assert(not hit.is_empty(), "Missing root " + key)
	var ids: Vector3i = hit.indices
	var weights: Vector3 = hit.weights
	var point := _points[ids.x] * weights.x + _points[ids.y] * weights.y + _points[ids.z] * weights.z
	return {"indices": ids, "weights": weights, "point": point}


static func _length(path: PackedVector3Array) -> float:
	var length := 0.
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i-1])
	return length


# Cut at arc length, including any route to a tie. A wound lock consumes
# more hair than a straight one with the same free end.
static func _trim(path: PackedVector3Array, length: float) -> PackedVector3Array:
	for i in range(1, path.size()):
		var step := path[i-1].distance_to(path[i])
		if step > length:
			path[i] = path[i-1].lerp(path[i], length / step)
			path.resize(i+1)
			break
		length -= step
	return path


static func _blend(path: PackedVector3Array, first: int, last: int) -> void:
	for pass_id in 3:
		var prior := path.duplicate()
		for i in range(first, mini(last, path.size() - 1)):
			path[i] = prior[i] * .5 + (prior[i-1] + prior[i+1]) * .25


func _add(key: String, region: String, root: Dictionary, path: PackedVector3Array, radius: float,
		kind := "hair", taper := .89) -> void:
	if kind in ["hair", "plait"]:
		path = _trim(path, traits.hair_length - approach)
	var bytes := seeds.child(key, "pigment").bytes
	var tint := Color.WHITE
	if root:
		var ids: Vector3i = root.indices
		var w: Vector3 = root.weights
		var p := (_reference[ids.x]*w.x + _reference[ids.y]*w.y + _reference[ids.z]*w.z) * 1000.
		var gray := Age.scalp(traits,p)
		var local := 1.
		if key.begins_with("fall/") or key.begins_with("lift/") or key.count("/") == 1:
			var crown := 1.-smoothstep(9.,60.,Vector2(p.x,p.z-94.).length())
			var temple := smoothstep(23.,57.,absf(p.x))*(1.-smoothstep(10.,55.,p.z))
			local -= .65*maxf(crown*traits.crown_loss,temple*traits.temple_loss)
		radius *= mass*local
		tint = Pigment.sample(traits,bytes[1]/256.,gray,bytes[2]/256.)
		var blend := .87 if key.begins_with("fall/") else .72
		tint = tint.lerp(Pigment.sample(traits,.34,gray),blend).darkened(.025 + .13 * bytes[0]/255.)
	if kind == "tie":
		tint = Color("3b2420")
	if kind == "pin":
		tint = Color("ce9a5f")
	locks.append({"id": key, "region": region, "root": root, "path": path, "approach": approach,
			"radius": radius, "color": tint, "kind": kind, "taper": taper, "seed": bytes[3]})


static func _region(angle: float) -> String:
	if absf(angle) < .67:
		return "front"
	if absf(angle) > 2.48:
		return "nape"
	var side := "left" if angle < 0. else "right"
	return side + ("_temple" if absf(angle) < 1.35 else "_side")


func _curtain(lower_only := false) -> void:
	var textured := family == "textured"
	var loose := not textured
	var count := 40 if textured else 58
	var flow: float = traits.comb * .18
	var fullness: float = .008 + traits.fullness * .012
	var width: float = .010 + traits.hair_width * .014
	for i in count:
		var key := "fall/%02d" % i
		var b := seeds.child(key).bytes
		var angle := lerpf(1.09, TAU - 1.09, (i + .09 + .72 * b[0] / 255.) / count)
		if angle > PI:
			angle -= TAU
		var side := signf(angle)
		var back := -cos(angle)
		var outward := Vector3(sin(angle), 0., back)
		# Interleave full-length underlayers with lighter, shorter outer
		# sections. Keep the same four wind groups and nine crown samples.
		var outer := loose and i % 2 == 1
		var framing := 1. - smoothstep(-.46, .28, back)
		var offset := b[1] * .00035
		if loose:
			offset += .02 if outer else .32
		var root := _root(key, Vector3(part * 10. + side * offset,
				1. if not lower_only else .36, back * (2.14 if back < 0. and not lower_only else 1.16)))
		var path := PackedVector3Array([root.point])
		var start: Vector3 = ((root.point - origin) / size).normalized()
		var length: float = traits.hair_length
		var drop := minf(length - .14, lerpf(.19, .675, traits.hair_drop))
		var wave := .0018
		match style:
			"bob": drop = .105 + .042 * traits.hair_drop
			"shag": drop = .06 + .092 * traits.hair_drop + .055 * b[1] / 255.
			"center_part": drop = .02 + .084 * traits.hair_drop
			"wavy": wave = .011 + .009 * traits.curl
			"coils": drop = .042 + .078 * traits.hair_drop
		drop *= .95 + .05 * b[3] / 255.
		if family == "long" or lower_only:
			# The outer line rises towards the cheek. The inner lengths
			# still reach the nape and form a shallow U across the back.
			drop *= .84 + .16 * back
			if outer:
				drop *= (.70 if style == "layered" else .92) - .28 * framing
			drop *= .96 + .075 * b[2] / 255.
		elif family == "medium":
			drop *= .92 + .08 * back
			if outer:
				drop *= .90 if style == "bob" else .78
		else:
			drop *= .83 + .17 * smoothstep(-.5, .15, back)
		var phi := b[5] / 255. * TAU
		var loft: float = fullness * (.68 + b[6] / 360.)
		var depth := width
		if loose:
			depth *= .95 if outer else .38
			loft *= 1.06 if outer else .52
		var rim := _rim(angle) + outward * (depth + loft * .55)
		rim.y += sin(3. * angle) * .009 + .009 * sin(phi)
		for j in range(1, 10):
			var t := j / 9.
			var direction := start.slerp(outward, t)
			var point := origin + direction * (size + Vector3.ONE * ((loft + .003) * (1. - pow(1. - t, 6.)) + depth * t * t))
			point += Vector3(flow * .035, .012 * traits.hair_rise, 0.) * sin(PI * t)
			# Keep the same scalp binding while the part opens.
			point.x += side * .021 * traits.part_loss * sin(PI * sqrt(t)) * (1. - t)
			point = point.lerp(rim, pow(t, 6.))
			path.append(point)
		var steps := maxi(8, ceili(drop / (.005 if textured else .011)))
		for j in range(1, steps + 1):
			var t := float(j) / steps
			var y := drop * t
			var sway := .006 * sin(phi + 7. * t) + wave * sin(y * 40. + 1.7 * angle)
			if loose:
				# Waves travel across adjacent sections. Use the continuous
				# angle at the nape so the two halves never split there.
				var phase := wrapf(angle, 0., TAU) - PI
				var bend := y * (39. + 4. * sin(phase * 4.)) + phase * 2. + flow
				sway = wave * sin(bend + (.65 if outer else 0.)) + .004 * sin(phi + y * 24.)
			var point := rim - UP * y + outward * (sway - t * .007) * smoothstep(0., .04, y)
			if style == "layered" and outer:
				var feather := smoothstep(.52, 1., t)
				point += outward * (.011 * sin(t * PI) + .016 * feather)
				point.z += .014 * feather * sin(2. * angle)
			if family == "long" or lower_only:
				var shoulders := smoothstep(.055, .205, y)
				point.z += (.013 + .107 * (1. - smoothstep(-.4, .92, back))) * shoulders
				point.x += outward.x * (.009 * sin(PI * t) - .017 * t * t)
				# Short face-framing locks turn in below the cheek.
				if outer:
					point.z -= framing * (.037 + .013 * sin(phi)) * smoothstep(.014, .12, y)
					point.x -= side * framing * .011 * smoothstep(.04, .14, y)
			elif family != "medium" and style != "coils":
				point.z += (.019 + .105 * (1. - smoothstep(-.34, .86, back))) * smoothstep(.035, .234, y)
				point.x += side * .019 * smoothstep(.04, .15, y) * (1. - smoothstep(.17, .3, y))
			else:
				point.z += .008 * sin(phi) * t
				point.x -= outward.x * .012 * t * t
			point.x += ((.007 if loose else .015) * sin(phi) + flow * .10) * t
			if style in ["ringlets", "coils"]:
				var pitch := .89 + .22 * b[7] / 255.
				var a := phi + y * pitch * (135. if style == "ringlets" else 248.)
				point += Vector3(cos(a), 0., sin(a)) * (.010 if style == "ringlets" else .006) * smoothstep(0., .023, y)
			path.append(point)
		_blend(path, 1, 12 if textured else path.size() - 1)
		var radius := (.009 if textured else .012) * (.85 + b[4] / 710.)
		if loose:
			var taper := .91 if outer else .75
			if family == "medium":
				taper = .42 if style == "bob" else .62
			_add(key, _region(angle), root, path, radius * (.80 if outer else 1.), "hair", taper)
			locks.back().outer = outer
		elif style == "twists":
			_twist(key, _region(angle), root, path, radius)
		else:
			_add(key, _region(angle), root, path, radius, "hair", .26 if style == "locs" else .85)


func _twist(key: String, region: String, root: Dictionary, path: PackedVector3Array, radius: float) -> void:
	for j in 2:
		var lock := path.duplicate()
		var d := 0.
		for i in range(1, path.size()):
			d += path[i].distance_to(path[i-1])
			var a := d * 103. + j * PI
			lock[i] += Vector3(cos(a), 0., sin(a)) * radius * .47
		_add(key + "/%d" % j, region, root, lock, radius * .64, "hair", .57)


func _gather() -> void:
	if style == "cornrows":
		_rows()
		return
	if style == "crown_braid":
		var headband := PackedVector3Array()
		for i in 81:
			var a := TAU * (i / 80. - .5)
			var radial := Vector3(sin(a), .62 + .17 * cos(a), -cos(a)).normalized()
			headband.append(origin + radial * (size + Vector3.ONE * .017))
		var start := _root("crown", Vector3(0., .64, 1.))
		_braid("wreath", start, headband, .009, false)
		ties.append(headband[0])
		return
	if style == "half_up":
		_curtain(true)
	var twin := style in ["twin_tails", "twin_braids"]
	var high := style in ["high_tail", "high_bun", "updo", "half_up"]
	for group in (2 if twin else 1):
		var side := 0. if not twin else (-1. if group == 0 else 1.)
		var direction := Vector3(side * 1.18, .87 if high else -.48, 1.).normalized()
		if style == "high_bun":
			direction = Vector3(0., 1., .33).normalized()
		var tie := origin + direction * (size + Vector3.ONE * .019)
		ties.append(tie)
		var id := "gather/%d" % group
		var bundle_root := _root(id, direction)
		approach = 0.
		var route := .0
		# Route thin scalp sections around the skull to a single constrained tie.
		for j in 26:
			var key := id + "/%02d" % j
			var angle := side * PI * (j + .5) / 26. if twin else TAU * j / 26. - PI
			var start := Vector3(sin(angle), .18 + .88 * maxf(0., cos(angle)), -cos(angle)).normalized()
			var root := _root(key, start)
			var path := PackedVector3Array([root.point])
			for k in range(1, 12):
				var t := k / 11.
				var axis := start.slerp(direction, t)
				var thick := .007 + .006 * sin(t * PI)
				path.append((origin + axis * (size + Vector3.ONE * thick)).lerp(tie, pow(t, 9.)))
			route = maxf(route, _length(path))
			_add(key, _region(angle), root, path, .009, "hair", .56)
		approach = route
		var radius : float = (.012 if twin else .018) * (.78 + .4 * traits.fullness)
		_band(id, tie, direction, radius * .87 * mass)
		if family == "pinned":
			_pin(id, bundle_root, tie, direction)
		elif family == "braided":
			var path := PackedVector3Array()
			var length := minf((traits.hair_length - approach - .04) * .64, .16 + traits.hair_drop * .43)
			for j in 61:
				var t := j / 60.
				path.append(tie + Vector3(side * .019 * t + .013 * sin(t * 4.), -length * t,
						(.022 + .025 * absf(side)) * smoothstep(0., .12, t * length)))
			_braid(id, bundle_root, path, radius * .74, true)
		else:
			_tail(id, bundle_root, tie, direction, radius)


func _tail(key: String, root: Dictionary, tie: Vector3, direction: Vector3, radius: float) -> void:
	for j in 22:
		var id := key + "/tail/%d" % j
		var b := seeds.child(id).bytes
		var reach := minf(traits.hair_length - approach - .03, .17 + .50 * traits.hair_drop)
		reach *= .73 + .27 * b[0] / 255.
		var angle := TAU * j / 22.
		var spread := Vector3(cos(angle), 0., sin(angle)) * radius * mass * (1. + b[2] / 210.)
		var top := Vector3(direction.x * .028, maxf(0., direction.y) * .066,
				.041 + .006 * absf(direction.x)) * minf(1., reach / .19)
		var path := PackedVector3Array([tie + spread * .15])
		for i in range(1, 23):
			var t := i / 22.
			var point := tie + top * (1. - pow(1. - t, 7.)) - UP * (reach * t * smoothstep(0., .26, t))
			point += spread * (.15 + .85 * smoothstep(0., .33, t)) + SIDE * (.018 * sin(t * 5. + direction.x) * t)
			point += BACK * (.016 * traits.curl * sin(10. * t + angle) * t)
			path.append(point)
		_add(id, "nape", root, path, radius * .63)


func _band(key: String, center: Vector3, direction: Vector3, radius: float) -> void:
	var x := UP.cross(direction).normalized()
	if x == Vector3.ZERO:
		x = SIDE
	var y := direction.cross(x)
	var path := PackedVector3Array()
	for i in 25:
		var a := i * TAU / 24.
		path.append(center + (x * cos(a) + y * sin(a)) * radius)
	_add(key + "/band", "nape", {}, path, .004, "tie", 0.)


# Three sections exchange sides. Double frequency depth gives alternating
# over and under crossings. Transport the frame around the crown.
func _braid(key: String, root: Dictionary, line: PackedVector3Array, radius: float, loose: bool) -> void:
	var length := _length(line)
	var turns := maxi(2, roundi(length / (radius * 7.)))
	for part_id in 3:
		var path := PackedVector3Array()
		if not loose:
			path.append(root.point)
		for i in line.size():
			var t := float(i) / (line.size()-1)
			var angle := TAU * (turns * t + part_id / 3.)
			var scale := radius * mass * (1. - .63 * t if loose else 1.)
			var axis := (line[mini(i+1, line.size()-1)] - line[maxi(0,i-1)]).normalized()
			var x := SIDE.slide(axis).normalized() if loose or style == "cornrows" else UP.slide(axis).normalized()
			var y := axis.cross(x)
			if not loose and style == "cornrows":
				scale *= .22 + .78 * smoothstep(0., .07, minf(t, 1. - t))
			path.append(line[i] + scale * (x * sin(angle) + y * .61 * sin(2. * angle)))
		if not loose and style == "cornrows":
			path.append(_root(key, (line[-1] - origin) / size).point)
		_add(key + "/braid/%d" % part_id, "nape" if loose else "crown", root,
				path, radius * .84, "plait", .63 if loose else 0.)
	if loose:
		_band(key + "/end", line[-2], Vector3.DOWN, .67 * radius * mass)


func _rows() -> void:
	for j in range(-5, 6):
		var key := "row/%d" % j
		var line := PackedVector3Array()
		var root: Dictionary
		for i in 91:
			var t := float(i) / 90.
			var x := j * .154 + .055 * sin(6. * t + j * .4)
			var angle := lerpf(-.98, 1.93, t)
			var axis := Vector3(x, sqrt(1. - x*x) * cos(angle), sqrt(1. - x*x) * sin(angle))
			if i == 0:
				root = _root(key, axis)
			line.append(origin + axis * (size + Vector3.ONE * .007))
		_braid(key, root, line, .0046, false)


func _pin(key: String, root: Dictionary, tie: Vector3, axis: Vector3) -> void:
	var width : float = (.036 + .023 * traits.hair_width) * (1.36 if style == "chignon" else 1.)
	var height : float = (.025 + .023 * traits.hair_rise) * (1.45 if style == "updo" else 1.)
	var y := axis.cross(SIDE)
	var center := tie + .021 * axis
	for j in 17:
		var phase := TAU * j / 17.
		var path := PackedVector3Array([tie])
		for k in range(1, 26):
			var t := k / 25.
			var a := phase + t * 4.7
			var offset : Vector3 = (SIDE * width * cos(a) + y * height * sin(a)) * sin(t * PI)
			path.append(center + offset - axis * .03 * cos(PI * t))
		_add(key + "/roll/%d" % j, "crown", root, path, .013, "hair", .46)
	for side in [-1, 1]:
		var across: Vector3 = (SIDE + y * (.38 * side)) * (width + .023)
		_add(key + "/pin/%d" % side, "crown", {}, PackedVector3Array([center - across, center + across]), .002, "pin", 0.)


func _sculpt() -> void:
	var compact := family == "sculpted"
	var curled := style in ["afro", "high_curls"]
	var count := 144 if compact else (490 if curled else 270)
	var rise: float = .052 + .076 * traits.hair_rise
	var span: float = .037 + .063 * traits.hair_width
	for i in count:
		var key := "lift/%d" % i
		var b := seeds.child(key).bytes
		# Distribute an even density around the crown without horizontal tiers.
		var angle := wrapf(i * 2.39996323, -PI, PI)
		var h := (i + .5) / count
		var elevation := asin(h)
		if not compact and elevation < .61 * cos(angle) - .03:
			continue
		var n := Vector3(sin(angle) * cos(elevation), h, -cos(angle) * cos(elevation))
		if compact:
			var width := .095 if style == "mohawk" else .58
			var a := lerpf(-.92, 1.94 if style == "mohawk" else 1.06, h)
			n = Vector3(width * cos(angle), cos(a), sin(a)).normalized()
		var root := _root(key, n)
		var path := PackedVector3Array([root.point])
		var x := n.cross(BACK).normalized()
		var y := n.cross(x)
		var loft := n * Vector3(span, rise, span) * lerpf(.52,1.,mass)
		var flow := Vector3.ZERO
		match style:
			"afro":
				# Round the underside into the temples and nape. Even a broad
				# crown needs lift above the forehead and shorter edge curls.
				var edge := maxf(0., .61 * cos(angle) - .03)
				var fullness := smoothstep(edge - .22, edge + .38, elevation)
				var spread := .72 * span * lerpf(.34, 1., fullness)
				loft = n * Vector3(spread, .036 + .65 * rise, spread)
				flow = UP * (.015 * fullness)
			"mohawk":
				loft = Vector3(n.x * .18, n.y, n.z * .62) * rise
				flow = BACK * .04
			"undercut", "asymmetric", "shaved_sides":
				_sweep(key, root, n, b)
				continue
			"pompadour":
				loft *= Vector3(.25, 1., .52) * smoothstep(-.08, .68, h) * smoothstep(.61, -.75, n.z)
				flow = BACK * .09
			"bouffant":
				loft *= Vector3(.51, 1., .69) * smoothstep(-.26, .87, h)
				flow = BACK * .081
			"high_curls":
				loft *= Vector3(.58, 1., .67) * smoothstep(-.32, .76, h)
				flow = UP * .033
		if loft.length() < .008:
			continue
		loft *= .88 + .24 * b[2] / 255.
		flow *= .73 + .45 * b[3] / 255.
		var steps := 16 if curled else 11
		for j in range(1, steps+1):
			var t := float(j) / steps
			var a := 11. * t + b[0]
			var point: Vector3 = root.point + flow * t + loft * sin(t * (1.98 if curled else 2.42))
			if curled:
				point += (x * sin(a) + y * cos(a)) * .006 * t
			else:
				point += n * (.013 * sin(PI * t)) + x * (.006 * sin(a * .31) * t)
			path.append(point)
		_add(key, _region(angle) if n.y < .67 else "crown", root, path,
				.008 if compact else .014, "hair", .64 if curled else .89)


# The comb follows the individual skull. Bend back toward the temple at
# the ends to keep the tips close to the skin.
func _sweep(key: String, root: Dictionary, n: Vector3, b: PackedByteArray) -> void:
	var across := Vector3(-1., 0., .38)
	var length := .68
	if style == "asymmetric":
		across = Vector3(1., 0., -.16)
		length = 1.28
	elif style == "shaved_sides":
		across = Vector3(.16, 0., 1.)
		length = .92
	var axis := UP.cross(across).normalized()
	var start: Vector3 = ((root.point - origin) / size).normalized()
	var path := PackedVector3Array([root.point])
	length *= (.78 + .32 * b[1] / 255.) * (1. - .34 * maxf(0., n.dot(across)))
	var lift: float = .017 + .019 * traits.hair_rise + .007 * b[2] / 255.
	var margin: Vector3 = root.point - origin - start * size
	for i in range(1, 15):
		var t := i / 14.
		var dir := start.rotated(axis, t * length)
		var height := lift * sin(2.82 * t) + .006 * t
		var p := origin + dir * (size + Vector3.ONE * height) + margin * (1. - t)
		if style == "asymmetric":
			p.y -= .035 * t * t
			p.x += .013 * t * t
		path.append(p)
	_add(key, "crown", root, path, .009, "hair", .89)
