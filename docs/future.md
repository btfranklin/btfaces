# Future work

These questions are open. Neither has an implementation schedule.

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
