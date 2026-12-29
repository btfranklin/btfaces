# Five improvements to generated faces

**Historical design.** All five tranches are complete. This page preserves
the original brief and acceptance criteria. See the [human portrait pipeline](architecture.md#human-portrait-pipeline),
[generation contract](../spec/BEHAVIOR.md) and [current comparison procedure](comparisons.md)
for the implementation and review commands.

The goal is to recognize a person by the shape of their face, see the same
person at different ages and believe the eyes and skin in a close portrait.
A player should still be able to tell two captains apart at 80 × 87 pixels.
Keep the generator useful on its own in a small Godot project.

## Goal loop

The original implementation goal follows.

> Implement all five tranches in BTFaces `docs/face-design.md` in order.
> For each tranche, run the required checks, render and review the complete
> 25-person comparison, fix regressions, then commit and push to main.
> Share the comparison and results for that tranche before continuing.
> Finish with the gallery showing every stage for every person.

Work on `main` in the BTFaces repository. Complete one row at a time.
The comparison and checks are part of each row. Record the accepted commit
and the location of its review bundle in the Goal progress report so work
can resume from the last completed row.

| Order | Deliverable | Question for the 25-person review |
| --- | --- | --- |
| 1 | [Individuality and the comparison tool](#1-individuality-and-the-comparison-tool) | Can we distinguish the closest lookalikes in uniform clay? |
| 2 | [Eyes and eyelids](#2-eyes-and-eyelids) | Do the lids rest on the eyes and do highlights follow the light? |
| 3 | [Adult aging](#3-adult-aging) | Does each face age convincingly while remaining recognizable? |
| 4 | [Asymmetry](#4-asymmetry) | Does the face look less mechanically even without looking injured or posed? |
| 5 | [Skin](#5-skin) | Does the surface look alive at close range and stay clean in small portraits? |

For each tranche, reproduce the previous result and implement the change.
Run focused tests and [render and inspect all 25 people](#rendered-comparison)
before accepting changes to fixtures. Fix defects, run the [common checks](#common-checks)
and repeat the tranche-specific tests. Regenerate the complete comparison
from the final code. Commit and push the tested tranche directly to `main`.
Share its comparison, findings and commit before advancing. Do not combine
several tranches into one final review. If a check fails or a real render
cannot be produced, report the specific blocker and leave that row open.

## Design boundaries

- Keep the runtime and workshop in GDScript with Godot materials and shaders.
  Support standard Godot 4.7 and later, including GL Compatibility. Use the
  existing offline Python tooling for model construction and analysis.
  A consumer needs only the add-on and Seedpath.
- Keep BTFaces MIT licensed. Use the documented [ICT Face Model Light
  sources](model.md) and original work. Preserve the ICT terms, credits and
  OBJ attribution. Do not import FLAME data, fitted parameters, textures,
  renders or other restricted comparison material. No inference service,
  learned generator or external asset download at runtime.
- Preserve source order, 24,591 positions, 48,836 triangles, winding, meter
  units, eye midpoint origin, neck boundary and five named material slots.
  Keep the globes rigid. Keep OBJ geometry consistent with the final vertices.
  Shader detail stays out of geometry-only OBJ files.
- Preserve the 15 [anatomical controls](controls.md), their evaluation order,
  the 35 base weights and existing calls. Keep original Seedpath keys stable.
  Shape tuning may change the resulting face. Document each intentional
  change and its effect on saved identities. Do not add a legacy generator.
- Keep heads neutral. Expressions, animation, hair, eyebrows as hair,
  inheritance, bodies, automatic mesh LOD, other languages and integration
  with a game are separate work. The small renders test readability.
  They do not require a game checkout.

### How the changes fit together

Keep one path from a person and optional edits to the final head. Extend
[the generator](../addons/btfaces/bt_faces.gd) in small steps as each
tranche needs them.

1. Resolve base anatomy and detail using the existing channels. Resolve new
   traits from independent named children under `person.child("face")`.
   A path such as
   `face/age/years` means `person.child("face", "age", "years")`.
   Use one stable key per decision. An edit replaces only its own sampled
   value. Do not draw from a common cursor or depend on gallery order.
2. Build the base positions with the [model decoder](../addons/btfaces/internal/model.gd).
   Apply aging, then asymmetry, then the final eyelid fit. Introduce each
   stage in its tranche. Work in one documented coordinate space and center
   the result once. Bind masks and paired vertices to the reference mesh.
3. Return these positions from `generate_vertices`. Use them for the mesh,
   node and OBJ paths. Recompute normals in the [surface builder](../addons/btfaces/internal/surfaces.gd)
   after deformation. Resolve surface properties from the same traits.
   A material edit must leave geometry unchanged.
4. Keep `get_weights` and `get_control_values` about base anatomy.
   Add `get_traits(person, controls)` when the first new user-editable trait
   ships. Return its effective values, including seeded defaults. Grow that
   dictionary only as controls ship. Document units and distinguish base
   measurements from changes caused by age and asymmetry.

Use nullable numeric properties on `BTFaces.Controls` for new edits. Follow
the existing null, explicit zero, finite input, clamping and failure rules.
Add a separate Traits section to the workshop. Support per-value reset,
Reset all, switching identities and copying a runnable example with edits.
The copied identity hash stays independent of edits. Leave other generated
heads and cached meshes untouched. Keep the gallery's default cast unedited.

## Rendered comparison

### Lock the reference cast

Before changing the generator in tranche 1, capture the current library.
The original reference revision is `e86dbb5d2eb38f3661c6e7091f57833ed9be09e5`.
Verify the generation files still match it, or document any intervening
changes and capture both. Use exactly this construction throughout the work.

```gdscript
var people := Seedpath.create(2857927792).child("person")
for i in 25:
    var id := "port/%02d" % i
    var person := people.child(id)
```

Keep the integer world seed and string IDs `port/00` through `port/24`.
Never recompute the world from a game seed word. Do not replace outliers,
reroll a feature, add individual overrides or select flattering views.
Use the same Seedpath installation on both sides. Keep the original
baseline for all five tranches.

### Build the review tool first

The current [capture script](../tools/capture.gd) writes workshop publicity
images. Add a separate maintainer command under `tools/` in tranche 1.
Document the working command in [quality checks](quality.md). It must take
an output directory, support running against an unmodified earlier add-on
in a disposable checkout and fail on missing frames or Godot errors.
Keep the camera and comparison code outside the add-on.

Use a graphical Godot renderer and the actual public `generate` result.
A virtual display with a working GL renderer is acceptable. Wait for the
viewport to finish drawing before readback. Check the cast for empty,
stale, repeated, clipped or incorrectly labeled frames. Headless geometry
tests cannot satisfy visual review.

Use the [workshop studio](../examples/face_workshop/studio.gd) as the
lighting reference. Freeze the rig in the review tool. Use the same
orthographic camera, eye placement, neutral background, exposure, light
colors and intensities, antialiasing and renderer for both sides. Start
with the workshop's 0.42 m vertical span, key angle of 32 degrees and
three-quarter yaw of −0.49 radians. Check framing across all 25 before
freezing it. Never scale a head to fill its own frame. Camera changes
require a fresh capture of all compared revisions with the same rig.

| Required output per identity and revision | Purpose |
| --- | --- |
| Shaded three-quarter at 800 × 870 | Inspect the actual materials and close anatomy |
| Shaded three-quarter at 160 × 174 | Inspect a captain directory portrait at 100% |
| Shaded three-quarter at 80 × 87 | Inspect a ship call portrait at 100% |
| Clay front, three-quarter and profile at 800 × 870 | Separate geometry changes from color and lighting |

Render the two small portraits at their native sizes so filtering and
shimmer show up. Supplemental downsampled portraits may be labeled separately.
Keep the same neutral pose without hair, clothing or a cosmetic pass. Use
the workshop's front and profile angles. Add the diagnostic views specified
in each tranche. Keep all diagnostic edits out of the main cast.

### Deliver a review bundle after every tranche

- Pair the previous accepted revision with the candidate, side by side for
  each ID. In tranche 1 the previous revision is the original. From tranche 2
  onward also let the reader switch back to the original. Include all 25
  identities at all three sizes (75 shaded portraits per revision), a five-by-five cast overview for each side,
  individual lossless PNGs, clay views and the extra diagnostics.
- Supply an offline index with previous and next ID, size selection, matched
  zoom or an in-place toggle, and a way to hide the revision labels during
  review. Small images must have a native-pixel view. Use stable filenames
  such as `after/call/port-05.png`. Check that all index links resolve.
- Include a manifest with source commits or candidate tree digest, model
  and fixture digests, identity hashes, edits, engine and Seedpath versions,
  renderer, hardware, rig settings, image dimensions and file digests. Verify
  all 25 IDs and all required views on each side. Confirm the final commit
  matches the code and assets rendered. Reuse a previous render only when
  its inputs and rig match exactly.
- Inspect every pair. Record findings by ID, including regressions and fixes,
  the closest lookalikes, visual differences at each size and any remaining
  limitation. Include test results, timing, memory and package size changes.
  Numeric distances alone cannot establish recognizability. If a blind
  preference test was not run, do not claim one.
- Deliver a downloadable archive and a directly viewable comparison or
  contact sheets with the tranche report. Keep large review files outside
  Git and the runtime ZIP. Keep the source and reproduction instructions
  in the repo. Use a fresh temporary directory for intermediate renders.
  Retain the delivered bundles so the fifth review can show the progression.

## 1. Individuality and the comparison tool

**Goal.** Reduce the impression of siblings, especially among people who
already have similar face width and jaw size.

### Work

1. Build the review tool and baseline above. Add a reproducible geometry
   report beside the existing [runtime tests](../tests/run.gd). Measure all
   300 unique pairs. Use a fixed central-face vertex mask excluding eyes,
   mouth interior, neck and rear skull. Publish how the mask is made.
   Remove translation, rotation and uniform scale with a similarity fit
   without reflection. Report RMS separation in millimeters at a common
   reference scale. Record the median across pairs, each person's nearest
   neighbor, the median of those 25 distances and the five closest pairs.
   Keep the existing distance test from `port/00` as a separate regression
   check. Its unaligned distances are not comparable to this measurement.
2. Measure regional differences for the brow and sockets, cheek contour,
   jaw angle, chin shape, nasal bridge and tip, nostrils, philtrum and lip
   outline. Audit how often generated measurements land at a limit.
   Inspect `port/05` and `port/24` together. They were close in the original
   study. Recompute the ranking because a different mask changes distances.
3. Try tuning conditional sampling and the weighting of residual fields in
   the [compiler](../tools/model/compile_model.py) separately. Use the 100
   ICT source offsets to preserve correlated structure. Favor distinct
   regional contours within the same broad proportions. Compare each trial
   to the baseline before combining changes. Prefer the simplest candidate
   that clears the review. Avoid blanket increases in variance, artificial
   noise and per-ID exceptions.
4. Keep later edits from moving earlier controlled measurements. Check the
   response table after quantization. Preserve explicit control endpoints,
   eye and lip openings and a natural skull-to-neck transition. If the
   basis changes, rebuild through the [model procedure](model.md) and
   verify the changed data from source.

### Accept when

- The median nearest-neighbor separation increases for the reference cast
  and a separate, fixed sample of 100 IDs `check/000` through `check/099`
  under the same world. Freeze that sample before tuning and use it for
  validation. Report the distribution and the largest changes. Inspect the
  five closest pairs before and after to catch new lookalikes.
- Distinctive contours survive the clay and small portrait reviews.
  Inspect the most extreme heads for stretched lips, collapsed jaws,
  broken nose profiles, eye exposure and visibly pinched surfaces. Reject
  gains that depend on global scale or implausible outliers.
- Include paired front and profile sheets of the closest pairs, the geometry
  report and a comparison of the tested sampling and compiler choices.
  Explain why the selected result justifies any fixture change.

## 2. Eyes and eyelids

**Goal.** Make the eyes look seated in the face and responsive to light.

### Work

1. Inspect the existing compiler's rigid eye fit and identify ordered upper
   and lower lid margins, inner and outer corners and the adjoining skin
   rings in source order. Measure each lid against its own globe. Preserve
   eye diameter, gaze, spacing and the person's opening and tilt.
2. Correct visible gaps and penetration with a bounded, smoothly fading
   displacement near the lid margins. Keep the corners anchored and protect
   the natural overlap of the upper lid. Shape the lid edge, tear duct and
   lower wet line with existing geometry and masks. Make the fit reusable
   after age and asymmetry change the surrounding skin.
3. Update the [eye shader](../addons/btfaces/materials/eye.gdshader) and
   materials. Separate moist highlights from iris pigment, give the iris
   depth, soften the outer iris boundary and vary the sclera near the
   corners. Use the existing local eye coordinates. Preserve the `iris`
   parameter on both eye surfaces. Filter fine detail at distance.
4. Capture paired close crops of both eyes for all 25, plus front and
   oblique views under a moving key light. Include small and large openings
   and opposite tilt extremes. Inspect the inner corners from both sides.

### Accept when

- Define and record signed lid-to-globe tolerances in millimeters using the
  baseline, with separate regions for intended overlap and visible contact.
  Test all 50 eyes, edit extremes and combined spacing, opening and tilt.
  Report the worst vertex and ID. No exposed gap, globe poking through skin,
  inverted rim, floating iris or cross-eyed gaze survives review.
- Both eyes catch the same light coherently. Highlights shift with the
  light. No painted glints, bright seams between slots, black halos or
  flickering radial lines appear in the small views.
- The measured globe diameters and rigid relative eye geometry remain
  unchanged. A material override on one head cannot recolor another.
  Repeat the contact tests after tranches 3 and 4.

## 3. Adult aging

**Goal.** Show the same adult at different ages while keeping the shape
cues that make them recognizable.

### Work

1. Add `age_years` as a continuous edit in years. Use 18–85 as the initial
   artistic range and 35 as the neutral reference. For an unset value,
   draw a repeatable adult age from `face/age/years`. Document the sampling
   distribution. Keep individual rates for cheeks, eyes and lower face on
   separate age keys. A change in years must reuse those rates.
2. Build smooth regional masks and signed offsets on the reference head.
   Model changes in temple and cheek fullness, under-eye volume, lid hooding,
   lip volume, the folds beside the mouth, jawline and neck transition.
   Give each region a smooth onset and bounded progression across adulthood.
   Use original, anatomically motivated corrections. Describe them as
   artistic approximations. The ICT identity offsets do not supply a
   longitudinal age study.
3. Keep bone landmarks recognizable. Preserve the skull scale, rigid eyes,
   nostril openings, mouth closure, tooth coverage and neck join. Refit
   lids last. Carry age-related surface cues such as fine crease intensity
   into tranche 5 using the same resolved age. Do not rely on color or
   wrinkles alone to convey age.
4. Add the trait readback and workshop controls described above. Show
   the effective age and allow a caller to set an exact age without
   changing the person's seed or advancing any other draw.

### Accept when

- Show an additional 25-row age progression at 20, 35, 55 and 75 years,
  in shaded and clay views. Include the youngest and oldest supported
  endpoints in automated tests. Compare the same edit on several different
  faces to catch identical masks or creases stamped on everyone.
- At 35 the age deformation contributes zero. Changing age and returning
  to the original value restores the same vertices. Base weights, identity
  hash and unrelated traits stay fixed. Check a sweep through consecutive
  years for jumps or reversed displacement in regions intended to progress
  monotonically.
- In clay, the older and younger versions read as the same person.
  Review profile and small portraits for identity loss. No sagging through
  teeth, cut-off folds, lid failures or sharp changes at the neck are visible.

## 4. Asymmetry

**Goal.** Add the small, coordinated left and right differences visible
in a resting human face.

### Work

1. Measure the asymmetry already present in the neutral mesh and generated
   heads. Define a reference midline and fixed left and right correspondences.
   Use reference triangles and barycentric coordinates where vertex pairs
   do not coincide. Store reproducible mapping data through the compiler.
   Never infer sides from screen position or the current camera.
2. Add `asymmetry` as a strength from 0 to 1. Zero removes the added
   displacement while preserving the input's existing differences. Draw
   the default strength and signed offsets from separate named children
   of `face/asymmetry`. Use a common tendency with smaller regional offsets
   for brow height, lid opening, cheek projection, nasal deflection, lip
   corner height and jaw contour. Avoid a uniform tilt of half the head.
3. Use smooth falloff across the midline. Preserve average landmark targets,
   gaze, eye rigidity, lip seal and the neck boundary. Account for the
   existing differences before applying each correction. Reduce the local
   correction when age or a manual edit leaves little safe movement.
4. Inspect normal and mirrored front views of all 25 with the effect off,
   at its seeded strength and at maximum. Include a magnified displacement
   map for debugging, clearly labeled with the scale factor. Judge the
   effect on ordinary, unamplified renders.

### Accept when

- For each paired region, record signed changes in millimeters and publish
  safe bounds alongside the masks. Verify both directions occur across the
  validation sample. Check the mean shift and worst case for one-sided bias.
  No individual receives a special correction keyed by ID.
- Strength zero reproduces the input stage, and the same signed tendencies
  persist as the person ages. Test the two age endpoints, neutral age and
  extreme mouth and eyelid edits in combination. Preserve eye contact,
  forward gaze and a neutral expression.
- Faces look more natural in front view. Reject visible facial droop,
  doubled folds, a permanent smirk, a raised eyebrow expression, a slanted
  head or a broken silhouette.

## 5. Skin

**Goal.** Give each face a coherent complexion that responds to light and
holds up when the portrait shrinks.

### Work

1. Replace the single base color in the surface builder with a deterministic
   palette covering a broad range of natural complexions. Add `skin_tone`
   as a continuous 0–1 edit from lighter to deeper pigmentation. Sample
   tone, undertone, freckling and small marks from independent children of
   `face/skin`. Preserve the location of markings across age and shape edits.
   Avoid coupling pigmentation to facial proportions.
2. Use reference-space coordinates and anatomical masks. The current skin
   has no general UV unwrap. Carry stable rest coordinates or equivalent
   attributes through the surface builder. Check interpolation at the
   face-to-skull join, lips, eyelids, ears and neck. Keep eye UVs intact.
   Do not sample in world or camera space.
3. Layer broad pigment variation, blood color around cheeks, nose and ears,
   lip tint and under-eye variation. Add sparse freckles and small marks,
   fine lines driven by age, pore-scale normal variation and regional
   roughness. Vary these features in amount and location across people.
   Keep moisture near the eyes and lips distinct from forehead and cheek
   sheen.
4. Give thin and fleshy areas a soft light response that works in GL
   Compatibility. Use a bounded approximation for light scattered through
   skin if necessary. Keep shadow direction, highlights and color responsive
   to the scene. Avoid baked lighting and a dependency on a screen-space
   effect that only works in one renderer.
5. Filter fine detail using projected pixel footprint or mipmaps. Fade
   unresolved pores and fine lines before they produce noise. Keep broad
   color variation visible at portrait size. Share immutable resources and
   retain independent material parameters. Avoid a unique large texture
   per person. Verify any new resource type survives the package filter
   and exported game.

### Accept when

- Show all 25 under the locked lights, then under a warmer side light
  and a cooler diffuse light with fixed exposure. Include close crops of
  the cheek, nose, eyelid and lip boundary. Show a tone sweep on the same
  geometry and the age progression with final skin.
- Check both tone endpoints for clipped highlights, crushed shadows, gray
  lips and lost facial planes. Orbit and zoom representative heads through
  all three sizes. Reject sliding marks, seams, glitter, repeating tiles,
  plastic shine and shadow painted into the albedo.
- Skin edits leave base weights, final positions, OBJ geometry and clay
  renders unchanged. The same person receives the same material parameters
  after hash restoration and in a clean exported project. Inspect the
  actual shaded export with a graphical renderer.
- Deliver a final gallery with the original and all five accepted stages
  for each ID. Summarize which changes remain visible at each portrait size
  and compare final cost and model size with the original.

## Common checks

These gates apply to every tranche, including one that changes only a
shader or a tool. Keep visual review separate from the automated headless
suite.

### Reproducibility and safety

- Install dependencies once with `python3 tools/setup.py` and retain a
  compatible Seedpath installation. Follow the [quality guide](quality.md)
  and run `python3 tools/check.py --output dist` on the final candidate.
  Keep the existing Godot 4.7, latest 4.7 patch and latest 4.8 patch CI
  coverage. Check the pushed revision's results when available. Fix failures
  before starting another tranche.
- Extend [runtime checks](../tests/run.gd), [workshop checks](../tests/workshop.gd)
  and the clean [consumer project](../tools/consumer/project.godot) as needed.
  Exercise the new behavior in the installed ZIP and PCK. Check normal and
  reverse generation order, fresh instances, hash restoration, unrelated
  draws, null resets, explicit zero, clamps, nonfinite edits and per-head
  ownership. Test copy and restore through the workshop.
- Retain the contract's cross-build tolerances of 0.00002 for coefficients
  and 0.000001 m for corresponding positions within a revision. Compare
  the final vertices against mesh and OBJ output in the correct order.
  Do not require identical pixels across different GPUs.
- Check finite positions, normalized normals, valid indices, surface order,
  winding, rigid eyes, lids, teeth, lip openings and neck continuity.
  Include all 25 defaults, the fixed validation sample and combinations
  of extreme edits relevant to the tranche. Record the ID, edits, region
  and worst measurement on failure. Add a regression test for each defect.
- Review every reference identity before updating [expected weights](../tests/weights.json).
  Only update values affected by an intentional change in base generation.
  Age, asymmetry and skin should use separate assertions. When the packed
  model changes, update compiler inputs, verification hashes and decoder
  together, rebuild independently and preserve all notices. Never replace
  a failing expectation solely to make a test pass.

### Cost and documentation

Use `godot --headless --script tools/benchmark.gd` before and after on the
same machine and engine. Compare the median of three fresh processes.
Record cold load and first mesh, warm median for 25 builds, static allocator
delta, packed model and ZIP bytes. Keep the existing model limit below
5 MiB. The [published measurements](architecture.md) provide context.
Use a fresh local baseline for decisions. For shader changes also measure
steady frame time with one head and the full gallery at a fixed viewport,
after compilation. Identify the renderer and distinguish CPU and GPU data
where available.

Investigate repeatable slowdowns, extra allocations and first-use hitches.
Compare a cheaper implementation before accepting a material regression.
Record the cost and visible benefit of any retained tradeoff. Keep the
headless checks free of hardware-dependent timing assertions.

Update the [API](../spec/API.md), [contract](../spec/BEHAVIOR.md),
[control guide](controls.md), [architecture](architecture.md),
[add-on guide](../addons/btfaces/README.md) and [index](README.md) where
affected. Keep current behavior in those guides and remove completed
proposals from [future work](future.md). Update the workshop and public
examples when controls or appearance change. Ship only the runtime and
notices in the add-on ZIP. Publishing a release is a separate decision.
