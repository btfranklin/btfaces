"""Compare hair detail and motion in both native Godot captures."""
import csv
import shutil
import subprocess

from PIL import Image

from bundle import PAPER, MINT, label, photo
from hair_bundle import inspect, wide
from lifetimes import AGES, SIDES, read

LEVELS = ("Full", "Medium", "Low", "Distant", "Automatic")
TURNS = ("wavy", "twin_braids", "high_curls")
ZOOM = (0, 4, 22)


def levels(roots, page):
    records = [read(root / "levels" / "capture.json") for root in roots]
    frame = Image.new("RGB", (1660, 1370), PAPER)
    label(frame, (8, 6), "Age 40   /   Before left, after right   /   Scalp triangles", 22, MINT)
    for col, mode in enumerate(LEVELS):
        x = col * 332 + 6
        label(frame, (x, 42), mode, 19)
        for row in range(5):
            y = row * 259 + 71
            index = page * 5 + row
            key = f"{index:02}-{col}"
            for j, root in enumerate(roots):
                tile = records[j][key]
                caption = f"{tile['scalp']:,}"
                if col == 4:
                    caption += " · " + LEVELS[tile['level']]
                label(frame, (x + 160*j, y), caption, 15, MINT)
                photo(frame, root / "levels" / (key + ".png"), x + 160*j, y+20, 158)
            if col == 0:
                label(frame, (x, y + 232), f"port/{index:02}   ·   {tile['cue'].replace('_', ' ')}", 16)
    return frame


def film(roots, out, group):
    if group == "motion":
        frames = [f"{style}-{light}-{i:02}" for style in TURNS for light in range(2) for i in range(48)]
        size, fps = (848, 848), 12
    elif group == "crowd":
        frames = [f"{i:02}" for i in range(60)]
        size, fps = (1820, 706), 12
    else:
        frames = [f"{index:02}-{i:02}" for index in ZOOM for i in range(77)]
        size, fps = (928, 1264), 10
    notes = [read(root / group / "capture.json") for root in roots]
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "%dx%d" % size,
               "-pix_fmt", "rgb24", "-r", str(fps), "-i", "-", "-c:v", "libx264", "-preset", "fast",
               "-threads", "2", "-crf", "15", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for key in frames:
            frame = Image.new("RGB", size, PAPER)
            if group == "motion":
                style, light, step = key.split("-")
                title = f"09   /   {style.replace('_', ' ')}   /   {'Light' if int(light) else 'Dark'}   /   Turn"
            elif group == "crowd":
                title = "00–35   /   Independent turns   /   Automatic"
            else:
                title = f"{key[:2]}   /   {notes[0][key]['cue']}   /   Smile"
            label(frame, (8, 5), "port/" + title + "   ·   Age 40   ·   No hat   ·   Still air", 19, MINT)
            for j, side in enumerate(SIDES):
                x = 8 + j * size[0] // 2
                info = notes[j][key]
                caption = side
                if group != "crowd":
                    caption += f"   ·   {LEVELS[info['level']]}   ·   {info['pixels']:.1f} px"
                label(frame, (x, 36), caption, 18)
                with Image.open(roots[j] / group / (key + ".png")) as image:
                    frame.paste(image, (x, 70 + (size[1] - 80 - image.height) // 2))
            encoder.stdin.write(frame.tobytes())
    if encoder.returncode:
        raise RuntimeError("Could not encode " + group)


def include(roots, out, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    data = {
        "wide": (cast, (400, 480)),
        "levels": ([f"{i:02}-{k}" for i in range(25) for k in range(5)], (312, 424)),
        "motion": ([f"{style}-{light}-{i:02}" for style in TURNS for light in range(2) for i in range(48)], (410, 768)),
        "crowd": ([f"{i:02}" for i in range(60)], (896, 624)),
        "zoom": ([f"{index:02}-{i:02}" for index in ZOOM for i in range(77)],
                 lambda p: (448, 1184 if p.name.startswith("00-") else 566)),
    }
    rows = []
    for side, source in zip(SIDES, roots):
        dest = out / side.lower()
        for name in cast:
            current = read(source / "wide" / (name + ".json"))
            main = read(source / "cast" / (name + ".json"))
            if (current["person"], current["age"], current["style"]) != (main["person"], main["age"], main["traits"]["hair_style"]):
                raise ValueError(f"Wide view does not match {side} {name}")
        for group, (keys, size) in data.items():
            inspect(source / group, keys, size, manifest[side]["images"])
            if group != "wide":
                cues = read(source / group / "capture.json")
                if sorted(cues) != sorted(keys) or any(r["age"] != 40 for r in cues.values()):
                    raise ValueError(f"Unexpected capture at {side} {group}")
            shutil.copytree(source / group, dest / group)
        costs = read(source / "distance-cost.json")
        if [(r["work"], r["mode"]) for r in costs] != [
                (work, mode) for work in ("parted", "twists", "high_curls", "gallery", "crowd")
                for mode in ("full", "medium", "low", "distant", "auto")]:
            raise ValueError("Incomplete cost comparison")
        rows.extend({"side": side, **row} for row in costs)
        shutil.copyfile(source / "distance-cost.json", dest / "distance-cost.json")
    with (out / "costs.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    for page, age in enumerate(AGES):
        levels(roots, page).save(out / f"levels-{page+1}.png")
        wide(roots, age).save(out / f"wide-{age}.png")
    for key in ("motion", "zoom", "crowd"):
        film(roots, out / (key + ".mp4"), key)


def links():
    names = ["costs.csv", "zoom.mp4", "motion.mp4", "crowd.mp4",
             *[f"levels-{page+1}.png" for page in range(5)], *[f"wide-{age}.png" for age in AGES]]
    return "".join(f'<a href="{name}">{name.split(".")[0].capitalize()}</a>' for name in names)
