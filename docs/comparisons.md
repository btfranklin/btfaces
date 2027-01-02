# Compare generated faces

Use a standard Godot editor with a working display, Python 3.10 or later,
NumPy and Pillow 10.1 or later. Run [setup](quality.md) first. The review
tools stay outside the add-on and the package checks run without a GPU.

## Lifetime comparison

Use Godot's editor build, the same graphics driver for both captures and
FFmpeg with libx264. Capture into a fresh directory per revision. A second
run in the same directory resumes completed records. Each record is
written after all native views. Never reuse a directory after changing
the driver, source or camera.

In each isolated source checkout, install the same Seedpath copy and use
the candidate's `tools/review/lifetimes.gd`, `sample.gd` and `loading.gd`.
Set `out` to the absolute capture directory and `body` to the corresponding
BTHumanoids checkout. Record any local edits alongside both commit IDs.

```sh
mkdir -p "$out"
git rev-parse HEAD > "$out/btfaces.commit"
git -C "$body" rev-parse HEAD > "$out/bthumanoids.commit"
godot --headless --import
godot --headless --script tools/review/sample.gd -- "$out"
godot --headless --script tools/review/loading.gd > "$out/loading.txt"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/lifetimes.gd -- "$out" --frames
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/lifetimes.gd -- "$out"
```

For parallel runs append a zero-based worker index and worker count
after the output path. Start each worker exactly once, for example
`"$out" 0 2` and `"$out" 1 2`. Compare loading times on an idle machine.
The per-image build times include competition between workers.
Run `--frames` on an idle machine. It samples `port/09` at 70 for
five warm-up and 30 measured frames per viewport. Times include
animation, rendering and frame scheduling.

From the candidate checkout, set `before` and `after` to the capture
directories. Set `review` to a new folder outside either repository.
Save the findings, hardware, renderer, commands and limitations as
`$after/findings.txt`. Run the expanded growth checks separately from
the normal package checks.

```sh
godot --headless --script tests/eyes.gd -- --lifetimes
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/lifetimes.gd -- "$after" --curves
python3 tools/review/measure.py "$before"
python3 tools/review/measure.py "$after" "$before"
```

With the same driver in both checkouts, set `out` to each revision's
capture directory and run this command once from each checkout. Use
the same absolute path to the candidate measurements both times.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/lifetimes.gd -- "$out" --inspect "$after/metrics.json"
```

Generate the offline bundle from the candidate checkout.

```sh
python3 tools/review/lifetimes.py "$before" "$after" "$review" --title "Regional aging"
```

Open the offline `index.html` or share the adjacent ZIP. The review checks
the identity, age, detail level, dimensions and frame edges. It includes
the 25-person cast at 25, 40, 55, 70 and 85, the native renders, five
lifetimes from 6 through 85 and the dark-haired and bare scalp studies.
The overview sheet reduces the large view. Select a portrait in the
index for the original pixels. Onset plots select the earliest, median
and latest person by mean onset across the four regions.
The controlled comparison holds hair color and duration fixed for
`port/19`. At 55 the late-onset and disabled images must agree exactly.
At 85 both full-strength treatments must reach the same image.

## Compare two revisions

Run these commands from the repository root. For an uncommitted change,
compare the current working tree with HEAD. If the candidate is already
committed, set `baseline` to the accepted commit that preceded it.
Use the same installed Seedpath and current capture drivers for both.
Choose optional diagnostics before capture. Use matching options where
both revisions support them. Read the special cases for
[contours](#contour-comparison) and [automatic detail](#automatic-detail-and-loading)
before adding those flags.

```sh
baseline="$(git rev-parse HEAD)"
work="$(mktemp -d)"
mkdir "$work/source"
git archive "$baseline" addons/btfaces tests | tar -x -C "$work/source"
cp -R addons/seedpath "$work/source/addons/"
python3 tools/review/capture.py "$work/before" --label Before --source "$work/source"
python3 tools/review/capture.py "$work/after" --label After
python3 tools/review/test_measure.py
python3 tools/review/measure.py "$work/before"
python3 tools/review/measure.py "$work/after" "$work/before"
python3 tools/review/bundle.py "$work/review" "$work/before" "$work/after"
```

Open `$work/review/index.html` offline. Inspect all 25 identities at
800 × 870 and the separate native 160 × 174 directory and 80 × 87 call
renders. Inspect the five closest pairs in front and profile. Use clay
to isolate shape from shading and hair. The six core views use the same
workshop camera, lights and neutral background on both sides.

Keep `$work/review.zip` and any source captures needed for a later
comparison outside the repository. Record the commit IDs and local
changes alongside the ZIP. Report visible differences, identities needing
attention and the results of any repeat captures. For a series, pass the
capture directories to the bundle command in chronological order. The
last two form the main comparison. Six stages also produce a progression
sheet covering the baseline and five changes.

Each capture isolates the specified add-on and its installed Seedpath with
the current studio. The manifest records a digest of the runtime files
(excluding editor UIDs), model, fixtures, renderer, studio and each frame.
Use the same machine and setup on both sides. Never point the output at
existing work. Start a fresh temporary directory for each review.

## Reading the measurements

The first 25 heads use `port/00` through `port/24`. Another 100 use
`check/000` through `check/099`. All use world 2857927792. Read the
[fixed mask](../tools/review/measure.py) in millimeters on the neutral face.
The window excludes the rear skull, ears, neck, eye openings and inner lip
folds. For each cast, center each face and normalize its RMS radius to the
reference mask. Fit each pair by a rotation without reflection. Compare
corresponding positions after that fit. Use the same transform for local
measurements to retain changes in relative feature position.

The report gives all-pair and nearest-neighbor distributions, each head's
nearest match, the five closest pairs and slider limit counts. The optional
`--require-gain` flag checks the median nearest distance in both casts for
the individuality experiment. Omit it when testing effects that should
leave shape unchanged. These measures differ from the unaligned distance
from one head in the runtime test. They do not predict recognition.

## Eyes and rendering cost

Add `--eyes` to both capture commands to render the eye strip under left
and right key lights from three angles. Two additional views test narrow
and wide openings with opposite tilt edits. Each crop is a new 960 × 336
render at a fixed camera height of 44 mm. Only the diagnostic views use
edits. The manifest lists them.

Run the following on the same display, using the same editor and renderer
for each checkout. Compare the median wall time between completed draws
for one head and a 25-person gallery. The fixed viewport is 800 × 870.
The script skips five warm-up draws and measures 12 more. Host work and
graphics synchronization contribute to the result.

```sh
godot --audio-driver Dummy --disable-vsync --resolution 96x96 --script tools/review/frames.gd
```

## Adult ages

Use `--ages` on a checkout with age controls. The extra shaded and clay
views render each person at 20, 35, 55 and 75. These closer crops use a
fixed 0.32 m span. Inspect both 25-row sheets and the individual PNGs.
The capture also records resolved defaults in `traits.json`.

## Asymmetry

Add `--asymmetry` for frontal and horizontally mirrored views at zero,
seeded and full strength. The diagnostic displacement view multiplies
the change from zero to full strength by eight. Blue means no movement.
Orange marks 1 mm or more before amplification. Judge expression on the
ordinary views. The diagnostic shows the skin alone.

## Skin and final gallery

Combine `--skin --ages` for a lighting and age review. It adds warmer side and
cooler diffuse lights, close views of four skin regions, an orbit at
three sizes, a five-step tone sweep and both age progressions. Compare
the clay PNGs against the preceding capture on the same renderer.

For a separate check on a graphical display, run
`python3 tools/check.py --output dist --portrait "$work/btfaces-export.png"`
with a fresh output path. Inspect the resulting image. This renders the
exported consumer with its own camera and light after checking that its
geometry and skin parameters match those from the installed ZIP.

## Portrait grooming

Use `--brows` for the eye views, separate brow and lash layers under
opposing lights and a five-step turn. Shaded captures use the public
portrait when available. Clay always hides attachments. The manifest
records the construction path.

Use `--hair` for front, side, rear and crown views with and without
scalp and facial hair, two lighting checks, ages 20 through 75 and a
mustache diagnostic. The six core views use a 0.48 m camera span and
0.038 m vertical shift to allow room above the crown. Recapture any
older views that used a different rig.

## Contour comparison

Use a separate capture for a current generator's contour diagnostics.
With `work` from [the paired review](#compare-two-revisions), run

```sh
python3 tools/review/capture.py "$work/contours" --label Contours --contours
python3 tools/review/measure.py "$work/contours"
```

Inspect the PNGs in `$work/contours`. Keep the ordinary pair for the ZIP.
The historical contour comparison requires the candidate's zero-strength
vertices to match the baseline's neutral vertices exactly. The measurement
and bundle tools enforce that condition for paired contour sheets. Two
recent revisions usually both apply contours to their neutral heads.

The extra front, three-quarter and profile views hide all grooming.
Compare the seeded and zero-strength faces. The unlit map projects
the change onto the outward normal of the zero-strength surface.
Blue indicates 4 mm inward, ivory indicates zero and orange indicates
4 mm outward. The scale clips beyond these limits. Use the separate
ear and skull measurements alongside the unchanged facial mask.

## Expressions and motion

Pass `--motion` to the capture command. The six core views still show
the neutral person. Open the extracted viewer offline and compare the
seven expressions, blink stages and left and right glances. Step through
the timeline for the whole cast, then inspect 00, 04 and 22 up close.
The timed sequence deliberately cues a common blink, glance and smile.
Other channels follow each identity's own idle schedule. Read the
requested channels in the diagnostics and the sampled values in
`poses.json`. The capture checks that reopening restores the open eye
strip and that a reset reproduces the native directory frame.

## Automatic detail and loading

For a detail-only change, add `--motion` to the baseline capture and
`--motion --detail` to the candidate in [the paired review](#compare-two-revisions).
This combination makes the bundle verify identical neutral full-detail
images, fixtures, model, pose, detail and grooming. If full-detail
appearance intentionally changes, review expressions with `--motion` on
both sides. Make a separate pair with `--detail` alone for the zoom review.

Run the performance probes separately in each checkout. Use the same
loading driver on both sides. With `--levels` it reports twelve cuts per
level after warming that level. Compare elapsed time with time spent on
the calling thread, including the initial request and polling. The longest
call includes the larger of preparation and any upload step. The last
column measures a synchronous change to Distant, or Low from Distant,
with the earlier level still cached. Pose and wind columns give mean
microseconds per sample over 300 samples. They exclude drawing.

```sh
godot --headless --script tools/review/loading.gd
godot --headless --script tools/review/loading.gd -- --levels
godot --audio-driver Dummy --disable-vsync --resolution 96x96 --script tools/review/frames.gd -- --sweeps
```

Review the smile and amusement comparisons for the whole cast. Look
at the curve of the lip opening and how the cheeks and eyes move
together. Check that facial hair follows the expression.

Compare the neutral core views at full detail with the previous stage.
Inspect the automatic and forced images at native size before enlarging.
Read `detail.json` for head height, level, triangles, materials and draws.
Step through the zoom in both directions for 00, 04 and 22. Watch the
hairline, jaw and changing smile across swaps. The capture verifies the
sequence of levels and checks that jitter never triggers a swap.

The loading probe compares staged builds, worker preparation, reuse and
memory after warm-up. The draw probe uses an 800 × 870 viewport inside
the small host window. Inspect cold draws separately from the repeated
static and animated draws. Repeat with `--sweeps-only` to isolate moving
portraits or `--gallery-only --static-only` for the 25-person comparison.
Compare medians on the same renderer and investigate the slowest frames.
Software-renderer wall times include CPU scheduling and draw completion.

## Robot heads

With Godot, Seedpath and a graphical display, run the
[robot renderer](../tools/review/robots.gd) from the project root.
Choose an empty directory for the PNG files.

```sh
out=$(mktemp -d)
godot --audio-driver Dummy --script tools/review/robots.gd -- "$out"
echo "$out"
```

View the rendered sheets for [Cyclops](images/cyclops.webp),
[Cluster](images/cluster.webp), [Scanner](images/scanner.webp),
[Binocular](images/binocular.webp), [Dome](images/dome.webp),
[Hammerhead](images/hammerhead.webp),
[Gyroscope](images/gyroscope.webp), [Periscope](images/periscope.webp),
[Resonator](images/resonator.webp) and [Sentinel](images/sentinel.webp).
Each uses world seed `2857927792` and person IDs `port/00`
through `port/24` in workshop order. The light and viewing angle stay
fixed. Each sheet fits its largest head and uses that scale for all 25.
To inspect a particular head, enter its world seed and ID in the workshop,
choose **Robot** and select the matching **Optics** layout.

## Head motion

Run the [animation capture](../tools/review/articulation.gd) with a
graphical Godot editor. Use FFmpeg to combine the 144 frames.

```sh
frames=$(mktemp -d)
godot --audio-driver Dummy --script tools/review/articulation.gd -- "$frames"
ffmpeg -framerate 24 -i "$frames/%03d.png" -c:v libx264 -crf 16 -pix_fmt yuv420p "$frames/heads.mp4"
```

The grid shows all ten mechanisms and the same skull from two angles.
Check clearance at both ends of travel, the fixed upper teeth and the
transition back to rest. Append `--stills` after the directory in the
Godot command to sample four frames for inspection.

## Facial volume study

Start with the matched lifetime captures and measurements above.
Use the same [clay driver](../tools/review/volume.gd) in both
checkouts. Run the first command in the earlier checkout. Run the
remaining commands in the candidate. Use absolute output folders.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/volume.gd -- "$before"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/volume.gd -- "$after" --patterns res://tools/review/volume-patterns.json
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/contact.gd -- "$after"
godot --headless --script tools/review/tissue.gd -- "$after"
python3 tools/review/volume.py "$before" "$after"
```

On Mesa llvmpipe, the Compatibility renderer can leave background
speckles on the cheek in the extreme expression close-ups. To check
those poses without the depth prepass, use a separate review copy.
Put the following in its temporary `override.cfg` for the contact
capture alone. Record the setting with the results. Keep both sides
of the matched comparisons and all timings on the same defaults.

```ini
[rendering]
driver/depth_prepass/enable=false
```

The [four settings](../tools/review/volume-patterns.json) hold timing
fixed on `port/09`. Use **off** as the reference for the three edits.
Landmarks report signed movement in millimeters along +X, +Y and −Z.
The cheek and jaw sections measure forward projection at fixed eye-relative
heights. The scan compares projected triangle areas against each matching
reference. It also measures front-view depth from the upper gum to
the cheek in neutral and with both mouth corners pulled down. This
samples vertices. Inspect the expression close-ups for edge crossings.

Capture the [clothed collar review](https://github.com/btfranklin/bthumanoids/blob/main/docs/development.md#collar-review)
into `$before/collar` and `$after/collar` with the corresponding BTHumanoids
checkouts and add-ons. Build the extended offline review in a new folder.

```sh
python3 tools/review/lifetimes.py "$before" "$after" "$review" --title "Facial volume" --volume
```

## Crease study

Use the [lifetime comparison](#lifetime-comparison) up through outlier
capture. Copy the same [crease driver](../tools/review/creases.gd)
into the earlier checkout. Run both commands for each revision with
`out` set to its absolute capture directory.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/creases.gd -- "$out"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/creases.gd -- "$out" --motion
```

Run the [attached expressions](https://github.com/btfranklin/bthumanoids/blob/main/docs/development.md#attached-expressions)
in both BTHumanoids checkouts. Use the same driver and each checkout's own
BTFaces dependency. Finish from the BTFaces candidate.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/creases.gd -- "$after" --patterns
python3 tools/review/lifetimes.py "$before" "$after" "$review" --title "Wrinkle formation" --creases
```

The 25 subjects use cropped hair and a clean shave at 70. A 68-degree
side light reveals the channels in neutral, smile, squint and brow raise.
The smaller smiles use native viewports and automatic detail. Compare
the full range of base tones under front, side and low light at age 85.
The four controlled settings at 78 use the same identity with all
creases off or one group at full strength. The motion study turns the
same head while raising the brows, squinting and smiling. Compare the
return to neutral and follow the same paths from 25 through 85. The
CSV measures the mean of the three per-channel RMS differences in
8-bit levels. It includes pose and lighting effects on the shaded skin.

## Hair and fittings

Start with the [lifetime comparison](#lifetime-comparison) through outlier
inspection. Keep the eye line fixed for the three ordinary crops.
For every cast member repeat all five ages at a wider 1.18 m height.
Use the candidate's [outline driver](../tools/review/outline.gd)
in each BTFaces checkout. Set `out` to the corresponding absolute
capture directory. The second command supplies five controlled cuts
at age 35 in each revision.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/outline.gd -- "$out" --wide
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/outline.gd -- "$out" --references
```

In each BTHumanoids checkout use the same candidate `tools/hats.gd` alongside
`tools/collar.gd`. Keep the previously accepted BTFaces with the previous
body. The long study uses a crop where waves are unavailable.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/hats.gd -- "$out/hat"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/hats.gd -- "$out/dressed" --long
```

Run the remaining studies on the candidate BTFaces. Set `after` to its
capture directory. The [hair driver](../tools/review/hair.gd) cycles
through each family's cuts over all 25 people. It keeps at least 6.5 cm
of slack beyond each minimum and sets thinning to zero. Each saved
record includes the unedited length. The camera fits the whole outline.
The [attachment driver](../tools/review/fittings.gd) shows one person at
6, 35 and 85. Add the findings, then build the offline review.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/hair.gd -- "$after/family"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/hair.gd -- "$after/angles" --angles
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/hair.gd -- "$after/turn" --turn
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/fittings.gd -- "$after/fittings"
python3 tools/review/lifetimes.py "$before" "$after" "$review" --title "Head fitting and hairstyles" --hair
```

Inspect every `portrait_crops` entry in the manifest with its wide
counterpart. Verify the ordinary crop only cuts hair. A whole silhouette
must fit within the wide frame. In the family sheets the insets show
the reference cut in the two revisions. The larger tile shows the new
variant, including a rear view for tied cuts. Check `lengths.csv` for
the available, minimum and longest used lengths in meters. Short cuts
without separate long guides report the cut allowance. Watch the
field hat through the turn and the tall curls from every angle.

## Hair detail and cost

Complete the [lifetime comparison](#lifetime-comparison) through outlier
inspection. In each checkout use identical copies of the candidate
[distance driver](../tools/review/distance.gd), [cost probe](../tools/review/distance_cost.gd)
and [outline driver](../tools/review/outline.gd). Set `out` to the absolute
capture directory for that revision. Run the cost probe alone.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/distance_cost.gd -- "$out"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/outline.gd -- "$out" --wide
for view in levels zoom motion crowd
do
    godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/distance.gd -- "$out" "$view"
done
```

The 25-person level study uses age 40. Read each pair left to right.
Each column forces the named level except **Automatic**, which uses
neutral projected height. Compare the outer edge, part and ties. The
zoom reproduces the [automatic detail sweep](#automatic-detail-and-loading)
with six additional jumps. The camera leaves room for the long hair on
00. Check dark and light hair through the moving key light. The crowd
shows 36 independent head turns. These clips use still air.

The cost probe uses one generator and an empty cache for each row.
It tests a parted cut, twists and high curls on the same person, then
25 static portraits and 36 moving heads. It includes initialization in
the first build. Each row reports build and first draw, then median
and p95 across 12 draws after three warm-ups. Reuse includes constructing
and freeing a second set from the cache. Times are in microseconds.
Memory columns record Godot static bytes. The sampled peak and retained
delta use the empty stage as baseline. The latter keeps the cache after
the stage is freed. The process peak is cumulative. Measure GPU memory
separately on the target device.

After recording both revisions and the findings, run the
[offline comparison](../tools/review/distance_bundle.py) from the candidate.

```sh
python3 tools/review/lifetimes.py "$before" "$after" "$review" --title "Hair at a distance" --distance
```

## Headwear comparisons

Start with the [common age captures](#compare-two-revisions). In both
BTFaces checkouts add the full silhouette set with the same camera.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/outline.gd -- "$out" --wide
```

Use the [BTHumanoids headwear drivers](https://github.com/btfranklin/bthumanoids/blob/main/docs/development.md#headwear-review)
to add the field hat to the earlier captures and the wardrobe, orbits
and clearance sweep to the candidate. Run the following in BTFaces.

```sh
python3 tools/review/lifetimes.py "$before" "$after" "$bundle" --headwear --title "Headwear and hair"
```

The field hat is the nearest previous garment. Each sheet also includes
the candidate with the feature off and after removal. The fixed cuts,
35-year-old wearer, walk phase and camera match between sides. For
rotations, watch the rear binding, exposed lengths, brim, pins, straps
and jaw. Gold traces in section views describe the measured head and
estimated hidden hair volume. Aqua traces mark the inside of the panel.

## Wind comparisons

Capture the [common views](#compare-two-revisions) and the wide
silhouettes from [headwear comparisons](#headwear-comparisons) on both
sides. Add the [BTHumanoids motion captures](https://github.com/btfranklin/bthumanoids/blob/main/docs/development.md#wind-review).
Build the archive from BTFaces with the same two directories.

```sh
python3 tools/review/lifetimes.py "$before" "$after" "$bundle" --wind --title "Motion and wind"
```

Each action sheet and film runs from the previous pair through motion
off, still air and gusts. Motion off preserves ordinary coat and scarf
inertia. Read the clock as sampled time, since the short turn studies
play in slow motion. Check the tie, shoulder, roll and wrap at the
extremes and through reversal. Compare the recorded guide spans with
the visible tips. Contact samples do not certify every rendered strand.

## Hair aging comparisons

Use the [common captures](#compare-two-revisions) and
[wide silhouettes](#headwear-comparisons). Copy the
[pigment driver](../tools/review/pigment.gd) into both checkouts and
run the first command on each side. Run the remaining commands on
the candidate only.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/pigment.gd -- "$out" 0 1
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/pigment.gd -- "$after" 0 1 --hold
python3 tools/review/lifetimes.py "$before" "$after" "$bundle" --pigment --title "Hair aging"
```

Check the front, side and crown at each age. Each triplet shows the
previous pair, both hair clocks held at 25, then natural progression.
All use the same crew cut and full beard. The separate rear study follows
a clean-shaven wearer with a 65 cm braid allowance annually from 25 to
85. Use the six example rows and the raw fractions in `grooming.csv` to
compare early and late changes. The fractions describe regional progress
before the pigment pattern and coverage mask.

## Life history comparisons

Keep the [common captures](#adult-ages), measurements, wide views and
age films. Use absolute paths to the current BTFaces and BTHumanoids driver
files with the previous and candidate checkouts. Run these commands from
the candidate BTFaces checkout. Import all four projects first.

```sh
godot --path "$old_faces" --audio-driver Dummy --resolution 128x128 --disable-vsync --script "$PWD/tools/review/history.gd" -- "$before" 0 1 --reference
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/review/history.gd -- "$after" 0 1
godot --headless --script tools/review/history_measure.gd -- "$after/response.csv"
godot --path "$old_bodies" --audio-driver Dummy --resolution 128x128 --disable-vsync --script "$new_bodies/tools/history_cast.gd" -- "$before/people" 0 1 --reference
godot --path "$new_bodies" --audio-driver Dummy --resolution 128x128 --disable-vsync --script "$new_bodies/tools/history_cast.gd" -- "$after/people" 0 1
godot --path "$new_bodies" --audio-driver Dummy --resolution 128x128 --disable-vsync --script "$new_bodies/tools/history_cast.gd" -- "$after/inputs" 0 1 --inputs
python3 tools/review/lifetimes.py "$before" "$after" "$bundle" --history --title "Environment and life history"
```

Use clean output paths after a generator change. The path driver skips
completed samples. Inspect the left insets for previous and disabled,
then the sheltered, outdoor and recovery columns. The isolated recovery
sweep holds health at 0.12. Compare `response.csv` with the body CSVs.
Regional millimeters are the sum of vertex displacement projected onto
each reference offset divided by the sum of offset lengths. The fold
count compares triangle orientation with the same person at the same
age. The body films align phases. Read the cycle durations for speed.

## All nine stages

Use the [integrated viewer builder](../tools/review/integrated.py) with
nine unpacked review directories in order and a new output directory.

```sh
python3 tools/review/integrated.py "$output" "$one" "$two" "$three" "$four" "$five" "$six" "$seven" "$eight" "$nine"
```

The builder checks both revision chains and the cast hashes, includes
all ten native portrait sets, and pairs the original and final annual
captures. Open `index.html` locally. Use the studies for optional inputs
that stay off in the common cast.

## Facial profiles

Use an absolute path for `out`. Render all 25 reference identities
in the workshop light with a short crop and clean jaw.

```sh
godot --audio-driver Dummy --disable-vsync --resolution 128x128 --script tools/review/profiles.gd -- "$out"
```

Compare `front`, `quarter` and `side` at each [profile](controls.md#facial-profile).
Each directory uses the view and setting, for example `quarter-feminine`.
The same filename identifies the same seed and age. Check the forehead
and brow from the side, cheek and jaw transitions at three quarters,
and individual variation across the front views.
