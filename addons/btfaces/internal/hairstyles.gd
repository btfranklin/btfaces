extends RefCounted
## Style rules. Lengths in meters include the route to the tie, slack and winding.
const FAMILIES := {
	"short": ["buzz", "crew", "crop", "curly", "slick"],
	"medium": ["parted", "center_part", "swept", "shag", "bob"],
	"long": ["straight", "wavy", "layered"],
	"gathered": ["high_tail", "low_tail", "twin_tails", "half_up"],
	"braided": ["braid", "twin_braids", "crown_braid", "cornrows"],
	"pinned": ["high_bun", "low_bun", "chignon", "updo"],
	"voluminous": ["afro", "pompadour", "bouffant", "high_curls"],
	"sculpted": ["mohawk", "undercut", "shaved_sides", "asymmetric"],
	"textured": ["locs", "twists", "coils", "ringlets"],
	"sparse": ["receding", "crown_loss", "horseshoe", "bare"],
}
const LENGTH := {
	"bare": 0., "crop": .006, "swept": .064, "parted": .072, "curly": .055,
	"buzz": .003, "crew": .022, "slick": .08, "center_part": 0.285, "shag": 0.29, "bob": 0.365,
	"straight": 0.445, "wavy": 0.48, "layered": 0.448,
	"high_tail": 0.405, "low_tail": 0.49, "twin_tails": 0.45, "half_up": 0.43,
	"braid": 0.55, "twin_braids": 0.52, "crown_braid": 0.94, "cornrows": 0.54,
	"high_bun": 0.44, "low_bun": 0.57, "chignon": 0.64, "updo": 0.5,
	"afro": .18, "pompadour": .12, "bouffant": .23, "high_curls": .18,
	"mohawk": .105, "undercut": .07, "shaved_sides": .09, "asymmetric": .145,
	"locs": 0.39, "twists": 0.43, "coils": 0.345, "ringlets": 0.5,
	"receding": .04, "crown_loss": .04, "horseshoe": .02,
}
const NAMES := ["bare", "crop", "swept", "parted", "curly", "buzz", "crew", "slick",
	"center_part", "shag", "bob", "straight", "wavy", "layered", "high_tail", "low_tail", "twin_tails",
	"half_up", "braid", "twin_braids", "crown_braid", "cornrows", "high_bun", "low_bun", "chignon", "updo",
	"afro", "pompadour", "bouffant", "high_curls", "mohawk", "undercut", "shaved_sides", "asymmetric",
	"locs", "twists", "coils", "ringlets", "receding", "crown_loss", "horseshoe"]
const OPTIONS := ["hair_length", "hair_density", "shaft_width", "hair_rise", "hair_width", "hair_part",
	"hair_drop", "whorl", "comb", "fullness"]


static func family(style: String) -> String:
	for key in FAMILIES:
		if style in FAMILIES[key]:
			return key
	return ""


static func feasible(length: float, group := "") -> Array:
	var options := []
	for key in FAMILIES:
		if not group.is_empty() and key != group:
			continue
		for style in FAMILIES[key]:
			if LENGTH[style] <= length:
				options.append(style)
	return options


static func parameters(hair: Seedpath.Seed, traits: Dictionary) -> void:
	for key in OPTIONS:
		traits[key] = hair.child(key).random().random()
	traits.hair_length = .23 + .86 * traits.hair_length
	traits.shaft_width = 38. + 71. * traits.shaft_width
	traits.hair_part = 2. * traits.hair_part - 1.
	traits.comb = 2. * traits.comb - 1.
	traits.whorl = 2. * traits.whorl - 1.


static func choose(hair: Seedpath.Seed, traits: Dictionary) -> String:
	var options := feasible(traits.hair_length)
	# Profiled hair ages on the scalp. A permanent horseshoe or bald
	# haircut would otherwise override those clocks even in childhood.
	var profiled: bool = traits.facial_profile != 0. and traits.loss_pattern == "profile"
	if traits.thinning > .75 and not profiled:
		options = feasible(traits.hair_length, "sparse")
	var choice: String = options[hair.child("style").random().below(options.size())]
	if profiled and choice in FAMILIES.sparse and traits.hair_length >= LENGTH.buzz:
		for cut in FAMILIES.sparse:
			options.erase(cut)
		choice = options[hair.child("covered_style").random().below(options.size())]
	return choice


static func treatment(style: String) -> Dictionary:
	var group := family(style)
	var exits := ["nape"]
	var alternate := "lay_flat"
	var minimum := .001
	var bend := .004
	match group:
		"short", "sparse":
			exits = []
			minimum = 0. if style == "bare" else .0006
		"medium", "long":
			exits.append_array(["left", "right"])
			alternate = "tuck"
			minimum = .003
		"gathered", "pinned":
			exits.append("rear")
			alternate = "lower_tie"
			minimum = .004
			bend = .012
		"braided", "textured":
			exits.append("rear")
			alternate = "route"
			minimum = .008
			bend = .008
		"voluminous", "sculpted":
			alternate = "sweep_back"
			minimum = .006
	return {"family": group, "style": style, "minimum_length": LENGTH[style], "bend_radius": bend,
			"minimum_thickness": minimum, "exits": exits, "alternate": alternate,
			"covered": ["crown", "front", "left_temple", "right_temple"]}
