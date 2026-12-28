"""Render one revision in isolation. Run with an actual display and GL renderer."""

import argparse
from hashlib import sha256
import json
import math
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


def eye_views():
    def crop(yaw, key, **edits):
        return dict(size=[960, 336], height_m=.044, shift_y=-.026, yaw=yaw,
                    key_degrees=key, edits=edits)

    views = {f"eyes-{view}-key-{side}": crop(yaw, key)
             for view, yaw in (("front", 0), ("left", -.49), ("right", .49))
             for side, key in (("left", -42), ("right", 42))}
    views["eyes-narrow"] = crop(0, 32, opening=-2.1, tilt=-2.1)
    views["eyes-wide"] = crop(0, 32, opening=2.1, tilt=2.1)
    return views


def brow_views():
    views = eye_views()
    # Wider field around the arch than the lid contact crops.
    for label, layer in (("brows", "lashes"), ("lashes", "brows"), ("both", None)):
        for angle, key in ((0, -42), (-.49, 42)):
            view = "front" if angle == 0 else "side"
            views[f"rim-{view}-{label}"] = dict(
                size=[800, 320], height_m=.056, shift_y=-.034, yaw=angle,
                key_degrees=key, edits={}, hidden=[layer] if layer else [])
    for i in range(5):
        views[f"turn-{i}"] = dict(size=[320, 144], height_m=.062, shift_y=-.034,
                                  yaw=-.2 + .1*i, key_degrees=32, edits={})
    return views


def hair_views():
    views = {}
    for angle, yaw, pitch in (("front", 0, 0), ("side", -1.5708, 0),
                              ("rear", 3.14159, 0), ("crown", 0, -1.5708)):
        for bare in (False, True):
            name = "uncovered" if bare else "hair"
            views[f"{name}-{angle}"] = dict(
                size=[320, 348], height_m=.48, yaw=yaw, pitch=pitch, key_degrees=32, edits={},
                shift_x=.062 if angle == "side" else 0,
                shift_y=-.08 if pitch else .038, hidden=["scalp", "beard"] if bare else [])
    for key in ("warm", "cool"):
        views[key] = dict(skin_views()[key], size=[320, 348], height_m=.48, shift_y=.038)
    for age in (20, 35, 55, 75):
        views[f"hair-{age}"] = dict(size=[320, 348], height_m=.48, shift_x=.029,
                                    shift_y=.038, yaw=-.49, key_degrees=32, edits={"age_years": age})
    views["mustache"] = dict(size=[320, 348], height_m=.48, shift_y=.038, yaw=0,
                             key_degrees=32, edits={"beard_style": "mustache"})
    return views


def contour_views():
    # Match the fixed core angles. Keep these bare even when grooming defaults change.
    views = {}
    for angle, yaw, x in (("front", 0, 0), ("quarter", -.49, .029), ("profile", -1.57079633, .062)):
        shot = dict(size=[480, 522], height_m=.48, yaw=yaw, shift_x=x, shift_y=.038,
                    key_degrees=32, hidden=["brows", "lashes", "scalp", "beard"])
        views[f"contour-seeded-{angle}"] = dict(shot, edits={})
        views[f"contour-zero-{angle}"] = dict(shot, edits={"contour_strength": 0})
        views[f"contour-map-{angle}"] = dict(shot, edits={}, signed_mm=4)
    return views


def motion_views():
    poses = ("neutral", "smile", "suspicion", "anger", "concern", "amusement", "resting")
    front = dict(size=[320, 348], height_m=.27, shift_y=.012, yaw=0, key_degrees=32, edits={})
    views = {f"pose-{name}": dict(front, expression=name) for name in poses}
    eyes = dict(front, size=[480, 168], height_m=.048, shift_y=-.026, expression="neutral")
    for label, blink in (("open", 0), ("half", .5), ("closed", 1), ("reopened", 0)):
        views["blink-" + label] = dict(eyes, channels=dict(blink_left=blink, blink_right=blink))
    for side, direction in (("left", 1), ("right", -1)):
        views["gaze-" + side] = dict(eyes, channels=dict(gaze_x=direction))

    # Only direct the named channels. Seeded idle continues under the cues.
    sequence = [
        ("Idle", {}), ("Idle", {}),
        ("Blink · closing", dict(blink_left=.5, blink_right=.5)),
        ("Blink · closed", dict(blink_left=1, blink_right=1)),
        ("Blink · reopening", dict(blink_left=.45, blink_right=.45)),
        ("Eyes open", dict(blink_left=0, blink_right=0)),
        ("Glance", dict(gaze_x=.45)), ("Glance", dict(gaze_x=.9)),
        ("Return", dict(gaze_x=.45)), ("Center", dict(gaze_x=0)),
        ("Smile · onset", dict(smile=.4, cheek_lift=.2)),
        ("Smile · hold", dict(smile=.8, cheek_lift=.5)),
        ("Smile · hold", dict(smile=.8, cheek_lift=.5)),
        ("Smile · release", dict(smile=.4, cheek_lift=.2)),
        ("Smile · release", dict(smile=0, cheek_lift=0)), ("Idle", {}),
    ]
    directory = dict(front, size=[160, 174], height_m=.48, yaw=-.49, shift_x=.029,
                     shift_y=.038, expression="neutral")
    for i, (cue, channels) in enumerate(sequence):
        sample = dict(directory, seconds=i / 10, cue=cue, channels=channels)
        views[f"motion-{i:02}"] = sample
        views[f"close-{i:02}"] = dict(sample, size=[480, 522], height_m=.218,
                                     shift_x=.012, shift_y=.012, yaw=-.2, ids=[0, 4, 22])
    views["pose-reset"] = dict(directory, reset=True)
    return views


def detail_views():
    studio = dict(size=[800, 870], height_m=.48, yaw=-.49, shift_x=.029, shift_y=.038,
                  key_degrees=32, edits={}, detail="auto")
    views = {"auto-large": studio, "auto-directory": dict(studio, size=[160, 174]),
             "auto-call": dict(studio, size=[80, 87]), "auto-distant": dict(studio, size=[48, 52]),
             "forced-distant": dict(studio, size=[48, 52], detail=0)}
    for view, yaw, x in (("front", 0, 0), ("clay", -.49, .029), ("profile", -1.57079633, .062)):
        views["auto-" + view] = dict(studio, mode=1, yaw=yaw, shift_x=x)
    for level, label in enumerate(("full", "medium", "low", "distant")):
        views["level-" + label] = dict(studio, size=[320, 348], detail=level)

    # Zoom slowly in projected pixels, adding a short camera wobble inside
    # each hysteresis band. Keep the identity, framing offsets and pose clock.
    samples = []
    sweep = [280, 267, 256, 246, 234, 224, 219, 213, 203, 181, 159, 140, 122, 105,
             92, 81, 77, 74, 70, 67, 64, 56, 48, 41, 36, 33, 31, 29, 28, 25]
    for pixels in sweep:
        samples.append(("Zoom out", pixels))
        if pixels in (246, 74, 33):
            boundary = {246: 240, 74: 72, 33: 32}[pixels]
            samples.extend(("Jitter", boundary * factor) for factor in (.97, 1.025, .98, 1.01))
    samples.extend(("Zoom in", pixels) for pixels in reversed(sweep[:-1]))
    for i, (cue, pixels) in enumerate(samples):
        smile = .4 * (1 - math.cos(i * .42))
        views[f"zoom-{i:02}"] = dict(
            studio, size=[520, 566], ids=[0, 4, 22], target_pixels=pixels, cue=cue,
            seconds=i / 10, expression="neutral", channels=dict(smile=smile, cheek_lift=smile * .6))
    return views


def verify_detail(output, cast, diagnostics, frames):
    detail = json.loads((output / "detail.json").read_text())
    core = {"large", "directory", "call", "front", "clay", "profile"}
    for i, person in enumerate(cast):
        samples = detail[person]
        expected = {k for k, settings in diagnostics.items()
                    if "detail" in settings and i in settings.get("ids", range(25))}
        if set(samples) != expected | core:
            raise ValueError(f"Incomplete detail samples for {person}")
        transitions = []
        for view, row in sorted(samples.items()):
            settings = diagnostics.get(view, {})
            request = settings.get("detail", 0)
            level, pixels = row["level"], row["pixels"]
            if row["requested"] != request or level not in range(4) or not 0 < pixels < 1000:
                raise ValueError(f"Invalid detail selection for {person} in {view}")
            if min(row["head_triangles"], row["materials"], row["surfaces"], row["draws"]) <= 0:
                raise ValueError(f"Missing geometry for {person} in {view}")
            if "target_pixels" in settings:
                if abs(settings["target_pixels"] - pixels) > .1:
                    raise ValueError(f"Missed target projection for {person} in {view}")
                if not transitions or transitions[-1] != level:
                    if settings["cue"] == "Jitter":
                        raise ValueError(f"Camera jitter switched detail for {person} in {view}")
                    transitions.append(level)
            elif request != "auto" and request != level:
                raise ValueError(f"Forced level mismatch for {person} in {view}")
            elif request == "auto":
                if level != sum(pixels < threshold for threshold in (240, 72, 32)):
                    raise ValueError(f"Incorrect automatic level for {person} in {view}")
                key = view.removeprefix("auto-")
                if level == 0 and key in core:
                    name = f"port-{i:02}.png"
                    if frames[f"{key}/{name}"] != frames[f"{view}/{name}"]:
                        raise ValueError(f"Full and automatic level 0 differ for {person} in {view}")
        if transitions and transitions != [0, 1, 2, 3, 2, 1, 0]:
            raise ValueError(f"Unexpected detail transitions for {person}: {transitions}")


def age_views():
    return {f"age{years}{suffix}": dict(size=[480, 522], height_m=.32, shift_x=.029,
                                      shift_y=.033, yaw=-.49, key_degrees=32, mode=mode,
                                      edits={"age_years": years})
            for years in (20, 35, 55, 75) for mode, suffix in enumerate(("", "-clay"))}


def asymmetry_views():
    views = {}
    for name, edits in (("off", {"asymmetry": 0}), ("seeded", {}), ("max", {"asymmetry": 1})):
        for mirror in (False, True):
            key = f"balance-{name}" + ("-mirror" if mirror else "")
            views[key] = dict(size=[400, 435], height_m=.27, shift_y=.017,
                              yaw=0, key_degrees=32, mirror=mirror, edits=edits)
    views["displacement-8x"] = dict(views["balance-max"], magnification=8)
    return views


def skin_views():
    views = {}
    for name, angle, color, energy in (("warm", 67, "ffbc84", 1.28), ("cool", 5, "c7e2ff", .62)):
        views[name] = dict(size=[480, 522], height_m=.33, shift_x=.029, shift_y=.04,
                           yaw=-.49, key_degrees=angle, key_color=color, energy=energy,
                           ambient=.65 if name == "cool" else .38, edits={})
    for name, x, y, span in (("cheek", 36, -29, 58), ("nose", 0, -32, 62),
                             ("lid", 31, 0, 42), ("lips", 0, -69, 55)):
        views[f"detail-{name}"] = dict(size=[480, 340], height_m=span/1000, shift_x=-x/1000,
                                      shift_y=-.026-y/1000, yaw=0, key_degrees=32, edits={})
    for i, (width, span, yaw) in enumerate(((80, .42, -.6), (160, .33, -.3), (800, .23, .12))):
        views[f"orbit-{i}"] = dict(size=[width, width*87//80], height_m=span, shift_x=-.055*yaw,
                                    shift_y=.021, yaw=yaw, key_degrees=32, edits={})
    for level in (0, 25, 50, 75, 100):
        views[f"tone-{level:03}"] = dict(size=[360, 390], height_m=.25, shift_y=.012, yaw=0,
                                       key_degrees=32, edits={"skin_tone": level / 100})
    return views


def describe(project, output, label, graphics, diagnostics):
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
                 background="232d3a", height_m=0.48, yaw=[0, -0.49, -1.57079633],
                 msaa=2, key_degrees=32, shift_x=[0,.029,.062], shift_y=.038),
        construction="generate_portrait" if "Construction generate_portrait" in graphics else "generate",
        pose="neutral", detail="full", grooming="seeded" if "Construction generate_portrait" in graphics else "none",
        world=2857927792, identities=cast, edits={}, diagnostics=diagnostics,
        frames={str(p.relative_to(output)): digest(p) for p in sorted(output.glob("*/*.png"))},
    )
    for view, settings in diagnostics.items():
        ids = settings.get("ids", range(25))
        if any(f"{view}/port-{i:02}.png" not in manifest["frames"] for i in ids):
            raise ValueError(f"Incomplete diagnostic {view}")
    if "auto-large" in diagnostics:
        verify_detail(output, cast, diagnostics, manifest["frames"])
        manifest["detail_samples"] = digest(output / "detail.json")
    if "pose-reset" in diagnostics or "auto-large" in diagnostics:
        poses = json.loads((output / "poses.json").read_text())
        for i, person in enumerate(cast):
            expected = {view for view, settings in diagnostics.items()
                        if "expression" in settings and i in settings.get("ids", range(25))}
            if set(poses.get(person, {})) != expected:
                raise ValueError(f"Incomplete motion samples for {person}")
            for view in expected:
                if view.startswith("close-") and poses[person][view] != poses[person][view.replace("close-", "motion-")]:
                    raise ValueError(f"Unmatched close-up for {person} at {view}")
            if "pose-reset" not in diagnostics:
                continue
            frames = manifest["frames"]
            for a, b in (("directory", "pose-reset"), ("blink-open", "blink-reopened")):
                if frames[f"{a}/port-{i:02}.png"] != frames[f"{b}/port-{i:02}.png"]:
                    raise ValueError(f"{b} did not restore {a} for {person}")
        manifest["poses"] = digest(output / "poses.json")
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


def run(project, *args, timeout=900):
    result = subprocess.run([ENGINE, "--path", str(project), *args], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=timeout)
    if result.returncode or re.search(r"ERROR:|leaked|still in use at exit", result.stdout):
        raise SystemExit(result.stdout)
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--label", required=True)
    parser.add_argument("--source", type=Path, default=ROOT, help="Checkout with Seedpath installed")
    parser.add_argument("--detail", action="store_true", help="Automatic and forced detail, zoom and jitter")
    parser.add_argument("--motion", action="store_true", help="Pose, blink, gaze and motion playback")
    parser.add_argument("--contours", action="store_true", help="Bare, zero-strength and signed surface maps")
    parser.add_argument("--hair", action="store_true", help="Hair, uncovered views and gray progression")
    parser.add_argument("--brows", action="store_true", help="Include eye crops, isolated layers and turn")
    parser.add_argument("--eyes", action="store_true", help="Include paired eye views and lid extremes")
    parser.add_argument("--ages", action="store_true", help="Compare shaded and clay adult ages")
    parser.add_argument("--asymmetry", action="store_true", help="Include front, mirror and displacement views")
    parser.add_argument("--skin", action="store_true", help="Lighting, detail, orbit and tone views")
    args = parser.parse_args()
    diagnostics = eye_views() if args.eyes else {}
    if args.hair:
        diagnostics.update(hair_views())
    if args.brows:
        diagnostics.update(brow_views())
    if args.ages:
        diagnostics.update(age_views())
    if args.asymmetry:
        diagnostics.update(asymmetry_views())
    if args.skin:
        diagnostics.update(skin_views())
    if args.contours:
        diagnostics.update(contour_views())
    if args.motion:
        diagnostics.update(motion_views())
    if args.detail:
        diagnostics.update(detail_views())
    output = args.output.resolve()
    output.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="btfaces-render-") as tmp:
        project = Path(tmp)
        for name in ("addons", "tests"):
            shutil.copytree(args.source / name, project / name)
        # The current workshop can reference APIs absent from older snapshots.
        config = (ROOT / "project.godot").read_text()
        (project / "project.godot").write_text(re.sub(r"(?m)^run/main_scene=.*$", "", config))
        studio = Path("examples/face_workshop")
        (project / studio).mkdir(parents=True)
        for name in ("studio.gd", "wire.gdshader"):
            shutil.copy2(ROOT / studio / name, project / studio / name)
        for name in ("sample.gd", "render.gd"):
            shutil.copy2(HERE / name, project)
        run(project, "--headless", "--import")
        sample_options = ["--contours"] if args.contours else []
        run(project, "--headless", "--script", "sample.gd", "--", str(output), *sample_options)
        graphics = run(project, "--audio-driver", "Dummy", "--resolution", "96x96",
                       "--script", "render.gd", "--", str(output), json.dumps(diagnostics),
                       timeout=900 + 90 * len(diagnostics))
        print(graphics)
        if graphics.count("Captured port/") != 25:
            raise SystemExit("Incomplete render")
        describe(project, output, args.label, graphics, diagnostics)


if __name__ == "__main__":
    main()
