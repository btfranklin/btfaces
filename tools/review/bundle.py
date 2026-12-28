"""Build a self-contained review folder and adjacent ZIP from ordered Godot captures."""

import argparse
from functools import lru_cache
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
CORE = {
    "large": (800, 870), "directory": (160, 174), "call": (80, 87),
    "front": (800, 870), "clay": (800, 870), "profile": (800, 870),
}
CAST = [f"port-{i:02}.png" for i in range(25)]
INK, MINT, PAPER, PANEL = "#e9eef4", "#77dfc4", "#0e151f", "#1e2937"


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def check_view(folder, name, expected):
    files = sorted(folder.glob("*.png"))
    if [p.name for p in files] != expected:
        raise ValueError(f"{folder} does not contain the requested cast")
    size = CORE.get(name)
    seen = {}
    for path in files:
        with Image.open(path) as image:
            if image.format != "PNG" or (size and image.size != size):
                raise ValueError(f"Expected a {size} PNG at {path}")
            size = image.size
            pixels = image.convert("RGBA")
            if pixels.getbbox() is None or pixels.getcolors(1):
                raise ValueError(f"Empty frame at {path}")
            if name in CORE or name.startswith(("auto-", "level-", "zoom-", "forced-")):
                # The fixed studio has a solid backdrop. Even the neck must fit.
                rgb = pixels.convert("RGB")
                background = Image.new("RGB", size, rgb.getpixel((0, 0)))
                bounds = ImageChops.difference(rgb, background).getbbox()
                if not bounds or min(bounds[:2]) == 0 or bounds[2] == size[0] or bounds[3] == size[1]:
                    raise ValueError(f"Clipped or empty head at {path}")
            key = sha256(pixels.tobytes()).digest()
            if key in seen:
                raise ValueError(f"Repeated frame at {path} and {seen[key]}")
            seen[key] = path
    return size


def stage(source, dest, baseline):
    manifest = json.loads((source / "manifest.json").read_text())
    for key in ("rig", "identities", "engine", "renderer", "seedpath"):
        if not manifest.get(key) or manifest[key] != baseline[key]:
            raise ValueError(f"{source} has missing or mismatched {key}")
    if (manifest.get("world") != 2857927792 or manifest.get("edits") != {} or
            set(manifest["identities"]) != {f"port/{i:02}" for i in range(25)} or
            len(set(manifest["identities"].values())) != 25 or not manifest.get("revision")):
        raise ValueError(f"Check the cast and revision in {source}")
    dest.mkdir()
    views = {}
    extras = sorted(p.name for p in source.iterdir() if p.is_dir() and p.name not in CORE
                    and any(p.glob("*.png")))
    diagnostics = manifest["diagnostics"]
    if set(diagnostics) != set(extras):
        raise ValueError(f"Unexpected or missing diagnostics in {source}")
    for view in [*CORE, *extras]:
        if not re.fullmatch(r"[a-zA-Z0-9_.-]+", view):
            raise ValueError(f"Unsafe view name {view}")
        settings = diagnostics.get(view, {})
        expected = [CAST[i] for i in settings.get("ids", range(25))]
        views[view] = check_view(source / view, view, expected)
        if settings and list(views[view]) != settings["size"]:
            raise ValueError(f"Diagnostic dimensions differ from the manifest for {view}")
        (dest / view).mkdir()
        for name in expected:
            shutil.copyfile(source / view / name, dest / view / name)
    frames = {p.relative_to(dest).as_posix(): digest(p) for p in dest.glob("*/*.png")}
    if manifest.get("frames") != frames:
        raise ValueError(f"Missing, extra or altered captures in {source}")
    timeline = []
    if "pose-reset" in diagnostics:
        if digest(source / "poses.json") != manifest["poses"]:
            raise ValueError(f"Stale pose samples in {source}")
        for view, settings in sorted(diagnostics.items()):
            if not view.startswith("motion-"):
                continue
            close = view.replace("motion-", "close-")
            if any(diagnostics[close][key] != settings[key] for key in
                   ("cue", "expression", "seconds", "channels")):
                raise ValueError(f"Unmatched samples for {view}")
            timeline.append(dict(cast=view, close=close, ids=diagnostics[close]["ids"],
                                 seconds=settings["seconds"], cue=settings["cue"]))
        if len(timeline) != 16 or any(frame["seconds"] != i / 10 or frame["ids"] != [0, 4, 22]
                                      for i, frame in enumerate(timeline)):
            raise ValueError(f"Missing or out-of-order motion samples in {source}")
    zoom = []
    levels = {}
    if "auto-large" in diagnostics:
        for name, key in (("poses", "poses"), ("detail", "detail_samples")):
            if digest(source / (name + ".json")) != manifest[key]:
                raise ValueError(f"Stale {name} samples in {source}")
        records = json.loads((source / "detail.json").read_text())
        for view, settings in sorted(diagnostics.items()):
            if view.startswith("zoom-"):
                levels_in_frame = {records[f"port/{i:02}"][view]["level"] for i in settings["ids"]}
                if len(levels_in_frame) != 1:
                    raise ValueError(f"Unmatched detail at {view}")
                zoom.append(dict(view=view, ids=settings["ids"], seconds=settings["seconds"],
                                 pixels=settings["target_pixels"], cue=settings["cue"],
                                 level=levels_in_frame.pop()))
            if view.startswith("auto-"):
                levels[view] = [[round(records[f"port/{i:02}"][view]["pixels"], 1),
                                 records[f"port/{i:02}"][view]["level"]] for i in range(25)]
        if not zoom or any(row["seconds"] != i / 10 or row["ids"] != [0, 4, 22]
                           for i, row in enumerate(zoom)):
            raise ValueError(f"Incomplete detail sweep in {source}")
    reports = []
    for path in sorted(source.iterdir()):
        if path.is_file() and path.suffix in (".json", ".md"):
            reports.append(path.name)
            shutil.copyfile(path, dest / path.name)
    return {
        "folder": dest.name, "name": manifest.get("label") or source.name,
        "revision": manifest["revision"], "views": views, "reports": reports, "timeline": timeline,
        "zoom": zoom, "levels": levels,
    }


@lru_cache(maxsize=None)
def font(size):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default(size=size)


def label(sheet, xy, text, size=15, color=INK):
    ImageDraw.Draw(sheet).text(xy, text, font=font(size), fill=color)


def photo(sheet, path, x, y, width):
    with Image.open(path) as image:
        image = image.convert("RGBA")
        if image.width != width:
            image = image.resize((width, round(width * image.height / image.width)),
                                 Image.Resampling.LANCZOS)
        sheet.paste(image, (x, y), image)


def grid(root, stages, view, path):
    """Use actual portrait pixels for every cell, including the ship call view."""
    w, h = stages[0]["views"][stages[0].get("view", view)]
    dx, dy = (w + 6) * len(stages) + 16, h + 44
    sheet = Image.new("RGB", (dx * 5 + 20, dy * 5 + 88), PAPER)
    label(sheet, (20, 14), f"BTFaces   /   {view.capitalize()}   {w} × {h}", 22)
    label(sheet, (20, 47), "     →     ".join(s["name"] for s in stages), 16, MINT)
    draw = ImageDraw.Draw(sheet)
    for i, name in enumerate(CAST):
        x, y = 16 + i % 5 * dx, 80 + i // 5 * dy
        draw.rounded_rectangle((x, y, x + dx - 12, y + dy - 10), 6, PANEL)
        label(sheet, (x + 8, y + 3), f"port/{i:02}", 13)
        for j, s in enumerate(stages):
            photo(sheet, root / s["folder"] / s.get("view", view) / name, x + 5 + j * (w + 6), y + 26, w)
    sheet.save(path)


def closest(root, stages):
    """Hold each selected pair fixed on both sides, including former lookalikes."""
    pairs = {}
    for s in stages:
        path = root / s["folder"] / "pairs.json"
        if not path.exists():
            continue
        for pair in json.loads(path.read_text()):
            if len(set(pair)) != 2 or not all(i in range(25) for i in pair):
                raise ValueError(f"Invalid pair {pair} in {path}")
            pairs.setdefault(tuple(sorted(pair)), []).append(s["name"])
    if not pairs:
        return []
    sheets = []
    for view in ("front", "profile"):
        sheet = Image.new("RGB", (1100, 86 + 314 * len(pairs)), PAPER)
        label(sheet, (24, 13), "BTFaces   /   Closest pairs   /   " + view.capitalize(), 22)
        for col, s in enumerate(stages):
            label(sheet, (24 + 540 * col, 52), s["name"], 17, MINT)
            for row, (ids, found_in) in enumerate(pairs.items()):
                x, y = 24 + 540 * col, 80 + row * 314
                for j, i in enumerate(ids):
                    photo(sheet, root / s["folder"] / view / CAST[i], x + j * 260, y + 25, 252)
                    label(sheet, (x + j * 260, y), f"port/{i:02}", 14)
                if s["name"] in found_in:
                    label(sheet, (x + 344, y), "IN CLOSEST FIVE", 12, MINT)
        name = f"closest-{view}.png"
        sheet.save(root / name)
        sheets.append(name)
    return sheets


def progression(root, stage, name, views, captions, width=240):
    """One row per ID, with consistent column labels across the cast."""
    w, h = stage["views"][views[0]]
    height = round(width * h / w)
    sheet = Image.new("RGB", (94 + len(views) * (width + 6), 56 + 25 * (height + 6)), PAPER)
    for col, (view, caption) in enumerate(zip(views, captions, strict=True)):
        x = 88 + col * (width + 6)
        label(sheet, (x, 14), caption, 17, MINT)
        for row, filename in enumerate(CAST):
            y = 50 + row * (height + 6)
            if not col:
                label(sheet, (12, y + height // 2), f"port/{row:02}")
            photo(sheet, root / stage["folder"] / view / filename, x, y, width)
    sheet.save(root / name)
    return name


def contours(root, stages):
    """All 25 at each angle, followed by the five largest changes in the fitted mask."""
    before, after = stages
    metrics = json.loads((root / after["folder"] / "metrics.json").read_text())
    changes = metrics["port"]["change_from_original"]["largest_identity_changes_mm"]
    if not metrics.get("zero_strength_matches_previous"):
        raise ValueError("Measure the contour capture against the prior stage before bundling")
    limit = json.loads((root / after["folder"] / "manifest.json").read_text())[
        "diagnostics"]["contour-map-front"]["signed_mm"]
    sheets = []
    for angle, clay in (("front", "front"), ("quarter", "clay"), ("profile", "profile"),
                        ("largest", "clay")):
        view = "quarter" if angle == "largest" else angle
        rows = changes if angle == "largest" else [(f"port/{i:02}", None) for i in range(25)]
        columns = [(before, clay, "Previous clay"), (after, clay, "Seeded clay"),
                   (after, f"contour-zero-{view}", "Without contours"),
                   (after, f"contour-seeded-{view}", "Seeded contours"),
                   (after, f"contour-map-{view}", "Signed movement")]
        sheet = Image.new("RGB", (1330, 110 + 267 * len(rows)), PAPER)
        title = "Five largest changes · fitted RMS" if angle == "largest" else view.title()
        label(sheet, (16, 12), "BTFaces   /   Anatomy   /   " + title, 21)
        label(sheet, (16, 48), f"Blue −{limit} mm inward   ·   Ivory 0   ·   Orange +{limit} mm outward"
              "   /   Along the original skin normal, clamped at the endpoints", 15)
        for row, (identity, rms) in enumerate(rows):
            i = int(identity.split("/")[1])
            y = 103 + 267 * row
            label(sheet, (15, y + 110), identity)
            if rms is not None:
                label(sheet, (15, y + 133), f"{rms:.3f} mm", 14, MINT)
            for j, (stage_info, key, caption) in enumerate(columns):
                x = 100 + j * 246
                if row == 0:
                    label(sheet, (x, 76), caption, 16, MINT)
                photo(sheet, root / stage_info["folder"] / key / CAST[i], x, y, 240)
        name = f"contours-{angle}.png"
        sheet.save(root / name)
        sheets.append(name)
    return sheets


def history(root, stages):
    """Keep the full progression at native directory resolution for offline review."""
    w, h = CORE["directory"]
    sheet = Image.new("RGB", (102 + len(stages) * (w + 6), 92 + 25 * (h + 6)), PAPER)
    label(sheet, (16, 12), "BTFaces   /   Portrait progression", 22)
    for col, stage_info in enumerate(stages):
        x = 90 + col * (w + 6)
        label(sheet, (x, 52), stage_info["name"], 15, MINT)
        for row, filename in enumerate(CAST):
            y = 82 + row * (h + 6)
            if not col:
                label(sheet, (12, y + h // 2), f"port/{row:02}")
            photo(sheet, root / stage_info["folder"] / "directory" / filename, x, y, w)
    sheet.save(root / "progression.png")
    grid(root, [stages[0], stages[-1]], "directory", root / "original-to-final.png")
    grid(root, [stages[0], stages[-1]], "call", root / "original-to-final-call.png")
    return ["progression.png", "original-to-final.png", "original-to-final-call.png"]


def match_full_detail(previous, current):
    """Compare all six neutral views with the last stage before simplification."""
    before, after = (json.loads((source / "manifest.json").read_text())
                     for source in (previous, current))
    for key in ("fixtures", "model", "pose", "detail", "grooming"):
        if before[key] != after[key]:
            raise ValueError(f"Full-detail {key} differs from the previous stage")
    for view in CORE:
        for filename in CAST:
            path = f"{view}/{filename}"
            if before["frames"][path] != after["frames"][path]:
                raise ValueError(f"Full detail changed the previous neutral image at {path}")


def build(root, sources):
    baseline = json.loads((sources[0] / "manifest.json").read_text())
    stages = [stage(src, root / f"stage-{i:02}", baseline) for i, src in enumerate(sources)]
    if stages[-1]["zoom"] and stages[-2]["timeline"]:
        match_full_detail(sources[-2], sources[-1])
    for s in stages:
        grid(root, [s], "directory", root / s["folder"] / "overview.png")
    sheets = []
    for view in ("directory", "call"):
        name = f"{view}.png"
        grid(root, stages[-2:], view, root / name)
        sheets.append(name)
    sheets.extend(closest(root, stages[-2:]))
    candidate = stages[-1]
    if "age20" in candidate["views"]:
        for suffix in ("", "-clay"):
            ages = (20, 35, 55, 75)
            sheets.append(progression(root, candidate, f"ages{suffix}.png",
                                      [f"age{age}{suffix}" for age in ages],
                                      [f"{age} years{suffix.replace('-', ' / ')}" for age in ages]))
    if "balance-off" in candidate["views"]:
        for suffix in ("", "-mirror"):
            sheets.append(progression(root, candidate, f"balance{suffix}.png",
                                      [f"balance-{key}{suffix}" for key in ("off", "seeded", "max")]
                                      + ["displacement-8x"],
                                      ["Off", "Seeded", "Maximum", "Front · motion ×8"]))
    if "tone-000" in candidate["views"]:
        sheets.append(progression(root, candidate, "tones.png",
                                  [f"tone-{i:03}" for i in range(0, 101, 25)],
                                  ["0", "0.25", "0.50", "0.75", "1"], width=180))
        sheets.append(progression(root, candidate, "lights.png", ["warm", "cool"],
                                  ["Warm side light", "Cool diffuse light"], width=330))
        sheets.append(progression(root, candidate, "features.png",
                                  ["detail-lid", "detail-cheek", "detail-nose", "detail-lips"],
                                  ["Eyelid", "Cheek", "Nose", "Lips"]))
    # Keep earlier diagnostic sheets available in the final six-stage archive.
    review = stages if len(stages) == 6 else [candidate]
    brows = next((s for s in reversed(review) if "rim-front-both" in s["views"]), None)
    if brows:
        for angle in ("front", "side"):
            sheets.append(progression(root, brows, f"brows-{angle}.png",
                                      [f"rim-{angle}-{part}" for part in ("brows", "lashes", "both")],
                                      ["Brows", "Lashes", "Both"], width=350))
    hair = next((s for s in reversed(review) if "hair-front" in s["views"]), None)
    if hair:
        for layer in ("hair", "uncovered"):
            angles = ["front", "side", "rear", "crown"]
            sheets.append(progression(root, hair, layer + ".png",
                                      [layer + "-" + a for a in angles], [a.title() for a in angles]))
        sheets.append(progression(root, hair, "gray.png",
                                  [f"hair-{a}" for a in (20, 35, 55, 75)],
                                  ["20 years", "35 years", "55 years", "75 years"]))
    for before, after in zip(stages, stages[1:]):
        if after in review and "contour-map-front" in after["views"]:
            sheets.extend(contours(root, [before, after]))
    motion = next((s for s in reversed(stages) if s["timeline"]), None)
    if motion:
        poses = ["neutral", "smile", "suspicion", "anger", "concern", "amusement", "resting"]
        sheets.append(progression(root, motion, "expressions.png",
                                  ["pose-" + p for p in poses], [p.title() for p in poses]))
        sheets.append(progression(root, motion, "blink-gaze.png",
                                  ["blink-open", "blink-half", "blink-closed", "blink-reopened",
                                   "gaze-left", "gaze-right"],
                                  ["Open", "Half", "Closed", "Reopened", "Their left", "Their right"],
                                  width=320))
    if all(s["timeline"] for s in stages[-2:]):
        for pose in ("smile", "amusement"):
            name = pose + "-comparison.png"
            pair = [dict(s, name=label) for s, label in zip(stages[-2:], ("Previous", "Revised"))]
            grid(root, pair, "pose-" + pose, root / name)
            sheets.append(name)
    if candidate["zoom"]:
        labels = ["Full", "Medium", "Low", "Distant"]
        sheets.append(progression(root, candidate, "detail-levels.png",
                                  ["level-" + key.lower() for key in labels], labels, width=320))
        for view in ("directory", "call", "distant"):
            name = f"automatic-{view}.png"
            full = "forced-distant" if view == "distant" else view
            grid(root, [dict(candidate, name="Full", view=full),
                        dict(candidate, name="Automatic", view="auto-" + view)], view, root / name)
            sheets.append(name)
    if len(stages) == 6:
        sheets.extend(history(root, stages))
    data = {"stages": stages, "sheets": sheets}
    template = (HERE / "viewer.html").read_text(encoding="utf-8")
    # Embed the list so a browser opening file:// never needs a fetch or server.
    encoded = json.dumps(data).replace("<", r"\u003c")
    (root / "index.html").write_text(template.replace("/*CAST*/", encoded), encoding="utf-8")
    for name in ("LICENSE", "ICT-LICENSE.txt", "ICT-CREDITS.txt"):
        shutil.copyfile(HERE.parents[1] / "addons/btfaces" / name, root / name)
    data["sha256"] = {p.relative_to(root).as_posix(): digest(p)
                      for p in sorted(root.rglob("*")) if p.is_file()}
    (root / "manifest.json").write_text(json.dumps(data, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("stages", nargs="+", type=Path, help="Original, optional earlier stages, candidate")
    args = parser.parse_args()
    archive = Path(str(args.output) + ".zip")
    if len(args.stages) < 2 or args.output.exists() or archive.exists():
        parser.error("Supply a new output path and at least two ordered capture folders.")
    with tempfile.TemporaryDirectory(prefix="btfaces-review-") as tmp:
        root = Path(tmp) / "review"
        root.mkdir()
        build(root, args.stages)
        with ZipFile(Path(tmp) / "review.zip", "w") as package:
            for path in sorted(root.rglob("*")):
                if path.is_file():
                    package.write(path, path.relative_to(root),
                                  ZIP_STORED if path.suffix == ".png" else ZIP_DEFLATED)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(root, args.output)
        shutil.move(Path(tmp) / "review.zip", archive)
    print(f"Verified {len(args.stages)} casts. Open {args.output / 'index.html'} or share {archive}.")


if __name__ == "__main__":
    main()
