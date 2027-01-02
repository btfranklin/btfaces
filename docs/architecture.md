# Architecture and performance

## Generation paths

Pass the same Seedpath person to any of the [three head types](../spec/API.md#head-types).
Each head faces −Z with +Y up in metres. The origin sits at the eye midpoint
or optical mount. Save explicit edits and the selected type alongside the
person. A generated robot layout can also be fixed explicitly.

| Output | Construction | What moves |
| --- | --- | --- |
| Neutral human | `generate_vertices` or `generate_mesh` evaluates the fitted full-resolution shape. | The result holds geometry for the caller. |
| Human portrait | `generate_portrait` adds grooming, shading and selectable detail. | Pose channels deform the visible face and attachments. |
| Skull | `generate_head` with `HeadType.SKULL` shapes the cranium, jaw and individual teeth. | The lower teeth travel with the hinged, sliding mandible. |
| Robot | `generate_robot` fits housings, bearings and optics around a generated or specified layout. | Named rigid parts move about their mounting points. |

Skulls and robots use [separate model sources](model.md#articulated-heads).
A skull uses a compiled bone surface. A robot builds its geometry from
procedural parts. Neither needs the human model to generate its shape.
Both use one detail level. The [articulation controller](../spec/API.md#head-motion)
can play a demonstration, seek to a time or accept direct input.
For a specific layout, compare its [mechanical response](../spec/BEHAVIOR.md#articulated-heads)
with the [rendered motion](comparisons.md#head-motion).

## Using BTHumanoids

[BTFaces](../README.md) depends on Seedpath. [BTHumanoids](https://github.com/btfranklin/bthumanoids)
uses both at runtime. A [resolved identity](../spec/API.md#resolved-identities)
lets a portrait and a dressed actor share the same decisions. In a Godot
4.8 project with all three add-ons, attach this script to a Node3D.

```gdscript
extends Node3D

func _ready() -> void:
    var person := Seedpath.create(2857927792).child("person", "port/03")
    var identity := BTFaces.new().resolve(person, null, BTFaces.HeadType.ROBOT)
    var body := BTHumanoids.new().from_identity(identity)
    add_child(body)
    body.walk()
    body.get_head().play()
```

BTHumanoids places the head and owns it until `detach_head()` returns it.
The game starts head playback independently. To synchronize with a route,
sample the head at the route time. A robot shares `robot/enamel`,
`robot/metal` and `robot/signal` with its body. The optical layout and
body frame use separate choices. A skull uses its own `skull` stream.

For a human, set the age and history once in the portrait controls.
The full actor inherits age, history and skin color from the identity.
BTHumanoids updates the [portrait collar](../spec/API.md#attaching-a-portrait-to-a-body)
as the person moves. The portrait can change detail independently of
the body. See the [BTHumanoids head guide](https://github.com/btfranklin/bthumanoids/blob/main/addons/bthumanoids/README.md#generated-heads)
for sizing, custom mounts and detachment.

## Human portrait pipeline

The [neutral shape](../spec/BEHAVIOR.md#human-heads) is the common input
to plain geometry, OBJ and portraits. For a difference in silhouette,
compare the bare heads first. For a difference visible only in motion,
inspect the posed layers and the selected detail level.

| Stage | What determines the result | How to inspect it |
| --- | --- | --- |
| Individuality | [Anatomical measurements](controls.md) and residual displacement fields | [Closest pairs](comparisons.md#reading-the-measurements) |
| Contours | [Local shape controls](#contours) applied to the weighted base | [Signed displacement](comparisons.md#contour-comparison) |
| Age | [Growth](#childhood-and-adolescence) and [regional aging rates](#adult-aging) | [Age progression](comparisons.md#adult-ages) |
| Asymmetry | [Side differences](#asymmetry) bounded by local anatomy | [Mirror views](comparisons.md#asymmetry) |
| Eyes | [Lid contact](#lid-contact) fitted to the final neutral geometry | [Eye crops](comparisons.md#eyes-and-rendering-cost) |
| Skin | [Pigment and surface detail](#skin) in the material | [Light and tone sweeps](comparisons.md#skin-and-final-gallery) |
| Brows and lashes | [Attached roots](#portrait-attachments) on the fitted surface | [Isolated layers](comparisons.md#portrait-grooming) |
| Scalp and beard | [Style, density and gray](#scalp-and-facial-hair) | [Crown and side views](comparisons.md#portrait-grooming) |
| Expression | [Clock, presets and channel edits](#portrait-motion) | [Timed poses](comparisons.md#expressions-and-motion) |
| Detail and loading | [Projected height](#choosing-portrait-detail) and [cached meshes](#loading-and-reuse) | [Zoom and timing probes](comparisons.md#automatic-detail-and-loading) |

### Human geometry

The [public generator](../addons/btfaces/bt_faces.gd) takes a Seedpath node and
optional human edits. The [articulated head generators](../spec/BEHAVIOR.md#articulated-heads)
build their own geometry. The first human request loads the human model.
The human generator samples coefficients, applies the landmark response table
and evaluates a weighted sum of displacement fields. The
[decoder](../addons/btfaces/internal/model.gd) verifies the source bytes
and expands the compact fields once. The [model guide](model.md) explains
their construction.

The [surface builder](../addons/btfaces/internal/surfaces.gd) prepares a
local index map for each of five surfaces. The face and rear skull share a
skin surface so normals are smooth at their join. Every polygon becomes a
triangle fan with reversed winding for Godot. The builder sums face normals
weighted by area and normalizes the result. Reference-space skin coordinates and
eye coordinates follow the deformed geometry.

The [comparison tool](comparisons.md) evaluates both the 25 reference
identities and a separate 100-person sample after removing scale and pose.

The [workshop](../examples/face_workshop/main.tscn) lives outside the add-on.
It creates a wireframe inspection mesh on demand and builds the gallery one
head per frame. The shaded preview uses the materials shipped to consumers.

![Workshop wireframe inspection](images/wire.jpg)

## Budgeting generation

The packaged model takes about 1.8 MB on disk. In a historical
[Godot 4.7 headless run](https://github.com/btfranklin/btfaces/actions/runs/52159394417)
on Linux x64, the first mesh including initialization took 157 ms. The
median of 25 warm builds was 29 ms. The Godot static allocator grew by
15,206,840 bytes with the first mesh alive. This excludes GPU memory and
does not predict frame time on another device. Run the benchmark separately
from correctness tests after setup and import.

```sh
godot --headless --script tools/benchmark.gd
```

Generate people during loading or between scenes. Cache the ArrayMesh by
identity and edits and assign it to as many MeshInstance3D nodes as needed.
Use per-node overrides for material differences. Release unused cached
meshes by dropping references. Store the seed and controls for a compact
save. For numerical work use raw positions to skip normals and materials.

## Contours

The [contour builder](../addons/btfaces/internal/contours.gd) uses the
eye-centered reference skin to bind nine sparse lists of vertex indices
and offsets. These fields use the original topology and require no
additional model bytes. The two sides share a broad shape. The later
asymmetry and age passes can still move the sides differently.

Each field uses the corresponding base measurement or coefficient to
reduce its effect near an extreme. The reduction starts at 1.25 in the
same direction and reaches 45% at 2.1. Around the thin folds of the ear
and nose tip, the builder also checks the changing area of each triangle
against its current normal. It scales each field back as needed to keep
at least a fifth of that projected area. A cheek can gain volume below
the cheekbone without simulating age-related descent. Attachments are
evaluated on the finished skin after lid fitting.

## Lid contact

The [lid fitter](../addons/btfaces/internal/lids.gd) projects a 46-point
rim on each side onto the actual sclera and iris triangles. One shared
triangle mesh in millimeters avoids losing hits on tiny triangles. The
centers follow the rigid eye assemblies. Each reference skin vertex within
6 mm of a rim binds to its nearest segment. Its two endpoint corrections
blend along the edge and fall off toward the surrounding skin.

Only depth changes. At the center, the outer edge sits 1.05 mm ahead of
the upper globe surface and 0.65 mm ahead of the lower surface. Limit
movement to 2.5 mm out or 3.5 mm in. Fade the fit toward the corners
where the rim turns beyond the projected globe. The inner edge continues
behind the surface. UV2 carries the wet edge and tear duct masks. The
eye shader filters fine iris detail as it shrinks and uses scene lights
for highlights.

## Childhood and adolescence

Keep the same person and set `age_years` in both libraries. BTFaces
changes the facial proportions in the eye-centered frame. BTHumanoids
places that frame and sizes it for the skeleton. Apply the head size
multiplier only once when attaching the portrait.

The [growth pass](../addons/btfaces/internal/aging.gd) reshapes the
resolved positions in millimeters. One smooth weight tapers from 6 to
18, another from 13 to 18. The cheek, jaw, chin and nasal bridge contours use 30% of their adult
strength through 13 and reach their full effect by 18. Growth and these
contours shorten the lower face, ease the jaw
and brow, round the cheeks and reduce nasal projection. The mouth and
teeth follow the same spatial field. It fades at the neck and leaves
the rigid eyes to the existing lid fit. The same positions supply the
portrait, detail meshes, static head and OBJ. These are artistic
proportions and do not predict an individual's growth.

## Adult aging

The [age masks](../addons/btfaces/internal/aging.gd) use millimeters on
the centered reference head. Three regional displacement fields each use
a smooth 18–85 year progression centered at 35. Eye changes
start earlier and the jaw and throat change later. The signed offsets
reduce temple and cheek volume, lower the cheek pad, deepen its boundary,
shape the upper lid and under-eye trough, thin the lips and soften the jaw.
Three additional fields lower the outer brow, deepen the hollow below
the cheekbone and carry volume toward the jaw. They share the original
sparse index. The generator binds all six fields once per reference mesh.

Each [regional curve](controls.md#regional-aging) uses its own onset,
duration and strength. The eye, midface and lower face values scale the
additional displacements and their matching fold shadows. A fourth
curve controls pigmentation spots and extra crease relief. The material
uses the same vector as the mesh. Skin strength alone leaves neutral
vertices unchanged. The early adult response remains active when the
extra effects are set to zero.

The masks fade before the neck join
and protect the nose tip, inner mouth and lid margins.
These are artistic approximations. The ICT basis supplies
identity variation without longitudinal observations of aging.

### Soft tissue

Eight additional [signed fields](controls.md#facial-volume) bind to the
same neutral surface. The cheek direction turns from forward to lateral
toward the ear. Descent moves the surface down, subtracts projection near
the cheekbone and adds it below. The original cheek, jaw and chin
coefficients reduce extra motion in the same direction by up to 35%.

The fields taper near the eyelid lining, nose, lips and collar. The upper
gum rim narrows above the molars as the cheek recedes. This uses 35% of
a smooth 35–75 year ramp and 65% of midface progress. Inward changes
share a limit where the two pads and upward lift overlap. The sum of
their inward weights, counting lift at 60%, cannot exceed 1.6 after
timing. Outward contributions keep their own weights. This leaves room
for the mouth corners to pull inward during a frown.

## Asymmetry

The [masks](../addons/btfaces/internal/asymmetry.gd) follow the same
reference as aging. The midline goes through the neutral nasal tip.
The compiler supplies [fixed pairs](../addons/btfaces/internal/probes.gd).
Measure existing differences after aging. Reduce each added movement
by up to 75% near the listed input threshold. Extreme edits to opening
or mouth size leave less room. Older lower faces get a further reduction
of up to 25%. Refit the lids after the combined displacement.

| Region | Motion per side in mm | Input threshold in mm | Tested bound on added difference in mm |
| --- | ---: | ---: | ---: |
| Brow height | 0.95 | 1.5 | 1.95 |
| Opening per lid | 0.24 | 1.0 | 1.00 |
| Cheek projection | 1.25 | 1.8 | 2.51 |
| Nose tip | 1.10 | 1.6 | 1.11 |
| Lip corner height | 0.52 | 1.2 | 1.10 |
| Jaw center | 1.35 | 2.1 | 1.36 |

Read height, opening and forward projection as positive-X minus negative-X
in model coordinates. The nose and jaw use the lateral position of the
pair midpoint. Opposed offsets pass smoothly through zero on the midline.
Lateral offsets bend the contour without increasing the average width.
The [contact and fold tests](../tests/eyes.gd) cover both directions,
average bias and the combined limits at three ages.

## Skin

The [surface builder](../addons/btfaces/internal/surfaces.gd) stores one
reference position per skin vertex in CUSTOM0. Face and scalp use the
same coordinates. This adds 12 bytes per skin vertex to the mesh. The
[skin shader](../addons/btfaces/materials/skin.gdshader) samples those
coordinates in millimeters. The palette interpolates five sRGB colors.
Separate fields vary undertone, capillary color, lip tint, freckling and
sparse marks. Broad color follows the whole surface. The projected mark
field fades before reaching the sides of the face.

Derivatives estimate the reference distance covered by a pixel. Fine
pores fade by 0.35 mm, freckles by 0.8 mm and finer mottling and creases
by 2.5 mm. Height derivatives perturb normals. Local roughness keeps
highlights stronger on lips, nose and the wet eyelid edge. A small warm
backlight contribution follows the incident light around the cheek, ear
and nose. This approximates scattering without a screen-space pass.

Late-life shading follows the same curve as the fourth field. Broad
shadows along the cheek folds, eye sockets and chin remain visible at
detail levels 0–2. Pigment patches use the existing skin seeds at levels
0 and 1. Only the closest view adds fine crease relief.

### Expression lines

The [crease binding](../addons/btfaces/internal/creases.gd) samples one
shared shape per field from `face/skin/creases`, then blends in 38% from
each named side. The two paths have related positions, curvature, reach
and spacing. Each side also draws its own fork, phase, delay and depth.
The [path functions](../addons/btfaces/internal/creases.gdshaderinc)
evaluate tapered channels on the reference skin. Their coordinates
interpolate with the moving triangle, so a line follows local anatomy
through a turn, a blink or a change of cheek fullness.

A small early contribution starts between ages 24 and 41 and reaches
its plateau at 71. The deeper component follows the regional clock
with a side-specific delay. Its endpoint stays fixed. Expression gain
rises gradually from 9 to 32. The shader samples live pose channels
only during motion and keeps the resting history on the material.

Fine channels broaden and fade as the pixel footprint grows. The two
mouth folds share their paths with their wider shadows. This keeps
the fine and distant shading aligned. Lip pigment, eyelid moisture and
anatomical masks protect the moving margins. Geometry-only calls skip
binding. Each cached portrait animates its own material.

### Nostril shading

The skin shader estimates depth behind each nostril rim from the reference
vertices. It dims the reflected light and suppresses highlights and
backlighting inside the cavity at every age and detail level.

All heads share one shader program. Each has independent parameters and
requires no generated texture.

## Portrait attachments

The [portrait](../addons/btfaces/portrait.gd) uses the ordinary head mesh.
The [grooming builder](../addons/btfaces/internal/groom.gd) projects brow
guides onto reference triangles and applies their barycentric weights to
the same triangles after deformation. Lash roots interpolate the fitted
rim. Each layer batches tapered strips with vertex colors into one surface.
The first portrait initializes the shared reference index. The plain head
skips that work. The [benchmarks](comparisons.md#eyes-and-rendering-cost)
include the cost of drawing visible attachments.

## Scalp and facial hair

The [scalp](../addons/btfaces/internal/scalp.gd) and
[beard](../addons/btfaces/internal/beard.gd) sample root triangles by
reference area. The deformed positions supply each lock's starting point.
[Style rules](../addons/btfaces/internal/hairstyles.gd) filter cuts by
available length. [Guides](../addons/btfaces/internal/hair_guides.gd)
bind rays to reference triangles in millimeters and interpolate the same
three deformed vertices in meters. The scalp, tie, coil and braid paths
share a neutral head frame. Gathered styles reserve the longest approach
to the tie. The remaining arc length includes every winding. A braid
uses three phase offsets with alternating depth at each crossing.
The [lock builder](../addons/btfaces/internal/locks.gd) transports a
cross section along each path and submits it with the scalp in one surface.
Loose cuts use flattened sections. The longer underlayer carries the
silhouette at a distance. Shorter sections frame the cheeks. When a
body supplies a chest frame, the loose sections bend over the shoulder
according to how far their tips reach. Short cuts respond to wind and
contact without being pushed back over the collar.
The scalp combines a fitted foundation with tapered locks guided by the
part, crown and skull surface. A filtered shader shades the fibers.
Facial hair uses a close layer of stubble under longer strands. Both
builders share a [pigment palette](../addons/btfaces/internal/hair_color.gd)
and use [regional hair clocks](../spec/BEHAVIOR.md#hair-aging) with
fixed follicle thresholds to turn individual hairs gray over time.
The shared region tables initialize on demand.

## Portrait motion

The [schedule](../addons/btfaces/internal/schedule.gd) computes the
time since the last blink directly from elapsed seconds. Each glance
eases into a new direction, then holds it. Separate oscillations drive
the breath and turn. The [motion binding](../addons/btfaces/internal/motion.gd)
updates existing materials on the portrait and its attachments. It
applies a local turn around the neck without changing the transform
that the caller uses to position the head.

The [shared vertex functions](../addons/btfaces/internal/pose.gdshaderinc)
work in millimeters. The irises and sclera rotate around the generated
eye centers. Lid and lash movement follows each eye separately. Brow,
cheek and lip offsets use reference coordinates so that the same muscle
region follows differently shaped faces. A hinge lowers the jaw, mouth
interior and lower teeth. Lip pressure limits opening. The skin shader
adjusts normals from nearby displacements. Idle and manual poses share
these functions. Neither path constructs a new mesh per frame.

A positive smile spreads the lips horizontally and lifts the center a
little. The rise becomes steeper near the corners. This leaves a shallow
curve under the incisors. Cheek lift raises the lower lids, with the
effect fading as each eye closes so that both edges meet at the seam.

## Choosing portrait detail

The [compiler](model.md#rebuild-the-detail-maps) reduces each material
surface separately. Its 113,524-byte resource holds three sets of vertex
and triangle indices. The generator computes the identity once for a
requested build, gathers the selected points with their original reference
coordinates, eye UVs, lid bindings and masks, then recomputes normals from
the new triangles. It can build Distant without creating any finer mesh.
The plain mesh, vertex array and OBJ paths still use the full topology.

The portrait projects its neutral crown and chin through the supplied
camera. Hair, animated features and the viewer's current expression do
not change those anchors. A directory head occupies about 80 pixels of
its frame, and a call head about 40. The [default thresholds](controls.md#portrait-detail)
put those heads at Medium and Low respectively. A 10% margin on either
side of each boundary prevents oscillation.

Full and Medium sample the same reference scalp. Medium projects a
subset of roots onto the displayed head and groups curls into wider
ribbons. Full spends extra samples on the bend over the forehead, adds
wisps and varies the normal across fibers using the direction of constant
U. All scalp components share one opaque surface.

At Low and Distant the [hair mass builder](../addons/btfaces/internal/hair_mass.gd)
samples the same solved guides. It joins the two sides of a loose fall,
takes directional extremes of the crest for the crown and measures
sections around the center of each tail, roll or braid. The material
uses interpolated color and normals at these distances. Individual
lashes disappear at Low. Switching levels rebinds pose and layer
visibility to the new surfaces.

## Loading and reuse

The [cache](../addons/btfaces/portrait_cache.gd) holds meshes in order of
last use. Its key combines the person hash, resolved weights, traits and
level. Each entry contains all available layers. Each live portrait owns
its material overrides, pose, visibility and selection history. Separate
portraits can follow separate cameras and share the same cache. Evicting
an entry releases the cache's reference. Live portraits retain the levels
they have used, so budget for those meshes separately.

A resolved human identity remembers its weights and key on first use.
When a second level needs the same head, any resident level can supply
its fitted points, measurements and hair guides. Each level still builds
its own topology, eyelid bindings and groom surfaces. The cache charges
one entry per level. It holds no extra list of evicted people.

[Preparation](../addons/btfaces/bt_faces.gd) initializes shared model and
projection tables on the caller. The optional worker computes the weighted
shape, fits the face, measures the head and builds the mesh arrays for the
skin, eyes, mouth and grooming. Jobs share read-only topology. The first
beard builds its own reference tables under a lock. Each job owns its
output buffers. Cancellation signals the worker between stages and within
dense follicle loops, then waits for it to stop.

The main thread creates materials and uploads complete surfaces. After
about one millisecond of uploads a background job yields between layers.
A large layer can take longer. A cache entry becomes visible only after
all layers are ready. Each level keeps the eye centers from its vertex
arrays so the first expression needs no readback. Later samples send
only changed pose channels to the materials that use them.

Prepare levels and draw them once during loading to cover initialization
and shader compilation. Use the [loading probes](comparisons.md#automatic-detail-and-loading)
to measure the first build, later views and animation on your target hardware.

## Fitted hair

[Headwear](../addons/btfaces/internal/headwear.gd) validates the prop
stack against the neutral sections. [Hair routing](../addons/btfaces/internal/hair_route.gd)
works on copies of exposed locks. The scalp builder clips the covered
foundation before drawing those lengths. The rear panel retains hair
inside the arch. Grouped styles preserve their part and plait IDs.

The portrait owns the applied answer and its meshes by detail level.
The shared entry keeps its original points, scalp builder and groom.
Removal drops only the local meshes. A detail change reuses the decision
and the renderer evaluates the current expression on the new surfaces.
The pose loop follows live markers without rebuilding the outfit.

## Sampling life history

The [sampler](../addons/btfaces/internal/history.gd) resolves sparse age
keys into independent dictionaries. Its bounded response enters the
existing soft tissue fields before childhood scaling. Cheek withdrawal
decreases as the age field deepens. Crease selection and material inputs
are resolved on the same portrait. The cache key includes the response.
The base pigment continues to the collar. Local weathering and changes
around the eyes fade above it. Use [one sample](../spec/API.md#life-history)
for head and body and pass the resolved skin color to the body.
