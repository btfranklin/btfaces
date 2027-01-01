"""Match raking light and motion captures from creases.gd across two revisions."""

import csv
import shutil
import subprocess

from PIL import Image, ImageChops, ImageStat

from bundle import CORE, MINT, PAPER, digest, label, photo

POSES = ("neutral", "smile", "squint", "raise")
SMALL = ("smile-directory", "smile-call")
LIGHT = ("front", "side", "low")
PATTERNS = ("off", "forehead", "eyes", "mouth")
SIDES = ("Before", "After")


def pairs(roots, names, columns, title, size):
    w, h = size
    rows = (len(names) + columns - 1) // columns
    sheet = Image.new("RGB", ((2*w+6)*columns, 43+(h+27)*rows), PAPER)
    label(sheet, (7, 6), title + "   /   Before · After", 18, MINT)
    for i, (name, caption) in enumerate(names):
        x = (i % columns) * (2*w+6) + 2
        y = 40 + (i // columns) * (h+27)
        label(sheet, (x, y), caption, 16)
        for j, root in enumerate(roots):
            photo(sheet, root / (name + ".png"), x+j*w, y+22, w)
    return sheet


def render_sheets(roots, out):
    for pose in (*POSES, *SMALL):
        names = [(f"{i:02}-{pose}", f"port/{i:02}") for i in range(25)]
        size = CORE[pose.split("-")[1]] if pose in SMALL else (196, 196)
        title = f"Age 70   /   Side light   /   {pose.replace('-', ' · ').title()}"
        pairs(roots, names, 5, title, size).save(out / ("crease-" + pose + ".png"))
    palette = [(f"tone-{i}-{light}", f"Tone {i*.25:.2f}   /   {light}")
               for i in range(5) for light in LIGHT]
    pairs(roots, palette, 3, "port/09   /   Age 85", (285, 285)).save(out / "palette.png")
    sheet = Image.new("RGB", (1208, 1290), PAPER)
    for i, name in enumerate(PATTERNS):
        x, y = i % 2 * 604, i // 2 * 645
        label(sheet, (x+6, y+5), f"port/09   ·   Age 78   /   {name.title()}   /   Side light", 19, MINT)
        photo(sheet, roots[1] / (name + ".png"), x, y+37, 600)
    sheet.save(out / "regions.png")


def film(roots, out, aging):
    fps, length = (6, 61) if aging else (20, 96)
    args = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "1200x668", "-pix_fmt", "rgb24",
            "-r", str(fps), "-i", "-", "-c:v", "libx264", "-preset", "fast", "-threads", "2",
            "-crf", "15", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    with subprocess.Popen(args, stdin=subprocess.PIPE) as proc:
        for frame in range(length):
            age = frame + 25 if aging else 70
            name = f"age-{age:02}" if aging else f"turn-{frame:03}"
            action = "Neutral" if aging else ("Brow raise", "Squint", "Smile")[frame // 32]
            canvas = Image.new("RGB", (1200, 668), PAPER)
            label(canvas, (10, 2), f"port/09   /   Age {age}   /   {action}   /   Side light · No headwear · Still air", 23, MINT)
            for j, (side, root) in enumerate(zip(SIDES, roots)):
                label(canvas, (600*j+10, 36), side, 18)
                photo(canvas, root / (name + ".png"), 600*j, 68, 600)
            repeats = 5 if aging and frame in (0, length-1) else 1
            proc.stdin.write(canvas.tobytes()*repeats)
    if proc.returncode:
        raise RuntimeError(f"Failed to encode {out}")


def include(sources, out, manifest):
    roots = [src / "creases" for src in sources]
    names = [f"{i:02}-{pose}" for i in range(25) for pose in (*POSES, *SMALL)]
    names += [f"tone-{i}-{light}" for i in range(5) for light in LIGHT]
    names += [f"turn-{i:03}" for i in range(96)] + [f"age-{i:02}" for i in range(25, 86)]
    for j, side in enumerate(SIDES):
        dest = out / side.lower() / "creases"
        dest.mkdir()
        for name in names + (list(PATTERNS) if j else []):
            path = roots[j] / (name + ".png")
            view = name.partition("-")[2]
            dims = CORE[view.removeprefix("smile-")] if view in SMALL else (600, 600)
            with Image.open(path) as image:
                if image.size != dims or image.getcolors(8):
                    raise ValueError(f"Check {path}")
            manifest[side]["images"]["creases/" + path.name] = digest(path)
            shutil.copyfile(path, dest / path.name)
    with (out / "crease-differences.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["sample", "mean_channel_rms_8bit"])
        for name in names:
            with Image.open(roots[0]/(name+".png")) as a, Image.open(roots[1]/(name+".png")) as b:
                values = ImageStat.Stat(ImageChops.difference(a.convert("RGB"), b.convert("RGB"))).rms
                writer.writerow([name, round(sum(values)/3, 5)])
    dressed = [src / "dressed" for src in sources]
    poses = [(f"70-{i:03}", key) for i, key in enumerate(("Neutral", "Smile", "Suspicion", "Concern"))]
    for root, side in zip(dressed, SIDES):
        dest = out / side.lower() / "dressed"
        dest.mkdir()
        for key, _ in poses:
            path = root / (key + ".png")
            with Image.open(path) as image:
                if image.size != (640, 540) or image.getcolors(8):
                    raise ValueError(f"Check attached head at {path}")
            shutil.copyfile(path, dest / path.name)
            manifest[side]["images"]["dressed/" + path.name] = digest(path)
    title = "port/09   /   Age 70   /   Standing · Fitted shirt · Still air"
    pairs(dressed, poses, 1, title, (640, 540)).save(out / "dressed.png")
    render_sheets(roots, out)
    film(roots, out / "expressions.mp4", False)
    film(roots, out / "close-aging.mp4", True)


def links():
    sheets = "".join(f'<a href="crease-{key}.png">{key.replace("-", " · ").title()}</a>'
                     for key in (*POSES, *SMALL))
    return sheets + """
<a href="palette.png">Lighting and pigment</a><a href="regions.png">Region controls</a>
<a href="expressions.mp4">Expression sequence</a><a href="close-aging.mp4">Close aging</a>
<a href="crease-differences.csv">Image differences</a>
<a href="dressed.png">Attached head</a>"""
