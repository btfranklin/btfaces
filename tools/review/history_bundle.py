"""Matched life histories, condition, protective dress and movement."""

import csv
import shutil
import subprocess

from PIL import Image, ImageChops

from bundle import MINT, PAPER, digest, label, photo
from hair_bundle import inspect, wide
from lifetimes import AGES, SIDES, read

PATHS = ("prior", "off", "shelter", "outdoor", "recovery")
TITLES = ("Previous", "History off", "Sheltered", "Outdoor work", "Hardship → recovery")
FIELDS = ("sun", "hardship", "weight", "nutrition", "training", "health", "recovery")
ACTIONS = {"walk": 36, "lift": 72}
YEARS = (6, 13, 18, 25, 40, 55, 70, 85)


def sources(roots, group, stem, modes=PATHS):
    return [(roots[0] if mode == "prior" else roots[1])/group/f"{stem}-{mode}.png" for mode in modes]


def paths(roots, age, action=None):
    # Insets on the left of every group give the nearest prior and disabled views.
    w, h = (95, 162) if action else (123, 136)
    cell = 4*w + 12
    sheet = Image.new("RGB",(cell*5,68+5*(h+28)),PAPER)
    title = "Crew cut" if not action else ("Walk" if action == "walk" else "Lift · 2 kg")
    label(sheet,(8,5),f"Age {age}    /    {title}    /    port/00 – port/24",23,MINT)
    label(sheet,(8,36),"Insets from top   Previous  ·  History off       Main from left   Sheltered  ·  Outdoor work  ·  Hardship and recovery",18)
    for i in range(25):
        x,y = 5+i%5*cell,68+i//5*(h+28)
        label(sheet,(x,y),f"port/{i:02}",14)
        k = (5 if action == "walk" else 38) if i == 0 else 0
        stem = f"{i:02}-{age}" + (f"-{action}-{k:03}" if action else "")
        for j,file in enumerate(sources(roots,"people" if action else "paths",stem)):
            if j < 2:
                photo(sheet,file,x+w//4,y+21+j*h//2,w//2)
            else:
                photo(sheet,file,x+(j-1)*w,y+21,w)
    return sheet


def sweeps(folder):
    sheet = Image.new("RGB",(1240,1586),PAPER)
    label(sheet,(10,10),"port/14    /    Age 55    /    One input at a time",23,MINT)
    for i,field in enumerate(FIELDS):
        y = 53 + i*218
        label(sheet,(10,y+35),field.capitalize(),19,MINT)
        if field == "training":
            label(sheet,(10,y+69),"Body only",16)
        if field == "recovery":
            label(sheet,(10,y+69),"Health held at 0.12",16)
        for step in range(5):
            prefix = folder/f"14-55-{field}-{step}"
            x = 190+209*step
            label(sheet,(x,y),f'{read(prefix.with_suffix(".json"))["input"][field]:+.2f}',16)
            photo(sheet,prefix.with_suffix(".png"),x,y+21,175)
    return sheet


def body_sweeps(folder):
    sheet = Image.new("RGB",(1590,1840),PAPER)
    label(sheet,(10,10),"port/14    /    Age 55    /    Walk and 2 kg lift    /    Still air",24,MINT)
    rows = {r["mode"]:r for r in csv.DictReader((folder/"people-0.csv").read_text().splitlines()) if "walk" in r["name"]}
    for i,field in enumerate(FIELDS):
        y = 53 + i*255
        label(sheet,(10,y+45),field.capitalize(),19,MINT)
        if field == "recovery":
            label(sheet,(10,y+82),"Health 0.12",15)
        for step in range(5):
            row = rows[f"{field}-{step}"]
            x = 158+286*step
            value = step*.5-1 if field in ("training","weight") else step*.25
            label(sheet,(x,y),f"{value:+.2f}    ·    {float(row['cycle_seconds']):.2f} s per stride",16)
            for j,action in enumerate(ACTIONS):
                photo(sheet,folder/f"14-55-{action}-000-{field}-{step}.png",x+j*137,y+22,135)
    return sheet


def encode(output, frames, fps):
    first = next(frames)
    cmd = ["ffmpeg","-v","error","-y","-f","rawvideo","-s",f"{first.width}x{first.height}",
           "-pix_fmt","rgb24","-r",str(fps),"-i","-","-c:v","libx264","-threads","2",
           "-crf","16","-pix_fmt","yuv420p","-movflags","+faststart",str(output)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as encoder:
        encoder.stdin.write(first.tobytes())
        for frame in frames:
            encoder.stdin.write(frame.tobytes())
    if encoder.returncode:
        raise RuntimeError("Video encoding failed")


def motion(roots, action):
    detail = "Walk · empty hands" if action == "walk" else "Lift · 2 kg case"
    for k in range(ACTIONS[action]):
        frame = Image.new("RGB",(1440,1096),PAPER)
        label(frame,(12,6),f"port/00   /   {detail}   /   Fitted clothing   /   Still air   /   Matched phase",24,MINT)
        for j,title in enumerate(TITLES):
            label(frame,(10+j*286,45),title,20)
        for i,age in enumerate((55,70)):
            y = 75+i*510
            label(frame,(10,y),f"Age {age}",20,MINT)
            stem = f"00-{age}-{action}-{k:03}"
            for j,file in enumerate(sources(roots,"people",stem)):
                photo(frame,file,10+j*286,y+25,284)
        yield frame


def pace(root):
    # Replay the measured cycle lengths. Use nearest native samples so
    # both feet retain the original contact geometry at each phase.
    data = {}
    for file in (root/"people").glob("people-*.csv"):
        for row in csv.DictReader(file.read_text().splitlines()):
            if row["name"].startswith("00-") and row["name"].endswith("walk-000"):
                data[int(row["age"]),row["mode"]] = float(row["cycle_seconds"])
    tracks = [(55,"shelter","Sheltered"),(55,"recovery","Hardship"),
              (70,"shelter","Sheltered"),(70,"recovery","Recovery")]
    images = []
    base = Image.new("RGB",(1184,606),PAPER)
    label(base,(12,9),"port/00   /   Real-time walk   /   Fitted clothing   /   Still air",23,MINT)
    for i,(age,path,title) in enumerate(tracks):
        x = 12+i*292
        label(base,(x,48),f"Age {age}   ·   {title}",20)
        label(base,(x,76),f"{data[age,path]:.3f} s per stride",17,MINT)
        frames = []
        for j in range(ACTIONS["walk"]):
            with Image.open(root/"people"/f"00-{age}-walk-{j:03}-{path}.png") as image:
                frames.append(image.convert("RGB"))
        images.append(frames)
    for tick in range(144):
        frame = base.copy()
        for i,(age,path,_) in enumerate(tracks):
            index = round(tick / (24*data[age,path]) * ACTIONS["walk"]) % ACTIONS["walk"]
            frame.paste(images[i][index],(12+i*292,110))
        yield frame


def continuity(roots, out):
    rows = {}
    for file in (roots[1]/"people").glob("people-*.csv"):
        with file.open() as stream:
            for row in csv.DictReader(stream):
                if row["name"].startswith("portrait"):
                    rows[row["name"]] = row
    for age in YEARS:
        for wrap in (["free","wrap"] if age >= 40 else ["free"]):
            stem = f"portrait-{age:02}-{wrap}"
            meta = rows[stem]
            frame = Image.new("RGB",(1980,572),PAPER)
            label(frame,(12,7),f"Age {age}    /    port/00    /    {meta['cut'].replace('_',' ').title()}    /    "
                  f"{'Desert wrap' if wrap == 'wrap' else 'Uncovered'}    /    Wind {float(meta['wind']):g} m/s    /    Mid-step",27,MINT)
            for j,file in enumerate(sources(roots,"people",stem)):
                label(frame,(8+j*394,63),TITLES[j],22)
                photo(frame,file,8+j*394,102,392)
            frame.save(out/(stem+".png"))
            for _ in range(6):
                yield frame


def check_actors(roots, names):
    original = {}
    fixed = ["person","age","progress","stride_m","height_m","thigh_m","arm_m","cut","cover","wind"]
    for j,root in enumerate(roots):
        modes = PATHS[1:] if j else PATHS[:1]
        expected = {(name,mode) for name in names for mode in modes}
        for table in (root/"people").glob("people-*.csv"):
            for row in csv.DictReader(table.read_text().splitlines()):
                name,mode = row["name"],row.pop("mode")
                expected.remove((name,mode))
                if j == 0:
                    original[name] = row
                if any(row[key] != original[name][key] for key in fixed):
                    raise ValueError(f"Physical scale or pose mismatch at {name} / {mode}")
                if mode in ("off","shelter") and row != original[name]:
                    raise ValueError(f"Neutral measurements differ at {name}")
        if expected:
            raise ValueError(f"Missing {len(expected)} actor records")


def verify(roots, manifest):
    cast = [f"{i:02}-{age}" for i in range(25) for age in AGES]
    for j,root in enumerate(roots):
        hashes = manifest[SIDES[j]]["images"]
        modes = PATHS[1:] if j else PATHS[:1]
        inspect(root/"wide",cast,(400,480),hashes)
        names = [f"{name}-{key}" for name in cast for key in (PATHS[1:] if j else PATHS[:1])]
        if j:
            names.extend(f"14-55-{key}-{n}" for key in FIELDS for n in range(5))
        for name in names:
            row = read(root/"paths"/(name+".json"))
            if row["person"] != manifest[SIDES[j]]["identities"][row["id"]] or row["age"] != row["traits"]["age_years"]:
                raise ValueError(name)
        inspect(root/"paths",names,(384,424),hashes)
        stems = [f"{i:02}-{age}-{task}-{k:03}" for i in range(25) for age in ((55,70) if i==0 else (55,))
                 for task,n in ACTIONS.items() for k in range(n if i==0 else 1)]
        stems.extend(f"portrait-{age:02}-{hat}" for age in YEARS for hat in (["free","wrap"] if age>=40 else ["free"]))
        for stem in stems:
            for file in sources(roots,"people",stem,modes):
                with Image.open(file) as image:
                    if image.size != ((392,460) if stem.startswith("portrait") else (284,480)):
                        raise ValueError(file)
                hashes[str(file.relative_to(root))] = digest(file)
    inputs = [f"14-55-{task}-000-{key}-{step}" for task in ACTIONS for key in FIELDS for step in range(5)]
    for name in inputs:
        file = roots[1]/"inputs"/(name+".png")
        with Image.open(file) as image:
            if image.size != (284,480):
                raise ValueError(file)
        manifest["After"]["images"]["inputs/"+file.name] = digest(file)
    check_actors(roots,stems)
    manifest["dressed_pixel_differences"] = {}
    for group, names, mode in [("paths",cast,"off"),("paths",cast,"shelter"),("people",stems,"off")]:
        for stem in names:
            a,b = sources(roots,group,stem,("prior",mode))
            if digest(a) == digest(b):
                continue
            # MSAA at overlapping eye surfaces can vary with material draw
            # order. Record all differing pixels in the dressed views.
            if group == "people":
                with Image.open(a) as left, Image.open(b) as right:
                    delta = ImageChops.difference(left.convert("RGB"),right.convert("RGB"))
                channels = delta.split()
                mask = ImageChops.lighter(channels[0],ImageChops.lighter(*channels[1:]))
                changed = mask.width*mask.height - mask.histogram()[0]
                manifest["dressed_pixel_differences"][stem] = {"pixels":changed,"bounds":delta.getbbox()}
                if changed < .0005 * delta.width * delta.height:
                    continue
            raise ValueError(f"Neutral render differs at {stem}")
    for file,sha in manifest["Before"]["images"].items():
        if file.split("/")[0] in ("wide","cast","dark","bare","lifetime") and manifest["After"]["images"][file] != sha:
            raise ValueError(f"Neutral portrait differs at {file}")


def include(roots,out,manifest):
    verify(roots,manifest)
    for side,root in zip(SIDES,roots):
        for group in ("paths","wide","people"):
            shutil.copytree(root/group,out/side.lower()/group)
    shutil.copytree(roots[1]/"inputs",out/"after"/"inputs")
    body_sweeps(roots[1]/"inputs").save(out/"body-inputs.png")
    shutil.copyfile(roots[1]/"response.csv",out/"response.csv")
    for age in AGES:
        wide(roots,age).save(out/f"wide-{age}.png")
        paths(roots,age).save(out/f"paths-{age}.png")
    sweeps(roots[1]/"paths").save(out/"sweeps.png")
    for action in ACTIONS:
        paths(roots,55,action).save(out/(action+".png"))
        encode(out/(action+".mp4"),motion(roots,action),18)
    encode(out/"pace.mp4",pace(roots[1]),24)
    encode(out/"continuity.mp4",continuity(roots,out),4)


def links():
    return ('<a href="sweeps.png">Single inputs</a><a href="body-inputs.png">Body inputs</a><a href="response.csv">Regional measurements</a>'
            '<a href="continuity.mp4">One person over time</a><a href="portrait-55-wrap.png">Desert wrap</a>'
            '<a href="portrait-55-free.png">Uncovered</a><a href="walk.mp4">Walk</a><a href="lift.mp4">Lift</a>'
            '<a href="walk.png">Walking cast</a><a href="pace.mp4">Real-time pace</a><a href="lift.png">Lifting cast</a>' +
            ''.join(f'<a href="{v}-{age}.png">{v.capitalize()} {age}</a>' for v in ("paths","wide") for age in AGES))
