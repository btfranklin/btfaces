"""Add the clay, section, expression and dressed motion studies to a lifetime review."""
import csv
import shutil
import subprocess

from PIL import Image, ImageChops, ImageDraw

from bundle import MINT, PAPER, digest, label, photo
from volume import AGES, ANGLES, PATTERNS


def clay_sheet(sources, age, angle):
    canvas = Image.new("RGB", (1660, 1080), PAPER)
    label(canvas, (10, 10), f"Age {age}   /   Clay · {angle}   /   Before · After", 23, MINT)
    for i in range(25):
        x, y = 6 + i % 5 * 332, 50 + i // 5 * 206
        label(canvas, (x, y), f"port/{i:02}", 14)
        for j, src in enumerate(sources):
            photo(canvas, src / "clay" / f"{i:02}-{age}-{angle}.png", x + j * 160, y + 23, 160)
    return canvas


def patterns(source):
    canvas = Image.new("RGB", (1600, 1150), PAPER)
    label(canvas, (12, 10), "port/09   /   Age 85   /   Same aging curves", 26, MINT)
    for i, name in enumerate(PATTERNS):
        label(canvas, (i * 400 + 10, 56), name.capitalize(), 24)
        for j, angle in enumerate(ANGLES):
            with Image.open(source / "clay" / f"{name}-{angle}.png") as im:
                canvas.paste(im.crop((114, 120, 686, 620)).resize((400, 350), Image.Resampling.LANCZOS),
                             (i * 400, 92 + j * 352))
    return canvas


def compare(source):
    rows = list(csv.DictReader((source / "landmarks.csv").open()))
    canvas = Image.new("RGB", (1640, 1010), PAPER)
    label(canvas, (10, 10), "Age 85   /   Strongest local changes   /   Shaded and clay", 22, MINT)
    seen = set()
    for i, name in enumerate(("temple", "under_eye", "pad", "lower_cheek", "jowl", "chin", "throat", "pad")):
        cases = [r for r in rows if r["sample"].endswith("-85") and r["landmark"] == name
                 and r["sample"] not in seen]
        field = "right_mm" if name == "temple" else "up_mm" if i == 7 else "forward_mm"
        strongest = max(cases, key=lambda row: abs(float(row[field])))
        key = strongest["sample"]
        seen.add(key)
        x, y = i % 2 * 820, 53 + i // 2 * 239
        label(canvas, (x + 8, y), f"port/{key[:2]}   {name.replace('_', ' ')}   {float(strongest[field]):+.2f} mm {field[:-3]}", 17)
        for j, path in enumerate([source / "cast" / (key + "-large.png")] +
                                 [source / "clay" / f"{key}-{a}.png" for a in ANGLES]):
            with Image.open(path) as im:
                canvas.paste(im.crop((116, 100, 684, 680)).resize((203, 207), Image.Resampling.LANCZOS),
                             (x + j * 204, y + 25))
    return canvas


def contact(source):
    canvas = Image.new("RGB", (1536, 1160), PAPER)
    label(canvas, (12, 8), "Age 85   /   Low · High   /   Press · Smile · Open", 23, MINT)
    for i, key in enumerate(("09", "066", "005", "076")):
        y = 44 + i * 278
        label(canvas, (12, y), ("port/" if len(key) == 2 else "check/") + key, 16)
        for j, direction in enumerate(("low", "high")):
            for k, pose in enumerate(("press", "smile", "open")):
                photo(canvas, source / "contact" / f"{key}-{direction}-{pose}.png",
                      (j * 3 + k) * 256, y + 22, 254)
    return canvas


def sections(source):
    traces = {}
    with (source / "sections.csv").open() as stream:
        for row in csv.DictReader(stream):
            traces.setdefault((row["sample"], int(row["height_mm"])), []).append(
                (float(row["x_mm"]), float(row["after_forward_mm"])))
    canvas = Image.new("RGB", (1450, 1090), PAPER)
    label(canvas, (15, 10), "port/09   /   Age 85   /   Front surface in mm", 25, MINT)
    colors = ("#c2cad9", MINT, "#f6b37c", "#dc91ba")
    pen = ImageDraw.Draw(canvas)
    for i, name in enumerate(PATTERNS):
        label(canvas, (620 + i * 196, 12), name.capitalize(), 20, colors[i])
    for j, y in enumerate((-30, -52, -85)):
        top = 56 + j * 343
        label(canvas, (10, top), f"Height {y} mm", 18)
        for h in range(-30, 51, 10):
            py = top + 190 - h * 3.2
            pen.line((122, py, 1322, py), fill="#334255")
            label(canvas, (61, py - 7), str(h))
        for x in range(-50, 51, 10):
            pen.line((722 + x * 12, top + 30, 722 + x * 12, top + 289), fill="#334255")
            label(canvas, (710 + x * 12, top + 292), str(x))
        for color, key in zip(colors, PATTERNS):
            pen.line([(722 + 12 * x, top + 190 - z * 3.2)
                      for x, z in traces[key, y] if abs(x) <= 50], fill=color, width=3)
    return canvas


def clip(sources, out):
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "1280x1200",
               "-pix_fmt", "rgb24", "-r", "16", "-i", "-", "-c:v", "libx264", "-preset", "fast",
               "-threads", "2", "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for frame in range(96):
            canvas = Image.new("RGB", (1280, 1200), PAPER)
            action = "Turn" if frame < 24 else "Lift and set down"
            for i, age in enumerate((25, 85)):
                y = 600 * i
                label(canvas, (10, y + 4), f"port/09   /   Age {age}   /   {action}   /   Case · Fitted shirt · Still air", 21, MINT)
                for j, s in enumerate(sources):
                    label(canvas, (j * 640 + 10, y + 32), ("Before", "After")[j], 17)
                    with Image.open(s / "collar" / f"{age}-{frame:03}.png") as im:
                        if im.size != (640, 540) or im.getcolors(4):
                            raise ValueError(f"Unexpected collar image at {frame}")
                        canvas.paste(im, (j * 640, y + 60))
            encoder.stdin.write(canvas.tobytes())
    if encoder.returncode:
        raise RuntimeError("Collar film encoding failed")


def include(sources, out, manifest):
    for side, src in zip(("Before", "After"), sources):
        dest = out / side.lower() / "clay"
        dest.mkdir()
        keys = [f"{i:02}-{age}" for i in range(25) for age in AGES]
        if side == "After":
            keys.extend(PATTERNS)
        for key in keys:
            for angle in ANGLES:
                path = src / "clay" / f"{key}-{angle}.png"
                with Image.open(path) as image:
                    rgb = image.convert("RGB")
                    bg = Image.new("RGB", rgb.size, rgb.getpixel((0, 0)))
                    box = ImageChops.difference(rgb, bg).getbbox()
                    if (rgb.size != (800, 870) or not box or min(box[:2]) == 0
                            or box[2] == rgb.width or box[3] == rgb.height):
                        raise ValueError(f"Check clay framing at {path}")
                manifest[side]["images"]["clay/" + path.name] = digest(path)
                shutil.copyfile(path, dest / path.name)
    for age in AGES:
        for angle in ANGLES:
            clay_sheet(sources, age, angle).save(out / f"{angle}-{age}.png")
    for name in ("landmarks.csv", "sections.csv", "stress.json"):
        shutil.copyfile(sources[1] / name, out / name)
    for study in (patterns, compare, contact, sections):
        study(sources[1]).save(out / (study.__name__ + ".png"))
    shutil.copytree(sources[1] / "contact", out / "after" / "contact")
    for path in (sources[1] / "contact").glob("*.png"):
        manifest["After"]["images"]["contact/" + path.name] = digest(path)
    clip(sources, out / "collar.mp4")
