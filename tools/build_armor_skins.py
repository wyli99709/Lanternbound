"""Normalize generated armor sheets to the existing animation canvases and anchors.

This performs sprite-sheet extraction, scale/foot registration and anchor measurement.
Armor artwork itself is authored with image_gen; this tool does not draw or recolor it.
"""
from pathlib import Path
import argparse
import json
import math
import cv2
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/"art/hero_armor/source"
OUTPUT=ROOT/"assets/characters/hero/armor"
POSES=["idle","run_1","run_2","run_3","run_4","run_5","run_6","jump","hurt","cast"]
ARMORS=["copper_armor","silver_armor","gold_armor"]
COMBAT=json.loads((ROOT/"data/player_combat_frames.json").read_text(encoding="utf-8"))
WEAPONS=json.loads((ROOT/"data/weapon_visuals.json").read_text(encoding="utf-8"))

def bounds(image):
    y,x=np.where(np.asarray(image)[:,:,3]>=128)
    if not len(x):
        raise ValueError("Empty character frame")
    return [int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)]

def sole(image):
    array=np.asarray(image)
    y,x=np.where(array[:,:,3]>=128)
    bottom=int(y.max())
    xs=x[y>=bottom-7]
    return np.array([(float(xs.min())+float(xs.max()))/2,bottom],dtype=float)

def normalize(old,new):
    old_box=bounds(old); new_box=bounds(new)
    factor=(old_box[3]-old_box[1])/(new_box[3]-new_box[1])
    size=(round(new.width*factor),round(new.height*factor))
    scaled=new.resize(size,Image.Resampling.LANCZOS)
    shift=np.rint(sole(old)-sole(scaled)).astype(int)
    registered=Image.new("RGBA",old.size)
    registered.alpha_composite(scaled,(int(shift[0]),int(shift[1])))
    if abs(sole(registered)[1]-sole(old)[1])>1:
        raise ValueError("Foot registration failed")
    return registered,{"scale":factor,"translation":shift.tolist(),"source_bounds":old_box,
                       "worn_bounds":bounds(registered),"source_sole":sole(old).tolist(),
                       "worn_sole":sole(registered).tolist()}

def match_anchor(old,new,point,radius=11,search=40):
    x,y=[int(round(v)) for v in point]
    radius=min(radius,x,y,old.width-x-1,old.height-y-1)
    if radius<4:
        return list(point),0.0
    template=np.asarray(old)[y-radius:y+radius+1,x-radius:x+radius+1,:3].copy()
    x0=max(0,x-search-radius); y0=max(0,y-search-radius)
    x1=min(new.width,x+search+radius+1); y1=min(new.height,y+search+radius+1)
    target=np.asarray(new)[y0:y1,x0:x1,:3].copy()
    color=cv2.matchTemplate(target,template,cv2.TM_CCOEFF_NORMED)
    target_gray=cv2.cvtColor(target,cv2.COLOR_RGB2GRAY)
    template_gray=cv2.cvtColor(template,cv2.COLOR_RGB2GRAY)
    edge=cv2.matchTemplate(cv2.Laplacian(target_gray,cv2.CV_32F),
                          cv2.Laplacian(template_gray,cv2.CV_32F),cv2.TM_CCOEFF_NORMED)
    scores=np.nan_to_num(color*.8+edge*.2,nan=-1.0,posinf=-1.0,neginf=-1.0)
    yy,xx=np.indices(scores.shape)
    distance=(xx+x0+radius-x)**2+(yy+y0+radius-y)**2
    regularized=scores-distance*.00035
    row,col=np.unravel_index(np.argmax(regularized),regularized.shape)
    return [int(col+x0+radius),int(row+y0+radius)],float(scores[row,col])

def reference_frames():
    for index,pose in enumerate(POSES):
        old=Image.open(ROOT/f"assets/characters/hero/{pose}.png").convert("RGBA")
        data=WEAPONS["poses"][pose]
        yield {"id":pose,"sheet":"locomotion","cell":index,"columns":5,"rows":2,
               "old":old,"anchors":{"grip":data["grip"]},"foot":[256,456]}
    for sheet,frames in COMBAT.items():
        original=Image.open(ROOT/f"assets/characters/hero/combat/{sheet}.png").convert("RGBA")
        for index,data in enumerate(frames):
            col,row=index%4,index//4
            box=(math.floor(col*original.width/4),math.floor(row*original.height/2),
                 math.floor((col+1)*original.width/4),math.floor((row+1)*original.height/2))
            origin=np.array(box[:2])
            anchors={name:(np.array(data[name])-origin).tolist()
                     for name in ("grip","other_grip","palm") if name in data}
            yield {"id":data["id"],"sheet":sheet,"cell":index,"columns":4,"rows":2,
                   "old":original.crop(box),"anchors":anchors,
                   "foot":(np.array(data["foot"])-origin).tolist()}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--partial",action="store_true",help="Build only available sheets during authoring")
    args=parser.parse_args()
    references=list(reference_frames())
    result={"schema_version":1,"rendering":"full_body_frame_replacement","items":{}}
    quality=[]
    override_path=ROOT/"data/armor_skin_anchor_overrides.json"
    overrides=json.loads(override_path.read_text(encoding="utf-8")) if override_path.exists() else {}
    for armor in ARMORS:
        frames={}
        for ref in references:
            path=SOURCE/armor/(ref["sheet"]+".png")
            if not path.exists():
                if args.partial:
                    continue
                raise FileNotFoundError(path)
            with Image.open(path) as atlas:
                col=ref["cell"]%ref["columns"]; row=ref["cell"]//ref["columns"]
                box=(round(col*atlas.width/ref["columns"]),round(row*atlas.height/ref["rows"]),
                     round((col+1)*atlas.width/ref["columns"]),round((row+1)*atlas.height/ref["rows"]))
                raw=atlas.convert("RGBA").crop(box)
            worn,registration=normalize(ref["old"],raw)
            anchors={}
            scores={}
            for name,point in ref["anchors"].items():
                anchors[name],scores[name]=match_anchor(ref["old"],worn,point)
            anchors.update(overrides.get(armor,{}).get(ref["id"],{}))
            if "other_grip" in anchors and math.dist(anchors["grip"],anchors["other_grip"])<12:
                delta=np.array(anchors["grip"])-np.array(ref["anchors"]["grip"])
                anchors["other_grip"]=(np.array(ref["anchors"]["other_grip"])+delta).tolist()
            destination=OUTPUT/armor/(ref["id"]+".png")
            destination.parent.mkdir(parents=True,exist_ok=True)
            worn.save(destination)
            frames[ref["id"]]={"path":str(destination.relative_to(ROOT)).replace("\\","/"),
                "size":list(worn.size),"anchors":anchors,"foot":ref["foot"],
                "source_sole":registration["source_sole"],"worn_sole":registration["worn_sole"]}
            quality.append({"armor":armor,"pose":ref["id"],"registration":registration,
                            "anchor_scores":scores,"anchors":anchors,
                            "manual_overrides":overrides.get(armor,{}).get(ref["id"],{})})
        result["items"][armor]={"frames":frames}
    (ROOT/"data/armor_skins.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf-8")
    report_dir=ROOT/"validation/feedback_20261124_playtest"
    report_dir.mkdir(parents=True,exist_ok=True)
    (report_dir/"skin_alignment.json").write_text(json.dumps(quality,ensure_ascii=False,indent=2),encoding="utf-8")
    lows=[{"armor":q["armor"],"pose":q["pose"],"scores":q["anchor_scores"]}
          for q in quality if any(score<.4 and name not in q["manual_overrides"]
                                  for name,score in q["anchor_scores"].items())]
    print(json.dumps({"frames":len(quality),"per_armor":{a:len(result["items"][a]["frames"]) for a in ARMORS},
                      "low_confidence_anchors":lows},ensure_ascii=False))

if __name__=="__main__":
    main()

