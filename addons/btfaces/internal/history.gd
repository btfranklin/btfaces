extends RefCounted
## A caller can supply one sample or a list of dated patches. Sun and
## hardship accumulate. All other fields can change in either direction.
const DEFAULTS := {"sun":0., "hardship":0., "nutrition":1., "health":1., "recovery":0.,
		"weight":0., "training":0.}
var error := ""
var _points: Array[Dictionary] = []


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value)


static func validate(values: Dictionary) -> String:
	for key in values:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or key not in DEFAULTS:
			return "Unknown history field " + str(key)
		var low := -1. if key in ["weight","training"] else 0.
		var value: Variant = values[key]
		if not _number(value) or value < low or value > 1.:
			return "History %s needs a finite number from %d to 1." % [key,low]
	return ""


func _init(keys: Array = []):
	var state := DEFAULTS.duplicate()
	var previous := 0.
	for point in keys:
		if point is not Dictionary or not _number(point.get("age")) or point.age < 6. or point.age > 85.:
			error = "Each history key needs a finite age from 6 to 85."
			return
		if point.age <= previous:
			error = "History ages must increase. Check age %s." % point.age
			return
		var patch: Dictionary = point.duplicate()
		patch.erase("age")
		error = validate(patch)
		if error:
			return
		for key in ["sun", "hardship"]:
			if patch.get(key,state[key]) < state[key]:
				error = "Accumulated %s cannot decrease at age %s." % [key,point.age]
				return
		state.merge(patch,true)
		previous = point.age
		_points.append({"age":previous, "values":state.duplicate()})


func sample(years: float) -> Dictionary:
	if error or not is_finite(years) or years < 6. or years > 85. or _points.is_empty():
		return {}
	var left := _points.front() as Dictionary
	for right in _points:
		if years <= left.age:
			break
		if years < right.age:
			var t := inverse_lerp(left.age, right.age, years)
			var result := {}
			for key in DEFAULTS:
				result[key] = lerpf(left.values[key], right.values[key], t)
			return result
		left = right
	return left.values.duplicate()


static func response(person: Seedpath.Seed, key: String) -> float:
	return .75 + .25 * person.child("history",key).random().random()


static func _tan(person: Seedpath.Seed, sun: float) -> float:
	return sun * response(person, "pigment")


static func apply_tan(base: Color, amount: float) -> Color:
	return base * Color(1. - .11 * amount, 1. - .23 * amount, 1. - .29 * amount)


## For an unedited base pigment. A resolved identity already includes this effect.
static func skin_color(person: Seedpath.Seed, base: Color, values: Dictionary) -> Color:
	return apply_tan(base, _tan(person, values.get("sun", 0.)))


static func resolve(person: Seedpath.Seed, values: Dictionary, edits) -> Dictionary:
	var sun: float = values.get("sun",0.)
	var hardship: float = values.get("hardship",0.)
	var lack: float = 1. - values.get("nutrition",1.)
	var strain: float = (1.-values.get("health",1.)) * (1.-values.get("recovery",0.))
	var weight: float = values.get("weight",0.)
	if sun == 0. and hardship == 0. and lack == 0. and strain == 0. and weight == 0.:
		return {}
	var color := _tan(person, sun) if edits.skin_tone == null else 0.
	var tissue := {}
	var fullness := .69*weight - .40*lack - .21*strain
	for key in ["temple_volume","cheek_pad_volume","lower_cheek_volume","jowl_volume","chin_volume"]:
		if edits.get(key) != null:
			continue
		var amount := fullness - .24*hardship
		if key == "temple_volume":
			amount = .65*fullness - .32*hardship
		elif key in ["jowl_volume","chin_volume"]:
			amount = .73*fullness
		if amount != 0.:
			tissue[key] = clampf(amount,-.82,.74)*response(person,key)
	var lines := {}
	for key in BTFaces.CREASE_REGIONS:
		if edits.get(key) != null:
			continue
		var amount := 0.
		if key in ["forehead_lines","crow_feet","under_eye_lines"]:
			amount += .54*sun
		if key in ["brow_furrows","smile_folds","corner_folds"]:
			amount += .48*hardship
		if amount:
			lines[key] = amount * response(person,key)
	return {"tissue":tissue, "lines":lines, "tan":color,
			"sun":sun*response(person,"surface"), "strain":strain*response(person,"complexion")}


## Illustrative keyframes shared by the workshops. No scenario is selected by seed.
static func examples() -> Dictionary:
	return {
		"Sheltered": [{"age":6.}],
		"Outdoor work": [{"age":18.}, {"age":35., "sun":.48, "training":.35},
			{"age":55., "sun":.88, "training":.45}, {"age":85., "sun":1., "training":.12}],
		"Hardship and recovery": [{"age":18.}, {"age":35., "sun":.23,"hardship":.25},
			{"age":50., "sun":.48, "hardship":.89, "weight":-.58, "nutrition":.23, "health":.18},
			{"age":55.}, {"age":70., "nutrition":1., "weight":.1, "health":.94, "recovery":.85},
			{"age":85., "health":1., "weight":.15, "recovery":0.}]
	}
