"""Render one revision in isolation. Run with an actual display and GL renderer."""

import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ENGINE = os.environ.get("GODOT", "godot")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def fingerprint(root):
    files = [p for p in sorted(root.rglob("*")) if p.is_file() and p.suffix != ".uid"]
    return sha256("".join(f"{p.relative_to(root)} {digest(p)}\n" for p in files).encode()).hexdigest()


def describe(project, output, label, graphics):
    cast = json.loads((output / "identities.json").read_text())
    if list(cast) != [f"port/{i:02}" for i in range(25)]:
        raise ValueError("Incomplete reference cast")
    source = project / "addons/btfaces"
    seedpath = project / "addons/seedpath"
    manifest = dict(
        label=label, revision=fingerprint(source),
        model=digest(source / "data/head.res"), fixtures=digest(project / "tests/weights.json"),
        seedpath=[(seedpath / "VERSION").read_text().strip(), digest(seedpath / "seedpath.gd")],
        engine=subprocess.check_output([ENGINE, "--version"], text=True).strip(),
        renderer=next(line for line in graphics.splitlines() if "Using Device:" in line),
        rig=dict(studio=digest(project / "examples/face_workshop/studio.gd"),
                 background="232d3a", height_m=0.42, yaw=[0, -0.49, -1.57079633],
                 msaa=2, key_degrees=32, shift_x=[0,.029,.062], shift_y=.046),
        world=2857927792, identities=cast, edits={},
        frames={str(p.relative_to(output)): digest(p) for p in sorted(output.glob("*/*.png"))},
    )
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


def run(project, *args):
    result = subprocess.run([ENGINE, "--path", str(project), *args], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=900)
    if result.returncode or re.search(r"ERROR:|leaked|still in use at exit", result.stdout):
        raise SystemExit(result.stdout)
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--label", required=True)
    parser.add_argument("--source", type=Path, default=ROOT, help="Checkout with Seedpath installed")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="btfaces-render-") as tmp:
        project = Path(tmp)
        for name in ("addons", "tests"):
            shutil.copytree(args.source / name, project / name)
        shutil.copy2(ROOT / "project.godot", project)
        shutil.copytree(ROOT / "examples", project / "examples")
        for name in ("sample.gd", "render.gd"):
            shutil.copy2(HERE / name, project)
        run(project, "--headless", "--import")
        run(project, "--headless", "--script", "sample.gd", "--", str(output))
        graphics = run(project, "--audio-driver", "Dummy", "--resolution", "96x96",
                       "--script", "render.gd", "--", str(output))
        print(graphics)
        if graphics.count("Captured port/") != 25:
            raise SystemExit("Incomplete render")
        describe(project, output, args.label, graphics)


if __name__ == "__main__":
    main()
