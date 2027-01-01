extends RefCounted
## Form a temporary set of exposed locks from the neutral groom.
## The original bindings, seeds, tints and per-lock length budgets stay intact.
const Guides := preload("hair_guides.gd")
const UP := Vector3.UP
const BACK := Vector3.BACK


static func _failure(section: String, reason: String) -> Dictionary:
	return {"section": section, "reason": reason}


static func _adjust(result: Dictionary, section: String, change: String, message: String) -> void:
	result.decision = "adjusted"
	result.section = section
	result.adjustment = change
	result.reason = message


static func _rim(fit: Dictionary, point: Vector3) -> Vector3:
	var direction: Vector3 = point - fit.band.center
	var t := fposmod(atan2(direction.x, -direction.z), TAU) * 32. / TAU
	var index := floori(t)
	return fit.band.path[index%32].lerp(fit.band.path[(index+1)%32], t-index)


# Run each loose length under the edge. The first nine samples now form
# a short bend from the band to the old side or rear guide.
static func _fall(lock: Dictionary, fit: Dictionary, floor_y: float) -> void:
	var path: PackedVector3Array = lock.path
	var start := mini(path.size()-1, 9)
	var edge := _rim(fit, path[start])
	var side: Vector3 = (edge - fit.band.center).normalized()
	var rim := path[start]
	rim.y = minf(rim.y, floor_y - .041)
	edge.y = floor_y - .003
	var old := Guides._length(path)
	for i in range(start+1):
		var t := float(i) / start
		path[i] = edge.lerp(rim, smoothstep(.27, 1., t))
		path[i].y = lerpf(edge.y, rim.y, t)
		path[i] += side * (.002 + .006 * t) * (1.-t)
	for i in range(start+1, path.size()):
		path[i].y = minf(path[i].y, rim.y - .0005 * (i-start))
	lock.path = Guides._trim(path, old)


# Relocate the gathered tip and smoothly turn the first few centimeters
# through the available exit. Keep the outer portion of each curl.
static func _move(lock: Dictionary, from: Vector3, target: Vector3, high: bool, pinned: bool) -> void:
	var path: PackedVector3Array = lock.path
	var old := Guides._length(path)
	var roll := Basis(Vector3.RIGHT, PI * .40 if high else -.41)
	for i in path.size():
		var local := path[i] - from
		if pinned:
			local = roll * local * .79
		elif lock.kind == "tie" and not "/end/" in lock.id:
			var angle := TAU * i / (path.size() - 1)
			local = Vector3(cos(angle), sin(angle), 0.) * local.length()
		elif lock.kind == "plait":
			var entry := smoothstep(0., .043, -local.y)
			local.z = lerpf(.010, maxf(local.z, .012), entry)
			local.x *= lerpf(.64, 1., entry)
		elif "/tail/" in lock.id:
			var t := float(i) / (path.size() - 1)
			var route := Vector3(local.x * .72, -.042 * t, .036 * smoothstep(0., .22, t))
			local.y = minf(0., local.y)
			local.z = maxf(.031, local.z)
			local = route.lerp(local, smoothstep(.12, .31, t))
		path[i] = target + local
	lock.path = Guides._trim(path, old) if lock.kind == "hair" else path


static func arrange(result: Dictionary, fit: Dictionary, groom, shell: Dictionary, restyle: bool) -> Dictionary:
	var hair: Dictionary = fit.hair
	var anchors: PackedVector3Array = hair.ties
	var band: Vector3 = fit.band.center
	var floor_y: float = shell.frame.origin.y + shell.rings[0][0].y
	var back: Vector3 = fit.band.path[16]
	var sweep: bool = hair.family in ["voluminous", "sculpted"]
	var pinned: bool = hair.family == "pinned"
	var high: bool = hair.style in ["high_tail", "half_up", "updo", "high_bun"]
	var trailing: bool = hair.family in ["pinned", "gathered"] or hair.style in ["braid", "twin_braids"]
	var through := false
	var buried := false
	var lower: bool = restyle and "lower_tie" in shell.adjustments
	var nape: bool = "nape" in shell.edges
	var bun: float = .032 + groom.traits.hair_rise * .021
	var volume: float = hair.minimum_thickness + groom.mass * (.008 * groom.traits.fullness + .003 * groom.traits.curl)
	var space: float = shell.minimum - shell.clearance
	var ties := PackedVector3Array()
	result.floor_y = floor_y
	result.route_samples = 0
	result.exit_slack = 1.
	result.rim = shell.rings[0]
	result.origin = shell.frame.origin
	result.rear = shell.exits[0] if shell.exits else {}
	for section in hair.regions:
		result.sections[section] = "compressed" if section in shell.coverage else "free"
	if sweep and volume > space + shell.pocket:
		if not restyle or "sweep_back" not in shell.adjustments or space + .00001 < volume * .49:
			return _failure("crown", "Too much volume. Allow a swept arrangement or choose a deeper crown.")
		_adjust(result, "crown", "sweep_back", "Swept the tall sections back under the crown.")
		result.sections.crown = "redirected"
	if not nape and trailing and restyle and "tuck" in shell.adjustments and space >= .017:
		buried = true
		_adjust(result, "nape", "tuck", "Unpinned and tucked the lengths into the hood.")
		result.sections.nape = "concealed"
	elif pinned and high and shell.pocket >= bun:
		buried = true
		result.sections.crown = "concealed"
	elif trailing:
		if shell.exits and anchors.size() == 1 and not pinned:
			var hole: Dictionary = shell.exits[0]
			var width: float = groom.mass * (.013 + groom.traits.fullness * .006) * (1.08 if hair.family == "braided" else 1.)
			if hole.radius >= width + shell.clearance:
				through = true
				var port: Vector3 = shell.frame * hole.position
				result.exits.append(port)
				ties.append(port + hole.direction * (shell.thickness + .006))
			elif not lower:
				return _failure("rear", "The opening is narrower than the gathered bundle. Widen it or permit a low tie.")
		if not through:
			if not nape or (high and not lower):
				return _failure("rear", "The crown blocks the tie. Allow a lower tie or choose an opening.")
			if high:
				_adjust(result, "rear", "lower_tie", "Lowered the tie below the rear edge.")
			for tie in anchors:
				var foot := _rim(fit, tie) if anchors.size() > 1 else back
				var outward := (foot-band).normalized()
				var target := foot + outward * (.023 if pinned else .010)
				target.y -= maxf(.048, bun + .022) if pinned else .029
				ties.append(target)
				result.exits.append(target)
		result.sections.nape = "gathered"
	if not nape and (hair.family in ["textured", "long"] or hair.style in ["shag", "bob", "center_part", "half_up"]):
		if not restyle or "tuck" not in shell.adjustments:
			return _failure("nape", "Leave the lower edge open or tuck the lengths into the hood.")
		_adjust(result, "nape", "tuck", "Tucked the loose lengths inside the hood.")
		buried = true
	result.ties = ties
	for original in groom.locks:
		var key: String = original.id
		var lock: Dictionary = original.duplicate(true)
		if key.begins_with("lift/") and nape and hair.style in ["afro", "high_curls"] and lock.path[0].y < floor_y and lock.path[0].z > band.z - .039:
			# Retain the lower curls, including their individual tip shapes.
			var bend: PackedVector3Array = lock.path
			var length := Guides._length(bend)
			var reach := .022 + .036 * sin(lock.seed * .71) ** 2.
			var wave: float = lock.seed
			for j in range(1, bend.size()):
				var t := j / float(bend.size()-1)
				var q := bend[j]
				var radius := (q - bend[0]).slide(UP)
				q -= radius * (.26 + .25*t)
				q.y = lerpf(bend[0].y, floor_y - reach, t) + .006 * sin(wave + t*11.)
				bend[j] = q
			lock.path = Guides._trim(bend, length)
			lock.id = "edge/" + key
			result.sections[lock.region] = "redirected"
		elif key.begins_with("fall/") and not buried:
			_fall(lock, fit, floor_y)
			result.sections[lock.region] = "redirected"
		elif key.begins_with("gather/") and not buried and (lock.approach > 0. or lock.kind in ["pin", "tie"]):
			var group := int(key.get_slice("/", 1))
			_move(lock, anchors[group], ties[group], high, pinned)
			if not through:
				for j in lock.path.size():
					var p: Vector3 = lock.path[j]
					p.y = minf(p.y, floor_y - lock.radius - .008)
					lock.path[j] = p
			if not pinned and lock.kind in ["hair", "plait"]:
				# Include the interior part of the bend for cutaway views.
				var path: PackedVector3Array = lock.path
				var opening: Vector3 = result.exits[group]
				path.insert(0, opening.lerp(path[0], .27))
				path.insert(0, opening - BACK * .007)
				lock.path = Guides._trim(path, hair.available_length - lock.approach)
		else:
			if buried and lock.region in result.sections:
				result.sections[lock.region] = "concealed"
			result.covered.append(key)
			continue
		# Recheck the routed segments at the aperture, including the
		# narrowest cross-section and the outer edge of the binding.
		if through and key.begins_with("gather/") and lock.kind in ["hair", "plait"]:
			var port: Vector3 = result.exits[0]
			for j in range(1, lock.path.size()):
				for t in [.5, 1.]:
					var v: Vector3 = lock.path[j-1].lerp(lock.path[j], t) - port
					if v.z < shell.thickness + .003:
						var slack: float = shell.exits[0].radius - v.slide(BACK).length() - lock.radius - shell.clearance
						result.route_samples += 1
						result.exit_slack = minf(result.exit_slack, slack)
						if slack < -.0001:
							return _failure("rear", "Bundle contacts the binding. Widen the opening.")
		result.exposed.append(key)
		result.locks.append(lock)
	return {}
