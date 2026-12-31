"""Measure paired skin samples and cut horizontal cheek and jaw sections in millimeters."""

import argparse
import csv
import json
from pathlib import Path

import numpy as np

LANDMARKS = {"temple": 430, "under_eye": 1082, "pad": 2170, "lower_cheek": 356,
             "jowl": 772, "chin": 452, "throat": 1683}
AGES = (25, 40, 55, 70, 85)
PATTERNS = ("off", "retained", "angular", "descended")
ANGLES = ("front", "quarter", "profile")


def points(path, count=14062):
    data = np.fromfile(path, "<f4").reshape((-1, count, 3)).astype(float) * 1000
    if not np.isfinite(data).all():
        raise ValueError(f"Invalid vertices at {path}")
    return data


def normals(vertices, triangles):
    a, b, c = vertices[triangles].transpose(1, 0, 2)
    return np.cross(a - b, a - c)


def scan(report, case, key, triangles, original, changed):
    a = normals(original, triangles)
    b = normals(changed, triangles)
    ratio = (a * b).sum(axis=1) / (a * a).sum(axis=1)
    if not np.isfinite(ratio).all() or ratio.min() <= 0:
        raise ValueError(f"{case} {key} folded skin at {triangles[ratio.argmin()]}")
    row = report.setdefault(case, {"samples": 0, "min_projected_area": 1., "max_mm": 0.})
    row["samples"] += 1
    if ratio.min() < row["min_projected_area"]:
        row.update(min_projected_area=float(ratio.min()), triangle=triangles[ratio.argmin()].tolist(), subject=key)
    delta = np.linalg.norm(changed - original, axis=1)
    if delta.max() > row["max_mm"]:
        row.update(max_mm=float(delta.max()), peak_index=int(delta.argmax()), peak_subject=key)


def section(vertices, triangles, y):
    # Intersect all triangles with the plane. A horizontal ray enters the face
    # at the least Z value. This skips the mouth cavity and rear skull.
    tri = vertices[triangles]
    dy = tri[:, :, 1] - y
    cut = tri[(dy.min(axis=1) <= 0) & (dy.max(axis=1) > 0)]
    edge = np.roll(cut, -1, axis=1)
    crossing = (cut[:, :, 1] > y) != (edge[:, :, 1] > y)
    a, b = cut[crossing], edge[crossing]
    ratio = (y - a[:, 1]) / (b[:, 1] - a[:, 1])
    lines = (a + ratio[:, None] * (b - a)).reshape(-1, 2, 3)
    for x in range(-60, 61, 2):
        span = lines[:, :, 0]
        hits = lines[(span.min(axis=1) <= x) & (span.max(axis=1) > x)]
        if len(hits):
            a, b = hits[:, 0], hits[:, 1]
            t = (x - a[:, 0]) / (b[:, 0] - a[:, 0])
            yield x, float(-(a[:, 2] + t * (b[:, 2] - a[:, 2])).min())


def frown_offset(rest):
    # Negative smile in pose.gdshaderinc. Check the corner pull with the
    # jaw closed. The region of interest sits above the moving lip rim.
    x, y, z = rest.T

    def smooth(t):
        t = t.clip(0., 1.)
        return t * t * (3. - 2. * t)

    corner = np.exp(-((abs(x) - 24.) / 18.)**2 - ((y + 68.) / 21.)**2)
    weight = corner * smooth(abs(x) / 19.) * (1. - smooth((z - 15.) / 34.))
    return -weight[:, None] * np.column_stack((5. * np.sign(x), np.full_like(y, 5.8), np.full_like(y, 2.6)))


def gum_clearance(points, triangles, offset):
    # Project each lateral upper gum vertex onto the front skin in the same
    # orthographic view as contact.gd. This samples the rim, not all edges.
    gum = points[14062:]
    x, y, z = gum.T
    rim = gum[(z < 0.) & (y > -60.) & (y < -40.) & (abs(x) > 12.)]
    tri = (points[:9409] + offset)[triangles]
    tri = tri[(tri[:, :, 2].min(axis=1) < 3.) & (tri[:, :, 1].min(axis=1) < -40.)
              & (tri[:, :, 1].max(axis=1) > -60.)]
    a, b, c = tri.transpose(1, 0, 2)
    b, c = b - a, c - a

    def cross(u, v):
        return u[..., 0] * v[..., 1] - u[..., 1] * v[..., 0]

    area = cross(b, c)
    valid = abs(area) > 1e-10
    delta = rim[:, None] - a[valid]
    u = cross(delta, c[valid]) / area[valid]
    v = cross(b[valid], delta) / area[valid]
    front = a[valid, 2] + b[valid, 2] * u + c[valid, 2] * v
    front[(u < 0.) | (v < 0.) | (u + v > 1.)] = np.inf
    return float((rim[:, 2] - front.min(axis=1)).min())


def stress(source, triangles):
    rest = points(source / "reference.bin", 24591)[0, :9409]
    frown = frown_offset(rest)
    face = triangles[triangles.max(axis=1) < 9409]
    report = {"triangles": len(triangles)}
    for i in range(125):
        key = f"port-{i:02}" if i < 25 else f"check-{i-25:03}"
        data = points(source / "tissue" / (key + ".bin"), 17039)
        adult, off, on, full, low, high, mixed = data[:, :14062]
        for index, name in ((2, "seeded"), (4, "low"), (6, "mixed")):
            for pose, offset in (("neutral", 0.), ("frown", frown)):
                gap = gum_clearance(data[index], face, offset)
                if not np.isfinite(gap) or gap <= 0:
                    raise ValueError(f"Exposed gum at {key} {name} {pose}, depth {gap} mm")
                row = report.setdefault("gum_" + name + "_" + pose, {"samples": 0, "min_mm": 100.})
                row["samples"] += 1
                if gap < row["min_mm"]:
                    row.update(min_mm=gap, subject=key)
        for case, a, b in (("adult_to_senior", adult, off), ("seeded", off, on),
                           ("low", full, low), ("high", full, high), ("mixed", full, mixed)):
            scan(report, case, key, triangles, a, b)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    before, after = args.before / "clay", args.after / "clay"
    triangles = np.fromfile(before / "triangles.bin", "<i4").reshape(-1, 3)
    if not np.array_equal(triangles.ravel(), np.fromfile(after / "triangles.bin", "<i4")):
        raise ValueError("Inconsistent skin topology")
    report = stress(args.after, triangles)
    print(json.dumps(report, indent=2), flush=True)
    (args.after / "stress.json").write_text(json.dumps(report, indent=2) + "\n")
    keys = [f"{i:02}-{age}" for age in AGES for i in range(25)]
    with (args.after / "landmarks.csv").open("w") as lm, (args.after / "sections.csv").open("w") as sc:
        landmarks, sections = csv.writer(lm), csv.writer(sc)
        landmarks.writerow(("sample", "landmark", "vertex", "right_mm", "up_mm", "forward_mm"))
        sections.writerow(("sample", "height_mm", "x_mm", "before_forward_mm", "after_forward_mm", "delta_mm"))
        for key in keys + list(PATTERNS):
            first = before / (key + ".bin") if key in keys else after / "off.bin"
            a, = points(first)
            b, = points(after / (key + ".bin"))
            scan(report, "matched", key, triangles, a, b)
            for name, index in LANDMARKS.items():
                delta = (b[index] - a[index]) * [1, 1, -1]
                landmarks.writerow((key, name, index, *np.round(delta, 5)))
            for y in (-30, -52, -85):
                pre, post = (dict(section(v, triangles, y)) for v in (a, b))
                for x in sorted(pre.keys() & post.keys()):
                    sections.writerow((key, y, x, round(pre[x], 5), round(post[x], 5), round(post[x] - pre[x], 5)))
    (args.after / "stress.json").write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
