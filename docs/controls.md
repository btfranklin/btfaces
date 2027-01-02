# Anatomical controls

Set one or more properties on `BTFaces.Controls.new()` and pass the object
after the person. Each anatomy slider runs from −2.1 to +2.1. For measured controls
these endpoints map to the listed limits in centimeters. Zero targets the
midpoint. For other controls the slider sets a conditional coefficient.
A positive value increases the indicated measurement.

| Property | Measurement | Range or effect |
| --- | --- | --- |
| width | Face width | 12.8–15.8 |
| length | Eye line to chin | 9.95–12.75 |
| jaw | Jaw breadth | 10.25–13.45 |
| chin | Chin projection | Further forward |
| cheeks | Cheek prominence | Further forward |
| spacing | Eye spacing | 5.63–6.77 |
| opening | Eyelid separation | 0.755–1.055 |
| tilt | Outer relative to inner eye height | −0.22–0.245 |
| brow | Brow projection | Further forward |
| nose_length | Eye line to nose tip | Longer |
| nose_width | Nostril span | 2.91–4.64 |
| nose_tip | Nasal projection | Further forward |
| mouth | Mouth breadth | 4.13–5.63 |
| lips | Combined lip height | 0.98–2.13 |
| lip_gap | Lip separation | 0.046–0.165 |

Generated jaw and length values offset some of the change in width.
This allows a wide face with a tapered jaw. Nose and brow projection
vary independently of the finer Seedpath detail channels.

Read these rows in evaluation order. Wide structural changes can move later
features. Later controls preserve earlier measurements to quantization
precision. Limits describe this generator's tuning, not population norms.

In the workshop, a highlighted number marks an edit. Click the number to
clear that edit or use **Reset all**. A new identity clears the edits. **Previous**
and **Next** cycle through the 25 port IDs at the current seed. **Random**
changes the seed. The reference gallery always uses the original world.

## Facial profile

Move **Facial profile** in **Traits** or set `controls.facial_profile`.
The two ends are −1 (masculine) and +1 (feminine). Zero keeps the
original face. The setting blends continuously. Try the same person
at both ends, then move back toward zero to keep more of the base
proportions. Adjust individual measurements underneath the profile.

The feminine end brings the upper forehead forward relative to the brow,
softens the cheek transition and tapers the jaw. The masculine end
emphasizes the brow ridge, chin projection and jaw breadth. Both adjust
the eyelid opening, nasal shape, lips, brow hairs and hairline. Neither
assigns a gender or adds a beard. [Hair aging](#hair-aging) uses the same profile. Through age 13 the
profile has no visible effect. It reaches full strength at 18.

The settings are art direction. The patterns in [3D adult facial
surfaces](https://pmc.ncbi.nlm.nih.gov/articles/PMC10335371/) and
[changes with age](https://pmc.ncbi.nlm.nih.gov/articles/PMC4841054/)
informed the design. The offsets and age curve are choices for this
generator. Individual faces can overlap across profiles.

## Traits

The **Traits** section follows the 15 anatomy sliders. Use
`faces.get_traits(person, controls)` for the effective values. Each trait
has its own range. Read or edit it independently of the base measurements.

- `age_years` accepts fractional years from 6 to 85. At 35 the age offsets
  are zero. To age someone over time, keep their Seedpath identity and
  change this property. Their regional aging rates stay the same.
  Omit age for a seeded adult. [Childhood](architecture.md#childhood-and-adolescence)
  changes the shape of the face while preserving the eye anchor. Through
  13 the default beard style is clean. Default thinning and beard density
  increase toward the seeded values between 13 and 18.
- `asymmetry` sets the strength of additional left–right differences from
  0 to 1. Zero retains any differences in the original face. The seeded
  directions stay fixed when the strength or age changes.
- `skin_tone` selects continuous pigmentation from 0 (lighter) to 1
  (deeper). It changes only the skin material. Shape, age, undertone
  and the placement of small marks remain independent.

## Regional aging

Open **Aging** in the workshop and move the age slider. The graph shows
the four additional effects from age 35 to 85. Each colored heading
matches its line. The white marker tracks the selected adult age.
**Compare ages** opens two independently adjustable neutral portraits
with the current identity and edits. Closing the dialog preserves the
main preview's age. Click a value to restore its seeded setting.

Choose a prefix from `eyes`, `midface`, `lower` and `skin`.
Use the following suffixes to control timing separately from severity.

| Suffix | Range | Effect |
| --- | --- | --- |
| `_onset` | 35–65 years | Start of the extra change |
| `_duration` | 20–65 years | Years from onset to the plateau |
| `_strength` | 0–1 | Height of the plateau |

For example, set `eyes_onset = 40`, `eyes_duration = 30` and
`eyes_strength = 0.6`. At 55 the extra changes around the eyes reach
0.3. At 70 they reach 0.6. Age still affects the underlying adult shape
and hair. To study the face alone, set `gray_amount = 0` and choose
a clean shave or hide grooming.

## Facial volume

Choose **Aging**, set age to 85 and click **Clay**. Open **Compare ages**
to compare the same edits at 35 and 85. Switch back to **Shaded** in the
main window to check how the shape catches light.

Each field in `BTFaces.VOLUME_REGIONS` accepts −1 to 1. For volume,
negative values hollow a region and positive values fill it. Zero keeps
the underlying age change. Click a value to return to its seeded setting.

| Curve | Volume fields | Where to look |
| --- | --- | --- |
| Eyes | `temple_volume`, `under_eye_volume` | Outside the brow and below the lower lid |
| Midface | `cheek_pad_volume`, `lower_cheek_volume` | Cheekbone and hollow beside the mouth |
| Lower face | `jowl_volume`, `chin_volume`, `throat_volume` | Jaw edge and profile below the chin |

The midface curve also controls `cheek_descent`. A positive value lowers
the pad and redistributes fullness toward the jaw. A negative value lifts
it. Try a full upper cheek with little descent, then increase descent
while keeping the pad full. The [comparison study](comparisons.md#facial-volume-study)
includes three complete settings at the same age.

## Creases

Choose **Aging** and **Shaded**. Try age 70 at full detail. Zoom in and
move the light to the side. Compare a neutral pose with a smile, then
raise the brows. Set a control to 0 to release the lines in that region
or 1 for the strongest response. Click its value to recover the generated
strength. **Compare ages** uses the same path shapes on each side.

| Regional timing | Fields | Expression that deepens the lines |
| --- | --- | --- |
| Skin | `forehead_lines`, `brow_furrows` | Raise or pinch the brows |
| Eyes | `crow_feet`, `under_eye_lines` | Squint or lift the cheeks |
| Midface | `smile_folds` | Lift the mouth corners |
| Lower face | `corner_folds`, `lip_lines` | Lower the corners or press the lips |

The slider affects both resting and expressive depth. Underlying anatomy,
orbital shading and pigmentation remain. To inspect the mesh alone,
switch to **Clay**. See the [rendered comparison procedure](comparisons.md#crease-study).

## Contours

The workshop's **Contours** tab shows the seeded or edited value of each
field. Each ranges from −1 to 1. Set `contour_strength` to blend all nine
from off (0) to full (1, the default). Lowering the strength preserves
your individual settings. Hover over a regional slider to see its value
multiplied by the strength. Zero on a single field removes just that field.

| Property | Effect of a positive setting |
| --- | --- |
| `skull_depth` | Extend the back of the skull |
| `forehead_slope` | Tilt the forehead back above the brows |
| `cheek_fullness` | Fill the lower cheeks below the cheekbones |
| `nasal_bridge` | Raise the bridge in profile |
| `nose_shape` | Broaden and lift the sides of the tip |
| `ear_projection` | Flare the outer rim |
| `ear_lobe` | Lengthen the free lobe |
| `jaw_angle` | Lower and fill the corner between jaw and chin |
| `chin_shape` | Broaden the chin away from the center line |

Use `jaw` for measured jaw breadth and `jaw_angle` for the shape below it.
Near an anatomical limit, a further push in the same direction has less
effect. The displayed field value precedes this local adjustment.

Avoid pinning all 15 base sliders to their endpoints at once. In some
such combinations the outer eyelid can extend past the globe even at
zero contour strength. Check eye contact in profile for extreme edits.

## Grooming

The shaded workshop portrait and gallery use `generate_portrait`.
Toggle **Brows** and **Lashes** independently. Clay and wireframe hide
both. Copy the example to reproduce the current edits and layer choices.
Each numeric property below accepts 0–1 and appears in `get_traits`.

- `brow_density` filters the hairs along the brow. Zero removes them.
- `brow_arch` raises the arch independently of anatomical `brow` depth.
- `lash_length` scales the upper and lower lashes. Zero removes them.

## Hair styles

In the workshop open **Grooming**. Select **Generated** to clear a style
choice. Use the visibility controls to compare styles with the same bare
head. Each style is a string on `BTFaces.Controls`. Set null for the
identity's default. Read the resolved strings with `get_traits`.

| Property | Choices |
| --- | --- |
| `hair_style` | Choose a cut from the [hair studio](#hair-studio) |
| `gray_pattern` | Choose a [gray distribution](#hair-aging) |
| `beard_style` | `clean`, `stubble`, `mustache`, `goatee`, `sideburns`, `full` |

- `hair_color` ranges from dark to light. Brows use a darker range of
  the same pigment input. `gray_amount` overrides the age-derived share
  of gray scalp and facial hair.
- `hairline` increases recession at the temples. `thinning` opens the crown
  and removes scalp hair at 1 with uniform loss. `curl` changes the bend in the locks.
- `beard_density` controls coverage. Zero removes facial hair.
  `beard_length` adjusts growth in the chosen region.

All seven numeric controls range from 0 to 1. An uncovered scalp and
a full beard can coexist. For example, set `controls.hair_style = "bare"`
and `controls.beard_style = "full"` before calling `generate_portrait`.

## Hair studio

Open **Grooming** in the workshop. Choose a family, then a cut. Check the
available and minimum lengths in centimeters. The length control uses
meters. Increase it if the chosen cut needs more hair. The previous
portrait stays onscreen until the selection works.

| Family | Values of `hair_style` |
| --- | --- |
| Short | `buzz`, `crew`, `crop`, `curly`, `slick` |
| Medium | `parted`, `center_part`, `swept`, `shag`, `bob` |
| Long | `straight`, `wavy`, `layered` |
| Gathered | `high_tail`, `low_tail`, `twin_tails`, `half_up` |
| Braided | `braid`, `twin_braids`, `crown_braid`, `cornrows` |
| Pinned | `high_bun`, `low_bun`, `chignon`, `updo` |
| Voluminous | `afro`, `pompadour`, `bouffant`, `high_curls` |
| Sculpted | `mohawk`, `undercut`, `shaved_sides`, `asymmetric` |
| Textured | `locs`, `twists`, `coils`, `ringlets` |
| Sparse | `receding`, `crown_loss`, `horseshoe`, `bare` |

| Control | Range | What to look for |
| --- | --- | --- |
| `hair_length` | 0–1.3 m | Available before gathering, winding and cutting |
| `hair_density`, `shaft_width` | 0–1, 25–135 µm | Fiber coverage and width. Density zero exposes the scalp. |
| `hair_part`, `comb`, `whorl` | −1 to 1 | Part offset, sweep and rotation around the crown |
| `fullness`, `hair_width`, `hair_rise`, `hair_drop` | 0–1 | Loft, span, height and free length where the style permits |

**Regenerate** chooses a new identity and a feasible cut in the current
family. **Lock identity** keeps the person. **Lock cut** carries the cut
and available length to the next person. **Seed hair** clears scalp edits.
Use **Reset all** for all controls. Scrub age, enable **Turntable** and
**Full outline**, or drag to inspect the nape. **Compare** shows the
generated and edited cuts with the same anatomy, pigment, age and light,
plus native 160 × 174 and 80 × 87 crops. Copy the example to reproduce
the edited portrait.

Under **Head fit**, turn on glasses and earrings, marker axes or contact
shapes. **Guides** traces representative paths. **Cap guides** draws
the test envelope and proposed routing through its rear opening. Use the
overlay on free hair. **Guides** follows the visible lengths while dressed.

## Trying a cap

In **Grooming**, set length to 0.95 m and choose **High tail**. Select
**Open cap**. Turn the portrait to see the tie through the rear panel.
Try **Closed cap** with **Allow restyle** off. The message explains
the conflict and the original cap stays on. Enable **Allow restyle**
and pick **Closed cap** again to lower the tie. Try **Narrow cap** for
an 8 mm opening. **No prop** restores the free hair.

The studio uses a simple shell to show the fit. Copy the example for
the hair arrangement and attach your own mesh. To try a custom request,
pass an array of [headwear descriptions](../spec/API.md#headwear) to
`Prop.apply(head, items, restyle)` in the [prop example](../examples/face_workshop/prop.gd).
The shell displays crown panels. BTHumanoids supplies finished garments.

## Pose

Select **Pose** on a shaded portrait. Choose **Neutral**, **Smile**,
**Suspicion**, **Anger**, **Concern**, **Amusement** or **Resting**.
In code, use the lowercase name. Resting uses a subtle seeded brow and
mouth setting. Each slider overrides the corresponding preset channel.

| Keys | Range | Positive direction |
| --- | --- | --- |
| `blink_left`, `blink_right` | 0 to 1 | Close the person's left or right eye |
| `gaze_x`, `gaze_y` | −1 to 1 | Look to the person's left or up |
| `brow_lift`, `brow_pinch` | −1 to 1 for lift, 0 to 1 for pinch | Raise brows or pull their inner ends together |
| `cheek_lift`, `smile` | 0 to 1 for lift, −1 to 1 for smile | Raise cheeks or lift mouth corners |
| `lip_press`, `jaw_open` | 0 to 1 | Press lips together or lower the jaw |

Click a value to clear an override. **Play** adds idle motion to the
undirected channels. Drag the timeline to pause and seek. **Reset pose**
returns to the neutral still. Clay and wire inspection use the unposed
mesh. The copied example includes the pose separately from identity edits.

## Portrait detail

The shaded preview starts at **Full**. Choose **Automatic** to follow
the camera or force any level to see what it preserves. The gallery
chooses automatically. Clay, wire and OBJ always use full geometry.

| Level | Neutral head height on first selection | Head triangles |
| --- | --- | ---: |
| 0 Full | 240 px and above | 48,836 |
| 1 Medium | 72 to less than 240 px | 15,940 |
| 2 Low | 32 to less than 72 px | 3,950 |
| 3 Distant | Below 32 px | 985 |

The studio reports visible scalp triangles and strand counts separately.
Try **Twists** with 0.92 m of hair. Switch levels in the shaded preview.
Full draws tapered locks, fine ribbons and selected loose hairs. Medium
groups curls and reduces the number of bends and sides. Low uses solid
sections for the crown, loose lengths and ties. Distant simplifies the
outline again. Both solid levels report zero separate strands. Use
[the distance review](comparisons.md#hair-detail-and-cost) for paired views.

Hair and other attachments are counted separately. The 160 × 174
directory and 80 × 87 call put a typical head near 80 and 40 pixels
respectively. At first selection those heads use Medium and Low.
After that, projected height must reach 110% of a boundary to select
finer detail or fall below 90% to select coarser detail. See the
[selection rules](../spec/BEHAVIOR.md#detail-selection) for forced levels.

## Wind preview

In Hair Studio, choose a long cut and switch **Motion off** to a left,
right or front wind. **Still air** enables the guides without wind.
**Gusts** varies the speed. Use Pose playback and the timeline to revisit
a gust. Try an open cap and inspect the fixed opening during a turn.
Copying the example takes one sample at the preview time. See the
[hair motion input](../spec/API.md#hair-motion) for your own clock.
For a moving coat, a pack or a case use the
[BTHumanoids wind controls](https://github.com/btfranklin/bthumanoids/blob/main/docs/workshop.md#wind).

## Hair aging

In the hair studio, try the crew cut with a full beard. Select
**Hold color** at 35 and drag Age up to 75. The hairline, density and
face still age. **Hold density** pins the scalp loss and brow density
clock instead. Use **Link ages** to follow the face again. A separate
slider lets you enter each sampling age from 6 to 85.

Use **Compare with natural aging** to keep the same cut, beard style
and face on both sides. The natural side clears the hair clocks, pattern,
gray fractions, loss, thinning and brow density edits. The ordinary
**Compare** button still compares cuts. **Seed hair** restores the seeded
scalp and hair aging settings. Reset an individual field with its readout.

| Control | What changes |
| --- | --- |
| Graying | Choose temples, scattered, streak or patches. The location follows this person between cuts. |
| Gray | Set a common gray fraction for scalp, beard, mustache and brows. |
| Scalp, beard, mustache and brow gray | Override a region independently from 0 to 1. A regional value wins over Gray. |
| Hair loss | Profile favors a widening part at the feminine end and temples and crown at the masculine end. Uniform spreads loss evenly. |
| Thinning | Set current severity. Choose Profile to keep the individual pattern. With Generated or Uniform, 1 makes the scalp bare. |
| Part width | Widen the exposed strip behind the front edge, following the combed part. |
| Temples, crown loss and diffuse loss | Override one fraction from 0 to 1. The temples retreat, the crown opens around the whorl and diffuse loss reduces density across the head. |

The age clocks control natural progression. Explicit fractions stay in
force until reset. Holding a clock leaves childhood beard growth tied to
the actual age. No usable hair leaves the cut selected so it can return
on rewind. Check the status below the style menus for the effective ages
and any fit limitation.

## Life history

Select a human head, open **Aging → Life history**, and choose an example
above each column. Set a shared age and enable **Compare both** to show
two neutral portraits with synchronized age sliders. The main portrait
uses the primary history. Moving a comparison slider is temporary. To
keep a time, set it in the main view or the life history dialog.

Edit the [keyframes](../spec/API.md#life-history) as JSON. Try outdoor work
against hardship and recovery at 55, then at 70. A single key gives a
constant input. **Save** writes both columns, comparison choice and sample
age to `user://life-history.json` for this workshop. **Load** previews the
saved choices. **Apply** updates the portrait. **Clear history** returns to
the current age with the history inputs disabled. The copied example
replays the primary timeline. Changing identity resets the edits.
