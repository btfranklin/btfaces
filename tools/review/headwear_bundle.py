"""Pair the field hat with the fitted wardrobe and verify removal."""
from collections import defaultdict
import csv
import shutil
import subprocess

from PIL import Image, ImageChops

from bundle import MINT, PAPER, digest, label, photo
from hair_bundle import inspect, wide
from lifetimes import AGES, SIDES, read

STYLES = ("desert_hat", "cap", "closed_cap", "helmet", "hood", "desert_wrap",
          "turban", "bandana", "shawl", "braid_wrap", "dust_cover",
          "goggles_over_wrap", "hat_over_scarf")
ORBITS = {"cap": 9, "turban": 10, "desert_hat": 4, "goggles_over_wrap": 1, "helmet": 9, "dust_cover": 3}
SECTIONS = tuple(ORBITS)[:4]


def title(style):
    return style.replace("_", " ").capitalize()


def read_changes(folder, styles):
    rows = {}
    for path in sorted(folder.glob("changes-*.csv")):
        with path.open() as source:
            for row in csv.DictReader(source):
                key = int(row["id"]), row["request"]
                if key in rows or row["pixel_difference"] != "0":
                    raise ValueError(f"Duplicate or shifted pose at {folder} {key}")
                rows[key] = row
    if set(rows) != {(i, style) for style in styles for i in range(25)}:
        raise ValueError(f"Incomplete wardrobe at {folder}")
    return rows


def uncovered(folder, person, style):
    # A single-item recapture can have its own uncovered frame.
    paired = f"{person:02}-{style}-free"
    return paired if (folder / (paired + ".png")).is_file() else f"{person:02}-free"


def wardrobe(roots, records, style):
    page = Image.new("RGB", (2000, 1630), PAPER)
    label(page, (10, 8), title(style) + "   /   Age 35   /   Left · previous field hat above free hair     Center · fitted     Right · restored", 23, MINT)
    for i in range(25):
        row = records[i, style]
        x, y = 400 * (i % 5) + 5, 312 * (i // 5) + 50
        label(page, (x, y), f"port/{i:02}   /   {title(row['cut'])}", 16)
        label(page, (x, y+24), title(row["change"] or row["decision"]), 15, MINT)
        # Larger central tile for the fitted case. All four native files
        # remain in the archive, including the separately rendered restore.
        photo(page, roots[0] / "hats" / f"{i:02}-field.png", x, y+57, 100)
        folder = roots[1] / "hats"
        photo(page, folder / (uncovered(folder, i, style) + ".png"), x, y+178, 100)
        photo(page, roots[1] / "hats" / f"{i:02}-{style}.png", x+103, y+57, 202)
        photo(page, roots[1] / "hats" / f"{i:02}-{style}-restored.png", x+308, y+148, 82)
    return page


def cutaways(folder):
    page = Image.new("RGB", (1920, 1160), PAPER)
    label(page, (6, 5), "Age 35    /    Gold · head and estimated compressed hair    /    Aqua · panel and exit", 22, MINT)
    for i, style in enumerate(SECTIONS):
        x = 480*i
        label(page, (x+5, 43), f"port/{ORBITS[style]:02}    ·    {title(style)}", 19)
        photo(page, folder / f"{style}-section.png", x, 74, 476)
    for i, (key, caption) in enumerate([("refusal", "Helmet refused · cap remains"),
                                       ("approved", "Restyle approved · tie lowered"),
                                       ("jaw-relaxed", "Full beard · relaxed jaw"),
                                       ("jaw-open", "Full beard · open jaw")]):
        label(page, (i*480+5, 606), caption, 19, MINT)
        photo(page, folder / (key+".png"), i*480, 637, 476)
    return page


def orbit(folder, path):
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "1440x1160",
               "-pix_fmt", "rgb24", "-r", "12", "-i", "-", "-c:v", "libx264", "-preset", "fast",
               "-threads", "2", "-crf", "15", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(path)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for j in range(48):
            frame = Image.new("RGB", (1440, 1160), PAPER)
            label(frame, (8, 4), "Age 35    /    Orbit    ·    Fixed walk phase    ·    Still air    ·    Dust cover with jaw motion", 21, MINT)
            for i, (style, person) in enumerate(ORBITS.items()):
                x, y = i % 3 * 480, i // 3 * 558 + 34
                label(frame, (x+4, y), f"port/{person:02}   ·   {title(style)}", 18)
                photo(frame, folder / f"{style}-{j:02}.png", x, y + 28, 476)
            encoder.stdin.write(frame.tobytes())
    if encoder.returncode:
        raise RuntimeError("Could not encode orbit")


def validate_sweep(path):
    decisions = defaultdict(set)
    covered = set()
    with path.open() as source:
        for row in csv.DictReader(source):
            key = row["person"], row["age"], row["style"], row["item"], row["allow_restyle"]
            decisions[key].add((row["decision"], row["reason"]))
            if not row["reason"]:
                raise ValueError(f"No explanation at {key}")
            if row["decision"] != "incompatible":
                covered.add((row["style"], row["item"]))
                if float(row["penetration_mm"]) > float(row["contact_tolerance_mm"]):
                    raise ValueError(f"Contact exceeds tolerance at {key}")
    if len(decisions) != 8112 or any(len(d) != 1 for d in decisions.values()) or len(covered) != 41*13:
        raise ValueError(f"Check sweep coverage ({len(decisions)} cases, {len(covered)} successful combinations)")


def check_image(path, size, hashes):
    with Image.open(path) as image:
        mask = ImageChops.difference(image.convert("RGB"), Image.new("RGB", size, image.getpixel((0, 0))[:3]))
        if image.size != size or not mask.getbbox() or mask.getbbox()[1] == 0:
            raise ValueError(f"Check framing at {path}")
    hashes[str(path.relative_to(path.parent.parent))] = digest(path)


def include(roots, out, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    for side, source in zip(SIDES, roots):
        hashes = manifest[side]["images"]
        for name in cast:
            shot = read(source / "wide" / (name + ".json"))
            main = read(source / "cast" / (name + ".json"))
            if (shot["person"], shot["age"], shot["style"]) != (main["person"], main["age"], main["traits"]["hair_style"]):
                raise ValueError(f"Wide view does not match {side} {name}")
        inspect(source / "wide", cast, (400, 480), hashes)
        records = read_changes(source / "hats", ("field",) if side == "Before" else STYLES)
        for (i, style), row in records.items():
            free = uncovered(source / "hats", i, style)
            for part in (free, f"{i:02}-{style}", f"{i:02}-{style}-restored"):
                key = f"hats/{part}.png"
                if key not in hashes:
                    check_image(source / key, (296, 348), hashes)
            if hashes[f"hats/{free}.png"] != hashes[f"hats/{i:02}-{style}-restored.png"]:
                raise ValueError(f"Removal mismatch in {side} for {i} {style}")
            if side == "After" and (row["decision"] == "incompatible" or row["cut"] != previous[i, "field"]["cut"]):
                raise ValueError(f"Changed cut or failed fit at {i} {style}")
        if side == "Before":
            previous = records
        for group in ("wide", "hats"):
            shutil.copytree(source / group, out / side.lower() / group)
    for age in AGES:
        wide(roots, age).save(out / f"wide-{age}.png")
    for style in STYLES:
        wardrobe(roots, records, style).save(out / (style + ".png"))
    validate_sweep(roots[1] / "sweep.csv")
    shutil.copyfile(roots[1] / "sweep.csv", out / "sweep.csv")
    folder = roots[1] / "orbit"
    names = [f"{style}-{i:02}" for style in ORBITS for i in range(48)]
    for key in names + [s+"-section" for s in SECTIONS] + ["refusal", "approved", "jaw-relaxed", "jaw-open"]:
        check_image(folder / (key + ".png"), (476, 520), manifest["After"]["images"])
    shutil.copytree(folder, out / "after" / "orbit")
    cutaways(folder).save(out / "sections.png")
    orbit(folder, out / "orbit.mp4")


def links():
    return ('<a href="orbit.mp4">Orbits</a><a href="sections.png">Sections and refusals</a>'
            '<a href="sweep.csv">Clearance sweep</a>' +
            ''.join(f'<a href="{s}.png">{title(s)}</a>' for s in STYLES) +
            ''.join(f'<a href="wide-{age}.png">Wide {age}</a>' for age in AGES))
