"""Author the individually arranged second-level terrain; no image processing."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
path = ROOT / 'data/level_02.json'
data = json.loads(path.read_text(encoding='utf-8'))

def surface(x,y,w,h,style='reef',one_way=False):
    return dict(rect=[x,y,w,h],style=style,one_way=one_way)

def enemy(kind,x,y):
    return dict(kind=kind,position=[x,y])

def section(name,span,spawn,bounds,enemies,hint):
    return dict(name=name,span=span,spawn=spawn,bounds=bounds,trigger_x=spawn[0]+100,enemies=enemies,hint=hint)

data['layout_version'] = 4
data['world_size'] = [15600,1100]
data['checkpoint']['position'] = [14300,620]
data['restored_shrine']['position'] = [15400,620]
data['boss']['bounds'] = [14320,15500]
data['boss']['spawn'] = [15160,620]
data['exit']['position'] = [15440,620]
data['stages'] = [
 section('珊瑚阶地',[0,1450],[160,620],[20,1120],
   [enemy('crab',340,620),enemy('shrimp',640,510),enemy('caster',950,400)],
   '宽礁逐层升高，再落向遗宫。这里没有深渊，可先熟悉各层落脚点。'),
 section('遗宫折廊',[1450,2900],[1560,700],[1470,2580],
   [enemy('crab',1830,700),enemy('shrimp',2340,580),enemy('caster',2040,380)],
   '先向右登台，再向左折返上层；触碰潮印处按 E，开启右侧潮闸。'),
 section('断船栈道',[2900,4250],[3020,700],[2920,4190],
   [enemy('crab',3100,700),enemy('shrimp',3690,650),enemy('caster',4020,790)],
   '船板沿海沟逐层下降，先看清下一块宽板再跳。坠入海沟会失去灯火。'),
 section('潮井',[4250,5800],[4390,800],[4270,5750],
   [enemy('crab',4510,800),enemy('shrimp',5210,420),enemy('caster',5570,420)],
   '高岸无法从井底直接跳上。站上井口水托，随水流升高后向右登岸。'),
 section('折潮迷宫',[5800,8700],[5910,420],[5820,8640],
   [enemy('crab',6050,420),enemy('shrimp',6590,420),enemy('caster',6610,800)],
   '上下回廊与双重潮闸相连，登高、折返后可重新绕回出口。'),
 section('沉船梁架',[8700,10650],[8830,800],[8720,10590],
   [enemy('crab',8940,800),enemy('shrimp',9240,680),enemy('caster',9590,560)],
   '上层断梁与下层礁岛都能通过。选择落脚点，避免在深渊上方盲目跳跃。'),
 section('长沟潮渡',[10650,12150],[10760,680],[10670,12110],
   [enemy('crab',10830,680),enemy('shrimp',11980,500),enemy('caster',12100,500)],
   '长沟没有中继落脚点。水托会往返斜向渡海，乘到彼岸再离开。'),
 section('回灯迷宫',[12150,14200],[12250,500],[12170,14160],
   [enemy('crab',12320,500),enemy('shrimp',13360,380),enemy('caster',13730,260)],
   '阶庭分为上层石廊与下层回路，守灯潮印藏在回望之处。'),
]
data['surfaces'] = [
 surface(0,620,470,510),surface(470,510,310,620),surface(780,400,310,730),surface(1090,620,360,510),
 surface(1450,700,1450,430,'stone'),
 surface(2180,580,320,32,'stone',True),surface(1860,380,330,32,'stone',True),surface(1530,180,320,32,'stone',True),
 surface(2900,700,370,430,'wood'),surface(3200,580,370,32,'wood',True),
 surface(3530,650,300,32,'wood',True),surface(3860,790,300,32,'wood',True),
 surface(4250,800,640,330,'stone'),surface(4890,420,910,710,'reef'),
 # Folded palace: right -> down -> left seal -> right ascent -> left seal -> right exit.
 surface(5800,420,320,180,'stone'),surface(6120,360,300,240,'stone'),surface(6420,420,380,180,'stone'),
 surface(6150,800,1110,330,'stone'),
 surface(6130,600,20,200,'stone'),surface(6760,760,210,40,'stone'),
 surface(7260,800,210,330,'stone'),surface(7470,680,250,450,'stone'),
 surface(7720,560,250,570,'stone'),surface(7970,440,260,690,'stone'),
 surface(7650,330,280,32,'stone',True),surface(7340,210,290,32,'stone',True),
 surface(8230,680,470,450,'stone'),surface(8280,560,250,32,'stone',True),
 # Expanded wreck: two routes, whirlpool in the lower reef, a descending exit valley.
 surface(8700,800,430,330,'wood'),surface(9040,680,430,32,'wood',True),
 surface(9370,560,370,32,'wood',True),surface(9880,620,370,32,'wood',True),
 surface(9480,860,270,270,'reef'),surface(9740,740,240,32,'wood',True),
 surface(10250,740,220,32,'wood',True),surface(10470,800,180,330,'reef'),
 surface(10650,680,300,450),surface(11910,500,240,630,'stone'),
 # Last maze: upper fighting route, lower return path, seal reached by looking back.
 surface(12150,500,350,630,'stone'),surface(12500,620,420,510,'stone'),
 surface(12920,500,300,32,'stone',True),surface(13220,380,300,32,'stone',True),
 surface(13520,260,380,180,'stone'),surface(12920,820,1280,310,'stone'),
 surface(13300,700,250,430,'stone'),surface(12880,200,400,32,'stone',True),
 surface(13840,500,260,32,'stone',True),surface(14080,700,120,120,'stone'),
 surface(14200,620,1400,510,'stone'),surface(14520,470,200,28,'stone',True),surface(15080,430,200,28,'stone',True),
]
data['lifts'] = [
 dict(id='well',start=[4760,800],end=[4760,340],width=240,speed=145,dwell=1.4),
 dict(id='ferry',start=[10890,680],end=[11810,440],width=260,speed=165,dwell=1.6),
]
data['mechanisms'] = [
 dict(id='palace_seal',position=[1650,180],gate=[2700,80,60,640],label='折廊潮闸'),
 dict(id='lower_seal',position=[6450,800],gate=[7160,80,60,740],label='下回廊潮闸'),
 dict(id='upper_seal',position=[7470,210],gate=[8440,80,60,740],label='上回廊潮闸'),
 dict(id='courtyard_seal',position=[13000,200],gate=[14020,-200,60,1040],label='守灯潮闸'),
]
data['hazards'] = [
 dict(id='palace_anchor',kind='anchor',position=[7040,800],damage=16),
 dict(id='wreck_vortex',kind='vortex',position=[9620,860],damage=10),
]
data['decorations'] = [
 dict(pos=[130,620],style='coral',size=[230,129]),dict(pos=[2790,700],style='arch',size=[620,444]),
 dict(pos=[4970,420],style='coral',size=[210,118]),dict(pos=[6270,800],style='coral',size=[180,101]),
 dict(pos=[8250,680],style='arch',size=[540,387]),dict(pos=[9580,860],style='coral',size=[170,96]),
 dict(pos=[13440,820],style='coral',size=[190,107]),dict(pos=[13830,260],style='arch',size=[480,344]),
 dict(pos=[15400,620],style='arch',size=[620,444]),
]
path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
