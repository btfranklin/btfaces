class_name BTFaces
extends RefCounted
## Generate a neutral Godot head from a Seedpath person.
## The nose points toward -Z. The origin is midway between the eyes.

enum HeadType { HUMAN, SKULL, ROBOT }
const Articulated := preload("internal/articulation.gd")
const Skull := preload("internal/skull.gd")
const Robot := preload("internal/robot.gd")
const RobotLayout := Robot.Layout

const Surfaces := preload("internal/surfaces.gd")
const Model := preload("internal/model.gd")
const Asymmetry := preload("internal/asymmetry.gd")
const Contours := preload("internal/contours.gd")
const FacialProfile := preload("internal/facial_profile.gd")
const Aging := preload("internal/aging.gd")
const Groom := preload("internal/groom.gd")
const Headwear := preload("internal/headwear.gd")
const Hairstyles := preload("internal/hairstyles.gd")
const HeadFit := preload("internal/head_fit.gd")
const Scalp := preload("internal/scalp.gd")
const Beard := preload("internal/beard.gd")
const Portrait := preload("portrait.gd")
const PortraitCache := preload("portrait_cache.gd")
const History := preload("internal/history.gd")
const HairAge := preload("internal/hair_age.gd")
const STYLES := {
	"gray_pattern": HairAge.PATTERNS,
	"loss_pattern": ["profile", "uniform"],
	"hair_style": Hairstyles.NAMES,
	"beard_style": ["clean", "stubble", "mustache", "goatee", "sideburns", "full"],
}
const AGING_REGIONS := ["eyes", "midface", "lower", "skin"]
const VOLUME_REGIONS := ["temple_volume", "under_eye_volume", "cheek_pad_volume",
		"lower_cheek_volume", "cheek_descent", "jowl_volume", "chin_volume", "throat_volume"]
const CREASE_REGIONS := ["forehead_lines", "brow_furrows", "crow_feet", "under_eye_lines",
		"smile_folds", "corner_folds", "lip_lines"]
const TRAITS := {
	"facial_profile": [-1., 1.],
	"pigment_age": [6., 85.],
	"density_age": [6., 85.],
	"scalp_gray": [0., 1.],
	"beard_gray": [0., 1.],
	"mustache_gray": [0., 1.],
	"brow_gray": [0., 1.],
	"temple_loss": [0., 1.],
	"crown_loss": [0., 1.],
	"diffuse_loss": [0., 1.],
	"part_loss": [0., 1.],
	"hair_length": [0.0, 1.3],
	"hair_density": [0.0, 1.0],
	"shaft_width": [25.0, 135.0],
	"hair_rise": [0.0, 1.0],
	"hair_width": [0.0, 1.0],
	"hair_part": [-1.0, 1.0],
	"hair_drop": [0.0, 1.0],
	"whorl": [-1.0, 1.0],
	"comb": [-1.0, 1.0],
	"fullness": [0.0, 1.0],
	"forehead_lines": [0., 1.], "brow_furrows": [0., 1.], "crow_feet": [0., 1.],
	"under_eye_lines": [0., 1.], "smile_folds": [0., 1.], "corner_folds": [0., 1.],
	"lip_lines": [0., 1.],
	"temple_volume": [-1., 1.], "under_eye_volume": [-1., 1.],
	"cheek_pad_volume": [-1., 1.], "lower_cheek_volume": [-1., 1.],
	"cheek_descent": [-1., 1.], "jowl_volume": [-1., 1.],
	"chin_volume": [-1., 1.], "throat_volume": [-1., 1.],
	"eyes_onset": [35.0, 65.0], "eyes_duration": [20.0, 65.0], "eyes_strength": [0.0, 1.0],
	"midface_onset": [35.0, 65.0], "midface_duration": [20.0, 65.0], "midface_strength": [0.0, 1.0],
	"lower_onset": [35.0, 65.0], "lower_duration": [20.0, 65.0], "lower_strength": [0.0, 1.0],
	"skin_onset": [35.0, 65.0], "skin_duration": [20.0, 65.0], "skin_strength": [0.0, 1.0],
	"age_years": [6.0, 85.0], "asymmetry": [0.0, 1.0], "skin_tone": [0.0, 1.0],
	"brow_density": [0.0, 1.0], "brow_arch": [0.0, 1.0], "lash_length": [0.0, 1.0],
	"hair_color": [0.0, 1.0], "gray_amount": [0.0, 1.0], "thinning": [0.0, 1.0],
	"hairline": [0.0, 1.0], "curl": [0.0, 1.0], "beard_density": [0.0, 1.0],
	"beard_length": [0.0, 1.0], "contour_strength": [0.0, 1.0],
	"skull_depth": [-1.0, 1.0], "forehead_slope": [-1.0, 1.0], "cheek_fullness": [-1.0, 1.0],
	"nasal_bridge": [-1.0, 1.0], "nose_shape": [-1.0, 1.0], "ear_projection": [-1.0, 1.0],
	"ear_lobe": [-1.0, 1.0], "jaw_angle": [-1.0, 1.0], "chin_shape": [-1.0, 1.0],
}
const Lids := preload("internal/lids.gd")
const VERTICES := Model.COUNT
const CONTROLS := [
	"width", "length", "jaw", "chin", "cheeks", "spacing", "opening", "tilt",
	"brow", "nose_length", "nose_width", "nose_tip", "mouth", "lips", "lip_gap"
]
const DETAILS := 20
const FIELD_COUNT := Model.FIELDS
# Bounds on measurements in cm, after the earlier controls have been applied.
const LIMITS := {
	"width": [12.8, 15.8], "length": [9.95, 12.75], "jaw": [10.25, 13.45],
	"spacing": [5.63, 6.77], "opening": [.755, 1.055], "tilt": [-.22, .245],
	"nose_width": [2.91, 4.64], "mouth": [4.13, 5.63], "lips": [.98, 2.13],
	"lip_gap": [.046, .165]
}

# Favor profile and brow relief over changes in overall head size.
const CONTRAST := {
	"width": .57, "length": .57, "brow": .95,
	"nose_length": .88, "nose_tip": .96, "jaw": .84,
}

static var _model: Model
static var _asymmetry: Asymmetry
static var _contours: Contours
static var _aging: Aging
static var _lids: Lids
static var _surfaces: Surfaces
static var _groom: Groom
static var _fittings: HeadFit
static var _scalp: Scalp
static var _beard: Beard
static var _beard_lock := Mutex.new()


## Leave a value null for its seeded default. Zero is an explicit edit.
class Controls extends RefCounted:
	var history := {}
	var width: Variant = null
	var length: Variant = null
	var jaw: Variant = null
	var chin: Variant = null
	var cheeks: Variant = null
	var spacing: Variant = null
	var opening: Variant = null
	var tilt: Variant = null
	var brow: Variant = null
	var nose_length: Variant = null
	var nose_width: Variant = null
	var nose_tip: Variant = null
	var mouth: Variant = null
	var lips: Variant = null
	var lip_gap: Variant = null
	var age_years: Variant = null
	## Human face morph. −1 masculine, 0 original, +1 feminine.
	var facial_profile: Variant = null
	var forehead_lines: Variant = null
	var brow_furrows: Variant = null
	var crow_feet: Variant = null
	var under_eye_lines: Variant = null
	var smile_folds: Variant = null
	var corner_folds: Variant = null
	var lip_lines: Variant = null
	var temple_volume: Variant = null
	var under_eye_volume: Variant = null
	var cheek_pad_volume: Variant = null
	var lower_cheek_volume: Variant = null
	var cheek_descent: Variant = null
	var jowl_volume: Variant = null
	var chin_volume: Variant = null
	var throat_volume: Variant = null
	var eyes_onset: Variant = null
	var eyes_duration: Variant = null
	var eyes_strength: Variant = null
	var midface_onset: Variant = null
	var midface_duration: Variant = null
	var midface_strength: Variant = null
	var lower_onset: Variant = null
	var lower_duration: Variant = null
	var lower_strength: Variant = null
	var skin_onset: Variant = null
	var skin_duration: Variant = null
	var skin_strength: Variant = null
	var asymmetry: Variant = null
	var skin_tone: Variant = null
	var brow_density: Variant = null
	var brow_arch: Variant = null
	var lash_length: Variant = null
	var hair_length: Variant = null
	var hair_density: Variant = null
	var shaft_width: Variant = null
	var hair_rise: Variant = null
	var hair_width: Variant = null
	var hair_part: Variant = null
	var hair_drop: Variant = null
	var whorl: Variant = null
	var comb: Variant = null
	var fullness: Variant = null
	var hair_style: Variant = null
	var beard_style: Variant = null
	var hair_color: Variant = null
	var gray_pattern: Variant = null
	var pigment_age: Variant = null
	var density_age: Variant = null
	var scalp_gray: Variant = null
	var beard_gray: Variant = null
	var mustache_gray: Variant = null
	var brow_gray: Variant = null
	var temple_loss: Variant = null
	var crown_loss: Variant = null
	var diffuse_loss: Variant = null
	var part_loss: Variant = null
	var loss_pattern: Variant = null
	var gray_amount: Variant = null
	var thinning: Variant = null
	var hairline: Variant = null
	var curl: Variant = null
	var beard_density: Variant = null
	var beard_length: Variant = null
	var contour_strength: Variant = null
	var skull_depth: Variant = null
	var forehead_slope: Variant = null
	var cheek_fullness: Variant = null
	var nasal_bridge: Variant = null
	var nose_shape: Variant = null
	var ear_projection: Variant = null
	var ear_lobe: Variant = null
	var jaw_angle: Variant = null
	var chin_shape: Variant = null


## Snapshot of the decisions shared by a portrait and a complete humanoid.
## No model, mesh or scene node is needed until generate_resolved().
class Identity extends RefCounted:
	var _person: Seedpath.Seed
	var _type: HeadType
	var _layout: RobotLayout
	var _traits: Dictionary
	var _controls: Controls
	var _weights := PackedFloat32Array()
	var _key := ""

	var person: Seedpath.Seed:
		get: return _person
	var type: HeadType:
		get: return _type
	var layout: RobotLayout:
		get: return _layout
	var age_years: float:
		get: return _traits.age_years
	var traits: Dictionary:
		get: return _traits.duplicate(true)
	var history: Dictionary:
		get: return _controls.history.duplicate(true) if _controls else {}
	var skin_color: Color:
		get: return Surfaces.skin_color(_traits) if type == HeadType.HUMAN else Color.WHITE


static func seeded_age(person: Seedpath.Seed) -> float:
	return 18. + 67. * person.child("face", "age", "years").random().uint32() / 4294967296.


## Select an independent enamel from an already-scoped part seed.
static func robot_enamel(part: Seedpath.Seed) -> Color:
	return preload("internal/instrument.gd").enamel_color(part)


## Resolve the colors shared by a robot head and chassis.
static func robot_finish(person: Seedpath.Seed) -> Dictionary:
	return preload("internal/instrument.gd").finish_colors(person.child("robot"))


func resolve(person: Seedpath.Seed, controls: Controls = null, type := HeadType.HUMAN,
		layout := RobotLayout.GENERATED) -> Identity:
	if not _valid(person, controls):
		return null
	if type not in HeadType.values() or layout not in RobotLayout.values() or (
			type != HeadType.ROBOT and layout != RobotLayout.GENERATED):
		last_error = "Choose a supported head type and a robot layout only for robots."
		return null
	var identity := Identity.new()
	identity._person = person
	identity._type = type
	identity._layout = Robot.resolve_layout(person, layout) if type == HeadType.ROBOT else layout
	if controls:
		identity._controls = Controls.new()
		identity._controls.history = controls.history.duplicate(true)
		for key in CONTROLS + TRAITS.keys() + STYLES.keys():
			identity._controls.set(key, controls.get(key))
	if type == HeadType.HUMAN:
		identity._traits = get_traits(person, controls)
		if not _valid_length(identity._traits):
			return null
	else:
		var age := seeded_age(person)
		if controls and controls.age_years != null:
			age = clampf(controls.age_years, TRAITS.age_years[0], TRAITS.age_years[1])
		identity._traits = {"age_years": age}
	return identity


func generate_resolved(identity: Identity, level := 0, cache: PortraitCache = null) -> MeshInstance3D:
	if not identity or not identity.person:
		last_error = "Resolve an identity before generating a head."
		return null
	last_error = ""
	match identity.type:
		HeadType.HUMAN:
			var request := _request(identity.person, identity._controls, level, cache, identity)
			return _portrait(identity.person, level, cache, request)
		HeadType.ROBOT:
			return generate_robot(identity.person, identity.layout)
		HeadType.SKULL:
			return Skull.generate(identity.person)
	return null


## Each type returns a fresh head with the origin at eye height, facing -Z.
func generate_head(person: Seedpath.Seed, type := HeadType.HUMAN) -> MeshInstance3D:
	if person == null:
		return null
	match type:
		HeadType.HUMAN:
			return generate_portrait(person)
		HeadType.SKULL:
			return Skull.generate(person)
		HeadType.ROBOT:
			return generate_robot(person)
	return null


## Fix the optical layout while allowing the seed to choose the other parts.
func generate_robot(person: Seedpath.Seed, layout := RobotLayout.GENERATED) -> Articulated:
	if person == null or not RobotLayout.values().has(layout):
		return null
	return Robot.build(person, layout)


func _load_human() -> void:
	if _model == null:
		var model := Model.new()
		if model.decode(load("res://addons/btfaces/data/head.res")):
			_model = model
		else:
			push_error("BTFaces could not verify the installed model.")


func _sample(channel: Seedpath.Seed) -> float:
	var stream := channel.random()
	var a := (stream.uint32() + .5) / 4294967296.0
	var b := (stream.uint32() + .5) / 4294967296.0
	return sqrt(-2.0 * log(a)) * cos(TAU * b)


var last_error := ""


func _valid(person: Seedpath.Seed, controls: Controls) -> bool:
	last_error = ""
	if person == null:
		last_error = "A person seed is required."
		return false
	if controls != null:
		last_error = History.validate(controls.history)
		if last_error:
			return false
		for key in STYLES:
			var style: Variant = controls.get(key)
			if style != null and (typeof(style) != TYPE_STRING or not STYLES[key].has(style)):
				last_error = "%s needs a supported style." % key
				return false
		for key in CONTROLS + TRAITS.keys():
			var value: Variant = controls.get(key)
			if value != null and (typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value)):
				last_error = "%s needs a finite number." % key
				return false
	return true


static func _unit(channel: Seedpath.Seed, key: String) -> float:
	return channel.child(key).random().uint32() / 4294967296.0


## Effective traits are independent of the 35 base weights.
func get_traits(person: Seedpath.Seed, controls: Controls = null) -> Dictionary:
	if not _valid(person, controls):
		return {}
	var strength := person.child("face", "asymmetry", "strength").random()
	var tone := person.child("face", "skin", "tone").random()
	var brows := person.child("face", "brows")
	var hair := person.child("face", "hair")
	var beard := person.child("face", "beard")
	# Give a clean shave the same weight as all the other styles together.
	var count := STYLES.beard_style.size() - 1
	var beard_index := maxi(0, beard.child("style").random().below(count * 2) - count + 1)
	var traits := {
			"facial_profile": 0.,
			"beard_style": STYLES.beard_style[beard_index],
			"hair_color": hair.child("pigment").random().random(),
			"thinning": pow(_unit(hair, "thinning"), 3),
			"hairline": _unit(hair, "hairline"), "curl": _unit(hair, "curl"),
			"beard_density": .48 + .52 * _unit(beard, "density"),
			"beard_length": .18 + .82 * _unit(beard, "length"),
			"brow_density": .32 + .66 * _unit(brows, "density"),
			"brow_arch": .08 + .84 * _unit(brows, "arch"),
			"lash_length": .35 + .6 * _unit(person.child("face", "lashes"), "length"),
			"skin_tone": tone.uint32() / 4294967296.0,
			"asymmetry": .55 + .4 * strength.uint32() / 4294967296.0,
			"age_years": seeded_age(person)}
	Hairstyles.parameters(hair, traits)
	# Shared timing moves all four onsets a few years. Severity is independent.
	var timing := person.child("face", "age")
	var shift := 8.0 * _unit(timing, "timing") - 4.0
	for region in AGING_REGIONS:
		var channel := timing.child(region)
		var offset := -2.0 if region == "eyes" else (3.0 if region == "lower" else 0.0)
		traits[region + "_onset"] = 41.0 + shift + offset + 12.0 * _unit(channel, "onset")
		traits[region + "_duration"] = 25.0 + 24.0 * _unit(channel, "duration")
		traits[region + "_strength"] = .65 + .35 * _unit(channel, "strength")
	var creases := person.child("face", "skin", "creases")
	for key in CREASE_REGIONS:
		traits[key] = .31 + .69 * _unit(creases.child(key), "strength")
	var volume := timing.child("volume")
	var retention := 2. * _unit(volume, "retention") - 1.
	for key in VOLUME_REGIONS:
		var local := 2. * _unit(volume, key) - 1.
		traits[key] = local if key == "cheek_descent" else lerpf(local, retention, .38)
	var contours := person.child("face", "contours")
	traits.contour_strength = 1.0
	for key in Contours.KEYS:
		traits[key] = 2.0 * _unit(contours, key) - 1.0
	if controls != null:
		for key in STYLES:
			if controls.get(key) != null:
				traits[key] = controls.get(key)
		for key in TRAITS:
			if controls.get(key) != null:
				traits[key] = clampf(controls.get(key), TRAITS[key][0], TRAITS[key][1])
	if not traits.has("loss_pattern"):
		traits.loss_pattern = "uniform" if controls and controls.thinning != null else "profile"
	if not traits.has("hair_style"):
		traits.hair_style = Hairstyles.choose(hair, traits)
	if traits.age_years < 18.0:
		var maturity := smoothstep(13.0, 18.0, traits.age_years)
		if controls.thinning == null:
			traits.thinning *= maturity
		if controls.beard_density == null:
			traits.beard_density *= maturity
		if controls.beard_style == null and maturity == 0.0:
			traits.beard_style = "clean"
	if controls != null and controls.history:
		var response := History.resolve(person, controls.history, controls)
		if response:
			traits.history = response
	HairAge.resolve(hair, traits, controls)
	return traits


## Optional controls range from -2.1 to 2.1. Bounded controls target a
## position within their measurement range. Others set a conditional weight.
func get_weights(person: Seedpath.Seed, controls: Controls = null) -> PackedFloat32Array:
	if not _valid(person, controls):
		return PackedFloat32Array()
	_load_human()
	if _model == null:
		return PackedFloat32Array()
	var edits := {}
	if controls != null:
		for key in CONTROLS:
			if controls.get(key) != null:
				edits[key] = controls.get(key)
	var face := person.child("face")
	var anatomy := face.child("anatomy")
	var detail := face.child("detail")
	var w := PackedFloat32Array()
	w.resize(FIELD_COUNT)
	for i in DETAILS:
		# Temper the four largest residuals and bring out the finer contours.
		var sample := _sample(detail.child(i))
		w[CONTROLS.size() + i] = 1.75 * tanh(sample / 1.75) if i < 4 else 2.25 * tanh(.8 * sample)
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		var value := 2.1 * tanh(_sample(anatomy.child(key)) * float(CONTRAST.get(key, .62)))
		# Length and jaw span retain some independence from the width field.
		if key == "length" or key == "jaw":
			value = clampf(value - .38 * w[0], -2.1, 2.1)
		elif key == "opening":
			value = -.64 + value * .67
		if key == "lip_gap":
			value = -.24 + value * .48
		_set_weight(w, i, edits.get(key, value), edits.has(key))
	return w


func _set_weight(w: PackedFloat32Array, i: int, value: float, measured: bool) -> void:
	var key: String = CONTROLS[i]
	w[i] = clampf(value, -2.1, 2.1)
	if LIMITS.has(key):
		var row: Array = _model.responses[key]
		var current: float = row[0]
		for j in FIELD_COUNT:
			current += row[j + 1] * w[j]
		var target := clampf(current, LIMITS[key][0], LIMITS[key][1])
		if key == "lip_gap":
			# The last landmark inherits movement from every earlier field.
			# Center its remaining range before the mouth hits either limit.
			target = .1055 + .0595 * tanh((current - .1055) / .067)
		if measured:
			target = lerpf(LIMITS[key][0], LIMITS[key][1], (w[i] + 2.1) / 4.2)
		w[i] += (target - current) / row[i + 1]


# Keep the editable base and the twenty independent detail channels intact.
# Re-solve in measurement order so a change to the jaw cannot move the eyes.
func _shape_weights(person: Seedpath.Seed, controls: Controls, traits: Dictionary) -> PackedFloat32Array:
	var w := get_weights(person, controls)
	var amount := FacialProfile.strength(traits)
	if amount == 0. or w.is_empty():
		return w
	var values := _values(w)
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		var value: float = values[key]
		if FacialProfile.SHAPE.has(key):
			value = FacialProfile.shift(value, FacialProfile.SHAPE[key], amount, 2.1)
		_set_weight(w, i, value, true)
	return w


## Return current slider positions, including the effects of earlier controls.
func get_control_values(person: Seedpath.Seed, controls: Controls = null) -> Dictionary:
	return _values(get_weights(person, controls))


func _values(weights: PackedFloat32Array) -> Dictionary:
	var values := {}
	if weights.is_empty():
		return values
	for i in CONTROLS.size():
		var key: String = CONTROLS[i]
		if not LIMITS.has(key):
			values[key] = weights[i]
			continue
		var row: Array = _model.responses[key]
		var measured: float = row[0]
		for j in FIELD_COUNT:
			measured += row[j + 1] * weights[j]
		var ratio := inverse_lerp(LIMITS[key][0], LIMITS[key][1], measured)
		values[key] = clampf(ratio * 4.2 - 2.1, -2.1, 2.1)
	return values


## Return a new position array in meters in the original vertex order.
func generate_vertices(person: Seedpath.Seed, controls: Controls = null) -> PackedVector3Array:
	return _vertices(person, controls, get_traits(person, controls))


func _vertices(person: Seedpath.Seed, controls: Controls, traits: Dictionary) -> PackedVector3Array:
	if traits.is_empty():
		return PackedVector3Array()
	var weights := _shape_weights(person, controls, traits)
	if weights.is_empty():
		return PackedVector3Array()
	_initialize_tables()
	return _fit(_model.vertices(weights), person, weights, traits)


func _initialize_tables() -> void:
	if _lids == null:
		_lids = Lids.new(_model)
		_aging = Aging.new(_model.rest)
		_contours = Contours.new(_model.rest, _model.faces)
		_asymmetry = Asymmetry.new(_model.rest)


func _fit(points: PackedVector3Array, person: Seedpath.Seed, weights: PackedFloat32Array,
		traits: Dictionary) -> PackedVector3Array:
	var values := _values(weights)
	_contours.apply(points, FacialProfile.outline(traits), values)
	_aging.apply(points, person.child("face", "age"), traits, values)
	_asymmetry.apply(points, person.child("face", "asymmetry"), traits.asymmetry, traits.age_years, values)
	_lids.fit(_model, points)
	return points


## Build a new, indexed mesh. Each call owns its materials.
func generate_mesh(person: Seedpath.Seed, controls: Controls = null) -> ArrayMesh:
	var traits := get_traits(person, controls)
	var points := _vertices(person, controls, traits)
	if points.is_empty():
		return null
	return _mesh(points, person, traits)


func _mesh(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary) -> ArrayMesh:
	if _surfaces == null:
		_surfaces = Surfaces.new(_model, _lids)
	return _upload(_surfaces.geometry(points, false, 0), person, traits)


func _upload(arrays: Array, person: Seedpath.Seed, traits: Dictionary, animated := false, level := 0) -> ArrayMesh:
	var pigments := ["513323", "76462c", "936538", "635335", "546245", "4c646d", "597c90"]
	var index := person.child("face", "eyes", "iris").random().below(pigments.size())
	return _surfaces.build(arrays, Color(pigments[index]), person.child("face", "skin"), traits, animated, level)


## The caller owns the returned node and must add it to a tree or free it.
func generate(person: Seedpath.Seed, controls: Controls = null) -> MeshInstance3D:
	var mesh := generate_mesh(person, controls)
	if mesh == null:
		return null
	var head := MeshInstance3D.new()
	head.mesh = mesh
	return head


## Optional groomed portrait. The caller owns the entire subtree.
func generate_portrait(person: Seedpath.Seed, controls: Controls = null, level: int = 0,
		cache: PortraitCache = null) -> Portrait:
	return _portrait(person, level, cache, _request(person, controls, level, cache))


func _portrait(person: Seedpath.Seed, level: int, cache: PortraitCache, request: Dictionary) -> Portrait:
	if request.is_empty():
		return null
	var entry := _level(level, request)
	# Retain the generator while the portrait can request another detail level.
	var generator := self
	var build := func(next: int) -> Dictionary: return generator._level(next, request)
	return Portrait.new(entry, person, level, build, cache != null)


func prewarm(cache: PortraitCache, person: Seedpath.Seed, controls: Controls = null,
		level: int = 0) -> bool:
	if cache == null:
		return false
	var request := _request(person, controls, level, cache)
	if request.is_empty():
		return false
	_level(level, request)
	return true


func _valid_length(traits: Dictionary) -> bool:
	var required: float = Hairstyles.LENGTH[traits.hair_style]
	if traits.hair_length < required:
		last_error = "hair_length needs at least %.1f cm for %s." % [100. * required, traits.hair_style]
		return false
	return true


# Resolve now, but keep resolve() itself model-free. An immutable identity
# can retain its small shape vector and key without keeping any meshes alive.
func _request(person: Seedpath.Seed, controls: Controls, level: int, cache: PortraitCache,
		identity: Identity = null) -> Dictionary:
	if level < 0 or level > 3:
		last_error = "Choose a portrait detail level from 0 to 3."
		return {}
	last_error = ""
	var traits := identity.traits if identity else get_traits(person, controls)
	if traits.is_empty() or not _valid_length(traits):
		return {}
	var weights := identity._weights if identity else PackedFloat32Array()
	if weights.is_empty():
		weights = _shape_weights(person, controls, traits)
		if weights.is_empty():
			return {}
		if identity:
			identity._weights = weights
	var key := identity._key if identity else ""
	if cache and key.is_empty():
		key = person.hex + var_to_bytes([weights, traits]).hex_encode()
		if identity:
			identity._key = key
	return {"cache": cache, "key": key, "person": person, "weights": weights,
			"traits": traits, "points": PackedVector3Array()}


## A job owns its private geometry buffers. Only advance() creates render
## resources and publishes the finished level into the caller's cache.
class Preparation extends RefCounted:
	var _advance: Callable
	var _worker: Thread
	var _stop: Semaphore
	var _stage := 0
	var _entry := {}
	var _cancelled := false

	func advance() -> bool:
		if _cancelled:
			if _worker and _worker.is_alive():
				return false
			cancel()
			return true
		if _entry.is_empty():
			_advance.call(self)
			if not _entry.is_empty():
				_advance = Callable()
		return not _entry.is_empty()

	func _finish() -> Dictionary:
		while not advance():
			pass
		return _entry

	func request_cancel() -> void:
		if _cancelled:
			return
		_cancelled = true
		if _worker and _worker.is_started():
			_stop.post()
		_entry = {}

	func cancel() -> void:
		request_cancel()
		if _worker and _worker.is_started():
			_worker.wait_to_finish()
		# The callback owns the generator until its worker has stopped.
		_advance = Callable()

	static func _stop_worker(worker: Thread, stop: Semaphore) -> void:
		if worker and worker.is_started():
			stop.post()
			worker.wait_to_finish()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			_stop_worker(_worker, _stop)


## Stage one level into a caller-owned cache during loading. Controls are
## resolved immediately. Cancel a superseded job before advancing it again.
func prepare(cache: PortraitCache, person: Seedpath.Seed, controls: Controls = null,
		level: int = 0, background := true) -> Preparation:
	if cache == null:
		return null
	var request := _request(person, controls, level, cache)
	if request.is_empty():
		return null
	return _start(level, request, background)


## Prepare the same human portrait that generate_resolved will request.
func prepare_resolved(cache: PortraitCache, identity: Identity, level := 0,
		background := true) -> Preparation:
	if not cache or not identity or not identity.person or identity.type != HeadType.HUMAN:
		last_error = "Supply a portrait cache and a resolved human identity."
		return null
	var request := _request(identity.person, identity._controls, level, cache, identity)
	if request.is_empty():
		return null
	return _start(level, request, background)


func prewarm_resolved(cache: PortraitCache, identity: Identity, level := 0) -> bool:
	var job := prepare_resolved(cache, identity, level, false)
	if not job:
		return false
	job._finish()
	return true


func _level(level: int, request: Dictionary) -> Dictionary:
	return _start(level, request, false)._finish()


func _start(level: int, request: Dictionary, background: bool) -> Preparation:
	var job := Preparation.new()
	var cache: PortraitCache = request.cache
	var key: String = request.key + str(level)
	if cache:
		job._entry = cache._find(key)
		var source := job._entry
		if source.is_empty() and request.points.is_empty():
			source = cache._anatomy(request.key)
		if source:
			request.points = source.points
			request.fit = source.fit
			request.groom = source.groom
		if job._entry:
			return job
	var beard: bool = request.traits.beard_style != "clean" and request.traits.beard_density > 0
	_prepare_tables(level)
	if background:
		job._worker = Thread.new()
		job._stop = Semaphore.new()
		if job._worker.start(_bake.bind(request, level, beard, job._stop), Thread.PRIORITY_LOW) != OK:
			job._worker = null
	# The worker never holds the job. Dropping it joins even an abandoned bake.
	var generator := self
	job._advance = func(pending: Preparation) -> void: generator._advance(pending, request, level, beard, key)
	return job


# Resolve lazy topology and projection tables on the calling thread. Workers
# only read the initialized slots, even when different levels load together.
func _prepare_tables(level: int) -> void:
	_initialize_tables()
	if not _surfaces:
		_surfaces = Surfaces.new(_model, _lids)
	_surfaces.prepare(level)
	if not _fittings:
		_fittings = HeadFit.new(_model, _surfaces)
		_groom = Groom.new(_model, _lids, _surfaces)
		_scalp = Scalp.new(_model, _surfaces)
	_scalp.prepare(level)


# The first bearded subject may appear long after opening the game.
# Only the fixed reference tables are shared, never individual strands.
func _beard_geometry(points: PackedVector3Array, person: Seedpath.Seed, traits: Dictionary,
		level: int, stop: Semaphore) -> Dictionary:
	_beard_lock.lock()
	if not _beard:
		_beard = Beard.new(_model, _surfaces)
	_beard.prepare(level)
	_beard_lock.unlock()
	return _beard.geometry(points, person, traits, level, stop)


func _bake(request: Dictionary, level: int, beard: bool, stop: Semaphore) -> void:
	for stage in 5:
		if stop.try_wait():
			return
		_geometry(request, level, beard, stage, stop)


func _geometry(request: Dictionary, level: int, beard: bool, stage: int, stop: Semaphore) -> void:
	var person: Seedpath.Seed = request.person
	var traits: Dictionary = request.traits
	var points: PackedVector3Array = request.points
	match stage:
		0:
			if points.is_empty():
				request.points = _fit(_model.vertices(request.weights), person, request.weights, traits)
		1:
			request.arrays = _surfaces.geometry(points, true, level)
			request.centers = Portrait.Motion.eye_centers(request.arrays[3][Mesh.ARRAY_VERTEX])
			if not request.has("fit"):
				request.fit = _fittings.measure(points, _model)
		2:
			request.strips = _groom.geometry(points, person, traits, {}, level)
			if not request.has("groom"):
				request.groom = _scalp.plan(points, person, traits, request.fit)
				request.fit.hair = request.groom.profile()
		3:
			request.hair = _scalp.geometry(points, person, traits, level, request.groom, {}, stop)
		4:
			if beard:
				request.beard = _beard_geometry(points, person, traits, level, stop)


func _advance(job: Preparation, request: Dictionary, level: int, beard: bool, key: String) -> void:
	if job._worker:
		if job._worker.is_alive():
			return
		if job._worker.is_started():
			job._worker.wait_to_finish()
			job._stage = 1
		# Tiny levels often fit in one frame. Yield between large uploads.
		var deadline := Time.get_ticks_usec() + 1000
		while job._entry.is_empty():
			_publish(job, request, level, beard, key)
			if Time.get_ticks_usec() >= deadline:
				break
	else:
		_geometry(request, level, beard, job._stage, null)
		_publish(job, request, level, beard, key)


func _publish(job: Preparation, request: Dictionary, level: int, beard: bool, key: String) -> void:
	match job._stage:
		1:
			request.mesh = _upload(request.arrays, request.person, request.traits, true, level)
			request.erase("arrays")
		2:
			request.layers = Groom.commit(request.strips)
			request.erase("strips")
		3:
			if request.hair:
				var scalp: ArrayMesh = request.hair.mesh(level)
				if scalp:
					request.layers.scalp = scalp
			request.erase("hair")
		4:
			if beard:
				var facial := Beard.commit(request.beard)
				if facial:
					request.layers.beard = facial
				request.erase("beard")
			job._entry = {"mesh": request.mesh, "layers": request.layers, "points": request.points,
					"fit": request.fit, "groom": request.groom, "scalp": _scalp, "centers": request.centers}
			if request.cache:
				request.cache._store(key, job._entry)
	job._stage += 1


## Export the original polygon groups in meters with attribution.
func export_obj(path: String, person: Seedpath.Seed, controls: Controls = null) -> Error:
	var points := generate_vertices(person, controls)
	if points.is_empty() or path.is_empty():
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_line("# BTFaces | meters | +Y up | -Z forward")
	for line in _model.notice.split("\n"):
		file.store_line("# " + line)
	for p in points:
		file.store_line("v %.9f %.9f %.9f" % [p.x, p.y, p.z])
	file.store_string(_model.faces)
	file.flush()
	return file.get_error()
