"""Rebuild data/detail.res in a set-up BTFaces checkout using NumPy and
meshoptimizer (MIT). The distributed maps contain only indices from ICT
Face Model Light. Reproduce with meshoptimizer 0.2.30a0 and Godot 4.8.
"""
import ctypes as c
import os
from pathlib import Path
import subprocess
import tempfile

import meshoptimizer
from meshoptimizer._loader import lib
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
BUDGETS = [(12000, 640, 1250, 1130, 920), (3090, 150, 220, 290, 200), (750, 44, 44, 100, 48)]
LANDMARKS = [239, 2480, 965, 2987, 746, 4841, 5312, 4853, 5526, 5517, 1045, 1516,
             121, 4, 964, 2148, 1358, 3265, 2810, 569, 3135, 894, 5623, 5525, 5945,
             6128, 3730, 2362, 4341]

# The Python binding omits this function's argument types. Specify the
# native prototype explicitly so size_t arguments use the platform width.
lib.meshopt_simplifyWithAttributes.argtypes = [
    c.c_void_p, c.c_void_p, c.c_size_t, c.c_void_p, c.c_size_t, c.c_size_t,
    c.c_void_p, c.c_size_t, c.c_void_p, c.c_size_t, c.c_void_p, c.c_size_t,
    c.c_float, c.c_uint, c.c_void_p,
]
lib.meshopt_simplifyWithAttributes.restype = c.c_size_t


def reduce_surface(points, rims, source, triangles, group, level, budget):
    xyz = points[source] * 1000.0
    x, y, z = xyz.T
    locks = np.zeros(len(source), np.uint8)
    if group == 0:
        # Anchor eyelid, nose, lip and jaw measurements and the silhouette.
        fixed = LANDMARKS + rims[:, ::level if level < 3 else 4].ravel().tolist()
        locks[np.isin(source, fixed)] = 1
        for axis in [x, -x, y, -y, z, -z]:
            locks[axis.argmax()] = 1
        for side in [x < 0, x > 0]:
            ear = np.flatnonzero(side & (y > -55) & (y < 8))
            locks[ear[np.abs(x[ear]).argmax()]] = 1
        if level == 1:
            locks[y < -180] = 1
    if group == 2 and level > 1:
        # Rear molars are occluded even at maximum permitted jaw opening.
        visible = np.abs(x) < (20 if level == 2 else 14)
        triangles = triangles[np.all(visible[triangles], axis=1)]
    if group == 3:
        # Keep each eye assembly's bounding-box center exactly unchanged.
        for side in [x < 0, x > 0]:
            indices = np.flatnonzero(side)
            locks[indices[xyz[side].argmin(axis=0)]] = 1
            locks[indices[xyz[side].argmax(axis=0)]] = 1
    destination = np.empty(triangles.size, np.uint32)
    count = meshoptimizer.simplify_with_attributes(
        destination, triangles.ravel(), xyz, np.zeros((len(xyz), 1), np.float32),
        np.ones(1, np.float32), vertex_lock=locks, target_index_count=budget * 3,
        target_error=1.0,
    )
    kept, indices = np.unique(destination[:count], return_inverse=True)
    if count == 0 or count > budget * 3 or not np.isin(np.flatnonzero(locks), kept).all():
        raise ValueError(f"Invalid budget or anchors for level {level} surface {group}")
    return kept, indices


def read_array(file):
    size = np.fromfile(file, "<u4", 1).item()
    return np.fromfile(file, "<u4", size)


def main():
    command = [os.environ.get("GODOT", "godot"), "--headless", "--script", "tools/model/detail.gd", "--"]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "reference.bin"
        subprocess.run([*command, "extract", path], check=True, cwd=ROOT)
        with path.open("rb") as file:
            points = np.fromfile(file, "<f4", 24591 * 3).reshape(-1, 3)
            rims = np.fromfile(file, "<u4", 92).reshape(2, -1)
            surfaces = [(read_array(file), read_array(file).reshape(-1, 3)) for _ in range(5)]
        with path.open("wb") as file:
            for level, limits in enumerate(BUDGETS, 1):
                counts = []
                for group, (source, triangles) in enumerate(surfaces):
                    kept, indices = reduce_surface(points, rims, source, triangles, group, level, limits[group])
                    counts.append(indices.size // 3)
                    for array in (kept, indices):
                        np.array([array.size], "<u4").tofile(file)
                        array.astype("<u4").tofile(file)
                print(f"Level {level}: {counts} = {sum(counts)} triangles")
        subprocess.run([*command, "pack", path], check=True, cwd=ROOT)


if __name__ == "__main__":
    main()
