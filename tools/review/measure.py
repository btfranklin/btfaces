"""Compare fixed BTFaces casts in millimeters. Requires NumPy.

Run measure.py STAGE [ORIGINAL] [--require-gain] after capturing geometry.
Each fit uses the same neutral mask. A region is measured after the full face
fit, so moving a nose relative to the cheeks remains a measurable change.
"""

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

VERTICES = 24591
CASTS = {
    "port": [f"port/{i:02d}" for i in range(25)],
    "check": [f"check/{i:03d}" for i in range(100)],
}


def masks(reference):
    # Only M_Face uses positions 0..9408. Exclude the back, ears, neck,
    # forehead above the brow region, both eye openings and inner lip folds.
    # All dimensions are mm relative to the midpoint of the eye centers.
    x, y, z = reference[:9409].T
    x = np.abs(x)
    skin = (x <= 72) & (y >= -115) & (y <= 35) & (z < 34) & (z < 34 + 1.5 * (y + 80))
    eyes = ((x - 31) / 19) ** 2 + (y / 9) ** 2 < 1
    inner_lips = (x < 26) & (y < -58) & (y > -80) & (z > -33.6 + 0.019 * x**2)
    indices = np.flatnonzero(skin & ~eyes & ~inner_lips)
    x, y = x[indices], y[indices]
    regions = {
        "brow_sockets": (x >= 12) & (y >= -12),
        "cheeks": (x > 21) & (y < -12) & (y >= -54),
        "jaw_angle": (x > 29) & (y < -54),
        "chin": (x <= 29) & (y <= -81),
        "nasal_bridge": (x < 12) & (y >= -29) & (y < 10),
        "nose_tip": (x < 9) & (y < -29) & (y >= -44),
        "nostrils": (x >= 9) & (x <= 21) & (y < -29) & (y >= -52),
        "philtrum": (x <= 10) & (y < -49) & (y > -61),
        "lip_outline": (x <= 25) & (y <= -61) & (y >= -80),
    }
    if not all(mask.any() for mask in regions.values()):
        raise ValueError("Empty region. Check source order, units and centering.")
    return indices, regions


def center(points):
    centered = points - points.mean(axis=-2, keepdims=True)
    radius = np.sqrt(np.mean(np.sum(centered**2, axis=-1), axis=-1))
    if np.any(radius <= 0):
        raise ValueError("Collapsed face")
    return centered, radius


def normalize(points, reference_radius):
    centered, radius = center(points)
    return centered * (reference_radius / radius)[..., None, None]


def squared_error(a, b):
    # Kabsch alignment of corresponding row vectors. Disallow reflections.
    u, _, vt = np.linalg.svd(a.T @ b)
    if np.linalg.det(u @ vt) < 0:
        u[:, -1] *= -1
    delta = a @ (u @ vt) - b
    return np.einsum("ij,ij->i", delta, delta)


def spread(values):
    keys = ("min", "p10", "median", "p90", "max")
    return dict(zip(keys, np.percentile(values, [0, 10, 50, 90, 100]).tolist()))


def clamps(controls):
    result = {}
    for key in controls[0]:
        column = np.array([row[key] for row in controls], dtype=float)
        if not np.isfinite(column).all() or np.any(np.abs(column) > 2.10002):
            raise ValueError(f"Invalid slider values for {key}")
        result[key] = {"low": int((column <= -2.09998).sum()),
                       "high": int((column >= 2.09998).sum())}
    return result


def measure(ids, points, controls, regions):
    n = len(ids)
    left, right = np.triu_indices(n, 1)
    distances = np.full((n, n), np.inf)
    regional = {key: [] for key in regions}
    for i, j in zip(left, right):
        error = squared_error(points[i], points[j])
        distances[i, j] = distances[j, i] = np.sqrt(error.mean())
        for key, region in regions.items():
            regional[key].append(np.sqrt(error[region].mean()))
    if np.any(distances[left, right] < 1e-6):
        raise ValueError("Repeated face after alignment")
    nearest = distances.argmin(axis=1)
    closest = np.argsort(distances[left, right])[:5]
    return {
        "count": n,
        "pairs": len(left),
        "pair_mm": spread(distances[left, right]),
        "nearest_mm": spread(distances.min(axis=1)),
        "closest": [[ids[left[k]], ids[right[k]], distances[left[k], right[k]]] for k in closest],
        "neighbors": {ids[i]: [ids[j], distances[i, j]] for i, j in enumerate(nearest)},
        "regional_pair_mm": {key: spread(values) for key, values in regional.items()},
        "slider_limit_counts": clamps(controls),
    }


def positions(path, count):
    values = np.fromfile(path, dtype="<f4").reshape(count, VERTICES, 3)
    if not np.isfinite(values).all():
        raise ValueError(f"Nonfinite position in {path}")
    return values


def contour_dimensions(heads, reference):
    """Absolute millimeters in the eye-centered frame, outside the face fit."""
    x, y, z = reference.T
    helix = (np.abs(x) > 86) & (z > 75) & (z < 100) & (y > -36) & (y < 3)
    temple = (np.abs(x) > 65) & (z > 48) & (z < 60) & (y > -36) & (y < 3)
    rear = (z > 160) & (y > -25) & (y < 45)
    projection = np.zeros(len(heads))
    for side in (x < 0, x > 0):
        if not (helix & side).any() or not (temple & side).any() or not rear.any():
            raise ValueError("Missing contour landmarks in reference")
        outer = np.abs(heads[:, helix & side, 0]).mean(axis=1)
        base = np.abs(heads[:, temple & side, 0]).mean(axis=1)
        projection += .5 * (outer - base)
    return {"ear_projection": projection * 1000,
            "skull_depth": heads[:, rear, 2].mean(axis=1) * 1000}


def report(folder, reference):
    indices, regions = masks(reference)
    _, radius = center(reference[indices])
    total = sum(map(len, CASTS.values()))
    heads = positions(folder / "vertices.bin", total)
    points = normalize(heads[:, indices].astype(float), radius)
    dimensions = contour_dimensions(heads, reference)
    controls = json.loads((folder / "values.json").read_text())
    if len(controls) != total:
        raise ValueError(f"Expected {total} control records")
    result = {
        "mask_vertices": len(indices),
        "mask_sha256": hashlib.sha256(indices.astype("<u4").tobytes()).hexdigest(),
        "region_vertices": {name: int(mask.sum()) for name, mask in regions.items()},
        "reference_rms_radius_mm": radius,
    }
    start = 0
    for name, ids in CASTS.items():
        rows = slice(start, start + len(ids))
        result[name] = measure(ids, points[rows], controls[rows], regions)
        result[name]["dimensions_mm"] = {
            key: {"spread": spread(values[rows]), "by_id": dict(zip(ids, values[rows].tolist()))}
            for key, values in dimensions.items()
        }
        start += len(ids)
    return result, points


def compare(current, original, points, before):
    start = 0
    for name, ids in CASTS.items():
        a, b = current[name], original[name]
        changes = {}
        for i, key in enumerate(ids, start):
            changes[key] = np.sqrt(squared_error(points[i], before[i]).mean())
        # Hold both the old and new closest pairs fixed across the comparison.
        pairs = {}
        for left, right, _ in b["closest"] + a["closest"]:
            i, j = start + ids.index(left), start + ids.index(right)
            old, new = (np.sqrt(squared_error(cast[i], cast[j]).mean()) for cast in (before, points))
            pairs[left + " " + right] = {"before": old, "after": new, "delta": new - old}
        start += len(ids)
        a["change_from_original"] = {
            "closest_pairs_mm": pairs,
            "dimension_delta_mm": {
                key: spread([row["by_id"][i] - b["dimensions_mm"][key]["by_id"][i] for i in ids])
                for key, row in a["dimensions_mm"].items()
            },
            "median_nearest_mm": a["nearest_mm"]["median"] - b["nearest_mm"]["median"],
            "median_pair_mm": a["pair_mm"]["median"] - b["pair_mm"]["median"],
            "largest_identity_changes_mm": sorted(changes.items(), key=lambda row: -row[1])[:5],
            "regional_median_mm": {
                key: values["median"] - b["regional_pair_mm"][key]["median"]
                for key, values in a["regional_pair_mm"].items()
            },
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    parser.add_argument("original", nargs="?", type=Path)
    parser.add_argument("--require-gain", action="store_true", help="Require both nearest medians to increase")
    args = parser.parse_args()
    if args.require_gain and not args.original:
        parser.error("--require-gain needs an original capture")
    reference = positions((args.original or args.stage) / "reference.bin", 1)[0].astype(float) * 1000
    result, points = report(args.stage, reference)
    if args.original:
        original, before = report(args.original, reference)
        compare(result, original, points, before)
        zero = args.stage / "zero.bin"
        if zero.exists():
            total = sum(map(len, CASTS.values()))
            if not np.array_equal(positions(zero, total), positions(args.original / "vertices.bin", total)):
                raise SystemExit("Zero contour strength changed the preceding neutral geometry")
            result["zero_strength_matches_previous"] = True
    pairs = [[CASTS["port"].index(a), CASTS["port"].index(b)] for a, b, _ in result["port"]["closest"]]
    (args.stage / "metrics.json").write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    (args.stage / "pairs.json").write_text(json.dumps(pairs) + "\n")
    for name in CASTS:
        data = result[name]
        line = (f"{name}: {data['pairs']} pairs, median {data['pair_mm']['median']:.4f} mm, "
                f"nearest median {data['nearest_mm']['median']:.4f} mm")
        if args.original:
            line += f" ({data['change_from_original']['median_nearest_mm']:+.4f} mm)"
        print(line)
    print("Closest port pairs", pairs)
    if args.require_gain and any(result[k]["change_from_original"]["median_nearest_mm"] <= 0 for k in CASTS):
        raise SystemExit("Nearest median did not increase in both casts")


if __name__ == "__main__":
    main()
