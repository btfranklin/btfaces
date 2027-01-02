extends RefCounted
## All fields resolve from one immutable person and absolute ages. Pattern
## coordinates are millimetres on the undeformed reference head.
const PATTERNS := ["temples", "scattered", "streak", "patches"]
const COLOR := ["scalp_gray", "beard_gray", "mustache_gray", "brow_gray"]
const LOSS := ["temple_loss", "crown_loss", "diffuse_loss"]
const FIELDS := ["pigment_age", "density_age", "gray_pattern", "loss_pattern", "part_loss"] + COLOR + LOSS


static func _unit(channel: Seedpath.Seed, key: String) -> float:
	return channel.child(key).random().uint32() / 4294967296.


static func resolve(hair: Seedpath.Seed, traits: Dictionary, edits) -> void:
	var color: float = traits.get("pigment_age", traits.age_years)
	var density: float = traits.get("density_age", traits.age_years)
	traits.pigment_age = color
	traits.density_age = density
	var onset := 22. + 37. * _unit(hair,"onset")
	var span := 26. + 35. * _unit(hair,"span")
	var linked := traits.has("gray_amount")
	if not linked:
		traits.gray_amount = smoothstep(onset,onset+span,color)
	var pigment := hair.child("silver")
	if not traits.has("gray_pattern"):
		traits.gray_pattern = PATTERNS[pigment.child("pattern").random().below(PATTERNS.size())]
	traits.streak_x = (17. + 34.*_unit(pigment,"offset")) * (-1. if _unit(pigment,"side") < .5 else 1.)
	traits.streak_width = 7. + 11.*_unit(pigment,"width")
	traits.patch_phase = TAU*_unit(pigment,"patch")
	for key in COLOR:
		if traits.has(key):
			continue
		if linked:
			traits[key] = traits.gray_amount
			continue
		var site := pigment.child(key)
		var shift := 0. if key == "scalp_gray" else lerpf(-15.,16.,_unit(site,"offset"))
		if key == "brow_gray":
			shift += 12.
		var start := maxf(19.,onset+shift)
		var years := span * (1. if key == "scalp_gray" else .63+.66*_unit(site,"span"))
		var retained := pow(_unit(site,"retained"),4.) * (.79 if key == "brow_gray" else .65)
		traits[key] = smoothstep(start,start+years,color) * (1.-retained)

	# The haircut was chosen using innate susceptibility. Never sample it
	# again here, even if the current loss crosses a style boundary.
	var loss := hair.child("loss")
	var fixed: bool = edits != null and edits.thinning != null
	_resolve_loss(loss, traits, fixed)
	if edits == null or edits.brow_density == null:
		var change := lerpf(-.56,.48,_unit(loss,"brows"))
		traits.brow_density = clampf(traits.brow_density * (1.+change*smoothstep(40.,84.,density)),0.,1.)


# Mix the three advancing clocks, never the current haircut. Regional
# overrides are applied last so a single edit cannot affect another site.
static func _resolve_loss(loss: Seedpath.Seed, traits: Dictionary, fixed: bool) -> void:
	var profile := preload("facial_profile.gd").strength(traits)
	var keep := _unit(loss, "retention") < .19
	var susceptibility: float = traits.thinning
	var values := {}
	for key in LOSS:
		var site := loss.child(key)
		if fixed:
			# A game can supply today's severity with its own age curve.
			var response := lerpf(.56, 1., _unit(site, "amount"))
			values[key] = susceptibility * lerpf(1., response, absf(profile))
			continue
		var start := maxf(18., 30. + 26. * _unit(site, "onset") - 15. * susceptibility)
		var course := smoothstep(start, start + 21. + 27. * _unit(site, "span"), traits.density_age)
		var severity := minf(.98, .68 * susceptibility + .82 * pow(_unit(site, "amount"), 2.))
		values[key] = course * severity * (.07 if keep else 1.)
	var temples: float = values.temple_loss
	var crown: float = values.crown_loss
	var diffuse: float = values.diffuse_loss
	values.part_loss = 0.
	if traits.loss_pattern == "uniform":
		var amount := susceptibility if fixed else (temples + crown + diffuse) / 3.
		for key in LOSS:
			values[key] = amount
	else:
		# Most people favor the profile direction. The tails overlap.
		var bias := _unit(loss, "distribution") * 2. - 1.
		var blend := clampf(profile * .88 + absf(profile) * bias*bias*bias * 1.22, -1., 1.)
		if blend > 0.:
			var top := .52 * crown + .32 * temples + .16 * diffuse
			values.part_loss = minf(.98, blend * top * 1.32)
			values.temple_loss *= 1. - .925 * blend
			values.crown_loss *= 1. - .81 * blend
			values.diffuse_loss = lerpf(diffuse, .58 * top + .32 * diffuse, blend)
		elif blend < 0.:
			values.temple_loss = lerpf(temples, minf(.98, temples * 1.24), -blend)
			values.crown_loss = lerpf(crown, minf(.98, crown * 1.12), -blend)
			values.diffuse_loss *= 1. + .69 * blend
	traits.merge(values)


# Modulate the middle of the curve. Both endpoints remain exact and
# the local fraction is monotonic for all biases between -1 and 1.
static func _bias(amount: float, bias: float) -> float:
	return amount + amount*(1.-amount)*clampf(bias,-1.,1.)


static func scalp(traits: Dictionary, p: Vector3) -> float:
	var amount: float = traits.scalp_gray
	var phase: float = traits.patch_phase
	var noise := sin(p.x*.103 + phase)*cos(p.y*.087 - p.z*.065)
	var bias := noise*.14
	match traits.gray_pattern:
		"temples":
			var sides := smoothstep(35.,63.,absf(p.x)) * (1. - smoothstep(48.,100.,p.z))
			bias += sides*1.75 - .49
		"streak":
			var x: float = traits.streak_x + sin(p.z*.04 + phase)*5. + .07*(p.z-60.)
			var width: float = traits.streak_width
			bias += 1.58 * (1.-smoothstep(width*.34,width*1.43,absf(p.x-x))) - .32
		"patches":
			bias += .73*sin(p.x*.063 + p.z*.036 + phase) + .52*cos(p.y*.068 - phase + p.z*.057)
	return _bias(amount,bias)


static func beard(traits: Dictionary, p: Vector3) -> float:
	var upper := (1.-smoothstep(22.,30.,absf(p.x))) * smoothstep(-76.,-63.,p.y)
	var amount := lerpf(traits.beard_gray,traits.mustache_gray,upper)
	var shift := sin(.092*p.x + traits.patch_phase) * cos(.071*p.y - .1*p.z)
	return _bias(amount,shift*.67)


static func silver(amount: float, threshold: float) -> float:
	var center := lerpf(.065,.935,threshold)
	return smoothstep(center-.065,center+.065,amount)


static func volume(traits: Dictionary) -> float:
	return 1. - .49*traits.diffuse_loss - .19*traits.crown_loss - .13*traits.temple_loss


static func viable(traits: Dictionary) -> bool:
	return traits.hair_density > 0. and traits.diffuse_loss < 1. and (traits.loss_pattern == "profile" or traits.thinning < 1.)
