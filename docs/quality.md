# Checks and release procedure

Install Python 3.10 or later, a standard Godot 4.7 or later editor, and
[Perfect Doc](https://github.com/btfranklin/perfect-doc). From the repository root run

```sh
python3 tools/setup.py
python3 tools/check.py --output dist
```

Use `python3 tools/setup.py --archive /path/to/seedpath-godot-0.1.0.zip`
for an offline install of the verified dependency. Existing installations
are left alone. Set `GODOT` to an editor executable to test another build.
The aggregate command runs the offline documentation check. For a prose-only
change use `perfect-doc --no-banner check . --offline`.

The suite imports a clean copy, verifies the deterministic fixtures,
landmark edits, topology and OBJ notices, and exercises workshop controls.
The [fitting checks](../tests/fittings.gd) compare live markers with the skin transform through seeks, resets, age edits and detail changes. They check cap routing, root positions and independent wearers.
The [head checks](../tests/heads.gd) evaluate 25 identities as skulls,
automatically selected robots and each explicit robot layout. They check
distinct shapes, seed replay, mesh bounds, triangle areas, normals and
material ownership. They also check rigid triangle bindings, joint travel,
repeatable seeks and the return to rest. The exported consumer includes
the posed joints and skin weights of every layout in its signature.
The suite packages just the add-on and installs the ZIP with Seedpath in a minimal
project. The signature covers vertex positions, indices, reference coordinates and skin
parameters and the portrait attachments. It must match before and after PCK export. Godot
errors, leaks, failed assertions, missing success markers and timeouts fail
the check. Release archives exclude the workshop, tools and Seedpath.

For [crease formation](comparisons.md#crease-study), inspect all 25
faces in side light and check the pigment range under three lights.
Compare the turn at full speed and frame by frame. Watch the corners
of the eyes, lips and nostrils. Confirm the return to rest. The runtime
tests also check rising depth, side variation, replay after age changes,
regional isolation and the neutral mesh.

The [detail checks](../tests/detail.gd) cover all four mesh budgets,
vertex attributes, camera projection, hysteresis, pose continuity,
edit snapshots, cancellation, eviction and independent materials.
Rebuild changed [detail maps](model.md#rebuild-the-detail-maps) in a
separate checkout. Use the [loading and draw probes](comparisons.md#automatic-detail-and-loading)
to compare costs outside the correctness suite.

For a matched review of all 25 people, follow the [comparison guide](comparisons.md).
For workshop publicity images, use the reference gallery and compare profiles, lips,
eyelids, winding and the neck join. Run `godot --audio-driver Dummy --script tools/capture.gd`
with a graphical display in a disposable checkout to regenerate review
images. Check the output before replacing published media.

Use the [facial volume study](comparisons.md#facial-volume-study) for
changes to the cheek, jaw, throat or mouth interior. Inspect the expression
close-ups even when all neutral skin triangles pass.

## GitHub setup

The admin command `python3 tools/configure_github.py` applies and verifies
the settings for **btfranklin/btfaces** with an authenticated GitHub CLI.
It sets the description, merge options, repository features, topics and
default Actions permissions. Review the script before running it. Verify
that main has no branch protection. Upload the
[social preview](../.github/social%20preview/btfaces_social_preview.jpg) under
repository settings.

Set `OPENAI_API_KEY` in the repository's Actions secrets. Run the
[Create Draft Release workflow](../.github/workflows/create-draft-release.yml)
manually to check that the secret is available. This check also runs when
the workflow changes on main. It never prints the key or creates a release.

## Future release

1. Confirm the main branch checks on Godot 4.7, the newest stable 4.7 patch
   and the newest stable 4.8 patch. Review the [installation guide](../addons/btfaces/README.md).
2. When approved, push a public tag of the form `vX.Y.Z`. Only a tag push
   starts the release jobs. After the matrix passes, the release job uses
   [Release Notes Scribe](https://github.com/btfranklin/release-notes-scribe)
   to generate notes from the repository changes and GitHub release notes.
   It creates a GitHub draft and attaches the verified
   `btfaces-godot-X.Y.Z.zip` from the 4.8 job. Only the release job has
   write access to repository contents.
3. Check the draft text and inspect the attached ZIP. Test that exact
   archive in an empty project with Seedpath installed separately. Publish
   only after review. Follow the [Store checklist](store.md) separately.
