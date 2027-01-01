# Future work

## Proposed implementation

[Individual aging, procedural hair and fitted headwear](aging-hair-headwear.md)
sets out nine tranches with BTBodies. [Regional aging](controls.md#regional-aging),
[facial volume](controls.md#facial-volume), [creases](controls.md#creases),
[hairstyles](controls.md#hair-studio), [attachment frames](../spec/API.md#head-fittings),
[hair detail](controls.md#portrait-detail), [headwear](../spec/API.md#headwear) and [wind](controls.md#wind-preview) are implemented.
[Hair aging](controls.md#hair-aging) and headwear refitting are available.
Tranche 9 covers environment and life history.
The plan covers fitting, movement and review in both workshops.

## Open questions

- **Family resemblance and inheritance.** How could relatives share some
  [anatomical traits](controls.md#traits) while keeping their own identities
  and independent edits? Today each person is generated independently.
- **Speech animation.** How could timed speech cues combine with
  [expressions, gaze and blinks](../spec/API.md#pose-and-playback)?
  The current portrait clock supports authored poses and idle movement.

## Project boundaries

[BTBodies](architecture.md#using-btbodies) already supplies optional bodies,
clothing and whole-body motion. BTFaces owns the heads, including skulls,
robot optics and their local animation. Each library works independently
with Seedpath. Game-specific integration and ports to other languages
belong in separate projects.

When an idea ships, move its behavior to the [contract](../spec/BEHAVIOR.md)
and relevant guides, update the [index](README.md) and remove it here.
