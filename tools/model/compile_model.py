"""Compile ICT Face Model Light into a landmark-conditioned Godot model."""
from pathlib import Path
import sys
import numpy as np

ROOT = Path.cwd()
# Mesh ordering is fixed by the source OBJ. Drop the four trailing eye overlays.
COUNT = 24591
DETAILS = 20
EYES = ((21451, 23021), (23021, COUNT))


def measurements(v):
    """Linear measurements in cm. Landmarks are zero-based ICT indices."""
    x, y, z = v.transpose(2, 1, 0)

    def average(coord, a, b):
        return (coord[a] + coord[b]) * .5

    upper = average(y, 3265, 1045)
    lower = average(y, 3730, 1516)
    level = (upper + lower) * .5
    return {
        "width": x[2480] - x[239],
        "length": level - y[965],
        "jaw": x[2987] - x[746],
        "chin": z[964] - z[4],
        "cheeks": average(z, 4341, 2148) - z[1358],
        "spacing": average(x, 3265, 3730) - average(x, 1045, 1516),
        "opening": upper - lower,
        "tilt": average(y, 2810, 569) - average(y, 3135, 894),
        "brow": average(z, 2362, 121) - average(z, 3265, 1045),
        "nose_length": level - y[4841],
        "nose_width": x[5312] - x[4853],
        "nose_tip": z[4841] - z[1358],
        "mouth": x[6128] - x[5623],
        "lips": y[5525] - y[5945],
        "lip_gap": y[5526] - y[5517],
    }


def fit_eyes(v):
    # Keep both globes rigid, centered behind the corresponding opening.
    # The upper lid overlaps more iris than the lower. Preserve lateral tilt.
    for (start, end), top, bottom, sign in zip(EYES, (3265, 1045), (3730, 1516), (1, -1)):
        base = v[0, start:end]
        center = (base.max(0) + base.min(0)) / 2
        lid = (v[:, top] + v[:, bottom]) / 2
        shift = lid.copy()
        shift[0] = lid[0] + [sign * .018, .051, -1.55] - center
        v[0, start:end] += shift[0]
        v[1:, start:end] = shift[1:, None, :]


def compile_model(folder):
    raw = np.fromfile(folder / "basis.bin", "<f4").reshape(101, 26719, 3)
    v = raw[:, :COUNT].astype(float)
    assert np.isfinite(v).all()
    fit_eyes(v)
    fields = v[1:].reshape(100, -1)
    measures = measurements(v)
    effects = np.array(list(measures.values()))[:, 1:]
    # Orthogonalize broad-to-local. A later slider cannot move earlier
    # measurements. Earlier sliders retain the correlated anatomical changes.
    q, r = np.linalg.qr(effects.T, mode='complete')
    k = len(measures)
    anatomical = q[:, :k] * np.sign(r.diagonal())
    residual = q[:, k:].T @ fields
    # Keep the leading remaining directions, giving the visible face priority.
    weights = np.ones(COUNT)
    weights[9409:] = .15
    weights[21451:] = 0
    weighted = residual * np.repeat(weights, 3)
    values, axes = np.linalg.eigh(weighted @ weighted.T)
    detail = axes[:, -DETAILS:][:, ::-1].T @ residual
    # Fix the arbitrary signs so repeated builds sample the same identities.
    detail *= np.sign(detail[np.arange(DETAILS), np.argmax(abs(detail), axis=1)])[:, None]
    controls = np.vstack([anatomical.T @ fields, detail])
    response = effects @ anatomical
    scales = np.max(abs(controls), axis=1) / 127.
    quantized = np.rint(controls / scales[:, None]).astype(int)
    decoded = quantized * scales[:, None]
    error = np.linalg.norm((decoded-controls).reshape(len(controls), COUNT, 3), axis=2)
    print("RMS accumulated position error for unit-variance coefficients (mm)",
          10 * np.sqrt(np.square(error).sum(0).mean()))
    print("Face-weighted residual energy retained", values[-DETAILS:].sum() / values.sum())
    with (ROOT / "shape.bin").open("wb") as f:
        v[0].astype('<f4').tofile(f)
        for scale, block in zip(scales, quantized):
            np.array([scale], '<f4').tofile(f)
            (block + 128).astype('u1').tofile(f)
    # Store measured responses after quantization for lid and lip limits.
    quant = np.vstack([v[:1], decoded.reshape(-1, COUNT, 3)])
    table = measurements(quant)
    import json
    (ROOT / 'landmarks.json').write_text(json.dumps(
        {name: np.round(row, 8).tolist() for name, row in table.items()}, indent=1)+'\n')
    for i, (name, row) in enumerate(table.items()):
        print(name, round(row[0], 3),round(response[i, i], 3),np.round(response[i,:i],2))
    faces = (folder / 'faces.txt').read_text().split('g M_LacrimalFluid')[0]
    assert max(int(p) for line in faces.splitlines() if line.startswith('f ')
               for p in line.split()[1:]) == COUNT
    (ROOT / 'faces.txt').write_text(faces)


if __name__ == '__main__':
    compile_model(Path(sys.argv[1]))
