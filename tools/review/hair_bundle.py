"""Build the hair and attachment studies from native Godot output."""
import csv
import json
import shutil
import subprocess

from PIL import Image, ImageChops

from bundle import label, photo, PAPER, MINT, digest
from lifetimes import AGES, read

# Closest supported previous cuts. The second inset repeats that cut with
# the new renderer. The large tile shows the requested variant.
FAMILIES = {
    "short": "crop", "medium": "parted", "long": "parted", "gathered": "swept",
    "braided": "swept", "pinned": "swept", "voluminous": "curly",
    "sculpted": "crop", "textured": "curly", "sparse": "bare",
}
EXAMPLES = ("curly", "bob", "wavy", "high_tail", "twin_braids", "high_bun",
            "high_curls", "mohawk", "ringlets", "crown_loss")


def inspect(folder, names, size, hashes):
    files = sorted(folder.glob("*.png"), key=lambda path: path.stem)
    if [path.stem for path in files] != sorted(names):
        raise ValueError(f"Missing or unexpected images in {folder}")
    for path in files:
        with Image.open(path) as image:
            expected = size(path) if callable(size) else size
            rgb = image.convert("RGB")
            background = Image.new("RGB", expected, rgb.getpixel((0, 0)))
            if image.size != expected:
                raise ValueError(f"Incorrect viewport at {path}")
            mask = ImageChops.difference(rgb, background)
            # The body turn frames the head and hat. The shoulders and chest
            # extend outside the shot. Fitting close-ups end at the collar.
            if folder.name == "hat":
                mask = mask.crop((0, 0, image.width, image.height // 2))
            box = mask.getbbox()
            cropped_body = folder.name in ("hat", "fittings")
            if (not box or min(box[:2]) == 0 or box[2] == image.width
                    or (not cropped_body and box[3] == image.height)):
                raise ValueError(f"Incomplete silhouette at {path}")
        hashes[str(path.relative_to(folder.parent))] = digest(path)


def family_sheet(roots, family):
    sheet = Image.new("RGB", (1680, 1580), PAPER)
    base = FAMILIES[family]
    label(sheet, (10, 5), f"{family.title()}   /   age 35", 24, MINT)
    label(sheet, (340, 10), f"Insets   {base} before and after     ·     Main   selected cut     ·     Length in cm used / available", 19)
    for i in range(25):
        x, y = 10 + i % 5 * 334, 47 + i // 5 * 306
        name = roots[1] / "family" / f"{family}-{i:02}"
        row = read(name.with_suffix(".json"))
        style = row["style"].replace("_", " ")
        label(sheet, (x, y), f"{i:02}   {style}", 17)
        label(sheet, (x+208, y), f"{row['used_m']*100:.1f} / {row['available_m']*100:.1f}", 15, MINT)
        photo(sheet, name.with_suffix(".png"), x, y+26, 224)
        for j, root in enumerate(roots):
            path = root / "base" / f"{i:02}-{base}.png"
            photo(sheet, path, x+227, y+26+j*135, 98)
    return sheet


def wide(roots, age):
    sheet = Image.new("RGB", (1660, 1150), PAPER)
    label(sheet, (8, 9), f"Whole silhouette    /    age {age}    /    before and after", 22, MINT)
    for i in range(25):
        x, y = 6 + i % 5 * 332, 46 + i // 5 * 220
        name = f"{i:02}-{age}"
        style = read(roots[1] / "wide" / (name + ".json"))["style"].replace("_", " ")
        label(sheet, (x, y), f"port/{i:02}    ·    {style}", 15)
        for j, root in enumerate(roots):
            photo(sheet, root / "wide" / (name + ".png"), x + 160*j, y+22, 160)
    return sheet


def grid(groups, title, width, height, columns):
    rows = (len(groups) + columns - 1) // columns
    sheet = Image.new("RGB", ((width + 6)*columns, 50 + (height+35)*rows), PAPER)
    label(sheet, (8, 8), title, 22, MINT)
    for i, (caption, path) in enumerate(groups):
        x, y = 3 + i % columns * (width+6), 48 + i // columns * (height+35)
        label(sheet, (x, y), caption, 16)
        photo(sheet, path, x, y + 26, width)
    return sheet


def studies(roots, out):
    root = roots[1]
    for i in range(2):
        order = [(f"{style.replace('_', ' ')}   /   {view}", root / "angles" / f"{style}-{view}.png")
                 for style in EXAMPLES[5*i:5*i+5] for view in ("front", "side", "back", "top")]
        grid(order, "port/09   /   Age 35   /   Same anatomy across five families", 300, 360, 4).save(out / f"angles-{i+1}.png")
    cases = [(f"Age {age}   /   {view}", root / "fittings" / f"{age:02}-{view}.png")
             for age in (6, 35, 85) for view in ("front", "side", "axes", "contact")]
    grid(cases, "port/09   /   Eyewear, earrings, marker frames and protected regions", 380, 380, 4).save(out / "fittings.png")
    grid([("Free guides", root / "angles/free.png"), ("Proposed routing", root / "angles/cap.png")],
         "High tail   /   Age 35   /   Diagnostic cap, 22 mm rear opening", 400, 480, 2).save(out / "cap.png")
    cases = [(f"{side}   /   {style}", path / "dressed" / f"long-{i}.png")
             for i in range(4) for path, side, style in zip(roots, ("Before", "After"), ("crop", "wavy"))]
    grid(cases, "port/09   /   Age 35   /   Walking pose · Fitted shirt · Still air", 352, 658, 4).save(out / "long-body.png")


def film(roots, out, hat):
    size = (1060, 600) if hat else (580, 678)
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "%dx%d" % size,
               "-pix_fmt", "rgb24", "-r", "16", "-i", "-", "-c:v", "libx264", "-preset", "fast",
               "-threads", "2", "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for i in range(48 if hat else 96):
            frame = Image.new("RGB", size, PAPER)
            label(frame, (10, 7), "port/09   ·   Age 35   ·   Still air", 20, MINT)
            if hat:
                for j, source in enumerate(roots):
                    caption = ("Before   /   Eye frame", "After   /   Fitted marker")[j]
                    label(frame, (8+j*528, 38), caption + "   ·   Field hat   ·   Turning", 18)
                    photo(frame, source / "hat" / f"turn-{i:02}.png", 8+j*528, 70, 520)
            else:
                label(frame, (10, 38), "High curls   /   Full detail   ·   No hat   ·   One turn", 18)
                photo(frame, roots[1] / "turn" / f"turn-{i:02}.png", 10, 68, 560)
            encoder.stdin.write(frame.tobytes())
    if encoder.returncode:
        raise RuntimeError("Video encoding failed")


def include(roots, out, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    common = {
        "wide": (cast, (400, 480)),
        "base": ([f"{i:02}-{style}" for i in range(25) for style in set(FAMILIES.values())], (400, 480)),
        "hat": ([f"turn-{i:02}" for i in range(48)], (520, 520)),
        "dressed": ([f"long-{i}" for i in range(4)], (460, 860)),
    }
    extra = {
        "family": ([f"{key}-{i:02}" for key in FAMILIES for i in range(25)], (400, 480)),
        "angles": ([f"{cut}-{view}" for cut in EXAMPLES for view in ("front", "side", "back", "top")] + ["free", "cap"], (400, 480)),
        "fittings": ([f"{age:02}-{view}" for age in (6, 35, 85) for view in ("front", "side", "axes", "contact")], (480, 480)),
        "turn": ([f"turn-{i:02}" for i in range(96)], (560, 600)),
    }
    for index, side in enumerate(("Before", "After")):
        src = roots[index]
        for key, (names, size) in (common | (extra if index else {})).items():
            inspect(src / key, names, size, manifest[side]["images"])
            shutil.copytree(src / key, out / side.lower() / key)
        for name in cast:
            row = read(src / "wide" / f"{name}.json")
            fixed = read(src / "cast" / f"{name}.json")
            if (row["person"], row["age"], row["style"]) != (fixed["person"], fixed["age"], fixed["traits"]["hair_style"]):
                raise ValueError(f"Wide crop mismatch at {side} {name}")
        for name in common["base"][0]:
            row = read(src / "base" / f"{name}.json")
            if row["person"] != manifest[side]["identities"][int(name[:2])] or row["style"] != name[3:]:
                raise ValueError(f"Wrong reference for {name}")
    records = []
    for key in extra["family"][0]:
        row = read(roots[1] / "family" / (key + ".json"))
        index = int(key[-2:])
        if (row["person"] != manifest["After"]["identities"][index] or row["age"] != 35
                or row["family"] != key[:-3] or row["used_m"] > row["available_m"] + .00001
                or row["required_m"] > row["available_m"]):
            raise ValueError(f"Unmatched or infeasible example at {key}")
        records.append({"id": f"port/{index:02}", **row})
    with (out / "lengths.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=list(records[0]))
        writer.writeheader()
        writer.writerows(records)
    for name in FAMILIES:
        family_sheet(roots, name).save(out / (name + ".png"))
    for age in AGES:
        wide(roots, age).save(out / f"wide-{age}.png")
    studies(roots, out)
    film(roots, out / "hat.mp4", True)
    film(roots, out / "turn.mp4", False)


def links():
    names = ["fittings.png", "long-body.png", "hat.mp4", "turn.mp4", "cap.png", "angles-1.png",
             "angles-2.png", "lengths.csv", *[f"wide-{age}.png" for age in AGES],
             *[f"{name}.png" for name in FAMILIES]]
    return "".join(f'<a href="{name}">{name.split(".")[0].capitalize()}</a>' for name in names)
