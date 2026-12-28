# Architecture and performance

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

## Adult aging

The [age masks](../addons/btfaces/internal/aging.gd) use millimeters on
the centered reference head. Cache three sparse displacement fields once.
Each uses a smooth 18–85 year progression centered at 35. Eye changes
start earlier and the jaw and throat change later. The signed offsets
reduce temple and cheek volume, lower the cheek pad, deepen its boundary,
shape the upper lid and under-eye trough, thin the lips and soften the jaw.
The masks fade before the neck join and protect the nose tip, inner mouth
and lid margins. These are artistic approximations. The ICT basis supplies
identity variation without longitudinal observations of aging.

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
The scalp combines a fitted foundation with tapered locks guided by the
part, crown and skull surface. A filtered shader shades the fibers.
Facial hair uses a close layer of stubble under longer strands. Both
builders share a [pigment palette](../addons/btfaces/internal/hair_color.gd)
and use fixed thresholds to turn individual hairs gray over time.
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
its frame, and a call head about 40. The initial 96 and 40 pixel boundaries
lost cheek curvature in the directory and split the call gallery between
two levels. The [final thresholds](controls.md#portrait-detail) keep both
sizes one level finer. A 10% margin on either side prevents oscillation.

The generator takes nested subsets of the same hair samples and fits
their roots to the displayed surface. A projected point on a reference
triangle supplies the weights for its deformed position. Fewer, wider
strands and fitted scalp and beard surfaces retain coverage. At Low the
individual lashes disappear. At Distant only the scalp foundation remains
for head hair. Shaders reduce fine highlights and skin detail. Switching
levels rebinds the current pose and layer visibility to the new surfaces.

## Loading and reuse

The [cache](../addons/btfaces/portrait_cache.gd) holds meshes in order of
last use. Its key combines the person hash, resolved weights, traits and
level. Each entry contains all available layers. Each live portrait owns
its material overrides, pose, visibility and selection history. Separate
portraits can follow separate cameras and share the same cache. Evicting
an entry releases the cache's reference. Live portraits retain the levels
they have used, so budget for those meshes separately.

[Preparation](../addons/btfaces/bt_faces.gd) snapshots the edits. A worker
can evaluate vertices into a private buffer using the initialized model.
The main thread builds the mesh, brows and lashes, scalp and beard in
separate steps, then publishes the result. Cancellation joins the worker
and drops the result. In a Godot 4.8 Linux loading trial with four Low
portraits the worker reduced the longest main-thread step from 73 ms
to 39 ms. A Medium cache hit took about 2.5 ms against 214 ms for a miss.
These measurements vary with the machine. Prepare levels and draw them
during loading to cover mesh creation and shader compilation before use.
See the [cast example](../addons/btfaces/README.md#detail-and-loading).
