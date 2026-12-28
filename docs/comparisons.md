# Compare generated faces

Use a standard Godot editor with a working display, Python 3.10 or later,
NumPy and Pillow 10.1 or later. Run [setup](quality.md) first. The review
tools stay outside the add-on and the package checks run without a GPU.
Use a fresh temporary directory for the working files and a new destination
for the review. These commands use the original library as an example.

```sh
work=$(mktemp -d)
mkdir "$work/source"
git archive e86dbb5 addons/btfaces tests | tar -x -C "$work/source"
cp -R addons/seedpath "$work/source/addons/"
python3 tools/review/capture.py "$work/original" --label Original --source "$work/source"
python3 tools/review/capture.py "$work/current" --label Current
python3 tools/review/test_measure.py
python3 tools/review/measure.py "$work/original"
python3 tools/review/measure.py "$work/current" "$work/original" --require-gain
python3 tools/review/bundle.py "$work/review" "$work/original" "$work/current"
```

Save the ZIP and any working captures needed for later comparisons before
cleaning up. Pass more capture directories between original and current in
chronological order to include intermediate stages. Open the extracted
`index.html` offline. Inspect each pair at full size, including the five
closest pairs in front and profile. Native small portraits are separate
renders. The main views use the same workshop camera, lights and neutral
background. Fixed shifts for each angle keep necks inside the frame.

Each capture isolates the specified add-on and its installed Seedpath with
the current studio. The manifest records a digest of the runtime files
(excluding editor UIDs), model, fixtures, renderer, studio and each frame.
Use the same machine and setup on both sides. Never point the output at
existing work. Use the [review procedure](face-design.md#rendered-comparison)
for the complete handoff.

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
