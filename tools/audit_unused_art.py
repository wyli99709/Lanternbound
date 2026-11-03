"""Read-only asset inspection; writes an audit report, never removes assets."""
from pathlib import Path
import json,csv,hashlib
R=Path(__file__).resolve().parents[1]
EXT={'.png','.jpg','.jpeg','.webp','.svg'}
manifest=json.loads((R/'assets/asset_manifest.json').read_text(encoding='utf-8-sig'))
for group,cfg in manifest['actors'].items():
 print('ACTOR',group,[(k,v['path'])for k,v in cfg['frames'].items()])
images=sorted(p for root in [R/'assets',R/'art']for p in root.rglob('*')if p.is_file()and p.suffix.lower()in EXT)
sources=[p for folder in ['scripts','scenes','data','tests','tools']for p in (R/folder).rglob('*')if p.is_file()and p.suffix in {'.gd','.tscn','.json','.py','.gdshader','.tres'}and p.name!=Path(__file__).name]
sources += [R/'project.godot']
texts={p.relative_to(R).as_posix():p.read_text(encoding='utf-8-sig',errors='replace')for p in sources}
groups={
 'A1_旧灯市装备':('art/shop_equipment_v1/', '六件装备全部改用 shop_equipment_v2，旧版无运行引用'),
 'A2_旧跑步帧':('', '当前跑步为 run_1 至 run_6，以下旧帧无运行入口'),
 'A3_旧界面与预览':('', '旧图鉴/出口光柱界面已由 ending_v2 与当前程序界面替代；预览图无运行用途'),
 'B1_旧雾桥灯':('', 'lantern_art.gd 常量仍有旧名称，但 index==1 已改走新海渊灯路径；删除时宜清理过期常量'),
 'B2_旧雾桥选关图':('', 'map_canvas.gd 保留旧路径配置，但 index==1 海渊绘制分支提前返回，实际不再读取'),
 'B3_旧回血图标':('', '素材清单仍登记 health_orb，当前脚本/场景没有生成或显示入口；删除时应移除清单记录'),
 'B4_旧护符掉落图':('', '仅闲置 charm_pickup.gd 引用；当前关卡与场景不实例化该脚本，建议同步处理遗留引用'),
 'B5_Boss闲置步行帧':('', 'asset_manifest 仍登记 boss.walk，但当前 Boss 通过冲撞移动，未找到该步行帧播放入口；需同步核对清单记录'),
 'C_原始图集':('assets/source_atlases/','仅作裁切来源记录；当前运行加载拆分素材，导出已排除 source_atlases，建议归档后再决定是否删除'),
}
oldrun={'run_a','run_b','run_c','run_d','run_air','run_left','run_right'}
rows=[]
for p in images:
 rel=p.relative_to(R).as_posix();group=''
 if rel.startswith('art/shop_equipment_v1/'):group='A1_旧灯市装备'
 elif rel.startswith('assets/characters/hero/')and p.stem in oldrun:group='A2_旧跑步帧'
 elif rel.startswith(('art/ui/codex/','art/ui/lamps/'))or rel=='art/ui/items/bamboo_charm_preview.png':group='A3_旧界面与预览'
 elif rel=='art/ending_v2/lamp_02_mist.png':group='B1_旧雾桥灯'
 elif rel=='art/ui/map/island_02_mist.png':group='B2_旧雾桥选关图'
 elif rel=='assets/ui/health_orb.png':group='B3_旧回血图标'
 elif rel=='art/ui/items/bamboo_charm.png':group='B4_旧护符掉落图'
 elif rel=='assets/characters/boss/walk.png':group='B5_Boss闲置步行帧'
 elif rel.startswith('assets/source_atlases/'):group='C_原始图集'
 if group:
  hits=[name for name,s in texts.items()if rel in s]
  manifest_hit=rel in json.dumps(manifest,ensure_ascii=False)
  rows.append({'group':group,'path':rel,'bytes':p.stat().st_size,'evidence':groups[group][1], 'literal_references':'; '.join(hits),'manifest_record':manifest_hit})
# Flag everything not matched by a literal path to manually cross-check dynamic loading.
for p in images:
 rel=p.relative_to(R).as_posix()
 if not any(rel==row['path']for row in rows)and not any(rel in s for s in texts.values()):print('DYNAMIC/REVIEW',rel)
vimages=sorted(p for p in (R/'validation').rglob('*')if p.is_file()and p.suffix.lower()in EXT)
print('TOTAL source images',len(images),'candidate',len(rows),'validation',len(vimages))
for group in groups:
 items=[r for r in rows if r['group']==group]
 print(group,len(items),round(sum(r['bytes']for r in items)/1048576,3),'MiB')
out=R/'docs/UNUSED_ART_AUDIT.md'
lines=['# 未使用美术素材盘点（2026-10-31）','','本次仅列举，没有删除图片、导入文件、原始图集或测试截图。范围为当前工程 assets/、art/；另统计 validation/ 内的图片，不涉及工程外 generated_images。人工检查动态拼接路径、分支替代和旧脚本入口；无字符串命中本身不构成可删除依据。','',f'工程素材图片共 {len(images)} 张；A/B类历史素材候选 {len([r for r in rows if not r["group"].startswith("C")])} 张，原始图集另 {len([r for r in rows if r["group"].startswith("C")])} 张；测试/试生成/预览图片 {len(vimages)} 张。大小只计算原始图片，不包含 .import 与 .godot 缓存。','']
for group in groups:
 items=[r for r in rows if r['group']==group]
 lines += [f'## {group}（{len(items)} 张，{sum(r["bytes"]for r in items)/1048576:.2f} MiB）','',groups[group][1],'','| 文件 | 大小 KiB | 字面引用（不代表实际执行） |','|---|---:|---|']
 for r in items:lines.append(f'| `{r["path"]}` | {r["bytes"]/1024:.1f} | {r["literal_references"] or "无"}{"；asset_manifest 仍登记" if r["manifest_record"] else ""} |')
 lines.append('')
lines += ['## 测试图片（单独统计）','',f'validation/ 内 {len(vimages)} 张图片，合计 {sum(p.stat().st_size for p in vimages)/1048576:.2f} MiB。属于验证截图、动作预览与试生成图，不是关卡运行素材；包含最近验收证据，未放入A/B删除候选。','','| 目录 | 张数 | MiB |','|---|---:|---:|']
for parent in sorted(set(p.parent for p in vimages)):
 items=[p for p in vimages if p.parent==parent]
 lines.append(f'| `{parent.relative_to(R).as_posix()}/` | {len(items)} | {sum(p.stat().st_size for p in items)/1048576:.2f} |')
lines+=['','## 明确保留的易误删素材','','- assets/environment/bamboo_background.png：仍用于主菜单背景。','- assets/ui/lantern_wheel.png、lamp_mark.png：仍用于快捷栏或技能面板；战斗效果替换不等于图标废弃。','- art/ui/map/island_03_cloud.png、art/ending_v2/lamp_03_cloud.png：第三关尚未制作，但选关和图鉴已展示。','- 当前 assets/sea/、assets/vfx/、art/ending_v2/（除列出的旧雾桥灯）、art/shop_equipment_v2/、art/travel_journal/：保留。','','若后续执行删除，B类需同步清理失效引用/记录；先按审核清单复核，再检查导入、选关、灯市、图鉴与两关运行。C类和validation图片单列，不混入历史资源候选。','']
out.write_text('\n'.join(lines),encoding='utf-8')
with (R/'docs/UNUSED_ART_AUDIT.csv').open('w',newline='',encoding='utf-8-sig')as f:
 w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
print('Reports written:',out)
