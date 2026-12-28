# Model construction and provenance

## Articulated heads

[Robot housings](../addons/btfaces/internal/housing.gd) and optics use
procedural profiles and require no model file. The [skull compiler](../tools/model/skull.gd)
sculpts the cranium and mandible separately and stores each half surface,
indices, ambient shading and the jaw pivot
in `addons/btfaces/data/skull.res`. Its inputs are the dimensions and
shapes in the script. Rebuild it in a disposable checkout with
`godot --headless --script tools/model/skull.gd`. Review the 25 skulls
in the workshop before replacing the packaged resource. The
[skull generator](../addons/btfaces/internal/skull.gd) shapes the bones
and builds the teeth for each identity at runtime.

## Human model

The inputs come from USC Institute for Creative Technologies'
[ICT Face Model Light](https://github.com/USC-ICT/ICT-FaceKit/tree/da5f95a607f5e6b37755b38d3385d7f2853732e5).
The source revision is `da5f95a607f5e6b37755b38d3385d7f2853732e5`.
Keep the [MIT terms](../addons/btfaces/ICT-LICENSE.txt) and
[credits](../addons/btfaces/ICT-CREDITS.txt). The distribution contains
no FLAME assets or comparison portraits.

1. [Import the source](../tools/model/import_ict.py). Read the neutral mesh
   and subtract it from each of 100 identity meshes. Preserve polygon indices
   and group names. See the [source hashes](../tools/model/SOURCES.txt).
2. [Compile the basis](../tools/model/compile_model.py). Drop the four trailing
   eye overlays and keep the first 24,591 vertices. Fit the globes to the lids
   and translate them rigidly under deformation.
3. Evaluate 15 linear landmark measurements on the offsets. QR decomposition
   separates their directions in broad-to-local order. Eigendecomposition
   selects 20 remaining directions with greater weight on the visible face.
   Fix each sign by its largest component.
4. Store the neutral positions as float32 and quantize each field with its
   own float32 scale and three biased bytes per vertex. Recalculate the
   landmark table after quantization.
5. Reflect seven soft-tissue landmarks about the neutral nasal midline.
   Require reciprocal nearest vertices within 0.06 mm and write the
   [source pairs](../addons/btfaces/internal/probes.gd). These correspond
   exactly in the source topology, including a self-pair at the nose.
6. [Pack the resource](../tools/model/pack.gd) with topology, the response
   table and notices. Standard Godot resource exports include it without
   custom file filters. The runtime checks the three data hashes.

## Reproduce the checked model

Use a disposable checkout, Python with NumPy, and Godot 4.7. These commands
replace the checkout's model. The workflow also [reconstructs it independently](../.github/workflows/verify-model.yml).

```sh
set -e
root="$PWD"
work="$(mktemp -d)"
cd "$work"
curl -fLsS -o ict.zip https://codeload.github.com/USC-ICT/ICT-FaceKit/zip/da5f95a607f5e6b37755b38d3385d7f2853732e5
python3 "$root/tools/model/import_ict.py" ict.zip source
OPENBLAS_NUM_THREADS=1 python3 "$root/tools/model/compile_model.py" source
shasum -a 256 -c "$root/tools/model/checksums.txt"
cmp probes.gd "$root/addons/btfaces/internal/probes.gd"
godot --headless --path "$root" --script tools/model/pack.gd -- "$work"
cd "$root"
python3 tools/setup.py
python3 tools/check.py
```

Stop on a checksum mismatch. Review numerical differences and compare the
reference gallery before accepting a model change. Godot resource identifiers
may differ between builds. The [checksums](../tools/model/checksums.txt)
cover the inputs to the packer.

## Rebuild the detail maps

Start with a disposable checkout containing the verified head resource
and installed Seedpath. Use Godot 4.8 and an isolated Python environment.
The reference build used the MIT meshoptimizer Python package 0.2.30a0.
Compiling its native module may require a C++ compiler.

```sh
python3 -m pip install 'meshoptimizer>=0.2.30a0' numpy
godot --headless --import
python3 tools/model/compile_detail.py
shasum -a 256 addons/btfaces/data/detail.res
python3 tools/check.py
```

The [packer](../tools/model/detail.gd) extracts the reference surfaces,
eye rims and vertex positions. The [simplifier](../tools/model/compile_detail.py)
locks landmarks and silhouette anchors, checks the retained indices and
enforces per-surface budgets. The packer writes only maps and notices.
The Godot 4.8 reference SHA-256 is
`e2469dea0cef21a5cd1806b63991df1eaa4ea8f9ee8da380bdf251b192da36ee`.
Check the toolchain if it differs. Repeat the [distance review](comparisons.md#automatic-detail-and-loading)
before accepting changes. End users need neither Python nor meshoptimizer.
