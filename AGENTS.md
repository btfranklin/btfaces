# Working on BTFaces

- Read the [documentation index](docs/README.md) and [behavior contract](spec/BEHAVIOR.md) first.
- Work on main. Keep runtime and example logic in GDScript. Keep maintainer
  tools outside the add-on. Use public release tags for distribution versions.
- Run `python3 tools/setup.py` once. Preserve installed Seedpath copies.
- Run `python3 tools/check.py` for changes to code, assets, packaging or workflows.
  For documentation alone, run `perfect-doc --no-banner check . --offline`.
- Keep the add-on guide self-contained. Update the index and affected specs
  together. Keep proposals in [future work](docs/future.md) until implemented.
- Change model sources through the compiler. Compare every reference identity
  before updating fixtures. Retain all notices. Use actual Godot output in images.
