"""Compare a previous pair and three weather settings on one action clock."""
import csv
import math
import shutil
import subprocess

from PIL import Image, ImageChops

from bundle import MINT, PAPER, digest, label, photo
from hair_bundle import inspect, wide
from lifetimes import AGES, SIDES, read

MODES = ("before", "off", "still", "gust")
TITLES = ("Previous", "Motion off", "Still air", "Gusts   /   10 m/s ±72%")
ACTIONS = ("walk", "turn", "bend", "lift")
MOVIES = {
    "cap": (9, "Reversal   /   Cap and ponytail"),
    "coat": (2, "Side walk   /   Long hair and coat"),
    "braids": (7, "Reversal   /   Twin braids"),
    "wrap": (0, "Lift   /   Wrapped scarf and loose ends"),
    "sweep": (17, "Distance sweep   /   Long hair and pack"),
    "crossing": (6, "Gangway   /   Braid and coat"),
    "case": (8, "Gangway   /   Case and pack"),
}


def samples(folder, kind):
    result = {}
    for file in sorted(folder.glob(kind + "-*.csv")):
        with file.open() as source:
            for row in csv.DictReader(source):
                key = row["name"], row["mode"]
                if key in result:
                    raise ValueError(f"Duplicate motion sample {key}")
                if not all(math.isfinite(float(v)) for k, v in row.items() if k not in ("name", "mode")):
                    raise ValueError(f"Invalid measurement {key}")
                if max(float(row[k]) for k in ("root_mm", "stretch_mm", "collar_mm")) > .01:
                    raise ValueError(f"Check attachment or span {key}")
                result[key] = row
    return result


def shot(roots, folder, key, mode):
    return roots[int(mode != "before")] / folder / f"{key}-{mode}.png"


def sheet(roots, action):
    page = Image.new("RGB", (5*760, 5*271+55), PAPER)
    label(page, (8, 6), f"Age 35    /    {action.capitalize()}    /    " + "    ·    ".join(TITLES), 27, MINT)
    for i in range(25):
        x, y = i % 5 * 760, i // 5 * 271 + 53
        label(page, (x+4, y), f"port/{i:02}", 20)
        for j, mode in enumerate(MODES):
            photo(page, shot(roots, "wind", f"{i:02}-{action}", mode), x+4+j*188, y+28, 186)
    return page


def film(roots, name, rows, path):
    person, title = MOVIES[name]
    keys = sorted(k for k, m in rows if k.startswith(name + "-") and m == "still")
    if len(keys) < 72 or keys != [f"{name}-{i:03}" for i in range(len(keys))]:
        raise ValueError(f"Incomplete film {name}")
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "1220x450", "-pix_fmt", "rgb24",
               "-r", "18", "-i", "-", "-c:v", "libx264", "-preset", "fast", "-threads", "2", "-crf", "15",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(path)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for key in keys:
            row = rows[key, "still"]
            frame = Image.new("RGB", (1220, 450), PAPER)
            label(frame, (6, 4), f"port/{person:02}    ·    Age 35    /    {title}", 22, MINT)
            label(frame, (960, 6), f"Action clock   {float(row['time']):.2f} s", 18)
            for j, mode in enumerate(MODES):
                x = j * 304 + 4
                text = TITLES[j]
                if name == "sweep":
                    text += "    L" + row["face_level"]
                label(frame, (x, 42), text, 17)
                photo(frame, shot(roots, "breeze", key, mode), x, 78, 300)
            encoder.stdin.write(frame.tobytes())
    if encoder.returncode:
        raise RuntimeError("Could not encode " + name)
    return len(keys)


def verify(roots, manifest, folder, kind):
    rows = {}
    for side, root in zip(SIDES, roots):
        for (key, mode), row in samples(root / folder, kind).items():
            if (side == "Before") != (mode == "before") or mode not in MODES:
                raise ValueError(f"Unknown mode {side} {key} {mode}")
            path = shot(roots, folder, key, mode)
            with Image.open(path) as image:
                bg = Image.new("RGB", image.size, image.getpixel((0, 0))[:3])
                if image.size != (300, 364) or not ImageChops.difference(image.convert("RGB"), bg).getbbox():
                    raise ValueError(f"Check {path}")
            manifest[side]["images"][str(path.relative_to(root))] = digest(path)
            rows[key, mode] = row
    keys = {key for key, _ in rows}
    if kind == "samples" and keys != {f"{i:02}-{a}" for i in range(25) for a in ACTIONS}:
        raise ValueError("Incomplete cast")
    if kind == "films" and {key.split("-")[0] for key in keys} != MOVIES.keys():
        raise ValueError("Incomplete film list")
    for key in keys:
        subject = int(key[:2]) if kind == "samples" else MOVIES[key.split("-")[0]][0]
        group = [rows[key, m] for m in MODES]
        if any(int(row["person"]) != subject for row in group) or len({row["time"] for row in group}) != 1:
            raise ValueError(f"Unmatched person or clock {key}")
    return rows


def include(roots, out, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    for side, root in zip(SIDES, roots):
        for key in cast:
            outline = read(root / "wide" / (key + ".json"))
            portrait = read(root / "cast" / (key + ".json"))
            if outline["style"] != portrait["traits"]["hair_style"]:
                raise ValueError(f"Changed hairstyle {key}")
        inspect(root / "wide", cast, (400, 480), manifest[side]["images"])
        for group in ("wide", "wind", "breeze"):
            shutil.copytree(root / group, out / side.lower() / group)
    for age in AGES:
        wide(roots, age).save(out / f"wide-{age}.png")
    verify(roots, manifest, "wind", "samples")
    for action in ACTIONS:
        sheet(roots, action).save(out / (action + ".png"))
    rows = verify(roots, manifest, "breeze", "films")
    manifest["motion_frames"] = {key: film(roots, key, rows, out / (key + ".mp4")) for key in MOVIES}


def links():
    return (''.join(f'<a href="{key}.mp4">{title}</a>' for key, (_, title) in MOVIES.items()) +
            ''.join(f'<a href="{k}.png">{k.capitalize()}</a>' for k in ACTIONS) +
            ''.join(f'<a href="wide-{age}.png">Wide {age}</a>' for age in AGES))
