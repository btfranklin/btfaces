# Public API

Install the two folders as described in the [quick start](../README.md).
Create a generator with `BTFaces.new()`. Pass a `Seedpath.Seed` representing
a person. Choose the [head type](#head-types) for a whole head.
Human geometry and portrait methods accept optional `BTFaces.Controls`. Generation is synchronous unless you request a loading job. Construct and use generators on the
main thread. The shared model initializes on first use.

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

## Attaching a portrait to a body

Read `portrait.skin_color` for the base sRGB pigment. Use it for exposed
skin on the body. Local shading, freckles and lighting affect the result.

[BTBodies](../docs/architecture.md#using-btbodies) manages the collar frame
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
  waits for an active vertex calculation and discards the result.

See the [cast loading example](../addons/btfaces/README.md#detail-and-loading).
