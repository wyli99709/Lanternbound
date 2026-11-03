from pathlib import Path
from PIL import Image
from collections import Counter
r=Path(__file__).resolve().parents[1]/'assets/sea'
for p in r.glob('*.png'):
    im=Image.open(p).convert('RGBA')
    hist=Counter(im.getchannel('A').getdata())
    print(p.name, im.size,'alpha common',hist.most_common(6),'corners',[im.getpixel(x)for x in[(0,0),(20,400),(800,400)] if x[0]<im.width and x[1]<im.height])
