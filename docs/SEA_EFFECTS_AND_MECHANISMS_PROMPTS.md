# 第二关攻击特效与机关素材

使用内置 ImageGen 生成八张透明 PNG，并复制到下列工程目录。裁框由原图透明通道测量后写入 data/sea_effect_frames.json，原始位图像素完整保留。生成工具原件位于 C:/Users/liwen/.codex/generated_images/01a1c954-9124-7343-a4ba-1f40ba2a3c4f/。

| 素材 | 工程保存路径 | 内容 |
| --- | --- | --- |
| claw | assets/sea/effects_v1/claw.png | 六帧蟹钳水刃 |
| spear | assets/sea/effects_v1/spear.png | 四帧飞矛 |
| column | assets/sea/effects_v1/column.png | 八帧潮柱 |
| sweep | assets/sea/effects_v1/sweep.png | 六帧挥杖水刃 |
| details | assets/sea/effects_v1/details.png | 四帧预警水纹及四帧命中水花 |
| seal | assets/sea/mechanisms_v1/seal.png | 潮印关闭和开启状态 |
| gate | assets/sea/mechanisms_v1/gate.png | 闸顶、闸身、底座、锁盘、锁链及绞盘 |
| anchor | assets/sea/mechanisms_v1/anchor.png | 落锚机关 |

## 接入

小怪特效按原有的蓄力、接触、收招时机播放。潮柱放在角色后方，命中飞矛和落锚有短暂水花。潮印发光状态与存档中的开启状态一致，潮闸的闸身升入顶冠，固定导轨和底座保留。落锚使用手绘锚体、锁链和海兽绞盘，并在落地时播放水花。

## 验证与实机预览

第二关完整验证脚本通过，包含84项战斗与行为检查、59项布局与机关检查、主路线、下层路线、12项镜头与菜单检查，以及正常按键模拟龙王战。龙王技能56项检查也通过。原始日志位于 validation/sea/ 和 validation/sea_art_v1/dragon_contracts.log。

实机预览为 validation/sea_art_v1/preview.mp4，16.23秒，由游戏渲染录像转码，覆盖三种怪的攻击、潮印两状态、潮闸升起和落锚。逐帧截图和预览脚本也位于 validation/sea_art_v1/。预览设置了展示位置与镜头，攻击由实际敌人行为触发，潮印使用E键开启。

八张PNG的41个区域都检查了裁框边界。潮柱的画面高度按当前伤害高度伸展，残留水花在攻击结束后单独消散。

## 完整生成提示

### claw

身份或风格参考为 `assets/sea/crab.png`，启用 transparent_background。

```text
Use case: illustration-story. Production 2D animation sprite atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platformer. Match the supplied character reference's crisp painted contours and soft cel-painted material shading. Draw EFFECTS ONLY, no character, no scenery. TRUE transparent alpha background and transparent empty gutters. No labels, numbers, letters, grid lines, watermark, dark backing or ground plane. Identical camera and canvas-space position per cell, no clipping, keep every isolated effect at least 18 pixels inside its own cell. Create SIX sequential frames in a strict even 3 columns by 2 rows 1536 by 1024 atlas. One fast crab-pincer snapping sweep, from left-origin to RIGHT target. Each frame's origin is near the LEFT of its cell, with the sharp outer edge sweeping along the RIGHT side of a shallow almost vertical crescent. A compact amber ivory slash of pressurized seawater edged in warm shell-gold and pale teal, with translucent ochre water body, bright ivory thin rim, and a few short broken droplets following the arc. This is a physical heavy pincer snap, not fire or an explosive ball. Frame 1 thin short wind streak leading into an arc; 2 crescent opens top to bottom; 3 strong clear curved cutting rim with a pointed rightmost edge; 4 full thick crescent, broad midsection; 5 crescent breaks into flowing fragments; 6 narrow dissolving arcs and sparse droplets. Maintain same effect footprint in all six cells, mostly between 20% and 87% of cell width, 16% to 85% of cell height. Strong clear negative space inside the crescent. Designed to render around 120 by 85 game pixels.
```

### spear

身份或风格参考为 `assets/sea/shrimp.png`，启用 transparent_background。

```text
Use case: illustration-story. Production 2D animation sprite atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platformer. Match the supplied character reference's crisp painted contours and soft cel-painted material shading. Draw EFFECTS ONLY, no character, no scenery. TRUE transparent alpha background and transparent empty gutters. No labels, numbers, letters, grid lines, watermark, dark backing or ground plane. Identical camera and canvas-space position per cell, no clipping, keep every isolated effect at least 18 pixels inside its own cell. Create FOUR sequential flying-spear frames in a strict even 2 columns by 2 rows on a 1536 by 1024 landscape atlas. Each cell is 768x512. Draw the SAME slender physical brown wooden spear with a single polished silver leaf-shaped head and a narrow antique-brass socket, flying horizontally toward screen RIGHT. The reference identifies the shrimp soldier's actual weapon, preserve that wooden spear identity. An ivory highlight runs on the metal edge, a short teal silk binding and very short aqua streaming wake behind the spear make its direction readable underwater. The physical spear has identical silhouette, length and tip location in all four frames. Nose tip is at 88% of cell width, shaft tail at 22%, all on the horizontal center line. The tiny water wake extends to 9% of width behind the shaft, thin curved aqua ribbons and pearl bubbles, varying across frames 1 through 4 as a repeating flight loop. Spear and wake entirely contained in center 30% of cell HEIGHT, leave wide transparent space above/below. One weapon per cell, no duplicate points, no bow, no fighter, no halo disk, no explosive starburst, no large broad magic beam. It should remain sharp and readable at 80 by 25 game pixels.
```

### column

身份或风格参考为 `assets/sea/caster.png`，启用 transparent_background。

```text
Use case: illustration-story. Production 2D animation sprite atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platformer. Match the supplied character reference's crisp painted contours and soft cel-painted material shading. Draw EFFECTS ONLY, no character, no scenery. TRUE transparent alpha background and transparent empty gutters. No labels, numbers, letters, grid lines, watermark, dark backing or ground plane. Identical camera and canvas-space position per cell, no clipping, keep every isolated effect at least 18 pixels inside its own cell. Create EIGHT sequential water-eruption frames in a strict 4 columns by 2 rows 1536x1024 landscape atlas. Each 384x512 cell contains a narrow vertical erupting wave column from a common ground line 91% down each cell. The ground line is invisible. Same central x axis in every cell. Deep saturated jade blue and teal water, pale cyan translucent folds and clean ivory foam tips. Chiseled graphic wave crests echo traditional Chinese carved wave-scroll motifs. The water is readable in a blue underwater scene because its internal darker teal folds contrast with the bright foam edge. An energetic narrow jet rises upward with spiral ribbons curling around its center, no huge wide splash canopy, no opaque glow rectangle. Frame 1 low gathered whirl about one third tall; 2 jet rising to two thirds height; 3 full narrow spiral pillar; 4 forceful full-height foam-topped wave; 5 twisting full-height jet with a different spiral; 6 pillar starting to separate at the top; 7 narrow broken streams falling; 8 low foam and falling droplets dissolving. Tall frames occupy at most 65% of each cell width and about 78% of its height, all bases aligned. It will render around 84x224 pixels. No architecture, no magic symbols, no drawn ground, no fish, no staff.
```

### sweep

身份或风格参考为 `assets/sea/caster.png`，启用 transparent_background。

```text
Use case: illustration-story. A hand-painted production VFX sprite atlas for Lanternbound, matching the supplied fish wizard's blue-jade water magic. Effects only. SIX sequential frames, strict even THREE columns by TWO rows on 1536x1024 transparent canvas. A compact short-range horizontal water slash travels from left origin towards screen RIGHT. An energetic swept ribbon of rich blue-teal water, ivory foam curling along its upper cutting edge and several clear blue droplets on trailing lower edge. Shape is a shallow wedge/crescent from lower-left to upper-right, open negative space below it. No character, no staff, no floor or scenery. Frames show small gathered curl, narrow launch ribbon, broad foamy strike, elongated curling sweep, broken stream, and scattered small flowing fragments. Each event fills about 70% of cell width and 40% cell height, center consistent, all ink fully contained. It must read clearly at 110x55 game pixels, use strong shape design and deeper teal interior, not just thin neon linework. GENUINE TRANSPARENT ALPHA BACKGROUND, clear empty gutters, no opaque or semiopaque black rectangles, no broad blurred glow fog, no grid lines, no typography.
```

### details

身份或风格参考为 `assets/sea/caster.png`，启用 transparent_background。

```text
Use case: illustration-story. Production hand-painted 2D water VFX atlas for Lanternbound using fish wizard reference solely for palette and paint style. Strict even 4 columns x2 rows on 1536x1024 landscape canvas, transparent alpha. EIGHT isolated effects. TOP ROW four consecutive ground-warning loop frames of the SAME flattened oval pool ring, elliptical perspective seen from side above: thick curling blue-teal water rim with ivory foam tips, a very thin warm amber outer edge for enemy danger cue, TRANSPARENT HOLE in center, concentric short currents curl around the rim with droplets shifting position. An invisible common baseline, each oval about 72% of cell width and 28% cell height centered 60% down cell. No rune symbols, no letters. BOTTOM ROW four sequential small impact splash frames: 1 tight ivory and teal star-shaped splash with a few droplets, 2 expanded sharp irregular liquid crown, 3 breaking curved foam ribbons and bubbles, 4 sparse small curling water fragments. These bottom effects are roughly round, full central 65% of cell width and height. Strong graphic silhouettes, rich deeper teal recesses, clear pale cyan surface and cream-white highlights. Readable at 75x55 game pixels. Real empty transparent gutters at least 24px, each effect separate with no clipping. No character, scene, pedestal, ground, black backing, rectangular glow, excessive haze, text, captions, borders or visible grid.
```

### seal

身份或风格参考为 `assets/sea/terrain.png`，启用 transparent_background。

```text
Use case: illustration-story. Hand-painted 2D side-view Chinese fantasy game Lanternbound. Input image is only a palette and material/style reference. New production sprite artwork on TRUE transparent alpha with genuinely empty gutters, no scenery, no backgrounds, no grid, no shadows cast on an invisible ground, no text, characters or UI. Same painted crisp contours and antique bronze/gold with ocean-jade blue tones as the reference. Fully contain every drawing within its cell. Create TWO matched states of ONE tide-seal shrine, side by side in a strict TWO columns by ONE row on a 1536 by 1024 landscape sheet. Each state in its own 768x1024 cell. Same side/front view, same scale and silhouette, same base baseline at 87% of canvas height. A compact circular jade disk enclosed by an ornate Chinese bronze wave-scroll frame on a small solid dark blue stone plinth, gilded seams, worn edges, a few barnacles, curling motifs shaped like two flowing waves meeting at the disk center. Important solid bronze and stone structure with a clear round luminous jade center. This object will be rendered only about 120 pixels tall, so use bold clean large shapes and few fine details. LEFT CELL inactive/unopened: jade center muted deep teal with a tiny warm amber pearl inset and carved wave emblem, subtle gold seams. RIGHT CELL activated/opened: IDENTICAL shrine body and disk; carved wave emblem and jade center glow a clear luminous mint cyan, bronze outer edge gets gentle reflected light. No separate floating halos around either object. Both entire shrines including the plinth within central 78% of the cell width and 78% of height. Generous transparent gutters. The two sculptures must not touch.
```

### gate

身份或风格参考为 `assets/sea/terrain.png`，启用 transparent_background。

```text
Use case: illustration-story. Hand-painted 2D side-view Chinese fantasy game Lanternbound. Input image is only a palette and material/style reference. New production sprite artwork on TRUE transparent alpha with genuinely empty gutters, no scenery, no backgrounds, no grid, no shadows cast on an invisible ground, no text, characters or UI. Same painted crisp contours and antique bronze/gold with ocean-jade blue tones as the reference. Fully contain every drawing within its cell. Create SIX isolated matching modular components for a very tall NARROW vertical Chinese sea-palace sluice gate. Strict even THREE columns by TWO rows 1536x1024 sheet, each 512x512 cell, transparent gutters at least 35px. This is a slim barrier across a side-view platform passage, not a wide doorway. 1 TOP LEFT: carved bronze and dark blue stone crown cap, near-frontal, 360px wide x220px tall, scallop shell crest, paired curling wave horns, gold rim. 2 TOP MIDDLE: a single repeatable vertical lattice segment, 220px wide x400px tall, two stout bronze side rails and a solid-looking engraved dark teal central diamond lattice with short gold cross braces, transparent negative openings, blocky clean shapes, no cap or foot. Designed to repeat vertically several times. 3 TOP RIGHT: heavy stone bottom socket/plinth 340px wide x180px high, blue carved stone with worn gold edging and two small shell ornaments. 4 BOTTOM LEFT: a round bronze lock medallion 280x280, a central turquoise jade pearl and spiral sea-wave emblem, isolated entire disc. 5 BOTTOM MIDDLE: a short vertical hanging iron chain of FOUR large oval interlocking links, 100px wide x380px high, aged blue steel with bronze edge highlights, top/bottom links complete. 6 BOTTOM RIGHT: a matching compact winch housing, 300x220, sculpted bronze fish-mouth chain socket with stone mounting plate, frontal. All six props have the same weathered blue stone/antique bronze material and restrained teal and amber highlights. No full doorway, no enormous stone pillars, no candles or hanging lamps. Avoid perspective on the lattice segment; its outer edges must remain straight and vertical. Art will be scaled down into game, use bold readable ornament rather than excessive filigree.
```

### anchor

身份或风格参考为 `assets/sea/terrain.png`，启用 transparent_background。

```text
Use case: illustration-story. Hand-painted 2D side-view Chinese fantasy game Lanternbound. Input image is only a palette and material/style reference. New production sprite artwork on TRUE transparent alpha with genuinely empty gutters, no scenery, no backgrounds, no grid, no shadows cast on an invisible ground, no text, characters or UI. Same painted crisp contours and antique bronze/gold with ocean-jade blue tones as the reference. Fully contain every drawing within its cell. Create ONE heavy hanging sea-anchor trap prop in a square 1024x1024 transparent image. Front-on 2D side-scroller sprite, little perspective. A powerful old iron and bronze double-hook anchor, squat broad claw-like flukes with inward-curved cutting tips and a long central shaft. A large thick iron suspension ring on the top attaches to a chain which the engine draws, so NO chain in this image. Lower anchor body is broad and dangerous; tips at left/right same height. Dark sea-blue aged metal body, bevelled bronze edge bands, a large turquoise inset pearl at the central junction, carved wave pattern on its shank, small barnacles and salt corrosion on the upper shoulder. Broad clean silhouette, polished hand-painted depth with visible highlights along sharp fluke edges, heavy and physical. Fill central 76% of square. Symmetric balanced weight, top ring at 15% image height, hook blade bottoms around 87%. No ground, no ropes, no floating glow, no hanging scenery. It should remain readable at approximately 100x125 game pixels.
```
