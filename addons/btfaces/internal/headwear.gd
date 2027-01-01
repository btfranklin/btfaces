extends RefCounted
## A prop supplies interior sections in the local frame of its attachment.
## The solver owns neither the prop mesh nor any mutable portrait state.
const Route := preload("hair_route.gd")
const UP := Vector3.UP
const BACK := Vector3.BACK


static func refusal(id: String, section: String, reason: String) -> Dictionary:
	return {"decision": "incompatible", "item": id, "section": section, "reason": reason, "adjustment": ""}


# A starting block for a prop maker. Ring zero follows the forehead.
# The last vertex joins the first implicitly. Rigid designs set stretch to zero.
static func block(fit: Dictionary, id: String, options := {}) -> Dictionary:
	var gap: float = options.get("gap", .012)
	var stand: float = options.get("stand", 0.)
	var height: float = options.get("height", 0.)
	var radius: float = options.get("rear", 0.)
	var center: Vector3 = fit.band.center
	var rings := []
	for skin in fit.crown.rings:
		var ring := PackedVector3Array()
		for j in skin.size():
			var p: Vector3 = skin[j] - center
			var t: float = p.y / fit.crown.height
			var side := (fit.band.path[j] as Vector3) - center
			side = side.normalized()
			var wall: Vector3 = fit.band.path[j] - center
			var contour := p.slide(UP).lerp(wall, stand)
			ring.append(contour + side * gap + UP * (p.y + (gap + height) * t))
		rings.append(ring)
	var exits := []
	if radius > 0.:
		var port: Vector3 = rings[0][16] + UP * (radius + .005)
		exits.append({"position": port, "direction": BACK, "radius": radius})
	return {"id": id, "slot": "crown", "anchor": "HatAnchor", "offset": Transform3D.IDENTITY,
			"rings": rings, "clearance": .001, "thickness": options.get("thickness", .003),
			"stretch": options.get("stretch", 0.), "brim": options.get("brim", 0.),
			"material": options.get("material", "fabric"), "contact": "band",
			"coverage": options.get("coverage", ["front", "crown"]), "exits": exits,
			"edges": options.get("edges", ["nape","left","right"]),
			"over": options.get("over", []), "adjustments": options.get("adjustments",
					["lower_tie","sweep_back","tuck","route"]), "pocket": options.get("pocket", 0.)}


static func _metric(v: Variant, maximum := .20) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= 0. and v <= maximum


static func _check(item: Dictionary, fit: Dictionary) -> String:
	if item.get("id") is not String or item.id.is_empty() or item.get("anchor") not in fit.anchors:
		return "Specify the item and an existing attachment."
	if item.get("offset") is not Transform3D or not item.offset.is_finite() or not item.offset.basis.is_equal_approx(Basis.IDENTITY):
		return "Use an upright attachment and a finite local offset."
	if not _metric(item.get("clearance")) or not _metric(item.get("thickness")) or not _metric(item.get("stretch")):
		return "Specify clearance, thickness and stretch in meters."
	if item.get("over") is not Array or item.get("material") is not String:
		return "Declare permitted layers and material."
	match item.get("slot"):
		"crown":
			if item.get("rings") is not Array or item.rings.size() != fit.crown.rings.size():
				return "Supply one closed section per skull ring."
			for ring in item.rings:
				if ring is not PackedVector3Array or ring.size() != fit.band.path.size():
					return "Match the sample count and winding of the band."
				for p in ring:
					if not p.is_finite():
						return "Check the interior for invalid coordinates."
			for key in ["coverage", "edges", "adjustments", "exits"]:
				if item.get(key) is not Array:
					return "Declare the " + key + " of the item."
			if not _metric(item.get("brim")) or not _metric(item.get("pocket")):
				return "Check brim and crown allowances."
			if item.anchor != "HatAnchor" or item.exits.size() > 1:
				return "Use the hat frame and at most one rear opening."
			for hole in item.exits:
				if hole is not Dictionary or hole.get("position") is not Vector3 or not hole.position.is_finite() \
						or hole.get("direction") != BACK or not _metric(hole.get("radius"), .045) or hole.radius == 0.:
					return "Use a finite rear opening directed along +Z."
		"eyes", "jaw":
			var marker := "EyewearAnchor" if item.slot == "eyes" else "FaceCoverAnchor"
			if item.anchor != marker:
				return "Use " + marker + " for this contact."
			if not _metric(item.get("depth")):
				return "Specify the distance to the inner face."
		_: return "Choose a crown, eyes or jaw contact."
	return ""


# Sample both ends and the midpoint of each span. Correspondence is
# fixed by the 32 anatomical rays, even when the head is asymmetric.
static func _sample(fit: Dictionary, item: Dictionary, inner: Array) -> Dictionary:
	var minimum := INF
	var location := Vector2i.ZERO
	var band: Vector3 = fit.band.center
	var offset: Vector3 = item.frame.origin - band
	for k in item.rings.size():
		var ring: PackedVector3Array = item.rings[k]
		var skin: PackedVector3Array = fit.crown.rings[k]
		for j in ring.size():
			var angle := j * TAU / ring.size()
			var side := Vector3(sin(angle), 0., -cos(angle))
			var tangent := UP.cross(side)
			# A crown may follow a section's own center or straighten
			# toward the band. The centers can differ by several cm.
			var shift := (skin[j] - band).dot(tangent)
			var slip := (ring[j] + offset).dot(tangent)
			if absf(slip - clampf(slip, minf(0., shift), maxf(0., shift))) > .007 or (k and ring[j].y <= item.rings[k-1][j].y):
				return refusal(item.id, "crown", "Align the sections with the head and keep them in ascending order.")
			if k == 0 and absf(ring[j].y + offset.y) > .004:
				return refusal(item.id, "band", "Place the contact edge on the hat band.")
			# Three samples on every radial seam and circumferential edge.
			for step in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1)]:
				if k == 0 and step.y:
					continue
				var row: int = k + step.y
				var col: int = j + step.x
				var p: Vector3 = ring[j].lerp(item.rings[row][col], .5) + item.frame.origin
				var base: Vector3 = inner[k][j].lerp(inner[row][col], .5)
				var normal := (base - band).slide(UP).normalized()
				var distance := (p-base).dot(normal)
				if k > 0:
					var y: float = (skin[j].y + fit.crown.rings[row][col].y) * .5 - band.y
					distance = minf(distance, (p.y-base.y) * fit.crown.height / y)
				if distance < minimum:
					minimum = distance
					location = Vector2i(k, j)
	item.minimum = minimum
	item.location = location
	return {}


static func _expand(fit: Dictionary, item: Dictionary, amount: float, outer: bool) -> Array:
	var rings := []
	for k in item.rings.size():
		var ring: PackedVector3Array = item.rings[k].duplicate()
		for j in ring.size():
			var skin: Vector3 = fit.crown.rings[k][j] - fit.band.center
			var rise := skin.y / float(fit.crown.height)
			ring[j] += ((fit.band.path[j] - fit.band.center).normalized() + UP * rise) * amount
			if outer:
				ring[j] = item.frame * ring[j]
		rings.append(ring)
	return rings


static func _measure(fit: Dictionary, item: Dictionary, inner: Array, required: float) -> Dictionary:
	var error := _sample(fit, item, inner)
	if error:
		return error
	var extra := maxf(0., required - item.minimum)
	# An oblique ray through a shifted section gains less clearance
	# than a radial one. Measure each correction against the same skin.
	for step in 4:
		var remaining: float = required - item.minimum
		if remaining < .000001 or item.expansion >= item.stretch:
			break
		var growth := minf(remaining * 1.015, item.stretch - item.expansion)
		item.expansion += growth
		item.rings = _expand(fit, item, growth, false)
		error = _sample(fit, item, inner)
		if error:
			return error
	if item.minimum < required - .00001:
		return refusal(item.id, "crown", "Crown needs %.1f mm more room. Choose a larger block or a flexible wrap." % (extra*1000.))
	item.outer = _expand(fit, item, item.thickness, true)
	for hole in item.exits:
		hole.position += BACK * item.expansion
		var back: Vector3 = item.rings[0][16]
		if absf(hole.position.z - back.z) > .006 or absf(hole.position.x - back.x) > .006 \
				or hole.position.y < hole.radius or hole.position.y + hole.radius + .006 > item.rings[-1][16].y:
			return refusal(item.id, "rear", "Keep the opening inside the rear panel.")
	return {}


static func solve(fit: Dictionary, groom, items: Array, restyle: bool) -> Dictionary:
	var layers := []
	var inner: Array = fit.crown.rings
	var previous := ""
	var slots := []
	var shell := {}
	var result := {"decision": "fits", "section": "head", "item": "", "reason": "Clearance verified.",
			"adjustment": "", "items": layers, "covered": [], "exposed": [], "sections": {},
			"style": groom.style, "ties": fit.hair.ties.duplicate(), "exits": [], "locks": [],
			"conceal_beard": false}
	for raw in items:
		if raw is not Dictionary:
			return refusal("", "item", "Supply a prop description.")
		var item: Dictionary = raw.duplicate(true)
		var error := _check(item, fit)
		if error:
			return refusal(str(item.get("id", "")), "item", error)
		if previous and previous not in item.over:
			return refusal(item.id, "layers", "Choose a layer that fits over " + previous + ".")
		if item.slot in slots and item.slot != "crown":
			return refusal(item.id, item.slot, "This contact is occupied.")
		item.frame = fit.anchors[item.anchor] * item.offset
		item.expansion = 0.
		item.location = Vector2i.ZERO
		if item.slot == "crown":
			if "eyes" in slots or "jaw" in slots:
				return refusal(item.id, "layers", "Fit the inner head covering first.")
			var room := 0.
			if shell.is_empty() and groom.covered:
				room = maxf(fit.hair.minimum_thickness, fit.hair.shell * (.24 + .12 * groom.traits.curl))
				if groom.family in ["voluminous", "sculpted"]:
					var volume: float = fit.hair.minimum_thickness + .008 * groom.traits.fullness + .003 * groom.traits.curl
					room = maxf(room, volume * .49 if restyle and "sweep_back" in item.adjustments else volume)
			var failure := _measure(fit, item, inner, item.clearance + room)
			if failure:
				return failure
			if shell.is_empty():
				shell = item
			inner = item.outer
			item.panel = _panel(item)
		elif item.slot == "jaw":
			var depth: float = fit.nose_projection + fit.hair.beard_clearance + fit.jaw_travel + item.clearance
			# Positive local Z moves the inside of the cover toward the jaw.
			var available: float = item.depth - item.offset.origin.z
			item.expansion = maxf(depth - available, 0.)
			if item.expansion > item.stretch:
				return refusal(item.id, "jaw", "Allow more room for the beard and open jaw.")
			item.minimum = available + item.expansion - depth + item.clearance
			result.conceal_beard = true
		else:
			item.minimum = fit.eyewear.lens_z - (item.frame.origin.z - item.depth)
			if item.minimum < item.clearance:
				return refusal(item.id, "eyes", "Move the lenses clear of the eyes.")
		if item.expansion > .00001:
			result.decision = "adjusted"
			result.adjustment = "stretch"
			result.section = item.slot
			result.reason = "Added %.1f mm within the fabric allowance." % (item.expansion * 1000.)
		previous = item.id
		result.item = previous
		layers.append(item)
		slots.append(item.slot)
	if shell and groom.covered:
		if shell.exits and layers.size() > 1 and layers[1].slot == "crown":
			return refusal(layers[1].id, "rear", "Leave the inner opening uncovered.")
		var failure := Route.arrange(result, fit, groom, shell, restyle)
		if failure:
			return refusal(shell.id, failure.section, failure.reason)
	else:
		result.locks = groom.locks.duplicate(true)
		for key in fit.hair.regions:
			result.sections[key] = "free"
			result.exposed.append(key)
	return result


# Return the exposed edge and contact grid in item coordinates. Subdivide
# by arc on the rear panel so small exits keep their specified radius.
static func _panel(item: Dictionary) -> Array:
	var rings: Array = item.rings
	var grid := []
	for k in 9:
		grid.append(PackedVector3Array())
	for j in 96:
		var index := j / 3
		var strip := PackedVector3Array()
		for ring in rings:
			strip.append(ring[index].lerp(ring[(index+1)%32], (j%3) / 3.))
		var base := strip[0].y
		var top := strip[-1].y
		if item.exits and strip[0].z > .01:
			var hole: Dictionary = item.exits[0]
			var dx := absf(strip[0].x - hole.position.x)
			var radius: float = hole.radius + .006
			if dx < radius:
				base = hole.position.y + sqrt(radius * radius - dx * dx)
		for k in grid.size():
			var y := lerpf(base, top, k / 8.)
			for i in range(1, strip.size()):
				if strip[i].y >= y or i == strip.size()-1:
					grid[k].append(strip[i-1].lerp(strip[i], inverse_lerp(strip[i-1].y,strip[i].y,y)))
					break
	return grid
