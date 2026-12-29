# Recognizable portraits in motion

**Historical design.** All five tranches are complete. This plan started with the
[completed face design](face-design.md). The [API](../spec/API.md) and
[generation contract](../spec/BEHAVIOR.md) describe the current library.
The original targets below are preserved for comparison. See the
[human portrait pipeline](architecture.md#human-portrait-pipeline),
[current thresholds](controls.md#portrait-detail) and [comparison procedure](comparisons.md).

A player should recognize a captain in a small portrait, see individual
hairs and facial contours up close, and recognize the same person when
they move, change their grooming or appear at a distance. A developer
should be able to use any of these features in a standalone Godot project.

## Goal prompt

> Implement all five tranches of BTFaces `docs/portrait-design.md` in order
> on `main`. Own implementation, workshop support, tests, documentation and
> visual review. Before changing the generator, capture the baseline. For
> each tranche, render and inspect all 25 people against the preceding
> accepted stage at all three native sizes, with clay views and the required
> diagnostics. Fix defects and repeat the checks and renders on the final
> candidate. Commit and push that tranche directly to main, verify CI and
> share its commit, comparison, offline bundle and findings before starting
> the next. Finish with the baseline and all five stages for every person,
> motion and distance reviews, measured costs and remaining limitations.
> Keep the work in BTFaces. Do not publish a release or modify a game.

| Order | Tranche | Review question |
| --- | --- | --- |
| 1 | [Eyebrows and eyelashes](#1-eyebrows-and-eyelashes) | Can we distinguish brows without losing the eyes at 80 pixels? |
| 2 | [Scalp and facial hair](#2-scalp-and-facial-hair) | Does the hair fit this head from every angle and at different ages? |
| 3 | [Anatomical diversity](#3-anatomical-diversity) | Can we tell the closest faces apart with all hair and color hidden? |
| 4 | [Expressions and motion](#4-expressions-and-motion) | Does the face stay recognizable through a blink, glance and smile? |
| 5 | [Automatic detail and performance](#5-automatic-detail-and-performance) | Can we lower cost without a visible change of identity or a hitch? |

Each row includes the [rendered comparison](#rendered-comparison) and
[completion checks](#completion-checks). Record the accepted commit, CI
result, bundle location and any remaining issue in the Goal progress report.
On resumption verify the last accepted revision and continue with the first
unfinished row. A missing render or failed check leaves the row open.

## One head per identity

Keep the add-on in GDScript and Godot shaders, compatible with standard
Godot 4.7 and later and GL Compatibility. Keep Python and build inputs in
maintainer tools. Use original work and the [documented MIT sources](model.md).
Retain all notices, credits and OBJ attribution. Do not import FLAME data,
third-party hair packs or learned models. No network or inference at runtime.

### Static head and optional features

- Keep the existing synchronous calls and their return types. The neutral
  full-resolution mesh has 24,591 positions in source order and 48,836
  triangles. Preserve meters, winding, the eye midpoint, rigid globes, neck
  boundary and the five named surfaces. Preserve eye UVs, skin reference
  coordinates in CUSTOM0 and lid masks in UV2.
- Add one opt-in `generate_portrait(person, controls)` entry point. Return a
  caller-owned node with a reference to its ordinary head mesh instance and
  optional child meshes. Reuse the same neutral evaluation and surface
  builder as `generate`. A developer who needs only geometry pays no hair,
  animation, cache or detail-selection cost. Freeing the portrait releases
  its children and stops its updates.
- A new portrait shows seeded grooming, holds a neutral pose and starts at
  full detail. Motion and automatic detail require explicit activation.
  Let callers hide brows, lashes, scalp hair and facial hair independently.
  Keep pose, visibility, playback and camera state on the instance. They
  do not change the identity or the result of a later generation call.
- Keep `generate_mesh`, `generate_vertices` and `export_obj` about the same
  neutral anatomy. The OBJ contains full-resolution geometry, without
  attachments, poses or reduced meshes. Only tranche 3 should change
  neutral positions for existing seeds. Document that change explicitly.

### Deterministic construction

Resolve existing anatomy and detail weights, then the new contour fields
from tranche 3, aging, asymmetry and final lid contact. Center once. Use
this neutral result to build surfaces and place attachments. Derive poses
from the neutral head and update attached roots from the posed surface.
A change of detail level samples this same person and pose.

Keep every existing Seedpath key and draw intact. Give new choices named
children under `person.child("face")`, grouped under `brows`, `lashes`,
`hair`, `beard`, `contours` and `motion`. Address a strand by region, side
and stable candidate index. Increasing density admits more candidates
without rearranging existing ones. Sample shared properties such as the
base hair pigment once. Separate style, coverage, graying and motion
timing. Do not infer a gender, ancestry, hairstyle or beard from complexion
or skull measurements.

Use the existing [control conventions](controls.md) for persistent edits.
Null restores the seeded value. Zero is an explicit edit. Clamp finite
numeric inputs and reject nonfinite values. Use documented named choices
for styles and reject unknown names. Expose resolved traits, keep the 15
anatomical slider readings and 35 coefficients meaningful, and store edits
separately from the identity hash. Add controls only as their features ship.

## Rendered comparison

### Baseline and cast

Start with the [accepted skin revision](https://github.com/btfranklin/btfaces/commit/68999d66dd17f32e1e3bd44b91a2b3ec08d45e08).
Verify its runtime, fixtures and model against the starting checkout. If
intervening changes affect the result, capture that starting point too and
explain the difference. Use the same Seedpath installation for every stage.

```gdscript
var people := Seedpath.create(2857927792).child("person")
for i in 25:
    var person := people.child("port/%02d" % i)
```

Keep `port/00` through `port/24` in order with no per-person edits, rerolls
or substitutions. Keep `check/000` through `check/099` under the same parent
as a separate validation set. Never tune individual seeds. At the baseline,
00 and 04 were easy to confuse in a ship call. Also track 05/11, 05/24,
17/20 and 11/24 alongside the current five closest pairs.

### Capture procedure

Follow the [comparison guide](comparisons.md). After setup, run these
commands from the repository root on a graphical display.

```sh
work=$(mktemp -d)
mkdir "$work/source"
git archive 68999d6 addons/btfaces tests | tar -x -C "$work/source"
cp -R addons/seedpath "$work/source/addons/"
python3 tools/review/capture.py "$work/base" --source "$work/source" --label Baseline
python3 tools/review/measure.py "$work/base"
```

Use new output paths for each attempt. Retain the accepted captures, including
the raw samples used by the measurement tool, until the final review.
Recreate missing inputs from their commits. Do not rely on a previous
machine's review folders or on a ZIP containing raw vertex files.

1. Before the first feature, confirm the old generator renders through
   `--source` with the current review tools. Keep the review rig independent
   of workshop UI changes. Use a working graphical renderer, wait for draw
   completion and save lossless PNGs. Headless tests cover numeric behavior.
2. Use the [studio](../examples/face_workshop/studio.gd) settings recorded
   by the [capture tool](../tools/review/capture.py). The orthographic span
   is 0.48 m from tranche 2 onward (0.42 m in the original capture), three-quarter yaw −0.49 radians, key angle 32 degrees, backdrop
   `#232d3a` and MSAA 2×. Hold the camera shifts, lights, exposure, renderer
   and engine fixed. Reserve room for hair. If clipping requires a wider
   frame, recapture every compared stage with one revised rig. Never fit
   the camera to one person.
3. For shaded views use the public portrait with its seeded defaults once
   available. The baseline uses `generate`. Keep all six stages neutral,
   stationary and at full detail in this series. For clay, hide every
   attachment and use the plain neutral mesh. Record the actual construction
   path. In tranche 5 also render the complete automatic series.
4. Capture the following six core views for every person on each side.
   Render small images directly at their display sizes. Do not substitute
   downsampled large images. Keep all edits and special lighting confined
   to labeled diagnostics.

| View | Native pixels | Purpose |
| --- | --- | --- |
| Shaded three-quarter | 800 × 870 | Roots, contact, shading and contours |
| Directory three-quarter | 160 × 174 | Readability of brows, hairline and expression |
| Ship-call three-quarter | 80 × 87 | Recognition, contrast and aliasing |
| Clay front, three-quarter and profile | 800 × 870 each | Isolate anatomy and silhouette |

Every tranche needs 75 shaded and 75 clay frames per stage before diagnostics.
Inspect every pair at native size. Report findings by ID, including any
regressions, lookalikes, corrections and remaining weaknesses. Group similar
findings when useful. Record which differences survive at each size. Keep
visual judgments separate from geometric measurements and user testing.

Run the measurement tool for each candidate against the previous accepted
capture. Use `--require-gain` **only in tranche 3**. The other four tranches
should preserve the preceding neutral anatomy. For example, after the first
two stages have been captured into `brows` and `hair`, the anatomy review uses
the following commands. First capture the candidate in `anatomy` with the
tranche's diagnostics. Put the findings in `anatomy/review.md` after
measurement and before bundling.

```sh
python3 tools/review/measure.py "$work/anatomy" "$work/hair" --require-gain
python3 tools/review/bundle.py "$work/review-anatomy" "$work/base" "$work/hair" "$work/anatomy"
```

### Offline delivery

Extend the existing [renderer](../tools/review/render.gd),
[bundle builder](../tools/review/bundle.py) and [viewer](../tools/review/viewer.html).
In tranche 1 decouple the six-stage history sheet from the `tone-000`
diagnostic. Keep the harness able to capture the baseline without loading
new add-on types. Document each new diagnostic command when it ships.

- Pair the preceding accepted stage and candidate. From tranche 2 onward
  also include the baseline. Provide 5 × 5 overviews, native directory
  and call comparisons, synchronized zoom or toggle, hidden labels,
  individual PNGs, diagnostic sheets and the review report.
- Preserve manifest checks for identity hashes, runtime, fixtures, model,
  Seedpath, rig, renderer, engine, edits, dimensions and frame digests.
  Add grooming, pose, sample time and requested and actual detail settings
  where applicable. Reject incomplete, empty, stale, duplicated, clipped
  or mislabeled captures. An intentional match across stages is valid.
- Test the extracted ZIP offline. Check every link, PNG and digest. Include
  motion and transition samples locally. Keep large review bundles outside
  Git and the installable ZIP. Share accessible links to the sheets, report
  and archive after each push.
- Deliver a final six-column progression for all 25 people, baseline versus
  final sheets, all five reports and individual views for each stage.
  Provide a separate motion and automatic-detail comparison so the static
  progression cannot conceal either feature.

## 1. Eyebrows and eyelashes

**Aim.** Give the upper face a distinctive shape and the lid a soft edge.
The existing `brow` slider moves bone and soft tissue. Keep hair separately
editable.

### Build

1. Define brow and lid root regions on the reference skin. Store triangle
   indices and barycentric weights so roots follow the deformed head.
   Build a local tangent frame from the surface and the direction along
   the arch or rim. Reuse this binding method for later hair and animation.
2. Vary inner spacing, arch peak, tail length and thickness. Grow tapered
   strands upward near the inner end, outward through the body and down
   toward the tail. Vary density, curl, length, pigment and grooming.
   Give both sides a common shape with small local differences.
3. Follow the fitted lid rim with curved upper lashes and shorter, sparser
   lower lashes. Ease density at the tear duct. Direct tips clear of the
   globe. Preserve the wet edge and avoid doubling the darkening from
   the existing skin shader when brows are visible.
4. Batch tapered ribbons or small strips by material. Avoid one node per
   strand. Test coverage under MSAA and oblique views. Expose brow density,
   arch and lash length edits with a true zero-density or off option.
   Make clay, wire and shaded workshop modes handle attachments explicitly.

### Accept

- For all 25, add matched frontal and oblique eye strips under opposing
  lights, using the existing `--eyes` views plus brows and lashes separately
  disabled. Check thin, thick, pale and dark examples and both opening
  extremes. Test slow camera movement through the three portrait sizes.
- Check finite root coordinates, valid skin triangles and barycentric sums.
  Measure root separation from the intended surface and inspect the worst
  cases. Reject floating tails, buried roots, globe intersections, dark
  solid bands, flicker or a silhouette that vanishes edge-on.
- All 125 neutral vertex arrays and the 75 clay frames must match baseline
  under identical conditions. Disabling both features restores the plain
  shaded head. Verify the result in an exported project.

## 2. Scalp and facial hair

**Aim.** Make a recognizable silhouette that fits the skull. Keep grooming
independent of the underlying face and stable as the person ages.

### Build

1. Define scalp coverage from forehead, temples, sideburns, crown, ears
   and nape. Use continuous hairline, recession, density and curl controls.
   Grow guide curves from the bound scalp with a part or crown whorl.
   Follow skull curvature before lifting away from it. Fit the underlying
   mass first, then add clumps, tapered ends and sparse flyaways.
2. Support bare scalp, close crop, short swept, parted and curly styles.
   Include thinning, receding and bald transitions. Keep ears, eyes and
   the neck join clear. Support a clean shave, stubble, mustache, goatee,
   sideburns and full beard with independent coverage and length.
   Use the actual upper lip, chin, cheek and jaw boundaries. Keep the lip
   opening clear. Use filtered skin shading for very short stubble.
3. Resolve a common natural base pigment with regional variation across
   brows, scalp and beard. Use stable per-strand gray thresholds and an
   individual onset and rate. Increasing age progressively changes the
   same strands. Allow early gray and retained pigment in older adults.
   Keep explicit style choices stable. A bald scalp can retain facial hair.
4. Reuse strand batches and shared shaders. Handle overlapping layers under
   GL Compatibility without depending on transparent sort order. Include
   an uncovered-head toggle, style selection, hair color, gray amount,
   thinning and beard controls in the workshop.

### Accept

- Show all 25 from the front, side, rear and crown, with and without
  grooming. Repeat at ages 20, 35, 55 and 75 using the same identities.
  Add a labeled style sheet on fixed heads for any missing combinations.
- Inspect the temple, ear, scalp join, beard edge and sideburn connection
  while turning. Reject helmet-like outlines, exposed scalp seams, holes
  through the skull, disconnected mustaches or hair growing across lips.
  Check the thinnest coverage under warm side and cool diffuse light.
- Verify stable root selection and monotonic gray coverage among retained
  strands. Changing a beard must leave scalp samples and brows unchanged.
  Hide scalp and facial hair to recover tranche 1. Repeat the neutral
  geometry and clay checks. Report added triangles, draws and material cost.

## 3. Anatomical diversity

**Aim.** Improve recognition with grooming removed. Test the earlier
observation that some people look like siblings on the same cast.

### Build

1. Before tuning, record the two casts' closest pairs, regional spread and
   slider saturation with [measure.py](../tools/review/measure.py). Inspect
   the closest front and profile pairs. Identify which existing controls
   already account for the difference before adding a field.
2. Add bounded, independently sampled contour fields for skull depth and
   forehead slope, cheek fullness and facial fat distribution, nasal bridge
   and tip shape, ear projection and lobe shape, jaw angle and chin outline.
   Start with sparse, smooth reference-space displacements. Use the
   [compiler](../tools/model/compile_model.py) for new source-derived data.
   Avoid increasing all existing weights to manufacture separation.
3. Protect measured landmarks, eye assemblies, lid margins, lip opening,
   teeth, ear attachment and neck boundary. Taper displacements smoothly.
   Limit combined extremes using local space available after the base
   controls. Refit lids and re-evaluate hair roots on the finished anatomy.
   Keep age-related sag distinct from baseline facial fullness.
4. Provide a contour strength edit, with zero suppressing the new fields,
   and individual controls for the major regions. Show effective values.
   Explain which contours affect the final outline beyond the existing
   measurements. Preserve `get_weights` and the original weight fixtures
   for these independent fields. Verify the final positions in OBJ.

### Accept

- For all 25, show fixed-light uncovered portraits, clay front, profile
  and three-quarter comparisons, and a signed displacement visualization
  with a common millimeter scale. Include the previous and new closest
  pairs and the five largest changes. Compare at zero and seeded strength.
- Run `measure.py` with the preceding capture and `--require-gain`. Require
  higher median nearest-neighbor distances in both the 25 and 100 sets.
  Report minimum, tenth percentile, median and regional changes. Inspect
  any worsening close pairs. The existing mask excludes ears and rear
  skull, so report ear projection and skull depth separately. Keep the
  mask and normalization fixed. Reject gains driven by distortion.
- Test combined extremes of contour, age, asymmetry and relevant anatomy
  edits across the validation set. Check folds, seams, eye contact and
  hair fit. Zero strength reproduces the previous neutral geometry.
  Other edits must reach the documented anatomical limits within existing
  tolerances. A larger distance alone does not establish recognition.

## 4. Expressions and motion

**Aim.** A face should acknowledge a glance, smile or blink and return to
exactly the same neutral person. Support both static expressions and live
portraits without requiring a body rig.

### Build

1. Add instance-local pose controls for left and right eyelid closure,
   gaze, brow lift and pinch, cheek lift, lip corners, lip compression and
   jaw opening. Define neutral, smile, suspicion, anger, concern and
   amusement as editable combinations. Allow a subtle seeded resting
   expression when requested. Keep the default neutral pose unmodified.
2. Evaluate bounded offsets or blend shapes against the generated head.
   Coordinate lips, cheeks, jaw and mouth interior. Keep upper teeth fixed
   and move lower teeth with the jaw. Respect existing asymmetry. Limit
   opposing actions before skin folds or teeth break through. Recompute
   affected shading and attachment frames, including the beard.
3. Rotate eyes rigidly around their own centers. Let the lids track gaze
   and meet over the globe during a blink. Use closure-specific contact
   checks where the ordinary open-eye targets no longer apply. Keep
   lashes attached, with no exposed strip of sclera at full closure.
4. Offer explicit pose, sample-at-time, pause, resume and reset operations.
   Drive blinks, small gaze shifts, breathing and head movement from
   deterministic schedules under `face/motion`. Vary timing per person.
   Sample by elapsed time so replay and seeking agree across frame rates.
   Use a local pivot and leave the caller's transform alone. Allow a
   caller-directed gaze or pose to take precedence over idle behavior.
5. Add workshop pose controls, playback and a time scrubber. Refresh the
   viewport while active and stop processing when paused or hidden.
   Reuse generated data across frames. Do not regenerate a full identity
   or allocate new meshes and materials every tick. Speech synthesis,
   lip synchronization and full-body motion are outside this tranche.

### Accept

- Keep the main comparison neutral. For each of the 25, also show neutral,
  the five expressions and the seeded resting pose. Show open, half-closed,
  closed and reopened eyes, plus left and right gaze. Include a matched
  playback sequence for the whole cast, with a timeline the viewer can
  pause and step through. Provide close motion samples for 00, 04 and 22.
- Review a complete blink, glance, expression onset, hold and release in
  motion. Reject synchronized idle loops, head drift, crossing eyes,
  lashes clipping the globe, beard sliding, torn corners or exposed teeth
  through closed lips. Check mixed poses at age and anatomy extremes.
- Compare direct seeks, forward playback at 30 and 60 Hz and reverse-order
  samples at identical timestamps. Reset must recover the exact neutral
  geometry and still image on the same renderer. Animating one portrait
  must leave another instance, the cached neutral mesh and OBJ unchanged.
  Verify no work continues after disposal.

## 5. Automatic detail and performance

**Aim.** Preserve recognizable features while reducing the cost of small
and distant portraits. Keep first-use work out of interactive frames.

### Build

1. Measure the full tranche 4 portrait first. Separate model initialization,
   geometry, attachments, materials, first draw, animation and repeated
   draws. Measure one head and the 25-person workshop gallery. Include
   the cost of switching detail and of returning to a previously seen ID.
2. Derive reusable simplification maps from the licensed reference topology
   offline. Reuse a single set of maps across identities. Protect the
   silhouette, lid and lip boundaries, nose, ears, neck and material seams.
   Transfer positions, normals, masks, reference coordinates and pose
   deltas consistently. Remap hair roots onto the displayed surface.
   Bound the cost of deriving a lower level without first building every
   higher level. Keep the full-resolution public geometry available.
3. Select by projected head height in viewport pixels using a stable
   neutral head bound. Exclude hair volume and changing expressions from
   the bound. Support perspective, orthographic and resized viewports.
   Provide a forced level for inspection and a caller-supplied pixel size
   for offscreen portraits. Keep different cameras independent.
4. Start with the following targets. Measure actual head height inside
   each native portrait. Tune thresholds and budgets from matched images,
   record the chosen values and explain any missed target.

| Projected head height | Starting geometry target, excluding hair | Appearance |
| --- | --- | --- |
| 240 px and above | Full 48,836 triangles | Full shading, strands and pose |
| 96–239 px | At most 16,000 triangles | Fewer hair clumps, filtered skin and lashes |
| 40–95 px | At most 4,000 triangles | Preserve eye line, brows, lips and hair outline |
| Below 40 px | At most 1,000 triangles | Simple silhouette, broad color and optional cached still |

### Transitions and loading

1. Add hysteresis around transitions, initially 10% on either side. Use
   consistent strand subsets, then coverage masks and simplified hair
   masses. Drop unresolved skin and eye detail as well as reducing geometry.
   Preserve active expressions and blink phase. Never freeze a live face
   into an unrelated pose. Skip hidden work and avoid rebuilding a level
   during every camera change.
2. Add an explicit prewarm path and a bounded, caller-owned portrait cache.
   Key geometry by the person hash, resolved edits and level. Include
   grooming and visible layers where they affect the cached result. A
   still also needs pose, framing, lighting and output size. Keep mutable
   instance state private. Expose clearing and eviction. Do not cache
   every animation frame or evict resources still held by visible nodes.
3. Measure staged generation against background preparation. Use workers
   only for isolated CPU work on immutable inputs and private buffers.
   Initialize shared tables once on the main thread. Keep scene changes,
   rendering and resource publication there. Cancel or discard stale
   results after edits, replacement or disposal. If staging meets the
   budget with less complexity, document the measurements and keep it.

### Accept

- Render all 25 at each native size with automatic selection and forced
  full detail, plus a forced-level sheet and a distant view. Log projected
  height, selected level, head and hair triangle counts, material and draw
  counts for each. Include slow zoom in both directions through every
  boundary, a stationary threshold test with small camera jitter and a
  moving expression during transitions.
- Reject visible jumps in identity, silhouette, hair coverage, expression,
  gaze or lighting. Inspect full-size differences and native playback.
  No repeated switches inside the hysteresis band. Verify that the forced
  full path matches tranche 4, including the neutral export.
- Demonstrate fewer total submitted triangles and lower median draw time
  for the automatic 25-person gallery against forced full on the same
  renderer. Include hair in totals. Show peak memory, cache hit and miss
  costs, and median, 95th percentile and worst frame across repeated
  camera sweeps. Investigate spikes and repeat noisy measurements before
  accepting. Do not infer hardware GPU performance from a software run.
- Exercise cold start, prewarmed use, repeated IDs, eviction, rapid edits,
  scene changes and shutdown. Verify bounded memory after warm-up, no
  stale portraits, no leaked resources and identical results for immediate
  and scheduled generation. Give consumers an example of loading a cast
  without blocking the first visible frame.

## Completion checks

Run these for every tranche on its final code and assets.

1. Follow the [quality guide](quality.md). Run `python3 tools/setup.py`
   once, preserving installed Seedpath. Add focused coverage to the
   [runtime](../tests/run.gd), [eye checks](../tests/eyes.gd),
   [workshop](../tests/workshop.gd) and [consumer](../tools/consumer/main.gd)
   as appropriate. Run `python3 tools/review/test_measure.py` and the
   aggregate `python3 tools/check.py --output dist`. Use its `--portrait`
   option with a fresh PNG path on a graphical display and inspect the
   exported game. Exercise each new feature from the installed ZIP and PCK.
2. Test fresh generators, normal and reversed order, hash restoration,
   unrelated draws, independent instances, null resets, explicit zero,
   endpoint clamps, invalid inputs and combinations with existing controls.
   Test workshop identity changes, individual and global reset, gallery
   selection and copied runnable examples. Keep transient state separate
   from saved identity edits.
3. Check finite positions, normalized normals, valid indices, winding,
   eye and mouth contact, neck continuity and OBJ agreement. Preserve
   the coefficient tolerance of 0.00002 and position tolerance of 0.000001 m
   across supported builds within a revision. Compare identical pixels
   only on a fixed renderer and rig. Test the current behavior contract.
   Do not write tests for removed behavior. Use matched renders to review
   artistic changes such as the shape of a smile.
   Review every reference face before any fixture change. Rebuild changed
   compiler outputs independently and verify their hashes and notices.
4. Run `godot --headless --script tools/benchmark.gd` on both revisions.
   Compare medians of three alternating fresh processes, each with a cold
   first mesh, static allocator delta and 25 warm builds. Extend the
   benchmark to include the optional portrait. Repeat the [draw benchmark](comparisons.md#eyes-and-rendering-cost)
   with the same machine, viewport and engine. Record runtime ZIP, packed
   model and additional data bytes. Keep the model below 5 MiB. Investigate
   regressions against a cheaper implementation and report tradeoffs.
   Keep hardware timing thresholds outside headless correctness tests.
5. Update the [API](../spec/API.md), [contract](../spec/BEHAVIOR.md),
   [architecture](architecture.md), controls, [add-on guide](../addons/btfaces/README.md),
   examples, comparison instructions and [index](README.md) together.
   Move shipped behavior out of [future work](future.md). Refresh published
   images with actual Godot output when the visible examples change.
6. Complete the comparison and verify manifests against the exact files
   to be committed. Push the tested tranche to main. Verify the remote
   commit and matching runtime and fixture digests. Check package CI on
   Godot 4.7, the latest 4.7 patch and latest 4.8 patch, workshop capture
   and any triggered model checks. Resolve failures and repeat affected
   reviews before advancing. Share the results even when the visual change
   is intentionally subtle.
