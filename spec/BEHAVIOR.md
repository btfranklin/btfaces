# Generation contract

A person can come from any stable Seedpath hierarchy. The workshop uses
`Seedpath.create(world).child("person", id)`. Store the exact seed and ID
or restore the same node with `Seedpath.from_hash(person.hex)`. Store edits
separately. The identity hash does not include edits. See the
[generation paths](../docs/architecture.md#generation-paths) for the
outputs, dependencies and attachment conventions.

## Shared identity

[Resolving an identity](API.md#resolved-identities) snapshots the input
controls and history. Changing a returned traits dictionary or the
original edits leaves later heads from this snapshot unchanged. Resolving
again from the same seed and controls reproduces the type, age, human
traits and robot layout. Only the consuming application needs to know
whether the identity will be used for a portrait or a complete humanoid.

## Articulated heads

The [head types](API.md#head-types) share an eye frame and use separate
Seedpath children. The original `face` stream belongs to human portraits.
A type change leaves the other two streams untouched. Skulls and robots have
one detail level. Expression, grooming, automatic detail and the OBJ
exporter apply to humans.

The [skull compiler](../tools/model/skull.gd) combines
solid and hollow shapes separately for the cranium and mandible. Surface nets extract
a mesh from the zero crossings at build time. The generator shares the neutral points
and shading across calls. It mirrors the two sides, shapes the vault,
orbits, nasal opening, cheekbones and jaw from the person's `skull`
child, and varies the sutures and bone color. Each of the 32 teeth
has its own stream by side, arch and position. The teeth follow the
same deformation as their sockets. Opening the jaw rotates the mandible
and all 16 lower teeth together about the shaped condyles by up to 0.48
radians. Beyond 28% opening, the joint glides up to 8 mm forward and
3.5 mm down. The cranium and upper teeth stay fixed. This is a visual
model for games.

The [robot generator](../addons/btfaces/internal/robot.gd) samples
`robot/layout` for the optics. Named siblings control case proportions,
paint, lights, trim, aerials and cooling. The layout determines the
mounting clearances. A cluster fits two to four smaller lenses beside
the main barrel. A scanner carries an optical read head along a bank of cells.
A dome encloses one or two lenses and a support frame under a tinted
cover. Parts with the same finish share an indexed surface. Each vertex
follows one bone. The [controller](API.md#head-motion) composes rotations
and translations around the original part pivots. It leaves the root
transform and the rest mesh intact.

| Layout | Response |
| --- | --- |
| Cyclops | Aim pans and tilts the eye. Focus advances the sleeve and turns the bezel. |
| Cluster | The primary eye aims and extends. Focus indexes the smaller lenses by one station. |
| Scanner | Horizontal aim sweeps the illuminated carriage across the rail. |
| Binocular | Both lenses aim together. Focus extends and converges the barrels. |
| Dome | The inner turret turns and elevates under the stationary canopy. |
| Hammerhead | The pods steer and converge. Focus lowers the optional survey lens. |
| Gyroscope | Nested hoops turn about their bearing pins and carry the rotor with them. |
| Periscope | Cameras pan and tilt. Focus extends telescopes or swings elbows where fitted. |
| Resonator | Horns steer at their throats. Signal level moves the diaphragms inside them. |
| Sentinel | The optical tier turns against the optional rangefinder. Focus moves the beacon and sunshade when fitted. |

Generated selection samples all ten layouts. Growing this set can change
which layout a given person gets. Specify the layout to keep the family
fixed. Each assembly below uses its own child of `robot` for construction
details and shares the person's paint, trim and signal choices.
[Robot finishes](API.md#head-types) sample the `enamel`, `metal` and
`signal` children of `robot` even when no head has been built.

All ten layouts use a muted palette and
[shared camera parts](../addons/btfaces/internal/optical.gd). The layout
choice, lens counts and handedness are stable for a given seed. The [objective shader](../addons/btfaces/materials/objective.gdshader)
shades curved glass with an optical coating, a recessed aperture and
view-dependent studio reflections. Only the dome cover uses transparency.
Surface coordinates for the [machined finish](../addons/btfaces/materials/machined.gdshader)
follow the hardware as the joints move.

- [Cyclops](../addons/btfaces/internal/cyclops.gd) fits a focus barrel and optional sun shield to an armored case.
- [Cluster](../addons/btfaces/internal/cluster.gd) sizes the primary barrel and filter wheel to fit the case. Its
  secondary lenses index together, with a separate coating per station.
- [Scanner](../addons/btfaces/internal/scanner.gd) moves its collimator
  along parallel rails. The stroke leaves room for the offset of the
  carriage and the diameter of its lens at both ends.
- [Binocular](../addons/btfaces/internal/binocular.gd) couples two
  focus barrels to a common bridge. The barrels converge as they extend.
- [Dome](../addons/btfaces/internal/dome.gd) turns the power banks, cables and camera frame on one platform.
  The inner camera tilts independently between its bearing pins.
- [Hammerhead](../addons/btfaces/internal/hammerhead.gd) sets the span
  first. Wider bridges leave less room for each optical pod. A truss,
  box beam or exposed rails connect the pods to a common bearing.
  Each pod carries one to three independently mounted lenses.
- [Gyroscope](../addons/btfaces/internal/gyroscope.gd) fits two to four
  tilted rings around the rotor and lens. Their planes determine the
  bearing axes. The outer ring carries a graduated scale, alignment lights and an optional toothed drive.
- [Periscope](../addons/btfaces/internal/periscope.gd) spaces one to
  three cameras on telescopic, hinged or curved supports. Each cable
  runs from its socket to the corresponding camera pivot. Sleeves
  follow the curve of a gooseneck.
- [Resonator](../addons/btfaces/internal/resonator.gd) pairs an optical
  sensor with a single horn, a matched pair, a bass and treble pair or
  three diverging horns. The bell profile sets the diaphragm diameter
  and the path of the outer ribs.
- [Sentinel](../addons/btfaces/internal/sentinel.gd) stacks two to five
  decks on a round, octagonal or rectangular chassis. The exhaust and
  optics sit below any beacon, radio and rangefinder decks. The
  rangefinder has four lenses, spaced a quarter turn apart.

## Human heads

Each of the 15 controls samples `person.child("face", "anatomy", key)`.
Each residual uses `person.child("face", "detail", i)` for integer i from
0 to 19. Two uniform draws from the node's own stream feed a Box–Muller
transform. The four strongest detail directions use 1.75 × tanh(sample / 1.75).
The other 16 use 2.25 × tanh(0.8 × sample). This gives local contours
more influence while limiting the largest changes. Anatomical samples
favor brow depth and nasal profile. Length and jaw samples compensate
for some width variation. The default lip gap gently approaches its
limits. Explicit edits can reach both endpoints. Read [controls](../docs/controls.md)
for the distinction between measurements and coefficients.

Drawing from unrelated streams, changing generation order and creating a
new generator leave the result unchanged. Within one build, identical calls
return equal positions. Across supported standard precision builds, compare
coefficients within 0.00002 and original transformed positions within
0.000001 m. Floating-point variation makes bytewise comparisons across
platforms inappropriate.

All 24,591 XYZ positions are in meters. The origin is the midpoint of the
bounding-box centers of the rigid eye assemblies. Subtract that midpoint
in source centimeters, then multiply components by (-0.01, 0.01, -0.01).
Up is +Y and forward is -Z. The mesh has 48,836 clockwise triangles.
OBJ uses counterclockwise source polygons with the same transformed positions.

The reference cast is world 2857927792, with 25 consecutive two-digit IDs
beginning at `port/00`. The suite checks the current coefficients, model byte
digests and face variation. For the extraction, the
[full vertex comparison](https://github.com/btfranklin/btfaces/actions/runs/52158661741)
measured zero maximum displacement over 614,775 points.

Each of the nine [contours](../docs/controls.md#contours) has its own key
under `face/contours`. Map the first unsigned draw to [−1, 1) by dividing
by 2³¹ and subtracting 1. The generator applies contours after the weighted
base shape, before age, asymmetry and lid fitting. Setting
`contour_strength = 0` skips the contour displacement. Coefficients and
source indices remain the same at every contour strength.

The optional human [facial profile](../docs/controls.md#facial-profile)
defaults to zero. Its strength is the clamped setting multiplied by
`smoothstep(13, 18, age_years)`. The generator solves the adjusted
measurements in order, retaining all 20 independent detail coefficients.
It applies the local brow, cheek and jaw offsets before age and eyelid
fitting. Grooming uses the same strength at every detail level. A
resolved identity retains the profile across preparation and cache hits.
Skull and robot generation follow their independent streams.

The generated iris tint uses `person.child("face", "eyes", "iris")`.
The final lid fit changes nearby skin depth while keeping the globes fixed.
The same correction reaches OBJ, raw positions and the indexed mesh.
[Contact tests](../tests/eyes.gd) check the central rim separately from
the intentional overlap at the corners.

Default age is uniform over [18, 85) from `face/age/years`. Keys `cheeks`, `eyes`
and `lower` under `face/age` give independent rates from 0.75 to 1.25.
Each uses one unsigned 32-bit draw divided by 2³². The age offsets apply
after contours and before asymmetry. At 35 the age offsets vanish.
The [regional curves](../docs/architecture.md#adult-aging) share a
timing offset of −4 to +4 years from `face/age/timing`. Under `face/age`,
each of `eyes`, `midface`, `lower` and `skin` draws `onset`, `duration`
and `strength` independently with the same unit conversion. Onset
starts at 41 plus the common offset plus up to 12 years. Subtract two
years for eyes and add three for the lower face. Duration spans 25–49
years and final strength spans 0.65–1. Explicit controls override each
draw individually. Progress is strength times smoothstep from onset
to onset plus duration. A late endpoint can lie beyond 85.

For [facial volume](../docs/controls.md#facial-volume), map draws under
`face/age/volume` to [−1, 1). Each volume combines 62% from its own
field name and 38% from `retention`. The `cheek_descent` draw stands
alone. Explicit edits clamp to [−1, 1]. Apply each signed field with its
regional progress and the [local limits](../docs/architecture.md#soft-tissue).
Changing these weights leaves timing and the 35-year reference intact.

Resolve the [crease strengths](../docs/controls.md#creases) with
`0.31 + 0.69 * u` under `face/skin/creases/<field>/strength`. Clamp
explicit edits to [0, 1]. Keep paired reference paths fixed for a person
across age, expression and detail changes. Sample their resting depths
from absolute years and the corresponding regional curves. Pose can
deepen them temporarily. A zero strength mutes both contributions.
Preserve vertex positions and OBJ geometry under every crease edit.

An explicit age clamps to 6–85. Below 18 the [growth deformation](../docs/architecture.md#childhood-and-adolescence)
acts on the resolved positions. The eyes stay rigid. Crown and eye
midpoint remain in the reference frame. The coefficients, topology,
person hash and random streams stay the same. Rebuild the head to apply
a new age. The cache distinguishes resolved ages.

Under `face/asymmetry`, `strength` defaults to a uniform value in
[0.55, 0.95). A signed `tendency` contributes 55% of each direction.
Independent keys `brow`, `opening`, `cheek`, `nose`, `corner` and `jaw`
contribute the remaining 45%. The [regional limits](../docs/architecture.md#asymmetry)
apply after aging and before lid fitting. Set `asymmetry = 0` to skip
this displacement while retaining the other shape controls.

Under `face/skin`, the independent keys `tone`, `undertone`, `freckling`,
`marks`, `grain` and `lines` each use one unsigned 32-bit draw divided by
2³². Tone selects a continuous position in the pigment palette. Maturity
follows the effective age with a smooth transition from 24 to 85.
Pigmentation has no effect on weights, positions, clay geometry or OBJ output.

Brow shape and density use `face/brows`. Lash length uses `face/lashes`.
Each candidate has a stable side and index within its region. A density
change filters candidates without moving retained roots. Pigment uses
`face/hair/pigment`. Grooming affects only portraits. The neutral mesh,
original-order positions, OBJ, coefficients and identity hash stay the same.

Scalp style, pigment, hairline, thinning, curl, gray onset and span use
separate `face/hair` children. Beard style, density and length use
`face/beard`. The candidate roots are fixed in reference triangles.
An age edit changes the default gray fraction. Through 13 the default
beard style is clean. Multiply default beard density and thinning by
`smoothstep(13, 18, age_years)`. Explicit edits to each grooming field
take precedence. Scalp style and root choices stay fixed. Brows retain their own aging rate.
Changing beard style has no effect on scalp sampling, brows or anatomy.

## Head fittings

[Neutral measurements](API.md#head-fittings) come from the final full
head before dressing. A portrait reuses them across detail changes.
Mutating a snapshot cannot affect the wearer or another cached copy.
Each live marker equals the rigid shader turn and rise times the neutral
frame. A pose reset restores the frame. Blinking and jaw motion leave
the band fixed. Only the mounted portrait receives its body contacts.

The [style catalog](../docs/controls.md#hair-studio) draws each parameter
from its own child of `face/hair`. Automatic style uses the ordered
feasible options. Neutral and uniform settings restrict the selection to
sparse cuts above .75 innate thinning. With a nonzero facial profile and
profiled loss, automatic selection keeps a covered cut whenever length
allows. A sparse draw uses the independent `covered_style` channel.
Explicit cuts always win.
Each reference guide has an independent ID under `face/hair/guides`.
Loose medium, long and half-up cuts interleave a longer underlayer
with shorter outer sections around the face. Flattened cross sections
follow the scalp. Neighboring waves share a phase across the nape.
At lower detail the envelope follows the longer layer. The same guides
drive motion and cap routing. The cut and cap preview preserve the anatomy
and intrinsic hair inputs.

### Fitting a garment

[Headwear](API.md#headwear) starts from the same unconstrained guide
set every time. Each crown must clear the skull or the previous shell.
Inspect points and edge midpoints. Stop after at most four fabric
adjustments. A rigid shell has no stretch. A front cover reserves room
for nose, beard and jaw travel. An occupied contact or unapproved stack
fails before changing the visible portrait.

The first crown routes hanging lengths below the band. A rear opening
must admit the bundle with clearance. Lowering a high tie, sweeping
excess volume back or tucking lengths inside a hood requires both
garment support and caller permission. A concealed section contributes
no free locks. Covered roots retain their source bindings for removal.
A refusal keeps the previous fitted mesh, markers, controls and clock.
Sharing a cached portrait never shares its applied outfit.

[Staging a fit](API.md#prepare-fitted-hair) leaves the current appearance
in place. Only the latest active request can prepare a new arrangement.
A change of outfit invalidates any pending fit for the previous one.
Prepared and synchronous fits must produce identical guides and scalp
geometry at the same level.

## Motion

The portrait clock uses named children of `face/motion`. The keys
`first` and `interval` set the blink schedule. `glance`, `phase`, `turn`
and `breath` set the timing of eye and head movement. `corners`, `brow`
and `lips` set the optional resting pose. Each key uses its own first
unsigned draw divided by 2³². Seeking evaluates absolute elapsed time.

Each sample starts at zero. Idle fills in blinks and gaze if enabled.
The preset replaces its named channels and explicit edits take priority.
For example, `head.set_pose("neutral", {"gaze_x": 0})` holds horizontal
gaze at center during playback. `head.set_pose("neutral")` releases
that direction. Use `head.reset_pose()` to stop idle as well. A reset
bypasses the shader deformation path. Motion does not change seeded
traits, identity edits, neutral geometry or later generation.

Smile and amusement move the outside of the mouth more than the center.
Cheek lift also narrows the lid opening, easing off as a blink reaches its
fitted seam.

## Collar attachment

The [collar fit](API.md#attaching-a-portrait-to-a-body) acts on the
rendered skin after portrait motion. The reference coordinates select
the throat and nape. The lower neck follows the attachment even when
the head turns. Each portrait retains its own fit across detail changes
and pose resets. Neutral positions, exports and cached geometry stay
unchanged.

## Detail selection

A portrait measures its neutral crown-to-chin span in meters. It projects
that span parallel to camera up at the eye midpoint, with the node's
vertical scale. Hair, head turns and expressions cannot trigger a switch.
Perspective and orthographic projection use the camera's own viewport.
Each portrait keeps independent [thresholds and history](../docs/controls.md#portrait-detail).
A forced choice clears that history. The first automatic sample uses
the nominal thresholds. Subsequent samples move to finer detail at 110%
of a boundary and coarser detail below 90%. A large jump can skip levels.

The four levels share scalp bindings, cut paths, part, ties and nominal
length. Full and Medium draw fibers. Low and Distant draw solid sections
without separate fibers or strand shading. A strand in `hair_cost()`
is a rendered lock, scalp ribbon or wisp. Pins, ties and the foundation
count toward triangles only. These are mesh counts before frustum culling.
The scalp receives its own culling margin for head turns and back contact.

Cache keys include the full identity hash, resolved coefficients, resolved
traits including grooming and the selected level. Every entry includes
all available layers. Visibility, clock, pose and camera settings are
per-instance and never change a cached entry. A level change reapplies
the current pose and layer choices. The neutral geometry, plain generation
calls and OBJ stay at full resolution.

A [loading job](API.md#detail-and-loading) keeps its generator alive
until it finishes or is cancelled. Only completed jobs publish entries.
Preparing a resolved human and generating from the same snapshot, level
and cache reuse that entry until eviction. A miss at a different level
may reuse the fitted points, measurements and guide paths of another
resident level with the same complete key. It still counts as a miss
and occupies its own entry. Concurrent builds may finish out of order.
Their layers and attachments must match synchronous generation.

## Hair motion

The [sample](API.md#hair-motion) is a complete description at one time.
There is no simulation debt after a seek or a detail switch. The neutral
groom and fitted meshes stay reusable. A portrait owns its shader
parameters and transient guide data. Cloning the same cached identity
does not couple wind, age, pose or dress.

[Guide bindings](../addons/btfaces/internal/hair_motion.gd) keep the cap
exit and the first nine samples of a loose fall fixed. Up to four loose
groups and two gathered groups each contribute six spans. Each free
vertex stores the group and fraction in UV2. The end binding follows
the last control. A bend changes direction while retaining span length.
The lowest standalone detail can solve three spans and rotate the
intermediate points with each chord. Fitted contact uses the finer
solve. The shader interpolates the offsets before applying the head
turn and the final clothing clearance. Contact samples describe
representative paths. Individual fibers can still brush a seam.

## Hair aging

[HairAge](../addons/btfaces/internal/hair_age.gd) keeps the shared onset
of 22–59 years and span of 26–61. Named children of `face/hair/silver`
give each region its own retention. The beard, mustache and brow clocks
also vary onset and span. A pattern biases the local gray fraction
between fixed endpoints. The scalp maps it in millimetres on the
undeformed source. The same reference point keeps its streak or patch
when the cut, shape or camera changes. Strands transition through a
smooth interval around a persistent threshold. Brow gray and density
have separate schedules. Lash color stays tied to the base pigment.

Children of `face/hair/loss` set independent starts, spans and severity
for temples, crown and diffuse loss. One draw favors little loss.
The automatic style uses the original susceptibility before age sampling.
Automatic loss starts no earlier than 18. The neutral profile keeps
the three independent clocks. The `distribution` draw blends their
effects continuously with the human facial profile. The feminine end
favors thinning across the top and a widening part behind the hairline.
The masculine end favors temple recession and a localized opening at the
whorl. Seeds can retain coverage or cross over between patterns. A
[regional edit](API.md#hair-aging) replaces its own result after mixing.
A change of cut can move the visible part without changing its severity.
The common edge field controls the foundation at all four distances.
Tapering reduces diameter, length and the surviving fraction of the
same candidate pool. Gathered locks, braids and bindings share the
available volume factor. Fitting and motion use the new bundle size.
Geometry and wardrobe changes never write back to the requested cut.
The [clock and replay test](../tests/hair_age.gd) covers both sampling
directions, a cap at each age, removal, motion and all four levels.

## Life history

[Inputs](API.md#life-history) are artistic direction. The generator never
infers events, illness or occupation from a person's appearance. Seedpath
children under `person.child("history", region)` vary sensitivity without
changing the person's base traits, hair clocks or motion choices. Direct
and keyed samples at the same age give the same result. Skipping history
or supplying its neutral values gives the same geometry and materials.

Explicit volume and crease edits take priority in their regions. A skin
tone edit holds the base pigment while local weathering can still vary.
Recovery softens the health effect. It leaves accumulated sun and
hardship intact. The caller accounts for past protection in the input.
Changing a head covering leaves the sampled history intact. Generate
the head from the sample before requesting the new headwear fit.
