from PIL import Image
from pathlib import Path
import json
r=Path(__file__).resolve().parents[1]
im=Image.open(r/'assets/vfx/lamp_combat_atlas.png')
print(im.size,im.mode)
names=['slash','heavy','spin','wheel','impact','burst','trail','sigil']
data={}
for i,name in enumerate(names):
    x0=round(i%4*im.width/4);x1=round((i%4+1)*im.width/4)
    y0=round(i//4*im.height/2);y1=round((i//4+1)*im.height/2)
    data[name]=[x0+2,y0+2,x1-x0-4,y1-y0-4]
(r/'data/vfx.json').write_text(json.dumps({'texture':'assets/vfx/lamp_combat_atlas.png','regions':data},indent=2),encoding='utf-8')
