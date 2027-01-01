# Individual aging, procedural hair and fitted headwear

**Implementation plan for BTFaces and BTBodies.** Tranches 1–8
cover [regional aging](controls.md#regional-aging), [facial volume](controls.md#facial-volume),
[creases](controls.md#creases), [head fittings](../spec/API.md#head-fittings),
[hairstyles](controls.md#hair-studio), [hair detail](controls.md#portrait-detail),
[headwear](../spec/API.md#headwear) and [wind](controls.md#wind-preview).
[Hair aging](controls.md#hair-aging) adds the regional clocks.
Continue with [environment and life history](#9-environment-and-life-history). The [BTFaces contract](../spec/BEHAVIOR.md) and the
[BTBodies contract](https://github.com/btfranklin/btbodies/blob/main/spec/BEHAVIOR.md)
describe what ships today. Names and numerical targets introduced here are
design choices to validate during implementation.

A player should recognize the same captain at 25, 55 and 85, even after
a change of hairstyle. Two captains of the same age should show different
histories. A person should be able to tie back long hair, put on a hat,
walk into the wind, remove the hat and recover the original hairstyle.
These interactions must hold up from behind, in profile and in a small
portrait as well as in a close frontal view.

## Goal prompt

> Implement all nine tranches of BTFaces `docs/aging-hair-headwear.md` in
> order, including the BTBodies work. Own the runtime, both workshops,
> presets, review tooling, tests, documentation and visual iteration.
> Capture the starting revisions before changing either generator. For
> each tranche, follow the shared review procedure and the tranche's
> specific comparisons. Render and inspect all 25 people against the last
> accepted stage. Correct defects, repeat the affected checks and render
> the final candidate. Commit and push each tested tranche directly to
> main in the affected repositories, verify the remote commits and CI,
> and share the comparison, measurements and remaining limitations before
> moving on. Keep BTBodies' workshop dependency current. Finish with a
> baseline-to-final review, all nine comparison bundles and reproducible
> commands. Do not publish a release or modify Titans.

| Order | Work | Decisive question |
| --- | --- | --- |
| 1 | [Individual aging trajectories](#1-individual-aging-trajectories) | When and how quickly does each region change? |
| 2 | [Facial volume](#2-facial-volume) | Where does the face retain, lose or redistribute fullness? |
| 3 | [Wrinkle formation](#3-wrinkle-formation) | Can we recognize a person's crease pattern across decades? |
| 4 | [Head fitting and hairstyles](#4-head-fitting-and-hairstyles) | Can an accessory follow the head and a haircut change its silhouette? |
| 5 | [Hair rendering and distance](#5-hair-rendering-and-distance) | Do close detail and crowd cost both hold up? |
| 6 | [Headwear and hair](#6-headwear-and-hair) | Can hair and garments share space and recover after removal? |
| 7 | [Motion and wind](#7-motion-and-wind) | Do hair, headwear and clothing move as one dressed person? |
| 8 | [Hair aging](#8-hair-aging) | Does a hairstyle age with its wearer? |
| 9 | [Environment and life history](#9-environment-and-life-history) | Can the same person show two different histories? |

## Shared design

### Owners and dependencies

- **BTFaces** owns human anatomy, aging, complexion, grooming, head landmarks,
  fitting measurements, head collision shapes and the response of hair to
  constraints and movement. Its standalone workshop can fit sample props
  and preview wind with no body installed.
- **BTBodies** owns garments, equipment, closures, cloth, wear order, body
  contacts and movement. Its workshop passes the same person and resolved
  age to both generators. It can dress third-party heads through the
  [fitting interface](#head-fitting-interface). Its runtime ZIP continues
  to require only Seedpath.
- **The caller** chooses style, outfit, activity, wind and history. A game
  may supply time spent in the sun. Neither library needs to know about
  occupations, settlements, factions or game time.
- Keep runtime code in GDScript and Godot shaders. Use the existing
  [model sources and notices](model.md) and original procedural geometry.
  Keep capture and measurement tools outside the add-ons. Preserve the
  existing human, skull and robot entry points. Hair and aging in this
  plan concern humans. Other heads can advertise the fittings they support.

### Identity, choices and state

1. Resolve the same Seedpath person in both libraries. Keep the current
   age draw at `face/age/years`, fractional age range 6–85, childhood
   growth and 35-year neutral adult anatomy. An edited age goes to both
   generators exactly once. Never use the current age as a new identity.
2. Derive persistent tendencies from named children of the person. Each
   region, guide, cluster and candidate strand has its own stable key.
   A draw for a new feature must leave all unrelated choices reproducible.
   Evaluate age from absolute years. An identical query at 70 must agree
   after advancing from 25, rewinding from 85 or loading directly.
3. Resolve innate traits, then age and history, then explicit feature
   overrides. Preserve explicit zero, bare scalp and clean shave. Keep
   hairstyle, accessories and temporary accommodation separate from innate
   traits. Temporary fit can rearrange visible hair without editing a saved
   style. Validate finite inputs, ranges, names and combinations before
   replacing a character. Report the failing field and reason.
4. Keep anatomy in the normal mesh, vertex and OBJ paths. Apply age after
   contours and before asymmetry and lid fitting. Preserve source order,
   topology, eye centers, lip contact, neck boundary and model attribution.
   Pigment, hair, headwear and motion do not change neutral vertices.
   Geometry-only callers do not construct a groom, markers or simulation.
5. Extend the current controls, workshop examples and BTBodies character
   presets as fields arrive. Save identity, choices, explicit edits, locks,
   layers in order, condition inputs and preview time. Rebuild derived
   geometry and fit on load. Preserve the meaning of existing named styles
   and the simple hat selection. Give each workshop a return-to-seed action.
6. Cache immutable neutral results by identity and effective inputs,
   including detail and any geometry-changing fit. Reuse them across
   actors. Keep materials that change, clocks, visibility, equipment and
   motion state per instance. Test two simultaneous copies with different
   outfits, poses and camera distances. Bound caches and release resources
   on eviction, replacement, detachment and teardown.

## Review after every tranche

Use the [comparison guide](comparisons.md#compare-two-revisions) and the
[BTBodies development guide](https://github.com/btfranklin/btbodies/blob/main/docs/development.md)
as starting points. The existing age capture uses **20, 35, 55 and 75**.
Extend the review tools in tranche 1 for the matrix below. Add the other
diagnostics alongside the features that need them. Record the actual
commands in the guides as they become available.

### Matched renders

- Freeze the original baseline and the last accepted commit in **both**
  repositories. Before tranche 1 they coincide. Compare the previous
  accepted pair against the candidate pair using identical review drivers,
  renderer, light, background, camera, pose, action phase and explicit
  controls. Record both commit IDs and any working tree differences.
  When a feature is new, pair it with the nearest supported prior state,
  label that state and also show the feature disabled on the candidate.
- Use world `2857927792` with `port/00` through `port/24`, in order.
  Render every person at **25, 40, 55, 70 and 85** after each tranche.
  This gives 125 matched pairs per view. Use the seeded appearance and
  fixed neutral expression for the common comparison. Include the
  tranche-specific views below. Keep challenging identities in the set.
- Capture actual Godot output at **800 × 870**, **160 × 174** and
  **80 × 87** with the intended camera and automatic detail. Render the
  smaller views natively. Keep the eye line and scale consistent. Add a
  wider matched view for tall styles, long hair or headwear that extends
  beyond the portrait crop. Show the whole outline and the ordinary crop.
- Run a second numerical set with `check/000` through `check/099`.
  Include ages 6, 13, 15.5, 17, 18 and 35 as growth and transition
  checks. Inspect the youngest and oldest fits and the most extreme
  measurements. Keep the [eye, fold and closure checks](../tests/eyes.gd)
  and measure identity separation using the [existing masks](comparisons.md#reading-the-measurements).
  Investigate outliers by looking at the corresponding people.
- For timelapses, keep **current age onscreen on every frame**. Include
  the earlier lifetime subjects `port/09`, `port/00`, `port/03`,
  `port/28` and `port/60` as a separate continuity check. Use annual
  steps from 6 through 85 with a longer hold through adolescence and at
  the endpoints. Keep names or IDs, comparison side and active changes
  legible. Use a common floor and physical scale for clothed body views.
  For motion clips, label action, equipment and wind and synchronize time.

### Completion and handoff

1. Each tranche delivers working controls and workshop examples, positive
   behavior tests, a review driver or extension, and current docs. Record
   measurements on the same machine with warm-up, sample count, renderer
   and hardware. Compare cold build, warm reuse, frame cost and memory
   when relevant. Quote measured differences and explain regressions.
2. Run `python3 tools/setup.py` in fresh checkouts as needed. Run
   `python3 tools/check.py` from each affected repository. Both include
   `perfect-doc --no-banner check . --offline`, which is sufficient for
   documentation alone. Check the installed ZIP and exported game.
   Inspect graphical runs for shader errors, leaks and invalid resources.
3. For combined work, test the candidate pair in an isolated BTBodies
   checkout first. Use the candidate BTFaces add-on there and verify its
   contents. Preserve existing developer installations. Once accepted,
   push BTFaces first. Update BTBodies' `tools/setup.py` source revision
   and extracted add-on digest plus its development links. Verify a fresh
   download, rerun BTBodies checks and push BTBodies. Verify both remote
   heads and CI. A failed second step leaves the tranche open. Record
   the published BTFaces commit and last accepted pair. On resumption,
   finish and verify the BTBodies update against that exact commit before
   advancing the comparison baseline. If either remote changed meanwhile,
   inspect the changes and repeat affected checks with the actual pair.
4. Inspect each sheet at native size and watch each required clip. Fix
   clipping, disappearing parts, inconsistent identities, implausible
   motion and distracting detail switches. Repeat affected captures and
   checks on the final code. Do not accept a stage on metrics alone.
5. Keep an offline review bundle outside both source trees for each
   tranche. Include a side-by-side index, individual images, labeled
   sheets, playable clips, measurements, manifest, reproduction commands
   and short findings with any limitations. Link the results and commits
   in the Goal report. Use fresh temporary directories for intermediates.
6. Update each affected API, behavior contract, add-on guide, workshop
   guide, index and future work list as behavior ships. Record the last
   accepted pair and the next tranche in the report so a resumed run can
   pick up there. At completion mark this plan historical and compare the
   original baseline, all nine stages and the final integrated result.

## 1. Individual aging trajectories

**BTFaces leads.** Establish the age controls and capture matrix
before changing the shape of individual regions.

The existing three adult rates vary by person. The additional displacement
and shading after 40 share one curve. Give each person a modest common
tendency and independent timing for the eyes, midface, lower face and
skin. Retain the existing `face/age` streams for cheeks, eyes and lower
face. Add named children for onset, duration and final strength. Keep
timing separate from severity so an early start can still be subtle.

Use smooth bounded curves evaluated at fractional years. A useful first
experiment is a smoothstep between a seeded onset and a later endpoint,
multiplied by regional strength. Allow endpoints beyond 85. Preserve
the existing young adult response and fade the added senior effects in
after the neutral reference. Carry the resulting regional values into
both displacement and shading so a shadow follows its fold. Expose the
resolved curves and optional overrides in the workshop beside an age
scrubber. Show the same person in two panes at independently chosen ages.

**Accept when** forward, reverse and shuffled age queries agree, each
regional progress value is bounded and monotone, and onset and plateau
vary across the cast. Check fractional samples around thresholds, the
35-year reference and the 84–85 interval. Compare early and late onset
at equal final strength, and different strengths at equal onset. Test
that a regional edit leaves other resolved curves intact.

**Render** the common matrix, annual timelapse, and early, median and
late examples with progress plots. Include fixed dark hair and bare
scalp views to distinguish changes in the face from graying.

## 2. Facial volume

**BTFaces leads.** Use the first tranche's timing to drive
independently weighted changes in temples, under-eye fullness, cheek
pads, lower cheeks, jowls, chin and throat.

Bind smooth sparse fields once to the neutral reference. Separate volume
retention, loss and downward redistribution. A descending cheek pad can
leave a hollow above and fullness below. A full cheek can remain full
into old age. Blend these directions with the person's original shape,
limit extreme combinations near the mouth and orbit, and taper before
the collar. Distinguish age from an optional weight change in tranche 9.
Expose the regional weights and a clay preview in the workshop.

**Accept when** matched people can retain fullness, become more angular
or develop a heavier lower face at the same chronological age. Report
signed landmark movement in millimeters and cross-sections through the
cheek and jaw. Scan the skin for reversed triangles, check blinks and
lip closure at expression extremes, and verify collar contact in a lift.
Keep the existing eye, nose tip and neck protections.

**Render** front, three-quarter and profile clay pairs for all 25 at
the five ages. Show shaded and clay views together for the most distinct
patterns. Include one identity with the same timing and three contrasting
volume settings, plus a clothed BTBodies turn and lift at 25 and 85.

## 3. Wrinkle formation

**BTFaces leads.** Bind persistent crease paths in the reference
skin coordinates. Seed position, length, curvature, branching, spacing,
depth and onset by region and side. Correlate the sides enough to read
as one face. Let local anatomy bend the paths around the eye sockets,
cheeks and mouth.

Cover horizontal forehead lines, vertical brow furrows, crow's feet,
under-eye lines, nose-to-mouth folds, lines below the mouth corners and
fine vertical lip lines. Keep the same paths as a person ages. Increase
their relief and visibility gradually. Let a smile, squint or brow raise
temporarily deepen the matching lines without changing the neutral
history. Use restrained pigmentation and surface relief, with broader
shading surviving after subpixel lines fade.

**Accept when** creases stay attached through turns, expressions and
age scrubbing. Check all skin tones under frontal, side and low light.
Reject regular stripes, painted outlines, mirrored copies, flicker and
doubled shadows over the volume fields. Check that nostril interiors
stay shaded and the eyes and lip margins remain clear.

**Render** neutral and expressive close-ups for all 25, with raking
light, a shared expression sequence and native small portraits. Include
a same-age comparison of forehead, eye and mouth dominant patterns and
a close timelapse of the same creases growing deeper.

## 4. Head fitting and hairstyles

**Start with the fitting interface in BTFaces.** Demonstrate it with
simple props in the standalone workshop and the current BTBodies hat
before building taller or longer styles. Then implement the hair model,
construction rules and hair studio in this same tranche.

### Head fitting interface

BTFaces owns the placement and measurements on generated heads. BTBodies
already consumes an optional `HatAnchor`. Preserve that convention and
its [custom head support](https://github.com/btfranklin/btbodies/blob/main/addons/btbodies/README.md#head-attachments).
Keep the eye reference `HeadAnchor` and the existing
[collar fit](../spec/API.md#attaching-a-portrait-to-a-body) separate
from the accessory markers.

Generate these direct child `Marker3D` nodes on human portraits. Derive
them from the individual's final anatomical landmarks, including age
and contour edits. Markers have rigid local transforms. Use meters,
+Y up, −Z forward and the wearer's anatomical left and right. Default
to axes aligned with the head. Orient a contact frame to its local
surface where needed and document the outward and up axes.

| Marker | Origin and purpose | Measurements used by the wearer or item |
| --- | --- | --- |
| `HatAnchor` | Center of the fitted hat band | Positive `hat_size` metadata as `Vector2` of inner X and Z radii in local meters, plus band path and crown clearance |
| `EyewearAnchor` | Bridge between the eyes for glasses and goggles | Bridge width, eye spacing, lens clearance and left and right paths to the ears |
| `LeftEarAnchor` | Left ear attachment at the lobe | Lobe position, upper ear support and outward direction |
| `RightEarAnchor` | Right ear attachment at the lobe | Independently fitted right ear landmarks and direction |
| `FaceCoverAnchor` | Center of the lower face for a mask or veil | Nose projection, cheek contacts, jaw travel and beard clearance |
| `HeadwrapAnchor` | Front center of the forehead wrap path | Forehead slope, temple and ear clearances, wrap rings and crown |
| `NapeAnchor` | Center of the rear hairline above the neck | Low tie position, neck clearance and rear exit direction |

Expose an optional `get_head_fit()` on the portrait returning a snapshot
of ordinary Godot values. Document the keys, units, frames and example
use in the public API. A third-party head can provide the same data
without importing BTFaces. A standalone consumer can attach eyewear or
earrings with no body. The snapshot should contain the following.

| Field | Data and use |
| --- | --- |
| `anchors` | Named neutral `Transform3D` values, with available names indicating supported attachments |
| `band`, `crown` | Ordered closed cross-sections sampled at consistent angles from the front, band circumference, inner radii, forehead height and crown height and curvature |
| `landmarks` | Paired eye, temple, ear and cheek points, bridge, nose tip, jaw, chin, hairline and nape |
| `colliders` | Small head-local convex shapes or ellipsoids for skull and face, with ear and jaw clearances. Label shapes so an item can distinguish a contact patch from a protected region |
| `hair` | Unconstrained outer shape by region, occupied volume, minimum compressed thickness, tie points, supported exits and free lengths. Include beard volume for face coverings |

Keep the bare head, normal hairstyle and temporary worn result distinct.
Build measurements from the full reference fit once per anatomy change.
Recompute the hair portion on grooming edits. Exclude transient state from
the snapshot and isolate returned data from internal caches. A reduced
mesh must yield the same fit. Do not measure the combined bounds of the
head, hat and hair to size the next hat.

The portrait's [motion code](../addons/btfaces/internal/motion.gd) sends
a head turn to the shader. Apply that same rigid turn and rise to the live
marker frames and collision shapes. Compose each neutral frame with the
current transform on every sample, including reset, pause and direct seek.
A body-mounted item uses the posed head transform times the live local
marker times its own offset. Convert between the body's +Z and portrait's
−Z once at the head mount. Apply the body and head scale once. Keep mouth
clearance valid during jaw motion without moving the hat with the jaw.

BTBodies should use available markers and measurements. A marker-only
custom head can still wear its declared hat. Retain the simple eye-frame
estimate where it is already supported. An invalid supplied marker or
missing measurement required for a complex fit must yield a clear failure.
A head without fitting support can still attach and move. Refit or release
equipment when switching head, age or form. Test detached ownership.

### Hair construction

Sample innate density, hairline, shaft thickness, growth direction,
whorls, curl, maximum available length, natural volume and pigment
independently of the style. Store roots on reference triangles with
barycentric weights. Derive locks from stable guide IDs. Keep left,
right, front, crown, temple, side and nape regions addressable. Use named
Seedpath children under `face/hair` for these choices.

Build a hairstyle by partitioning roots, choosing part lines, combing
along guides, cutting lengths, gathering sections, tying, twisting,
braiding or pinning, then resolving clearances. Define required length,
minimum bend radius, compatible sections and permitted temporary changes
per operation. Count the length used in a braid or bun. Automatic choices
should sample feasible styles. Explain infeasible explicit requests.
Changing a style leaves the person's anatomy and intrinsic hair intact.

| Family | Required range and structural variation |
| --- | --- |
| Short | Buzz, crew, cropped curls and slicked back, with different taper and fringe |
| Medium | Side or center part, swept, shag and bob with varied part and layers |
| Long | Straight, wavy and layered, from the shoulders to the waist |
| Gathered | High and low ponytails, twin tails and half-up, with distinct ties and loose sections |
| Braided | Single and twin braids, crown braid and cornrows with real interleaving and taper |
| Pinned | High and low buns, chignons and updos with coiled sections and pins |
| Voluminous | Afro, pompadour, bouffant and high curls with independent width and rise |
| Sculpted | Mohawk, undercut, shaved sides and asymmetric cuts |
| Textured | Locs, twists, coils and loose ringlets with varied diameter and grouping |
| Sparse | Receding temples, crown loss, horseshoe fringe and bare scalp, also usable as controlled examples for tranche 8 |

Keep style independent of age and gender except for actual feasibility
and the established grooming defaults. Specify headwear response for
each family now. Model covered regions, compression limits, permitted
exit paths and alternate gathering arrangements before constructing
visible locks. Test with a cap-shaped volume and an opening at the rear.

### Workshop and acceptance

Add a hair studio with family and variant selection, named parameters,
independent identity and style locks, regenerate and reset, age scrub,
turntable, guide and collision overlays, marker axes and head measurements.
Show before and after on one person. Support native small views, a full
silhouette and copying a reproducible example. Round-trip the choices in
the BTBodies workshop preset. A preset must recreate the same style,
including a deliberately bare head.

**Accept when** the seven markers follow age, asymmetric anatomy, head
size, tilt, independent portrait turns and all detail levels. Check
finite right-handed frames and measure marker drift against the posed
landmark targets, aiming for at most 1 mm in local space. Verify custom
heads, marker-only heads, no head, malformed fits and two simultaneous
wearers. Inspect scalp seams, root attachment, tie continuity and the
silhouette of each family. Verify style changes leave the face intact.

**Render** the common matrix, all 25 people with seeded hair, and a
25-person sheet per family with feasible lengths recorded. Show one
person across every family. Include front, side, rear and above views,
a long-hair full-body view and a tall-hair turntable. Show attachment
axes and fitted sample props on children, adults and elders, with the
current hat following a turn in BTBodies.

## 5. Hair rendering and distance

**BTFaces leads.** Derive all levels from the same guide solution and
outer shape. Use oriented locks, layered ribbons, strand-direction
highlights and selected flyaways up close. Keep a coherent base under
the fibers. Let part lines and sparse areas reveal the scalp naturally.
Handle overlapping locks under front and back light. Check both light
and dark hair against contrasting backgrounds.

| Existing level | First selection by neutral head height | Hair representation |
| --- | --- | --- |
| Full | At least 240 px | Detailed locks, wisps, tapered tips and close material relief |
| Medium | 72 to below 240 px | Grouped ribbons with the same part, ties and braid paths |
| Low | 32 to below 72 px | Solid masses with directional shading and simplified trailing sections |
| Distant | Below 32 px | Minimal outline with recognizable color, volume and tie position |

Preserve [automatic selection and hysteresis](controls.md#portrait-detail).
Use neutral crown-to-chin height even with a tall hairstyle. Expand
culling bounds for moving hair independently. Expose forced levels,
automatic choice and costs in the studio. Keep roots and guide identity
stable through level swaps. Batch compatible geometry and cache by the
resolved style and fit. Support the existing staged preparation path.

**Accept when** triangle and strand counts decline with distance on dense
styles and far actors skip fine shading and strand simulation. Benchmark
generation, first draw, reuse, draws, triangles, peak and retained memory,
median and p95 frame time for one head, 25 portraits and a moving crowd.
Record hardware and identical workloads before choosing budgets. Compare
the four forced levels against automatic selection. Investigate any
slowdown on the original short cuts and demonstrate savings on the long
and dense styles relative to forced Full. Check cache eviction and a
second camera viewing the same identity.

**Render** the common matrix and all 25 across forced and automatic levels.
Use the [zoom review](comparisons.md#automatic-detail-and-loading) in both
directions, including jitter near boundaries and abrupt jumps. Show a
crowd and a moving close-up of long, braided and high-volume hair. Reject
holes, floating tips, severe shimmer, clipping at the viewport edge or
a changed part or tie when switching levels.

## 6. Headwear and hair

**BTBodies leads garment construction. BTFaces resolves the hair.** Build
on the earlier fit interface, the current hat block and the procedural
garment patterns. Generate a hat with an actual band, crown and brim.
Include a brimmed desert hat, a close cap with an optional rear opening,
a rigid helmet and a soft hood. Allow a custom prop to supply the same
constraints in the standalone hair studio.

### Equip, inspect and remove

1. BTBodies samples the bare head and unconstrained hair. A garment
   describes its anchor and local offset, interior sections, contact
   surfaces, required clearance, coverage, open edges and exits, material
   stretch limits and supported layers. A brim and a helmet shell are
   obstacles. A rear opening has a position, direction and usable radius.
2. Place rigid contact points first. Fit flexible parts within the
   material limits. Express the resulting constraints in neutral head
   space using ordinary Godot values. Combine all worn layers in order.
   Protect the skull, face, eyes, ears, jaw motion and air space of
   the garment. A second item must respect the first item's outside shape.
3. Ask the hair system for a candidate arrangement. Classify each section
   as free, compressed, redirected, gathered or fully concealed. Respect
   length, thickness, root placement, curl and compressibility. Rebuild
   the section along a valid exit before cutting hidden geometry. Keep
   visible edges, sideburns and loose strands. Suppress fully covered
   geometry and its motion cost.
4. Recheck clearance with the arranged hair and any flexible garment
   adjustment. Bound the search and use a stable tie break. Give callers
   a strict choice or permission to try a temporary restyle and allowed
   garment alternatives. Return the chosen arrangement or a failure
   naming the conflicting region and possible remedy. Never enlarge a
   rigid helmet arbitrarily or silently replace a selected style.
5. Apply garment and hair together only on success. Failure preserves
   the worn outfit, hairstyle and preset. On removal recompute from the
   original style and remaining layers. With every item removed, restore
   the same free groom for that person, age and edits. Avoid accumulating
   changes through repeated equips. A saved outfit should reproduce the
   same fit from its inputs when reloaded.

| Hair | First fitting choice | Difficult case |
| --- | --- | --- |
| Short or sparse | Compress under the band | Keep a natural exposed hairline and bare scalp clearance |
| Long and loose | Flatten the crown and route lengths below the edge | Prevent locks crossing a brim or collar |
| Ponytail | Pass the gathered bundle through the opening | Lower the tie to the nape if permitted and there is no opening |
| Braids and locs | Retain grouping and guide the lengths to exits | Reject an opening narrower than the bundle can accommodate |
| Afro, curls or tall front | Compress within the available volume or sweep back | Retain exposed volume and refuse excess compression |
| High bun or updo | Use a crown opening or a permitted lower arrangement | Report a closed helmet that cannot contain it |
| Full beard | Fit a face covering around measured beard volume | Retain jaw clearance or report an incompatible seal |

### Example of a shared fit

Use a high ponytail with a cap as the first end-to-end case. Give a
standalone prop and the BTBodies cap the same interior sections and
opening in the hat band's frame. The two callers should obtain the same
result. Use an inspectable request and response built from Godot values.

| Value | Meaning |
| --- | --- |
| Request | Ordered items with IDs, marker names, local offsets, closed interior rings, clearance in meters, openings, material limits and permitted adjustments |
| Decision | One of `fits`, `adjusted` or `incompatible`, with the item ID, affected section, selected adjustment and a reason when constrained |
| Result | Resolved item transforms, exposed sections, exit positions, temporary tie arrangement and a list of covered sections. Only a successful result can be applied |

With sufficient clearance, curve the tail through the opening and keep
its free length outside. Close the opening and repeat. If lowering the
tie is permitted, route it below the band and report the change. With
the original tie locked and no usable exit, return `incompatible` and
leave the previous cap and tail visible. Check this outcome in both
workshops. Remove the cap and compare the free groom with the original
at the same pose and time. Repeat the sequence on a second instance
sharing the underlying geometry to check isolation.

### Wraps and layered equipment

Construct headscarves from procedural fabric panels. Follow the forehead,
temples, crown and nape along wrap paths. Define coverage, overlap order,
thickness, folds, pinned spans, knot location and the length left for
loose ends. Account for enclosed hair in successive wraps. Keep the
existing neck scarf independently selectable. Support loose desert wraps,
turbans, bandanas, hooded shawls, wraps exposing braids and lower-face
dust coverings. Include goggles over a wrap and a hat over a scarf.
Check sightlines, straps behind ears, beard contact and opening the jaw.

Add a fitting mode to the BTBodies workshop. Cycle through all supported
style and item combinations, orbit, isolate layers, inspect sections and
openings, toggle hair and view the chosen response or failure. Keep
validation and messaging consistent with the standalone studio. Save
explicit policies and choices with the character. Test changing age and
head size while dressed, detaching, swapping forms and loading a preset
with an impossible edit.

**Accept when** the combination sweep records one outcome and reason per
case. Exercise every family and item on at least one representative each,
then all 25 with a fixed set of challenging outfits. Require a successful
example per supported combination and deliberate refusal cases. Sample
points and segments against protected surfaces. Record worst penetration,
location and permitted contact tolerance per material. No visible
breakthrough, floating band, vanishing fringe, unsupported layer or
changed identity is acceptable. Test repeated removal and round trips.

**Render** the common matrix plus one sheet per headwear family on the
25 people. Show free, worn and restored hair together. Supply orbit views
and a cutaway of the rear opening, a bun under a wrap, a tall style under
a brim and goggles over fabric. Demonstrate one rejected helmet fit and
the approved alternate arrangement on the same person.

## 7. Motion and wind

**Both libraries participate.** BTFaces moves exposed hair. BTBodies
moves garments and supplies optional collision samples for shoulders,
back, chest, collar, pack and carried objects. Share time, gravity,
wind velocity and posed transforms through a small value-based input.
Document coordinate spaces and units. Convert world vectors into the
recipient's frame once. Supply a stationary default for standalone use.

- Solve the body and head pose, then the fitted rigid items and wrap
  pins. Sample body obstacles at that pose. Move free hair and fabric
  against those shapes. Keep roots, ties, brim contacts and wrap seams
  fixed. Give a covered lock no independent motion. Resolve hair and
  cloth overlap in a fixed order with a bounded correction pass.
- Start with a few guide segments per exposed bundle and a few panel
  controls per loose end. Vary stiffness, inertia, damping and wind
  response by length, mass, curl, braid and fabric. A braid should lag a
  quick turn, a ponytail should swing and settle, and loose tips should
  react earlier than a secured wrap. Apply wind shielding under headwear.
- Follow the existing BTBodies pose sampling approach. Use a bounded
  window of reproducible input samples or deterministic fixed steps from
  a known state. Define rest behavior on teleport, first sample and missing
  history. Direct seeks use the same sampled history as playback. Freeze
  on pause. Avoid catch-up explosions after culling. Keep time continuous
  across detail changes. Reduce guide count or use bounded analytic sway
  at distance. Keep the distant outline and attachment points stable.
- Give the fitting workshop controls for direction, strength, gusts,
  slow motion, freeze, seek and collision overlays. Use the same wind
  sample for hair, headwear, scarf and coat. Keep a motion-off comparison.

**Accept when** replay, seek and different display frame rates agree
within documented tolerances on the same input trace. Measure root drift,
length error, peak penetration, settling time and frame cost. Inspect
high angular acceleration, rapid stops, moving decks and a case held near
the body. Preserve planted feet, case grips, jaw motion, sightlines and
the collar seam. Verify independent instances and stable resume.

**Render** the common matrix plus walk, turn, bend and lift samples for
all 25. Film matched still-air and gust sequences from the front, side and
rear. Include a gangway crossing with and without a case, a sudden
reversal, a ponytail through a cap, long hair over a coat, heavy braids
and a scarf with loose ends. Include a distance sweep during motion.

## 8. Hair aging

**BTFaces leads.** Add this after the shape, fitting and motion systems
can retain an individual's style. Keep the existing seeded adult gray
onset and span as an individual tendency. Give scalp, beard, moustache
and brows their own related timing, distribution and severity. Preserve
explicit grooming choices and the current childhood beard rules.

- Model temple recession, crown thinning and diffuse loss independently.
  Include people who retain a full head into old age. Use stable follicle
  thresholds and gradual tapering of diameter, pigment and coverage.
  Keep strands attached at the same roots as density changes.
- Seed temple-first, scattered, localized streak and patch patterns.
  Anchor patches in scalp space so changing cuts preserves their location.
  Let a dark scalp accompany a gray beard and the reverse. Allow brows
  to thin, thicken or gray on their own schedule. Change strand texture
  and bundle thickness gradually without reselecting the style.
- Regenerate guide widths, tie volumes and exposed scalp from available
  hair. Preserve the person's part, curl, gathering preference and
  silhouette where feasible. Refit headwear and motion from the result.
  Surface an infeasible style or offer a declared alternate. Preserve the
  saved preference when scrubbing back to an earlier age.
- Add linked and independent age controls to the studio. Let the user
  hold hair color fixed, hold density fixed and compare scalp, beard
  and brows against natural progression.

**Accept when** identical ages reproduce roots, strand selection and
pigment in either time direction. Test overlapping follicles across
styles, independent region overrides and childhood through adult beard
development. Check continuous density and color changes, persistent
streaks and no sudden bald patches caused by switching detail. Test
removing a hat after changing age underneath it.

**Render** the common matrix and annual timelapse with natural grooming.
Show a persistent braid from 25 to 85, crown and temple views, two
different beard graying schedules, a late dark-haired elder and an early
gray adult. Include a fixed-style comparison of all 25 with identical
lighting and matched front, side and top views.

## 9. Environment and life history

**Coordinate both libraries through optional caller inputs.** Use
bounded artistic controls. A game supplies experiences directly. Do not
infer them from skin tone, sex, occupation or age. A caller that omits
history gets the result of tranche 8. These controls describe appearance
and movement in a game and do not diagnose or predict health.

| Input | BTFaces response | BTBodies response |
| --- | --- | --- |
| Cumulative sun exposure | Uneven pigmentation, exposed-area texture, deeper selected lines | Coordinate exposed skin color where visible |
| Sustained physical hardship | Modest changes in hollowing and persistent lines | Influence carriage and exertion through condition |
| Nutrition and changes in weight | Fullness around cheeks, temples and jaw | Use existing weight and training inputs for tissue and muscle |
| General health and recovery | Bounded effects on complexion and soft tissue | Sample existing endurance, fatigue and recovery controls |

Keep accumulated exposures separate from reversible condition. Accept a
resolved sample for a given age or let the workshop evaluate keyed
history over time. Normalize environmental controls to 0–1 with a neutral
default. Preserve the documented signed body controls for weight and
training. Validate ordered times and finite values. Record exposure
already accumulated while protected by a hat or wrap in the caller's
history. Equipping a hat today cannot erase earlier sun exposure.

Use a shared person and age, with stable regional sensitivity from named
Seedpath children. Keep individual movement preferences. Feed condition
into the existing body solution once, preserving adult bone lengths,
task limits, contact and reach. Apply the facial response to tissue and
shading before grooming and fitting. Re-evaluate fit when measurements
change. Do not run the age curve a second time. Resolve explicit edits
consistently and show the reason for limits. Provide paired timelines in
the workshop with identity, build, clothing and camera locked. Save and
restore both the selected inputs and the sample time.

**Accept when** direct sampling, replay and preset reload agree. Verify
neutral input, each input alone, combined extremes, long stable periods
and recovery. Measure changes in regional fullness, skin shading, posture
and gait. Check independent face-only and body-only use. A change to
one pathway must leave unrelated seeded traits intact. Check contacts
during a load change and consistent exposed color across the collar.

**Render** the common matrix plus parallel histories for each of the 25.
Hold identity and age fixed across a sheltered life, years of outdoor
work and a period of hardship followed by recovery. Include isolated
input sweeps, clothed full-body walking and lifting, and close-ups with
and without a protective wrap. Finish with the annual lifetime film,
current age visible, comparing the original and final systems. Include
one person through changes in haircut, headwear, weather and life
history so recognition can be judged across all nine tranches.
