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
It packages just the add-on and installs the ZIP with Seedpath in a minimal
project. The mesh signature must match before and after PCK export. Godot
errors, leaks, failed assertions, missing success markers and timeouts fail
the check. Release archives exclude the workshop, tools and Seedpath.

For visual review, use the reference gallery and compare profiles, lips,
eyelids, winding and the neck join. Run `godot --audio-driver Dummy --script tools/capture.gd`
with a graphical display in a disposable checkout to regenerate review
images. Check the output before replacing published media.

## GitHub setup

The admin command `python3 tools/configure_github.py` applies and verifies
the settings for **btfranklin/btfaces** with an authenticated GitHub CLI.
It sets the description, merge options, repository features, topics and
default Actions permissions. Review the script before running it. Verify
that main has no branch protection. Upload the
[social preview](../.github/social%20preview/btfaces_social_preview.jpg) under
repository settings.

## Future release

1. Confirm the main branch checks on Godot 4.7, the newest stable 4.7 patch
   and the newest stable 4.8 patch. Review the [installation guide](../addons/btfaces/README.md).
2. When approved, push a public tag of the form `vX.Y.Z`. The
   [draft workflow](../.github/workflows/prepare-draft.yml) reruns
   the matrix, collects commit subjects since the previous tag and bundles the verified
   `btfaces-godot-X.Y.Z.zip` from the 4.8 job with `notes.md` as the
   `draft-materials` artifact. The workflow has read-only repository access.
   Download the artifact. Create a GitHub draft for that tag, paste the notes
   and attach the unchanged inner ZIP.
3. Check the draft text and inspect the attached ZIP. Test that exact
   archive in an empty project with Seedpath installed separately. Publish
   only after review. Follow the [Store checklist](store.md) separately.
