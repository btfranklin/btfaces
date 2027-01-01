"""Compare the original and all nine accepted pairs from unpacked review folders."""

import argparse
import json
from pathlib import Path
import shutil
from zipfile import ZipFile, ZIP_STORED

from PIL import Image

from bundle import MINT, PAPER, digest, label, photo
from lifetimes import AGES, VIEWS, film, read, sheet

NAMES = ("Original", "Regional aging", "Volume", "Creases", "Hairstyles",
         "Detail", "Headwear", "Wind", "Hair aging", "Life history")
HIGHLIGHTS = ("onsets.png", "patterns.png", "regions.png", "hat.mp4", "zoom.mp4",
              "orbit.mp4", "case.mp4", "braid.mp4", "continuity.mp4")


def stages(sources, person, age):
    frame = Image.new("RGB",(1700,858),PAPER)
    label(frame,(10,9),f"port/{person:02}   /   Age {age}   /   Original through stage 9   /   Seeded appearance",26,MINT)
    for i,source in enumerate(sources):
        x,y = 5+i%5*340,62+i//5*397
        label(frame,(x,y),f"{i}    {NAMES[i]}",20)
        photo(frame,source/"cast"/f"{person:02}-{age}-large.png",x,y+30,330)
    return frame


def page(records):
    rows = []
    for i,row in enumerate(records):
        link = f'<a href="{i}/{HIGHLIGHTS[i-1]}">Study</a> · <a href="{i}/findings.txt">Findings and commands</a>' if i else ""
        rows.append(f'<tr><td>{i} · {NAMES[i]}</td><td>{row["btfaces"][:10]}</td>'
                    f'<td>{row["bthumanoids"][:10]}</td><td>{link}</td></tr>')
    return """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>One cast over time</title>
<style>body{background:#0e151f;color:#e9eef4;font:17px/1.55 system-ui;margin:3% auto;width:94%;max-width:1650px}
a,h1{color:#77dfc4}select,button{background:#1e2937;color:white;border:1px solid #466476;padding:7px;font:inherit}
section{display:flex;gap:10px;flex-wrap:wrap;align-items:center}img{max-width:100%}td,th{padding:6px;text-align:left}
#pair{display:grid;grid-template-columns:1fr 1fr;align-items:center}table{font-size:clamp(10px,1.5vw,17px)}
small{color:#acc4d0}figure{margin:0}</style>
<h1>One cast over time</h1>
<p><a href="lifetime.mp4">Annual film · 6–85</a>　<a href="9/continuity.mp4">Haircuts, wind and protection</a>　
<a href="9/walk.mp4">Walking</a>　<a href="9/pace.mp4">Real-time pace</a>　<a href="9/lift.mp4">Lifting</a>　<a href="manifest.json">Revisions and measurements</a></p>
<p>Choose a person and compare any two stages. Open either portrait at its native resolution.
The shared cast keeps optional inputs off. Use the studies below to see the effect of equipment,
wind and individual histories. Some stages change only the body or the way detail is drawn.</p>
<section><label>Person <select id="person"></select></label><label>Age <select id="age"></select></label>
<label>View <select id="view"></select></label><label>Left <select id="left"></select></label>
<label>Right <select id="right"></select></label></section>
<div id="pair"><a id="a"><img id="first" alt="Left portrait"></a><a id="b"><img id="last" alt="Right portrait"></a></div>
<h2>All ten snapshots</h2><img id="stages" alt="Same person through all stages">
<h2>Original and final</h2><img id="cast" alt="25 matched people">
<p><a href="9/paths-55.png">Histories at 55</a>　<a href="9/sweeps.png">Face inputs</a>　<a href="9/body-inputs.png">Body inputs</a></p><h2>Review by stage</h2><table><tr><th>Stage</th><th>BTFaces</th><th>BTHumanoids</th><th>Review</th></tr>""" + "".join(rows) + """
</table><p>Rebuild from nine unpacked reviews in chronological order with
<code>python3 tools/review/integrated.py OUTPUT REVIEW1 … REVIEW9</code>.</p>
<script>
const get=id=>document.getElementById(id), pad=n=>String(n).padStart(2,'0');
function choose(id,items,index){const s=get(id);items.forEach(t=>s.add(new Option(t)));s.selectedIndex=index;s.onchange=show;}
function show(){
 const p=pad(get('person').selectedIndex), y=get('age').value, v=get('view').value;
 for(const [which,link,frame] of [['left','a','first'],['right','b','last']]){
  const path=get(which).selectedIndex+'/cast/'+p+'-'+y+'-'+v+'.png';
  get(link).href=path;get(frame).src=path;
 }
 get('stages').src='steps/'+p+'-'+y+'.png';get('cast').src=v+'-'+y+'.png';
}
choose('person',Array.from({length:25},(_,i)=>'port/'+pad(i)),14);
choose('age',[25,40,55,70,85],4);choose('view',['large','directory','call'],0);
const names=""" + json.dumps(NAMES) + """;
choose('left',names,0);choose('right',names,9);show();
</script></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path)
    parser.add_argument("reviews",type=Path,nargs=9)
    args = parser.parse_args()
    out = args.out
    out.mkdir()
    sources = [args.reviews[0]/"before"]+[d/"after" for d in args.reviews]
    records = []
    for i,source in enumerate(sources):
        folder = out/str(i)
        folder.mkdir()
        data = read(source.parent/"manifest.json")
        # The nine published comparison bundles predate the repository rename.
        for entry in (data["Before"], data["After"]):
            if "btbodies" in entry:
                entry["bthumanoids"] = entry.pop("btbodies")
        side = data["After" if i else "Before"]
        if i and any(data["Before"][key] != records[-1][key] for key in ("btfaces","bthumanoids")):
            raise ValueError(f"Broken revision chain at {source}")
        if side["identities"] != data["Before"]["identities"] or (i and side["identities"] != records[0]["identities"]):
            raise ValueError(f"Cast changed at {source}")
        record = {key:side[key] for key in ("btfaces","bthumanoids","identities","median_build_ms")}
        record.update(name=NAMES[i],images={})
        for age in AGES:
            for person in range(25):
                for view in VIEWS:
                    key = f"cast/{person:02}-{age}-{view}.png"
                    sha = digest(source/key)
                    if sha != side["images"][key]:
                        raise ValueError(source/key)
                    record["images"][key] = sha
        shutil.copytree(source/"cast",folder/"cast")
        for file in ("metrics.json","frames.json","loading.txt"):
            shutil.copyfile(source/file,folder/file)
        if i:
            for file in ("findings.txt",HIGHLIGHTS[i-1]):
                shutil.copyfile(source.parent/file,folder/file)
        records.append(record)
    for file in ("walk.mp4","pace.mp4","lift.mp4","sweeps.png","body-inputs.png","paths-55.png"):
        shutil.copyfile(args.reviews[-1]/file,out/"9"/file)
    ends = [sources[0],sources[-1]]
    (out/"steps").mkdir()
    for age in AGES:
        for view in VIEWS:
            sheet(ends,view,age).save(out/f"{view}-{age}.png")
        for person in range(25):
            stages(sources,person,age).save(out/f"steps/{person:02}-{age}.png")
    film(ends,out/"lifetime.mp4","Original and final · seeded appearance")
    (out/"manifest.json").write_text(json.dumps(records,indent=2)+"\n")
    (out/"index.html").write_text(page(records))
    with ZipFile(out.with_suffix(".zip"),"x",ZIP_STORED) as archive:
        for file in sorted(out.rglob("*")):
            if file.is_file():
                archive.write(file,file.relative_to(out))


if __name__ == "__main__":
    main()
