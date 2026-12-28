# Public API

Install the two folders as described in the [quick start](../README.md).
Create a generator with `BTFaces.new()`. Pass a `Seedpath.Seed` representing
a person. Each method accepts an optional `BTFaces.Controls` argument after
the person. Methods run synchronously. Construct and use generators on the
main thread. The shared model initializes on first use.

| Call | Return value |
| --- | --- |
| `generate(person, controls)` | A new MeshInstance3D with a shaded mesh |
| `generate_portrait(person, controls)` | A MeshInstance3D with optional child meshes |
| `generate_mesh(person, controls)` | An indexed ArrayMesh with five material slots |
| `generate_vertices(person, controls)` | PackedVector3Array in source order, in meters |
| `get_weights(person, controls)` | PackedFloat32Array of 15 conditional and 20 detail coefficients |
| `get_control_values(person, controls)` | Dictionary of 15 effective anatomical slider positions |
| `get_traits(person, controls)` | Dictionary of resolved traits including unedited defaults |
| `export_obj(path, person, controls)` | Godot Error, with OK on success |

Nodes belong to the caller. Add the node to the tree or free it. Meshes,
materials and arrays can be changed separately for each generated head.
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
portrait owns its mesh, attachment meshes and mutable materials.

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
[-2.1, 2.1]. `age_years` clamps to 18–85. Both `asymmetry` and `skin_tone` clamp to 0–1. Assign null to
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
