# Public API

Install the two folders as described in the [quick start](../README.md).
Create a generator with `BTFaces.new()`. Pass a `Seedpath.Seed` representing
a person. Choose the [head type](#head-types) for a whole head.
Human geometry and portrait methods accept optional `BTFaces.Controls`. Generation is synchronous unless you request a loading job. Construct and use generators on the
main thread. The shared model initializes on first use.

## Resolved identities

`resolve(person, controls, type, layout)` returns a `BTFaces.Identity`.
The options default to null controls, a human head and generated layout.
Only robots accept a specific layout. Invalid inputs return null with
`last_error`. Resolve on the main thread. This step needs no scene,
graphics resources or decoded human model.

Read `person`, `type`, `layout`, `age_years`, `history` and `traits`.
Human traits include the resolved grooming and surface values. The
`skin_color` property includes exposure and explicit skin tone edits.
Skulls and robots share age and history, expose only age in traits and
return white for the unused skin color. A generated robot layout resolves
to a concrete choice. Use `BTFaces.seeded_age(person)` for the unedited
age alone.

`generate_resolved(identity, level, cache)` creates an independent head.
Human detail defaults to 0 and the optional portrait cache defaults to
null. Articulated heads use their single level. The caller owns the node.
See [using BTHumanoids](../docs/architecture.md#using-bthumanoids) for
the complete actor.

## Head types

`generate_head(person, type)` accepts `BTFaces.HeadType.HUMAN` (default),
`SKULL` or `ROBOT`. The human option calls `generate_portrait(person)`.
The two [articulated types](BEHAVIOR.md#articulated-heads) return independent
`BTFaces.Articulated` nodes derived from `MeshInstance3D`. Each has an indexed ArrayMesh with vertex colors.

`generate_robot(person, layout)` defaults to `BTFaces.RobotLayout.GENERATED`,
the same choice as `generate_head(person, BTFaces.HeadType.ROBOT)`.
Specify `CYCLOPS`, `CLUSTER`, `SCANNER`, `BINOCULAR`, `DOME`, `HAMMERHEAD`,
`GYROSCOPE`, `PERISCOPE`, `RESONATOR` or `SENTINEL` for a particular
[assembly](BEHAVIOR.md#articulated-heads). The robot surfaces are `Enamel`, `Alloy`, `Optics`
and, for a dome, `Canopy`. Both calls return null for a missing identity
or an invalid enumeration value.

Use `BTFaces.robot_finish(person)` for matching chassis colors. The result
contains `enamel`, `trim` and `lamp` as Color values. To choose paint
for an independent part, pass its own seed to `BTFaces.robot_enamel(part)`.
It draws directly from the `enamel` child of that seed.

All heads face −Z in metres with +Y up. The origin lies between the
eyes or at the center of the optical mounting plane. Attach the
unparented node to a body or add it directly to your scene. Free the
node if you do neither. The generators have independent Seedpath streams.
A skull shares the person's identity but does not reconstruct the bones
of that person's human portrait.

## Head motion

The [motion controller](../addons/btfaces/internal/articulation.gd) starts
paused at rest. Call `generate_robot` for a typed robot or cast the result
of `generate_head` to `BTFaces.Articulated` for a skull or robot. The
head owns its skeleton and skin. The indexed mesh contains rest positions.

| Call | Effect |
| --- | --- |
| `play()` | Advance the six-second demonstration while visible in the scene tree. |
| `pause()` | Stop advancing and keep the current pose. |
| `sample_at(seconds)` | Seek to a nonnegative time modulo `PERIOD` without changing playback. |
| `reset_pose()` | Pause at time zero with all joints at rest. |
| `set_jaw(opening)` | Set a skull's opening from 0 (closed) to 1 (fully open). |
| `set_controls(aim, focus, signal_level)` | Aim a robot with a Vector2 and optionally set focus and diaphragm travel. |

Read `playing`, `time_seconds` and `jaw_open` to inspect the state. Manual
controls change the current pose without changing time. Pause first to
hold that pose. Sampling and manual calls return false for nonfinite or
out-of-range inputs or a control on the wrong head type. The pose stays
unchanged on failure.

Each component of aim ranges from −1 to 1. Positive horizontal aim turns
toward local −X and positive vertical aim toward +Y. Focus and signal
range from 0 to 1 and default to zero. The [mechanisms](BEHAVIOR.md#articulated-heads)
determine the response. Attach the head normally and use the same controls
while the parent moves.

## Human head API

| Call | Return value |
| --- | --- |
| `generate(person, controls)` | A new MeshInstance3D with a shaded mesh |
| `generate_portrait(person, controls, level, cache)` | A portrait, defaulting to full detail without a cache |
| `generate_mesh(person, controls)` | An indexed ArrayMesh with five material slots |
| `generate_vertices(person, controls)` | PackedVector3Array in source order, in meters |
| `get_weights(person, controls)` | PackedFloat32Array of 15 conditional and 20 detail coefficients |
| `get_control_values(person, controls)` | Dictionary of 15 effective anatomical slider positions |
| `get_traits(person, controls)` | Dictionary of resolved traits including unedited defaults |
| `export_obj(path, person, controls)` | Godot Error, with OK on success |

Nodes belong to the caller. Add the node to the tree or free it. Meshes,
materials and arrays are private unless you explicitly supply a cache.
A shader program is shared. Set material parameters on the instance.
To override a surface without changing a cached mesh, use the node.

```gdscript
var skin := head.mesh.surface_find_by_name("Skin")
head.set_surface_override_material(skin, my_material)
```

The other surface names are `Mouth`, `Teeth`, `Eyes` and `Irises`. Set the
`iris` shader parameter on both eye materials for a consistent tint.
The skin passes neutral positions in millimeters through CUSTOM0 as
three floats. UV2 carries lid moisture and tear duct masks. Its shader
accepts `pigment` as a color and `maturity`, `undertone`, `freckling`,
`marks`, `grain` and `lines` as unit floats.
Eye UVs are local iris coordinates. There is
no general-purpose skin unwrap. Surface arrays index their own vertices.
Use `generate_vertices` for the original vertex order.

## Crease controls

`BTFaces.CREASE_REGIONS` lists the seven [regional strengths](../docs/controls.md#creases)
on `Controls`. Read them through `get_traits`. Explicit numbers clamp to
[0, 1]. Zero disables the corresponding lines at rest and during motion.
Use null to restore the seeded value. The generated material binds its
own paths. Use `Portrait.set_pose` for expression changes.

## Regional aging

Call `BTFaces.Aging.progress(traits, years)` with a successful
`get_traits` result and a finite age in years. It samples the four
[regional curves](../docs/controls.md#regional-aging) without building
a mesh. The return value and the skin shader's `seniority` uniform are
a `Vector4` in `BTFaces.AGING_REGIONS` order. The components are eyes,
midface, lower face and skin. Each lies between zero and one.
Set `controls.age_years` to generate the corresponding portrait.

## Neutral contours

Use `get_traits` for the nine [contour controls](../docs/controls.md#contours)
and their common strength. They affect all geometry entry points, including
`export_obj`. Neither the 35 coefficients nor the 15 slider readings include
these independent displacements. Use `generate_vertices` for final positions.

For humans, `controls.facial_profile` accepts a number in [−1, 1].
Read the clamped direction and strength in `identity.traits.facial_profile`.
The [profile](../docs/controls.md#facial-profile) acts on the edited base.
`get_weights` and `get_control_values` describe that base so a workshop
can adjust the profile without changing other slider positions.

## Portrait layers

The portrait is the head node. Add it to a scene or free it with its children.
`set_layer("brows", false)` and `set_layer("lashes", false)` hide individual
layers. Use the same method with `"scalp"` and `"beard"`. The
[style choices](../docs/controls.md#hair-styles) accept a listed string
or null. Invalid styles follow the invalid-edit rules. Pass true to restore them. A missing layer is ignored.
`set_grooming(false)` temporarily hides all attachments for inspection.
`set_grooming(true)` restores the individual choices. Only a visible brow
layer reduces the skin shader's `drawn_brow` parameter. Every generated
portrait owns its mutable materials. A supplied cache shares read-only geometry.

## Head fittings

Read `portrait.get_head_fit()` for a detached dictionary of neutral
measurements. The human portrait has seven direct `Marker3D` children.
Meters, +Y up and −Z forward apply throughout. Left means the wearer's
left (−X here). Frames follow the portrait axes except at the ears and
nape, where −Z points outward and +Y follows projected head up.

| Marker | Neutral origin |
| --- | --- |
| `HatAnchor` | Band center. Metadata `hat_size` gives the positive inner X and Z radii as a Vector2 and `crown_height` gives the rise. |
| `EyewearAnchor` | Bridge between the eyes |
| `LeftEarAnchor`, `RightEarAnchor` | Individual lobes |
| `HeadwrapAnchor` | Center front of the band |
| `FaceCoverAnchor` | Lower face between mouth and nose tip |
| `NapeAnchor` | Center back hairline |

A local prop can follow a marker directly. For a separate scene node
update its global transform on body pose and the portrait's
`fittings_changed` signal. Use the marker's global transform once.

```gdscript
var fit := portrait.get_head_fit()
var bridge := portrait.get_node("EyewearAnchor") as Marker3D
bridge.add_child(glasses)
glasses.position.z = fit.eyewear.lens_z - fit.landmarks.bridge.z
```

| Snapshot entry | Fields and interpretation |
| --- | --- |
| `anchors` | Marker names to neutral Transform3D frames. Check keys for optional third-party support. |
| `band` | `center`, `radii`, `inner_radii`, `circumference`, `forehead_height`, unit `slope` and `path`. Paths have 32 samples from the front toward +X. Connect last to first. |
| `crown`, `wrap` | Crown `top`, `height`, five `rings` and four `curvature` samples of radius change per height. Wrap has three paths. |
| `landmarks` | `bridge`, `nose_tip`, `mouth`, `chin`, `hairline`, `nape` and two sides, `left` and `right`. Each has `eye`, `temple`, `cheek`, `jaw`, `ear`, `ear_support` and unit `ear_outward`. |
| `eyewear` | `bridge_width`, `spacing`, `lens_z` and `arms` keyed by side, from hinge to ear. |
| `colliders` | Ellipsoids for `skull`, `face`, `left_ear`, `right_ear` and `jaw`. Each has a `center`, `radii` and `contact` of band or protected. The jaw allows for mouth opening. |
| `jaw_travel`, `nose_projection`, `neck_clearance`, `rear_exit` | Clearance distances and the rearward unit vector. |
| `hair` | `family`, `style`, `worn_style`, `limitation`, `regions` as local AABBs, estimated `volume` in m³, `shell`, `minimum_thickness`, `beard_clearance`, `ties`, `free_lengths`, `minimum_length`, `available_length`, `used_length`, `covered` region names, `bend_radius`, `exits` and `alternate` arrangement. |

`get_head_colliders()` supplies current centers and a rigid basis for each
ellipsoid. `get_hair_guides()` copies neutral path records, including ID,
region, kind, path, radius and the source triangle and weights where
rooted. `inspect_cap(gap, rear)` accepts an interior gap and rear opening
radius, defaulting to 12 and 22 mm respectively. It returns diagnostic
rings, centerlines, opening, radius and a routing flag, or an error.
Zero radius closes the exit. The preview leaves the portrait unchanged.

Choose a cut with `BTFaces.Hairstyles.feasible(length_m, family)`.
Omit the family for all feasible cuts. A portrait request with
insufficient length returns null. Inspect `faces.last_error` immediately
for the required minimum. See [hair studio controls](../docs/controls.md#hair-studio).

## Headwear

```gdscript
var cap := portrait.headwear_block("cap", {"rear": 0.022, "stretch": 0.003})
var result := portrait.fit_headwear([cap])
if result.decision == "incompatible":
    print(result.section, " · ", result.reason)
else:
    print(result.items[0].panel.size())
```

Call `inspect_headwear(items, restyle = false)` for a dry run.
`fit_headwear` takes the same arguments and changes the hair only
on success. Pass the whole stack from inside out, including when
removing a layer. Pass `[]` to restore the original groom.
`get_headwear()` copies the applied result or returns an empty dictionary.
`get_hair_guides()` follows the exposed arrangement. The neutral profile
in `get_head_fit()` remains available for drafting the next item.

Use metres. `headwear_block(id, options)` starts from the measured band
with a 12 mm gap. Set `gap`, `height`, `stand` (0 follows the skull,
1 gives vertical walls), `thickness`, `material`, `stretch`, `brim`,
`pocket` (usable depth above the crown), `rear` (zero closes the opening),
`edges`, `coverage`, `over` and `adjustments`. An enclosed hood has no
open edges. A high bun can stay pinned in a deep pocket. Only declare
space, exits and fabric travel the finished mesh provides.

| Description | Godot values |
| --- | --- |
| All items | String `id`, `slot`, `material` and `anchor`. Upright local Transform3D `offset`. Nonnegative `clearance`, `stretch` and `thickness`. Array `over` lists allowed immediate predecessors. |
| Crown | `slot = "crown"` on HatAnchor. Five local `rings` of 32 Vector3 samples each. Keep their order and implicit closing edge. Include the band, `brim`, `pocket`, `coverage`, open `edges`, permitted `adjustments` and `exits` from the block. |
| Rear exit | At most one arch with local `position`, `direction = Vector3.BACK` and usable `radius`. The panel leaves 6 mm additional trim space. |
| Eyes or jaw | `slot = "eyes"` on EyewearAnchor or `"jaw"` on FaceCoverAnchor. Set `depth` along local −Z to the inner lens or cloth. The lower cover encloses the beard. |

Read `decision` for `fits`, `adjusted` or `incompatible`. Inspect `item`,
`section`, `adjustment` and `reason`. A successful result includes `items`
with neutral `frame`, `minimum` room, `expansion` and limiting `location`.
Crown `panel` contains nine local courses of 96 points each. The outer
rings for the next garment are already in neutral head coordinates.
The response also reports `sections`, `covered`, `exposed`, exposed `locks`,
`ties` and `exits` in neutral head space. Mount the prop separately and
remove it with its constraints. See [the studio](../docs/controls.md#trying-a-cap).

### Prepare fitted hair

Call `portrait.prepare_headwear(options, level = -1)` to try an ordered
array of stacks. Each dictionary supplies an `items` array and an optional
`restyle` boolean that defaults to false. The portrait copies the options
and stops at the first compatible stack. The default level is the current
one. An empty list, malformed option, invalid level or worker startup failure
returns null. The ordinary synchronous fit remains available.

```gdscript
var job := portrait.prepare_headwear([{"items": [cap]}, {"items": [cap], "restyle": true}])
while job and not job.advance():
    await get_tree().process_frame
var restyle := portrait.inspect_headwear([cap]).decision == "incompatible"
var fitted := portrait.fit_headwear([cap], restyle)
```

The solver and hair geometry run on a worker. Advance the job on the
main thread to upload the scalp. Inspect and fit the same stack with
the same restyle choice on the same portrait. Fit at the requested level
to use the staged scalp immediately. Applying another stack supersedes
the prepared one. The garment owner still builds the shell and trim.

For an existing outfit, `portrait.prepare_worn_level(level)` stages its
scalp for a later `set_detail(level)`. It returns null for an undressed
head, an already fitted level, an invalid level or worker startup failure.
Both methods return a `BTFaces.Portrait.Fitting` job with the same
`advance`, `request_cancel` and `cancel` behavior as a
[loading job](#detail-and-loading). Prepare the bare level with that job
first. A missing bare level otherwise loads synchronously.

## Attaching a portrait to a body

Read `portrait.skin_color` for the base sRGB pigment. Use it for exposed
skin on the body. Local shading, freckles and lighting affect the result.

[BTHumanoids](../docs/architecture.md#using-bthumanoids) manages the collar frame
and clears it on detachment. The following steps are for a custom rig.

Call `portrait.fit_neck(collar, radii)` after placing the head. The
`Transform3D` is a rigid frame in portrait space, in meters. Its origin
is the center of the opening. Local +Y points up the neck and +Z points
toward the back of the head. The two positive radii give half the width
and depth. For a scaled head, convert both distances into portrait space
and orthonormalize the frame. Invalid input returns false and preserves
the current fit.

Update the frame as the body moves. The lower neck extends up to 31 mm
below the opening so a shirt collar can cover the edge. Call
`portrait.clear_collar()` to release the neck.

For long hair, also call `portrait.fit_back(chest, depth)` with the
rigid chest frame at the base of the neck (+Z toward the back) and
the positive distance to the clothed back. Supply both in portrait
space. This approximates shoulder and shirt clearance for the free
ends. Call `portrait.clear_back()` on removal.

## Pose and playback

The following operations belong to the returned `BTFaces.Portrait`.
The default is static with all channels at zero. See the
[expression names and ranges](../docs/controls.md#pose).

| Member | Behavior |
| --- | --- |
| `set_pose(expression, edits = {})` | Replace the preset and all overrides. Keep the clock and idle state. |
| `get_pose()` | Return a copy of all ten current channel values, including idle contributions. |
| `sample_at(seconds)` | Enable idle and seek in seconds. A paused clock stays paused. |
| `play()` | Start or resume from the current time. |
| `pause()` | Hold the current pose and stop advancing the clock. |
| `reset_pose()` | Stop playback, disable idle, clear overrides and restore neutral at time zero. |
| `playing`, `elapsed` | Read the playback request and elapsed seconds. A hidden portrait holds its time. |

`set_pose` and `sample_at` return a Boolean. An unknown preset or key,
a nonnumeric or nonfinite channel, or a negative or nonfinite time
returns false without changing the portrait. Null removes an override.
Finite channel edits clamp to each channel's range. An explicit zero
is an override. Display motion leaves the caller's transform, raw mesh
positions and OBJ untouched. Use one portrait per independent clock.

## Edits and invalid input

Use the [anatomy and trait properties](../docs/controls.md) on `BTFaces.Controls.new()`.
Godot scalar floats cannot represent an unset value. Each property is a
nullable Variant that accepts finite integers or floats. Anatomy clamps to
[-2.1, 2.1]. `age_years` clamps to 6–85. Both `asymmetry` and `skin_tone` clamp to 0–1. Assign null to
remove an edit. Zero explicitly requests a value and is subject to clamping.
Traits leave weights and anatomical slider readback unchanged.
A missing person or invalid edit returns an empty array or dictionary, null
for a node or mesh, or ERR_INVALID_PARAMETER for OBJ. Invalid model data
raises a Godot error during initialization and generation returns no result.

OBJ export replaces a writable file. Use a user-selected path or `user://`.
An empty path returns ERR_INVALID_PARAMETER. Open and write errors are
returned to the caller. The file keeps source polygon groups and embeds
license notices. It contains positions and faces without a material library,
rig or texture maps. See the [coordinate contract](BEHAVIOR.md).

## Detail and loading

`generate_portrait(person, controls = null, level = 0, cache = null)`
can start at any [detail level](../docs/controls.md#portrait-detail)
without constructing intermediate meshes. Invalid levels return null.
The portrait retains the resolved appearance even if the caller later
changes the controls. Live animation and visibility belong to the node.

| Member | Behavior |
| --- | --- |
| `hair_cost()` | Dictionary with integer `triangles` and `strands` for the enabled scalp mesh. Hidden or absent hair returns zeros. Counts exclude brows, lashes and beard. |
| `detail_level` | Current level, an integer from 0 to 3 |
| `set_detail(level)` | Force a level and clear automatic selection history. Invalid input returns false. |
| `set_auto_detail(camera)` | Track this camera while visible. Pass null to stop tracking. |
| `projected_height(camera)` | Measure neutral head height in pixels. Returns zero outside the tree or behind the camera. |
| `select_detail(pixels)` | Supply an offscreen height, disconnect camera tracking and return the selected level. Invalid height returns −1. |
| `BTFaces.Portrait.level_for_pixels(pixels)` | Choose a starting level without transition history. |
| `prewarm_levels()` | Synchronously build all missing levels for this portrait. Does not change the visible level. |

Create `BTFaces.PortraitCache.new(capacity)` to reuse read-only geometry.
The default capacity is 16, the minimum is 1 and each level occupies one
entry. Each portrait gets its own material overrides. Use the node's
`get_active_material` to inspect them. `size()`, `capacity`, `hits` and
`misses` expose usage. `evict_oldest()` removes the least recently used
entry. `clear()` releases all entries. Counters are cumulative. A living
portrait retains its own references until freed.

- `faces.prewarm(cache, person, controls = null, level = 0)` prepares one
  entry synchronously and returns false on invalid input.
- `faces.prepare(cache, person, controls = null, level = 0, background = true)`
  returns a loading job or null on invalid input. Call `job.advance()` on
  the main thread until it returns true. Only a finished job publishes
  its entry. Set `background` to false to stage everything on the main
  thread. Use `job.cancel()` before replacing a pending job. Cancellation
  signals the worker, waits for it to stop and discards unpublished work.
  To cancel without waiting, call `job.request_cancel()` and keep calling
  `job.advance()` until it returns true. Dropping a pending job waits
  for the worker to stop.
  The model and projection tables initialize on the calling thread. The
  worker fits the head and builds geometry in private buffers. Advance
  on the main thread to upload the meshes and materials. A single upload
  can exceed a frame budget. Warm the levels you expect during loading.
  A pending job keeps its generator alive through completion or cancellation.
- `faces.prepare_resolved(cache, identity, level = 0, background = true)`
  returns a job for a resolved human identity. Use
  `faces.prewarm_resolved(cache, identity, level = 0)` to finish the work
  synchronously. These calls require a cache and a human identity. They
  return null and false respectively on invalid input. Call
  `faces.generate_resolved(identity, level, cache)` to use the result.

See the [cast loading example](../addons/btfaces/README.md#detail-and-loading).

## Hair motion

`Portrait.sample_hair_motion(sample: Dictionary) -> bool` replaces the
entire input. See the [standalone example](../addons/btfaces/README.md#moving-hair).
An empty dictionary switches motion off. Other samples use these fields.

| Field | Value in portrait coordinates |
| --- | --- |
| `time` | Finite seconds, default zero |
| `wind` | Velocity toward the destination in m/s, default zero |
| `gravity` | Acceleration in m/s², default 9.81 down |
| `inertia` | Apparent acceleration opposite the carrier's acceleration in m/s² |
| `turn` | Lagging angular velocity in radians/s, right-handed |
| `contacts` | Array of up to 32 spheres, each a finite Vector4 with center XYZ and radius W in (0, 2] metres |
| `extra_depth` | Additional rear clearance over a fitted back, zero to 0.5 m |

Omitted lag terms and depth are zero. All four vector inputs are finite
Vector3 values. Validate before changing state. Unknown fields fail.
`get_air_sample()` copies the supplied input. `get_hair_motion()` returns
an array of exposed groups with `kind`, `index`, `rest`, `points`,
`length` and `radius`. Each line has seven points in neutral head
coordinates. Transform each point by `scalp_frame()` for the current
portrait-space location. Multiply by the portrait transform only when
drawing in the parent's space. The results are independent copies.

## Hair aging

The [hair studio](../docs/controls.md#hair-aging) uses these nullable fields
on `Controls`. Numeric values follow the usual clamping and validation.

| Field | Range and priority |
| --- | --- |
| `pigment_age`, `density_age` | 6–85 years. Each defaults to `age_years`. |
| `gray_pattern` | `temples`, `scattered`, `streak` or `patches`. |
| `scalp_gray`, `beard_gray`, `mustache_gray`, `brow_gray` | 0–1. Explicit fraction, then explicit `gray_amount`, then regional clock. |
| `loss_pattern` | `profile` distributes loss by profile and seed. `uniform` sets common loss at temples, crown and across the scalp. |
| `temple_loss`, `crown_loss`, `diffuse_loss`, `part_loss` | 0–1. An explicit region overrides the pattern at that site. |

Automatic aging uses `profile`. Supplying `thinning` alone selects
`uniform`. To supply the current severity from a game, set both
`controls.thinning` and `controls.loss_pattern = "profile"`.
For example, .6 then describes a patterned loss at the current age.
The library does not apply the density clock twice. Without a severity
override, `uniform` averages the three natural clocks. It keeps the part
closed unless you edit `part_loss` directly.

`get_traits` returns the resolved ages and fractions. `gray_amount` reports
the shared tendency. Use `scalp_gray` for scalp progression. Fractions
describe a field before local variation and strand filtering.
`get_head_fit().hair.style` retains the selected style. Read
`worn_style` and `limitation` for the bare fallback at zero density,
complete uniform thinning or complete diffuse loss. Length constraints still apply.
Regenerate at the new age and request the same outfit on the new head.

## Life history

Set `BTFaces.Controls.history` to a resolved dictionary. To use a timeline,
construct `BTFaces.History.new(keys)`, check its `error` string, then call
`sample(years)`. See the [complete example](../addons/btfaces/README.md#life-history).
Pass the same age to `age_years`. Supply finite numbers only.

| Key | Range | Default | Effect |
| --- | --- | --- | --- |
| `sun` | 0–1 | 0 | Accumulated exposure, surface variation and selected lines |
| `hardship` | 0–1 | 0 | Accumulated strain around temples, cheeks, brow and mouth |
| `weight` | −1–1 | 0 | Signed change in soft tissue |
| `nutrition` | 0–1 | 1 | Current support for fullness |
| `health` | 0–1 | 1 | Current complexion and fullness |
| `recovery` | 0–1 | 0 | Reduces the current effect of low health |
| `training` | −1–1 | 0 | Passed through for a body consumer |

Every keyframe needs an `age` in 6–85, strictly later than the previous
one. Start with a neutral key if earlier dates should be neutral. The
first and last samples hold outside the key interval. A missing field
retains its last value at that key. Interpolate between these complete
states. Sun and hardship cannot decrease. Unknown fields, invalid ages,
out-of-range inputs or nonfinite numbers produce an error. Use
`BTFaces.History.validate(values)` to check a direct dictionary.
An invalid or empty timeline or invalid sample age returns `{}`.
An empty history leaves the generator at its seeded appearance.

For an unedited base pigment, `BTFaces.History.skin_color(person, base, values)`
applies the person's response to sun in a validated sample. Use
`identity.skin_color` directly for a resolved portrait. It already accounts
for the sample and honors explicit skin tone edits.
`BTFaces.History.response(person, key)` gives a stable multiplier from
0.75 up to 1 for a named sensitivity under the person's `history` seed.

The [workshop](../docs/controls.md#life-history) uses the same samples.
The optional `history_editor.gd` dialog takes two arrays, a shared age and
a comparison flag. It has no dependency on a game or body library.
