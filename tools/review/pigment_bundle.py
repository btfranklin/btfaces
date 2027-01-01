"""One stable haircut across ages, plus a full-length annual braid study."""
import csv
import math
import shutil
import subprocess

from PIL import Image, ImageChops

from bundle import MINT, PAPER, digest, label, photo
from hair_bundle import inspect, wide
from lifetimes import AGES, SIDES, read

VIEWS = ("front", "side", "top")
FIELDS = ("scalp_gray", "beard_gray", "mustache_gray", "brow_gray",
          "temple_loss", "crown_loss", "diffuse_loss", "brow_density")
CAPTIONS = ("Previous", "Held at 25", "Natural")
CASES = ((0, "Temples first"), (11, "Early silver"), (13, "Beard first"),
         (14, "Late color change"), (19, "Silver beard, darker scalp"), (3, "Crown thinning"))


def check_group(folder, held, side):
    table = []
    for index in range(26):
        braid = index == 25
        person = 7 if braid else index
        for age in (range(25, 86) if braid else AGES):
            stem = f"braid-{age}" if braid else f"{index:02}-{age}"
            row = read(folder / (stem + ".json"))
            t = row["traits"]
            if (row["person"] != side["identities"][person] or row["held"] != held
                    or t["age_years"] != age or t["hair_style"] != ("braid" if braid else "crew")
                    or t["beard_style"] != ("clean" if braid else "full")):
                raise ValueError(f"Check fixed controls at {stem}")
            if "scalp_gray" in t:
                clock = 25 if held else age
                if t["pigment_age"] != clock or t["density_age"] != clock:
                    raise ValueError(f"Check ages at {stem}")
                values = [t[key] for key in FIELDS]
                if not all(math.isfinite(v) and 0 <= v <= 1 for v in values):
                    raise ValueError(f"Check fractions at {stem}")
                table.append((stem, age, t["gray_pattern"], *values))
            for view in (("plait",) if braid else VIEWS):
                path = folder / f"{stem}-{view}.png"
                with Image.open(path) as im:
                    bg = Image.new("RGB", im.size, im.getpixel((0, 0))[:3])
                    box = ImageChops.difference(im.convert("RGB"), bg).getbbox()
                    if (im.size != (384, 448 if braid else 400) or not box or box[0] == 0
                            or box[2] == im.width or box[1] == 0 or (braid and box[3] == im.height)):
                        raise ValueError(f"Check framing at {path}")
                side["images"][f"{folder.name}/{path.name}"] = digest(path)
    return table


def page(dirs, angle, age):
    sheet = Image.new("RGB", (3400, 5*280+58), PAPER)
    label(sheet, (10, 7), f"Age {age}   /   Crew cut and full beard   /   {angle.capitalize()}   /   " +
          "   ·   ".join(CAPTIONS), 29, MINT)
    for person in range(25):
        x, y = person % 5 * 680 + 5, person // 5 * 280 + 58
        info = read(dirs[-1] / f"{person:02}-{age}.json")["traits"]
        label(sheet, (x, y), f"port/{person:02}   /   {info['gray_pattern'].capitalize()}", 20)
        for j, folder in enumerate(dirs):
            photo(sheet, folder / f"{person:02}-{age}-{angle}.png", x+j*223, y+32, 221)
    return sheet


def examples(directory):
    sheet = Image.new("RGB", (5*296+10, len(CASES)*358+48), PAPER)
    for j, age in enumerate(AGES):
        label(sheet, (j*296+10, 7), f"Age {age}", 24, MINT)
    for i, (who, title) in enumerate(CASES):
        y = 48 + i*358
        label(sheet, (10,y), f"port/{who:02}    /    {title}", 22)
        angle = {0:"side", 3:"top"}.get(who,"front")
        for j, age in enumerate(AGES):
            photo(sheet, directory / f"{who:02}-{age}-{angle}.png", j*296+10, y+34, 291)
    return sheet


def film(dirs, output):
    command = ["ffmpeg","-y","-v","error","-f","rawvideo","-pix_fmt","rgb24","-s","852x380",
               "-r","5","-i","-","-c:v","libx264","-crf","15","-threads","2","-pix_fmt","yuv420p",
               "-movflags","+faststart",str(output)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for age in range(25,86):
            page = Image.new("RGB",(852,380),PAPER)
            label(page,(9,4),f"Age {age}    /    port/07    /    Braided hair",30,MINT)
            for i, directory in enumerate(dirs):
                label(page,(i*284+5,50),CAPTIONS[i],21)
                # Keep one camera and native pixels. Trim the same empty
                # margins from all three views throughout the film.
                with Image.open(directory / f"braid-{age}-plait.png") as frame:
                    page.paste(frame.crop((53, 22, 331, 306)), (i*284+3, 88))
            data = page.tobytes()
            for _ in range(6 if age in (25,85) else 1):
                encoder.stdin.write(data)
    if encoder.returncode:
        raise RuntimeError("Could not encode the braid timeline")


def include(roots, out, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    dirs = [roots[0]/"pigment",roots[1]/"held",roots[1]/"pigment"]
    for side, root in zip(SIDES, roots):
        inspect(root / "wide",cast,(400,480),manifest[side]["images"])
        shutil.copytree(root / "wide",out / side.lower() / "wide")
    for i, folder in enumerate(dirs):
        side = SIDES[int(i > 0)]
        rows = check_group(folder, i == 1, manifest[side])
        if i == 2:
            if len(rows) != 186:
                raise ValueError("Missing hair samples")
            with (out/"grooming.csv").open("w",newline="") as stream:
                writer = csv.writer(stream)
                writer.writerow(["sample","age","pattern",*FIELDS])
                writer.writerows(rows)
        shutil.copytree(folder,out / side.lower() / folder.name)
    for age in AGES:
        wide(roots,age).save(out/f"wide-{age}.png")
        for angle in VIEWS:
            page(dirs,angle,age).save(out/f"{angle}-{age}.png")
    examples(dirs[-1]).save(out/"schedules.png")
    film(dirs,out/"braid.mp4")


def links():
    return ('<a href="schedules.png">Six paths</a><a href="braid.mp4">Annual braid</a>'
            '<a href="grooming.csv">Hair measurements</a>' +
            ''.join(f'<a href="{v}-{age}.png">{v.capitalize()} {age}</a>'
                    for v in (*VIEWS,"wide") for age in AGES))
