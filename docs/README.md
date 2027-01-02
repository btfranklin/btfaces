# BTFaces guides

## Use BTFaces

[Install BTFaces](../addons/btfaces/README.md) in a game or
[run the workshop](../README.md#try-the-workshop) to inspect the 25 reference
identities. The [public API](../spec/API.md) covers inputs, ownership and
errors. The [generation contract](../spec/BEHAVIOR.md) defines what the
same seed reproduces.

| Task | Start here | How it works |
| --- | --- | --- |
| Share an identity and match skin or robot finishes | [Resolve once](../spec/API.md#resolved-identities) | [Snapshot rules](../spec/BEHAVIOR.md#shared-identity) and [robot colors](../spec/API.md#head-types) |
| Choose a human, skull or robot | [Head types](../spec/API.md#head-types) | [Generation paths](architecture.md#generation-paths) |
| Generate a child or teenager | [Age in years](controls.md#traits) | [Childhood and adolescence](architecture.md#childhood-and-adolescence) |
| Age an adult | [Regional aging](controls.md#regional-aging), [facial volume](controls.md#facial-volume) and [creases](controls.md#creases) | [Adult aging](architecture.md#adult-aging) and [skin shading](architecture.md#skin) |
| Compare masculine and feminine profiles | [Facial profile](controls.md#facial-profile) | [Matched views](comparisons.md#facial-profiles) |
| Shape a human face | [Measurements, age and contours](controls.md) | [Human heads](../spec/BEHAVIOR.md#human-heads) |
| Change hair, brows or lashes | [Grooming](controls.md#grooming) | [Portrait layers](../spec/API.md#portrait-layers) |
| Cut, gather and pin hair | [Hair studio](controls.md#hair-studio) | [Guide construction](architecture.md#scalp-and-facial-hair) |
| Fit a cap or supply a garment | [Headwear](../spec/API.md#headwear) and [staged fitting](../spec/API.md#prepare-fitted-hair) | [Try a cap](controls.md#trying-a-cap) |
| Fit a hat, glasses or earrings | [Head fittings](../spec/API.md#head-fittings) | [Attachment frames](../spec/BEHAVIOR.md#head-fittings) |
| Choose a hair loss pattern or age hair and brows | [Hair aging](controls.md#hair-aging) and [fields](../spec/API.md#hair-aging) | [Sampling](../spec/BEHAVIOR.md#hair-aging) and [fixed cuts](comparisons.md#hair-aging-comparisons) |
| Move hair in wind | [Wind preview](controls.md#wind-preview) and [input](../spec/API.md#hair-motion) | [Motion](../spec/BEHAVIOR.md#hair-motion) and [wind comparisons](comparisons.md#wind-comparisons) |
| Compare two life histories | [Aging panel](controls.md#life-history) and [inputs](../spec/API.md#life-history) | [Contract](../spec/BEHAVIOR.md#life-history) and [reviews](comparisons.md#life-history-comparisons) |
| Animate a portrait | [Pose controls](controls.md#pose) | [Timing and overrides](../spec/BEHAVIOR.md#motion) |
| Open a jaw or drive robot optics | [Head motion](../spec/API.md#head-motion) | [Skull and ten robot mechanisms](../spec/BEHAVIOR.md#articulated-heads) |
| Attach a head to a character | [Using BTHumanoids](architecture.md#using-bthumanoids) | [Fit a custom collar](../spec/API.md#attaching-a-portrait-to-a-body) |
| Prepare a cast from seeds or snapshots, or zoom the camera | [Detail and loading](../spec/API.md#detail-and-loading) | [Pixel thresholds](controls.md#portrait-detail) and [reuse](architecture.md#loading-and-reuse) and [loading measurements](comparisons.md#automatic-detail-and-loading) |

## Inspect and maintain the library

- [Architecture and performance](architecture.md) explains deformation,
  materials, attachments and runtime costs.
- [Model sources and reconstruction](model.md) covers provenance, notices,
  model compilation and detail maps.
- [Compare generated faces](comparisons.md) covers native portrait sizes,
  [measurements](comparisons.md#reading-the-measurements), the [lifetime comparison](comparisons.md#lifetime-comparison),
  [hair studies](comparisons.md#hair-and-fittings) and [hair detail and cost](comparisons.md#hair-detail-and-cost).
  See also [headwear comparisons](comparisons.md#headwear-comparisons).
- [Render all ten robot layouts](comparisons.md#robot-heads) or
  [inspect the mechanisms and jaw in motion](comparisons.md#head-motion).
- [Quality checks and release procedure](quality.md) covers development,
  packaging, repository settings and releases.

## Proposals and distribution

- [Future work](future.md) lists open ideas and the scope of this library.
- [Godot Asset Store preparation](store.md) contains draft listing copy and a submission checklist.

## Completed designs

These documents preserve the original targets and experiments. Use the
[implementation guide](architecture.md#human-portrait-pipeline) for current behavior.

- [Individual aging, procedural hair and fitted headwear](aging-hair-headwear.md)
  records the joint design with BTHumanoids and [review of all nine stages](comparisons.md#all-nine-stages).
- [Five improvements to generated faces](face-design.md) covered individuality, eyelids, aging, asymmetry and skin.
- [Recognizable portraits in motion](portrait-design.md) covered grooming, contours, expression, detail and loading.
