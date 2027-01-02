# BTFaces for Godot

Generate human heads, skulls and robot heads in Godot 4.7 or later.
Install [Seedpath 0.1.0 or later](https://github.com/btfranklin/seedpath/releases)
in `res://addons/seedpath` and this folder in `res://addons/btfaces`. Open the
project in the editor to register both classes. No plugin activation is needed.

## Head types

Pass the same Seedpath identity to any of the three generators.
Each call returns a new `MeshInstance3D` owned by the caller. The origin
is on the eye line, with +Y up and −Z forward. Distances are in metres.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/00")
var faces := BTFaces.new()
var head := faces.generate_head(person, BTFaces.HeadType.SKULL)
add_child(head)
```

| HeadType | Result |
| --- | --- |
| `HUMAN` (default) | An animated portrait at full detail, initially at rest |
| `SKULL` | A skull with a hinged, sliding mandible and two dental arches |
| `ROBOT` | A mechanical head with articulated optics and a matching case |

To choose the optics while keeping the identity, use
`faces.generate_robot(person, BTFaces.RobotLayout.CLUSTER)`.
The choices are `GENERATED` (seeded), `CYCLOPS`, `CLUSTER`, `SCANNER`,
`BINOCULAR`, `DOME`, `HAMMERHEAD`, `GYROSCOPE`, `PERISCOPE`, `RESONATOR`
and `SENTINEL`. Pick an explicit layout to keep the same family when the
pool grows. The identity still determines the parts, dimensions and
finishes. A null person or invalid choice
returns null.

## Reuse an identity

BTFaces works on its own with Seedpath. Resolve a snapshot before you need
a mesh. The same snapshot can supply a separate portrait and a complete
[BTHumanoids](https://github.com/btfranklin/bthumanoids) actor.

```gdscript
var faces := BTFaces.new()
var controls := BTFaces.Controls.new()
controls.age_years = 47.
controls.history = {"sun": .6}
var identity := faces.resolve(person, controls)
var portrait := faces.generate_resolved(identity)
```

With BTHumanoids installed, pass that identity to
`BTHumanoids.new().from_identity(identity)`. Each call creates a fresh
head. The actor owns its head and fits the neck. The caller owns the
separate portrait. Free each node when you have finished with it.

Use `identity.skin_color` directly for exposed skin. It already includes
the effect of sun and explicit tone edits. For machines,
`BTFaces.robot_finish(person)` returns the colors `enamel`, `trim` and
`lamp`. Use `BTFaces.robot_enamel(part)` with a replacement part's own
seed to give it an independent paint choice.

## Head motion

Skulls and robots are `BTFaces.Articulated` mesh instances. They start
paused. Call `play()` to loop the demonstration, `pause()` to hold a pose,
`sample_at(seconds)` to seek or `reset_pose()` to stop and return to rest.
The loop takes six seconds. Pause before setting a manual pose.

```gdscript
var skull := faces.generate_head(person, BTFaces.HeadType.SKULL) as BTFaces.Articulated
add_child(skull)
skull.set_jaw(0.65)

var robot := faces.generate_robot(person, BTFaces.RobotLayout.PERISCOPE)
add_child(robot)
robot.position.x = 0.4
robot.set_controls(Vector2(0.5, -0.25), 0.8)
```

Jaw opening, focus and signal level each range from 0 to 1. The two aim
components range from −1 to 1. Positive values turn toward −X and +Y
in the head's local frame. `set_controls(aim, focus, signal_level)` uses
zero for omitted focus and signal. Layouts use only the inputs their
mechanisms support. Signal level drives the Resonator diaphragms.

## Human portraits

Attach this script to a Node3D in a lit scene. A camera at (0, 0, -0.6) looking
toward the origin with a 40 degree field of view will see the face.

```gdscript
extends Node3D

func _ready() -> void:
    var person := Seedpath.create(2857927792).child("person", "port/08")
    var controls := BTFaces.Controls.new()
    controls.age_years = 54
    controls.jaw = 1.2
    controls.cheek_fullness = 0.6
    controls.nose_tip = -0.4
    var head := BTFaces.new().generate_portrait(person, controls)
    if head:
        add_child(head)
```

Set `controls.facial_profile` anywhere from −1 (masculine) through 0
(original shape) to +1 (feminine). Omit it for the original shape.
The profile changes only human heads. It fades in from age 13 to 18.
Each face keeps its own features, age, explicit cut and beard selection.
Profiled automatic cuts leave sparse areas to the hair aging controls.
Store the value with the other controls and resolve once to share it
between a portrait and a body.

Omit age to generate an adult. Set `controls.age_years` to any value
from 6 to 85, including fractional years. Read the effective age with
`BTFaces.new().get_traits(person, controls).age_years`. A child's face has
a shorter lower face, smaller nose, softer brow and fuller cheeks. The
original seed determines the adult features. Through age 13 the default
grooming gives a clean face and full hair density for the selected style.

For an age change, resolve a new identity with the updated controls.
Set `controls.asymmetry` from 0 to 1 to adjust the added left–right
differences. Age 35 and asymmetry 0 preserve the shape before both edits.

For extra late-life changes, use `eyes`, `midface`, `lower` or `skin` with
the suffixes `_onset` (35–65 years), `_duration` (20–65 years) and
`_strength` (0–1). For example, set `controls.eyes_onset = 42`.
Zero strength disables that region's extra change. Sample
`BTFaces.Aging.progress(traits, years)` using the dictionary from
`get_traits` to get the four unit values in the order above.

For more control over the aged shape, set values from −1 to 1 on
`controls`. The eyes curve drives `temple_volume` and `under_eye_volume`.
The midface drives `cheek_pad_volume`, `lower_cheek_volume` and
`cheek_descent`. The lower face drives `jowl_volume`, `chin_volume`
and `throat_volume`. Positive volume adds fullness. Positive descent moves
it down the cheek. Zero keeps the underlying age changes. Set a field
to null to recover the generated value. `BTFaces.VOLUME_REGIONS` lists
all eight keys. Read their signed values with `get_traits`.

Set `controls.forehead_lines`, `brow_furrows`, `crow_feet`,
`under_eye_lines`, `smile_folds`, `corner_folds` or `lip_lines` from 0
to 1. These are the seven fields in `BTFaces.CREASE_REGIONS`. Null restores
the seeded setting. At age 70 try `controls.crow_feet = 1.0` and call
`portrait.set_pose("smile")` at full detail. Resetting the pose restores
resting depth. Fine channels affect the rendered skin. The neutral
vertices, exported OBJ and hair remain independent of these settings.

Shape the head with `skull_depth`, `forehead_slope`, `cheek_fullness`,
`nasal_bridge`, `nose_shape`, `ear_projection`, `ear_lobe`, `jaw_angle`
and `chin_shape`. Each runs from −1 to 1. Set `contour_strength` from
0 (omit all nine) to 1 (full effect). Assign null to clear an edit.
These contours change the neutral mesh, including OBJ exports.

Use `controls.skin_tone` from 0 (lighter) to 1 (deeper) for pigmentation.
It changes only the skin material. Other controls still work independently.

Choose one of 41 cuts from `BTFaces.Hairstyles.FAMILIES`. For example,
set `controls.hair_length = .92` and `controls.hair_style = "twin_braids"`.
List choices with `BTFaces.Hairstyles.feasible(.92)`. Length is in meters
from 0 to 1.3. An infeasible cut returns a null portrait and sets
`faces.last_error`. Choose `"bare"` to uncover the scalp. Set
`hair_density`, `hair_width`, `hair_rise`, `hair_drop` and `fullness` from
0 to 1, `comb`, `whorl` and `hair_part` from −1 to 1 and `shaft_width`
from 25 to 135 µm. Choose a `beard_style` of `"clean"`, `"stubble"`, `"mustache"`,
`"goatee"`, `"sideburns"` or `"full"`. Assign null to restore a seeded
style. The numeric controls `hair_color`, `gray_amount`, `thinning`,
`hairline`, `curl`, `beard_length` and `beard_density` accept values from
0 to 1. By default the gray fraction follows age. Hide either layer with
`head.set_layer("scalp", false)` or `head.set_layer("beard", false)`.

The portrait also has independent brow and lash meshes. Set `brow_density`,
`brow_arch` and `lash_length` from 0 to 1. Zero density or length omits
that layer. Hide a layer temporarily with `head.set_layer("brows", false)`
or `head.set_layer("lashes", false)`. Use `generate` for the plain head.

### Expressions and playback

Portraits begin still. Use `head.set_pose("smile", {"gaze_x": 0.3})` for
a directed expression. Choose `neutral`, `smile`, `suspicion`, `anger`,
`concern`, `amusement` or the person's seeded `resting` expression.

Use `blink_left`, `blink_right`, `brow_pinch`, `cheek_lift`, `lip_press`
and `jaw_open` from 0 to 1. Use `gaze_x`, `gaze_y`, `brow_lift` and
`smile` from −1 to 1. Positive gaze looks to the person's left or up.
The channel dictionary replaces the previous overrides. An omitted or
null value restores the expression's setting.

Call `head.play()` to add blinks, glances, breath and head movement.
Call `head.pause()` to freeze or `head.sample_at(1.5)` to seek in seconds.
An explicit gaze or blink takes precedence. `head.reset_pose()` stops
playback and restores the exact neutral head. These changes affect only
the displayed portrait. Save identity edits separately.

### Body attachment

Use the same person seed for the body and the portrait. Read
`head.skin_color` for the base sRGB pigment. To anchor the lower neck,
call `head.fit_neck(collar, Vector2(.054, .05))` after positioning the
head. Pass the opening as a rigid Transform3D in head space, with +Y up
and +Z toward the back. The radii are half the width and depth in local
meters. Update the fit as the torso moves. Call `head.clear_collar()`
to release it.

A human portrait exposes seven local markers, `HatAnchor`,
`EyewearAnchor`, `LeftEarAnchor`, `RightEarAnchor`, `HeadwrapAnchor`,
`FaceCoverAnchor` and `NapeAnchor`. Parent a prop to its marker. Read
`head.get_head_fit()` for neutral frames, band and crown paths, landmarks,
protected ellipsoids and hair clearances. The live nodes follow turns.
The hat marker has Vector2 metadata `hat_size` with inner X and Z radii
in meters. Use `head.fit_back(chest, depth)` for long hair. Supply the
rigid chest frame at the neck base (+Z back) and clothed depth in head
space. Call `head.clear_back()` on release.

### Fit a head covering

```gdscript
var block := head.headwear_block("cap", {"rear": 0.022, "stretch": 0.003})
var fitted := head.fit_headwear([block], false)
if fitted.decision == "incompatible":
    print(fitted.reason)
```

Call `inspect_headwear` with the same arguments for a preview. The first
argument lists all layers from inside out. The second permits temporary
restyling. The result gives the chosen ties, exposed guides and resolved
items. Use the nine local rings in `fitted.items[0].panel` to construct
a shell under HatAnchor. Each has 96 points beginning at the front.
Close the last point to the first. The rear opening is already cut.
The garment owner supplies the trim and the top. Remove the mesh and
call `head.fit_headwear([])` to restore the original groom.

To prepare hair under a cap, call
`head.prepare_headwear([{"items": [block]}])`. Poll `job.advance()` on
the main thread until it returns true, then call
`head.fit_headwear([block])`. Before changing detail, prepare the bare
level first and then poll `head.prepare_worn_level(level)` the same way.
Skip null jobs. To retire either kind of job without blocking, call
`job.request_cancel()` and keep polling until it finishes. Use
`job.cancel()` to wait for shutdown.

### Geometry

Coordinates are meters, with +Y up and the nose toward -Z. Call `generate_mesh` to cache an ArrayMesh, or
`generate_vertices` for 24,591 original-order positions. Generation runs on
the calling thread. Build once per identity and reuse.

Read the [API](https://github.com/btfranklin/btfaces/blob/main/spec/API.md)
and [control guide](https://github.com/btfranklin/btfaces/blob/main/docs/controls.md).
The complete repository includes a runnable workshop.

Keep the [MIT license](LICENSE), [ICT license](ICT-LICENSE.txt) and
[ICT credits](ICT-CREDITS.txt) with redistributed copies, including game credits
or accompanying notices when distributing generated assets.

### Detail and loading

The default portrait stays at full detail. Call `head.set_auto_detail(camera)`
for automatic changes based on the projected crown-to-chin height. Use
`head.select_detail(80.0)` to supply that height in pixels yourself or
`head.set_detail(0)` to return to full. Read `head.detail_level` for the
current selection. Levels 0, 1, 2 and 3 mean Full, Medium, Low and Distant.

Call `head.hair_cost()` to inspect the active scalp layer. The result has
`triangles` and `strands`. A strand is one lock, scalp ribbon or wisp.
Both counts are zero when hair is hidden. Full and Medium keep individual
fibers. Low and Distant use solid sections with zero individual strands.
A tall hairstyle does not increase the height used to choose detail.
For two cameras, give each its own portrait and share the cache.

For a resolved human identity, use `faces.prepare_resolved(cache, identity, 2)`
to stage Low detail or `faces.prewarm_resolved(cache, identity, 2)` to load
it synchronously. Create the head with `faces.generate_resolved(identity, 2, cache)`.
A job retains its generator until completion or cancellation. The first
request initializes shared model and projection tables. A worker fits the
face and builds hair, beard and surface buffers. Call `advance()` on the
main thread to upload the result. Use the same identity and cache for
different views to reuse the fitted head and its hair guides across levels.

For a menu, create a bounded cache and prepare the cast during loading.
This example builds Low directly. Keep the cache alive while the menu uses it.

```gdscript
var faces := BTFaces.new()
var cache := BTFaces.PortraitCache.new(25)

func load_cast(people: Seedpath.Seed) -> void:
    for i in 25:
        var person := people.child("port/%02d" % i)
        var job := faces.prepare(cache, person, null, 2)
        while not job.advance():
            await get_tree().process_frame

func show_person(person: Seedpath.Seed) -> void:
    var portrait := faces.generate_portrait(person, null, 2, cache)
    add_child(portrait)
```

Use `await load_cast(Seedpath.create(2857927792).child("person"))` before
revealing the menu. For a zoomable portrait call `head.prewarm_levels()`
during loading and draw it once in your viewport before interaction.
First draws can still compile shaders. Call `job.cancel()` when an edit
supersedes a pending job. `cache.clear()` releases the cache's references.
Live nodes retain their displayed meshes. Treat cached meshes as read-only.

### Moving hair

The portrait stays still until you supply a sample. Give it seconds and
vectors in the portrait's local frame, before any animated head turn.
Positive Y points up. Wind blows toward the given direction in m/s.
A hair sample never advances the face clock.

```gdscript
portrait.sample_hair_motion({"time": 0.75, "wind": Vector3.RIGHT * 8.0})
var guides := portrait.get_hair_motion()
portrait.sample_hair_motion({})  # Restore the fitted rest shape.
```

Optional fields are gravity and inertial acceleration in m/s², turn
lag in radians/s, up to 32 contact balls in local metres as
`Vector4(x, y, z, radius)` and `extra_depth` in metres for a pack over
a fitted back. Gravity defaults to 9.81 downward. Each sample replaces
all fields. Keep the same time to freeze a pose. The renderer bends
only exposed lengths. Map guide points into the animated portrait
with `portrait.scalp_frame()`. Both `get_air_sample()` and
`get_hair_motion()` return copies.

### Hair aging

Keep the same person and rebuild the portrait at each absolute age.
To keep the pigment from age 40 and let density follow the face, use
the following controls.

```gdscript
var edits := BTFaces.Controls.new()
edits.age_years = 72.
edits.pigment_age = 40.
edits.gray_pattern = "streak"
edits.beard_style = "full"
edits.mustache_gray = .8
var head := BTFaces.new().generate_portrait(person, edits)
```

Set `density_age` independently or leave either age null to follow the
person. The choices for `gray_pattern` are `temples`, `scattered`,
`streak` and `patches`. Explicit `scalp_gray`, `beard_gray`,
`mustache_gray` and `brow_gray` override the common `gray_amount`.
Natural loss follows the facial profile and the person's seed. The
feminine end favors a widening part and thinner coverage on top. The
masculine end favors the temples and crown. Either can retain coverage.
If your game supplies a severity, set `edits.loss_pattern = "profile"`
alongside `edits.thinning`. Setting thinning alone gives uniform loss.
Choose `"uniform"` explicitly to average the natural clocks.
Use `temple_loss`, `crown_loss`, `part_loss` and `diffuse_loss` to override individual
loss fractions. These fractions range from 0 to 1. Complete loss can
show a bare scalp while retaining the style. Check
`head.get_head_fit().hair.limitation` and refit headwear on the new head.

## Life history

Give a human portrait an optional sample at the same age as the head.
The host chooses the history. The seed controls individual sensitivity.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/14")
var path := BTFaces.History.new([
    {"age": 18.}, {"age": 55., "sun": .8, "hardship": .6, "weight": -.4},
    {"age": 70., "weight": .1, "recovery": .8}
])
assert(path.error.is_empty())
var edits := BTFaces.Controls.new()
edits.age_years = 60.
edits.history = path.sample(edits.age_years)
var portrait := BTFaces.new().generate_portrait(person, edits)
add_child(portrait)
```

Alternatively set `edits.history` directly to a dictionary such as
`{"sun": .4, "health": .7}`. Sun and hardship are cumulative from 0 to 1.
Nutrition and health start at 1. Recovery starts at 0. These three can
vary in either direction between 0 and 1. Weight and training range from
−1 to 1 and start at zero. Training affects bodies only. Ages must be
finite and increasing from 6 through 85. Keys retain omitted fields,
interpolate linearly and hold at the ends. Check `path.error` before use.
An invalid sample time returns an empty dictionary. An invalid control
rejects generation and sets `last_error` on the generator. For a body,
use the same sample and copy the generated `portrait.skin_color` once.
