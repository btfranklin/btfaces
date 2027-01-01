"""Pair two Godot lifetime captures, check native images and make an offline review."""

import argparse
from html import escape
import json
from pathlib import Path
import shutil
from statistics import mean, median
import subprocess
from zipfile import ZipFile, ZIP_STORED

from PIL import Image, ImageChops, ImageDraw

from bundle import CORE, MINT, PAPER, INK, digest, label, photo

AGES = (25, 40, 55, 70, 85)
LIFETIMES = (9, 0, 3, 28, 60)
VIEWS = ("large", "directory", "call")
COLORS = {"eyes": "#82dbce", "midface": "#e7b176", "lower": "#acbafa", "skin": "#ed90b2"}
SIDES = ("Before", "After")


def read(path):
    return json.loads(path.read_text())


def validate(folder, hair=False):
    portrait_crops = []
    hashes = {}
    timings = []
    identities = {}
    for group in ("cast", "dark", "bare", "lifetime"):
        for person in (range(25) if group == "cast" else LIFETIMES):
            ages = range(6, 86) if group == "lifetime" else AGES
            for age in ages:
                prefix = folder / group / f"{person:02}-{age:02}"
                row = read(prefix.with_suffix(".json"))
                if (identities.setdefault(person, row["person"]) != row["person"]
                        or age != row["age"] or age != row["traits"]["age_years"]):
                    raise ValueError(f"Identity or age mismatch at {prefix}")
                views = VIEWS if group == "cast" else ("large",)
                if row["levels"] != {view: VIEWS.index(view) for view in views}:
                    raise ValueError(f"Unexpected detail at {prefix}")
                if group == "cast":
                    timings.append(row["build_us"])
                for view in views:
                    path = prefix.with_name(prefix.name + "-" + view + ".png")
                    with Image.open(path) as image:
                        if image.size != CORE[view]:
                            raise ValueError(f"Wrong viewport at {path}")
                        pixels = image.convert("RGB")
                        bg = Image.new("RGB", image.size, pixels.getpixel((0, 0)))
                        bounds = ImageChops.difference(pixels, bg).getbbox()
                        if not bounds or bounds[0] == 0 or bounds[2] == image.width:
                            raise ValueError(f"Empty or clipped output at {path}")
                        if bounds[1] == 0 or bounds[3] == image.height:
                            # Keep the ordinary eye scale. The companion wide view
                            # must include the whole style at all five cast ages.
                            style = row["traits"]["hair_style"]
                            if not hair or style in ("bare", "crop", "buzz", "parted", "crew", "slick"):
                                raise ValueError(f"Clipped output at {path}")
                            portrait_crops.append(str(path.relative_to(folder)))
                    hashes[str(path.relative_to(folder))] = digest(path)
    if len(set(identities.values())) != len(identities):
        raise ValueError("Expected distinct people")
    result = {"identities": identities, "median_build_ms": median(timings) / 1000, "images": hashes}
    if hair:
        result["portrait_crops"] = portrait_crops
    return result


def sheet(sources, view, age):
    # Use the native small portraits. Provide full-size closeups in the viewer.
    width = 160 if view == "large" else CORE[view][0]
    height = round(width * 870 / 800)
    cell = width * 2 + 12
    canvas = Image.new("RGB", (5 * cell, 50 + (height + 32) * 5), PAPER)
    label(canvas, (8, 10), f"Age {age}    /    {view.capitalize()}    /    Before  ·  After", 22, MINT)
    for person in range(25):
        x, y = 6 + person % 5 * cell, 50 + person // 5 * (height + 32)
        label(canvas, (x, y), f"port/{person:02}", 14)
        for side, source in enumerate(sources):
            path = source / "cast" / f"{person:02}-{age:02}-{view}.png"
            photo(canvas, path, x + side * width, y + 23, width)
    return canvas


def examples(source):
    rows = [read(source / "cast" / f"{p:02}-55.json")["traits"] for p in range(25)]
    order = sorted(range(25), key=lambda p: mean(rows[p][key + "_onset"] for key in COLORS))
    canvas = Image.new("RGB", (1500, 1000), PAPER)
    label(canvas, (25, 16), "Regional aging   /   ordered by mean onset", 26)
    for j, (name, color) in enumerate(COLORS.items()):
        label(canvas, (740 + j * 180, 20), name.capitalize(), 21, color)
    for i, rank in enumerate((0, 12, 24)):
        person = order[rank]
        traits = rows[person]
        y = 68 + i * 306
        title = ("Early", "Median", "Late")[i]
        label(canvas, (24, y), f"{title}   ·   port/{person:02}", 21, MINT)
        for j, age in enumerate(AGES):
            x = 425 + j * 212
            label(canvas, (x, y), f"Age {age}", 19)
            photo(canvas, source / "cast" / f"{person:02}-{age:02}-large.png", x, y + 38, 208)
        draw = ImageDraw.Draw(canvas)
        for age in range(35, 86, 10):
            x = 32 + (age - 35) * 7
            draw.line([(x, y + 46), (x, y + 238)], fill="#38485c")
            label(canvas, (x - 10, y + 242), str(age))
        for region, color in COLORS.items():
            a, d, s = (traits[f"{region}_{k}"] for k in ("onset", "duration", "strength"))
            points = []
            for step in range(201):
                t = min(1, max(0, (35 + step * .25 - a) / d))
                points.append((32 + step * 1.75, y + 238 - 192 * s * t * t * (3 - 2 * t)))
            draw.line(points, fill=color, width=3)
    return canvas


def outliers(sources):
    """Show the biggest changes in the default-age geometry, including the second cast."""
    canvas = Image.new("RGB", (1700, 912), PAPER)
    label(canvas, (10, 10), "Largest shape changes   /   Before above, after below at the seeded age", 24, MINT)
    data = read(sources[1] / "metrics.json")
    for i, cast in enumerate(("port", "check")):
        rows = data[cast]["change_from_original"]["largest_identity_changes_mm"]
        for j, (key, delta) in enumerate(rows):
            x, y = j * 340 + 6, i * 430 + 55
            before, after = [read(src / "inspect" / (key + ".json")) for src in sources]
            if before["person"] != after["person"] or before["age"] != after["age"]:
                raise ValueError(f"Unmatched outliers at {key}")
            label(canvas, (x, y), f"{key}   /   Age {before['age']:.1f}   /   {delta:.3f} mm", 16)
            for side, source in enumerate(sources):
                with Image.open(source / "inspect" / (key + "-large.png")) as image:
                    crop = image.crop((56, 180, 702, 566)).resize((323, 193), Image.Resampling.LANCZOS)
                    canvas.paste(crop, (x, y + 28 + 196 * side))
    return canvas


def treatments(source):
    """Inspect the same face with graying held fixed and a span of 25 years."""
    canvas = Image.new("RGB", (1600, 934), PAPER)
    label(canvas, (15, 10), "port/19   /   Controlled aging   /   25-year duration", 26, MINT)
    cases = {"off": "Off", "early": "Start 35 · Full", "late": "Start 55 · Full", "mild": "Start 35 · 35%"}
    for row, age in enumerate((55, 85)):
        hashes = {}
        for col, (name, caption) in enumerate(cases.items()):
            path = source / "curves" / name / f"19-{age}-large.png"
            hashes[name] = digest(path)
            x, y = col * 400, 62 + row * 438
            label(canvas, (x + 15, y), f"Age {age}   /   {caption}", 21)
            with Image.open(path) as img:
                canvas.paste(img.crop((171, 177, 571, 563)), (x, y + 40))
        # Before onset the disabled and late cases agree. At the plateau timing no longer matters.
        pair = ("off", "late") if age == 55 else ("early", "late")
        if hashes[pair[0]] != hashes[pair[1]] or len(set(hashes.values())) != 3:
            raise ValueError(f"Check controlled aging at {age}")
    return canvas


def film(sources, output, title):
    command = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-s", "1920x960",
               "-pix_fmt", "rgb24", "-r", "5", "-i", "-", "-c:v", "libx264", "-preset", "fast",
               "-threads", "2", "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(output)]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for age in range(6, 86):
            frame = Image.new("RGB", (1920, 960), PAPER)
            label(frame, (22, 13), f"Age {age}", 40, MINT)
            label(frame, (268, 19), title, 30)
            for i, person in enumerate(LIFETIMES):
                x = 150 + i * 354
                label(frame, (x, 66), f"port/{person:02}", 24)
                for j, source in enumerate(sources):
                    y = 112 + 420 * j
                    photo(frame, source / "lifetime" / f"{person:02}-{age:02}-large.png", x, y, 350)
                    if i == 0:
                        label(frame, (15, y + 160), SIDES[j], 29, MINT if j else INK)
            data = frame.tobytes()
            for _ in range(8 if age in (6, 85) else 2 if age <= 18 else 1):
                encoder.stdin.write(data)
    if encoder.returncode:
        raise RuntimeError("Video encoding failed")


def index(title, volume=False, creases=False, hair=False, distance=False, headwear=False, wind=False, pigment=False, history=False):
    studies = ""
    if volume:
        studies = """
<a href="patterns.png">Volume controls</a><a href="compare.png">Shaded and clay</a>
<a href="contact.png">Expressions</a><a href="collar.mp4">Turn and lift</a>
<a href="sections.png">Sections</a><a href="landmarks.csv">Landmarks</a>
<a href="sections.csv">Section data</a><a href="stress.json">Triangle scan</a>"""
    if creases:
        from crease_bundle import links
        studies += links()
    if hair:
        from hair_bundle import links as hair_links
        studies += hair_links()
    if history:
        from history_bundle import links as history_links
        studies += history_links()
    if pigment:
        from pigment_bundle import links as pigment_links
        studies += pigment_links()
    if wind:
        from wind_bundle import links as wind_links
        studies += wind_links()
    if headwear:
        from headwear_bundle import links as headwear_links
        studies += headwear_links()
    if distance:
        from distance_bundle import links as distance_links
        studies += distance_links()
    return """<!doctype html><html lang="en"><meta charset="utf-8">
<title>Lifetime comparison</title><style>
body{background:#0e151f;color:#e9eef4;font:17px system-ui;margin:1.5em}
a,button,select{color:#77dfc4;background:#1e2937;font:inherit;padding:.4em;border:none}
nav{display:flex;gap:1em;flex-wrap:wrap}figure{display:inline-grid;margin:1em .6em 0 0}
img{max-width:45vw}h1{font-size:1.4em}</style><h1>""" + escape(title) + """</h1>
<nav><a href="lifetime.mp4">Ages 6–85</a><a href="onsets.png">Onset plots</a>
<a href="curves.png">Timing and strength</a><a href="outliers.png">Largest changes</a>
<a href="findings.txt">Findings</a><a href="manifest.json">Manifest</a>
<a href="after/metrics.json">Measurements</a>""" + studies + """</nav>
<p>Choose an age and a view. Click a portrait for its native pixels.</p>
<select id="age" aria-label="Age"></select>
<select id="view" aria-label="View"></select> <a id="grid">Comparison sheet</a>
<main></main><script>
const age=document.querySelector('#age'),view=document.querySelector('#view');
for(const a of [25,40,55,70,85]) age.add(new Option('Age '+a,a));
age.value=70;
const angles=""" + ('["front","quarter","profile"]' if volume else '[]') + """;
const poses=""" + ('["neutral","smile","squint","raise"]' if creases else '[]') + """;
for(const v of ['large','directory','call','dark','bare',...angles])view.add(new Option(v,v));
for(const pose of poses)view.add(new Option('Age 70 · '+pose,pose));
function show(){
 const main=document.querySelector('main'),grid=document.querySelector('#grid');
 main.replaceChildren();
 const v=view.value, close=poses.includes(v), cast=!['dark','bare'].includes(v);
 age.disabled=close;
 if(close)age.value=70;
 const years=age.value;
 grid.hidden=!cast;grid.href=close?'crease-'+v+'.png':v+'-'+years+'.png';
 for(const i of cast?Array.from({length:25},(_,k)=>k):[9,0,3,28,60]){
  const id=String(i).padStart(2,'0'), pair=document.createElement('div');
  for(const side of ['Before','After']){
   const group=angles.includes(v)?'clay':(cast?'cast':v);
   const file=close?'creases/'+id+'-'+v:group+'/'+id+'-'+years+'-'+(cast?v:'large');
   const url=side.toLowerCase()+'/'+file+'.png';
   pair.innerHTML+='<figure><figcaption>port/'+id+' · '+side+' · Age '+years+'</figcaption>'+
    '<a href="'+url+'"><img loading="lazy" alt="'+side+' portrait" src="'+url+'"></a></figure>';
  }
  main.append(pair);
 }
}
age.onchange=view.onchange=show;show();
</script></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("before", "after", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--title", required=True)
    parser.add_argument("--volume", action="store_true", help="Include clay views, measurements and dressed motion")
    parser.add_argument("--creases", action="store_true", help="Include raking light, motion and crease studies")
    parser.add_argument("--hair", action="store_true", help="Include fitted props, wide views, family sheets and turns")
    parser.add_argument("--distance", action="store_true", help="Include level, zoom, motion and cost comparisons")
    parser.add_argument("--headwear", action="store_true", help="Add wardrobe, removal, clearance and orbit captures")
    parser.add_argument("--history", action="store_true", help="Parallel histories and dressed movement")
    parser.add_argument("--pigment", action="store_true", help="Fixed cuts, pigment, density and braid timeline")
    parser.add_argument("--wind", action="store_true", help="Compare motion, drape and wind at fixed action times")
    args = parser.parse_args()
    sources = [args.before, args.after]
    manifest = {name: validate(src, args.hair or args.distance or args.headwear or args.wind or args.pigment or args.history) for name, src in zip(SIDES, sources)}
    if manifest["Before"]["identities"] != manifest["After"]["identities"]:
        raise ValueError("Identity mismatch between revisions")
    out = args.output
    out.mkdir(parents=True, exist_ok=False)
    for name, src in zip(SIDES, sources):
        dest = out / name.lower()
        dest.mkdir()
        for group in ("cast", "dark", "bare", "lifetime", "inspect"):
            shutil.copytree(src / group, dest / group)
        for filename in ("metrics.json", "btfaces.commit", "bthumanoids.commit", "loading.txt", "frames.json"):
            shutil.copyfile(src / filename, dest / filename)
        for repo in ("btfaces", "bthumanoids"):
            manifest[name][repo] = (src / (repo + ".commit")).read_text().strip()
    manifest.update({"world": 2857927792, "title": args.title, "ages": AGES,
                     "sizes": {k: CORE[k] for k in VIEWS}, "lifetime_people": LIFETIMES})
    if args.volume:
        from volume_bundle import include
        include(sources, out, manifest)
    if args.creases:
        from crease_bundle import include as include_creases
        include_creases(sources, out, manifest)
    if args.hair:
        from hair_bundle import include as include_hair
        include_hair(sources, out, manifest)
    if args.history:
        from history_bundle import include as include_history
        include_history(sources, out, manifest)
    if args.pigment:
        from pigment_bundle import include as include_pigment
        include_pigment(sources, out, manifest)
    if args.wind:
        from wind_bundle import include as include_wind
        include_wind(sources, out, manifest)
    if args.headwear:
        from headwear_bundle import include as include_headwear
        include_headwear(sources, out, manifest)
    if args.distance:
        from distance_bundle import include as include_distance
        include_distance(sources, out, manifest)
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (out / "index.html").write_text(index(args.title, args.volume, args.creases, args.hair, args.distance, args.headwear, args.wind, args.pigment, args.history))
    shutil.copyfile(args.after / "findings.txt", out / "findings.txt")
    for age in AGES:
        for view in VIEWS:
            sheet(sources, view, age).save(out / f"{view}-{age}.png")
    examples(args.after).save(out / "onsets.png")
    outliers(sources).save(out / "outliers.png")
    treatments(args.after).save(out / "curves.png")
    shutil.copytree(args.after / "curves", out / "after" / "curves")
    film(sources, out / "lifetime.mp4", args.title)
    with ZipFile(out.with_suffix(".zip"), "x", ZIP_STORED) as archive:
        for path in sorted(out.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(out))


if __name__ == "__main__":
    main()
