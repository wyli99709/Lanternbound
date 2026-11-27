# 第二关三种小怪攻击特效 V2

使用内置 ImageGen（built-in），六张最终 PNG 均启用 transparent_background。原始位图像素保留，未做像素后处理；运行时通过 AtlasTexture 裁框与播放时序接入。

生成工具原件目录：`C:/Users/liwen/.codex/generated_images/01a1c954-9124-7343-a4ba-1f40ba2a3c4f/`。游戏只引用工程内素材。

| 素材 | 工程保存路径 | 最终生成原件 |
| --- | --- | --- |
| claw | assets/sea/effects_v2/claw.png | exec-05e78e9b-d638-4285-8a90-c7144705e191.png |
| spear | assets/sea/effects_v2/spear.png | exec-2366320c-0acd-45ae-ac90-b67c4e8f9850.png |
| impacts | assets/sea/effects_v2/impacts.png | exec-4de9d7fe-352a-497b-9e47-14926065e310.png |
| column | assets/sea/effects_v2/column.png | exec-df1e5c85-4175-4285-9cc7-983207862c5c.png |
| sweep | assets/sea/effects_v2/sweep.png | exec-8f4472bd-5f44-4ab9-a66b-1c06898bcb56.png |
| fish_details | assets/sea/effects_v2/fish_details.png | exec-b43950e9-b63a-420c-aaa9-5a7f5940ddfe.png |

六张图集均为 1536×1024、4列×2行、8帧。claw 为蟹钳击的蓄力、刃口、夹击及碎片；spear 为晶体水矢与旋转尾流；impacts 上四帧蟹钳命中、下四帧水矢命中；column 为潮柱起落；sweep 为近身水刃；fish_details 上四帧流动预警水阵、下四帧细浪命中。

## 接入和判定

- 蟹钳击在接触时保持金白刃口和夹击爆点，收招碎片单独消散。
- 虾兵飞行弹体改为凝聚水矢，八帧尾流循环；以晶体尖端为基准修正第二行素材的垂直轴心。
- 鱼卫预警使用交织水纹与金边，潮柱分成生长、流动及分离回落，挥杖使用珠光浪刃。潮柱保留角色后方层级，避免遮住人物。
- 潮柱高度继续跟随现有伤害高度和头顶地形限制。攻击伤害、预警时间、射程、移动规则均沿用既有逻辑。
- 独立的消散节点没有伤害判定。机关继续使用 V1 素材，不受这轮替换影响。

## 验证

`Run-SeaValidation.ps1 -Full` 通过：84项战斗行为、59项布局机关、八段主路线、下层路线、12项菜单镜头及正常按键模拟龙王战。日志位于 `validation/sea/`。

实际游戏渲染的对照截图、录制脚本与录像位于 `validation/sea_effects_v2/`。展示调整了位置与镜头，攻击由原有AI触发。左右朝向的蟹钳击均造成16伤害，飞矢均造成14伤害，正常跳跃躲开蟹钳击时不扣血。鱼卫静止命中分别为潮柱18伤害和近身水刃12伤害。

鱼卫的侧移场景使用实际移动输入，玩家离开预警后潮柱保持原位，HP保持198；无遮挡截图为 `after_column_dodge_active.png` 和 `after_column_dodge_crest.png`。最终23.55秒实机录像为 `preview.mp4`，包含双朝向攻击、蟹钳跳跃躲避、鱼卫潮柱与近身水刃、潮柱侧移躲避。

龙王技能56项检查通过，日志为 `validation/sea_effects_v2/dragon_contracts.log`。六张最终素材与生成原件的SHA256全部相同，记录在同目录 `source_sha256.json`；完整清单65个裁框均在对应图像边界内。图形录制日志中的Godot着色器缓存目录权限提示不影响实际渲染。

## 完整生成提示

### claw

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/effects_v1/claw.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/crab.png"]`。

```text
Use case: illustration-story. Production animation VFX atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platform game. Render EFFECTS ONLY on true transparent alpha. Hand-painted clean contours, sharp controlled silhouettes and bright opaque painted highlights. NO characters, scenery, ground, UI, lettering, numbering, visible grid or watermark. No large fog halo or smoky backing. Real empty transparent gutters between every cell and on every outer edge. Every shape fully inside its own cell, never clipped. The first reference is the OLD overly pale crab slash to REPLACE. The second reference is the crab's character/style. Make a MUCH MORE FORCEFUL new crab pincer snap effect. EIGHT sequential frames in a strict even FOUR columns by TWO rows 1536x1024 landscape sprite sheet. Each cell is 384x512. Same pivot and overall footprint across frames. The open inside of the slash faces screen LEFT, outer cutting edge bulges to screen RIGHT. Two short opposed crescents converge like a pincer's jaws, with a broad saturated burnished AMBER/GOLD water body, dark rust-copper inner bevels, a brilliant near-white SOLID cutting rim, and small turquoise foam chips around the rim. The active stroke must be visibly THICK and dense even at 120x90 game pixels. Main active painted cores are opaque, not ghostly transparent pastel. Retain distinctly watery wave curls, not fire or smoke. Important use dark copper shadow adjacent to bright white edge to retain contrast on a bright blue sea background. Frame0 a tight loaded ivory gold claw-shaped glint, 1 two short leading ribbons, 2 strong growing hooked crescent, 3 full thick hard-edged sweep, 4 full crossing pair of pincer-jaw slashes with a sharp white contact star at its front, 5 full hooked cutting rim breaking into forceful liquid pieces, 6 two broken golden arcs with large sharp foam chips, 7 few bright small angular drops. Active frames2 through5 occupy central 78% of each cell width and 70% of its height. Leave the crescent's center largely empty so the character remains readable. Avoid mist, broad glow clouds, faded outlines, thin line-only slashes, huge circles, white filled disks, black background, and any part of a crab body.
```

### spear

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/shrimp.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/effects_v1/spear.png"]`。

```text
Use case: illustration-story. Production animation VFX atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platform game. Render EFFECTS ONLY on true transparent alpha. Hand-painted clean contours, sharp controlled silhouettes and bright opaque painted highlights. NO characters, scenery, ground, UI, lettering, numbering, visible grid or watermark. No large fog halo or smoky backing. Real empty transparent gutters between every cell and on every outer edge. Every shape fully inside its own cell, never clipped. The first reference is the shrimp character STYLE. The second reference shows the OLD ordinary wooden flying spear. Completely redesign the flying PROJECTILE as a compact magically condensed WATER LANCE, visibly different from the wooden weapon in the shrimp soldier's hands. EIGHT loopable flight frames in strict even FOUR columns by TWO rows 1536x1024 landscape sprite sheet. Every projectile faces screen RIGHT, horizontal, identical nose and head position and scale. A single sharp THREE-DIMENSIONAL faceted ocean-jade arrowhead, with a solid deep cobalt/teal crystalline core, strong pale ivory specular bevels, a small warm golden seam along its leading edge and a white-hot central spine. The head occupies the rightmost THIRD of each projectile's width, its pointed nose at 88% cell width. A short inner core extends behind it, made from liquid light, with TWO tightly winding translucent aqua ribbons coiling around the rear core and streaming LEFT into a tapered comet wake. NO wooden shaft, brown pole, long metal stick, or duplicate spear. The turquoise ribbon wake should be thin, fast and energetic, with layered darker aqua and white foam edges and separated pearl bubbles. In each frame the coils advance and the specular highlights shift, creating a real animated twisting wake. Head stays identical. Fill x12% through88% and y34% through66% of each cell, center line at50%. Projectiles will render about110x38 game pixels, so head must have substantial readable volume at that size. All eight must remain completely separated with generous transparent gutters. Chinese fantasy painted magic, not a neon sci-fi laser symbol, not a flat arrow icon, not fire, no bow or shrimp drawn in sheet.
```

### impacts

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/crab.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/caster.png"]`。

```text
Use case: illustration-story. Production animation VFX atlas for Lanternbound, a hand-painted Chinese fantasy side-view action platform game. Render EFFECTS ONLY on true transparent alpha. Hand-painted clean contours, sharp controlled silhouettes and bright opaque painted highlights. NO characters, scenery, ground, UI, lettering, numbering, visible grid or watermark. No large fog halo or smoky backing. Real empty transparent gutters between every cell and on every outer edge. Every shape fully inside its own cell, never clipped. Create EIGHT high-impact liquid contact bursts in a strict even FOUR columns by TWO rows 1536x1024 atlas. TOP ROW is FOUR sequential frames for a golden crab pincer hit: 0 compact brilliant ivory sharp contact-star with amber copper notches, 1 dense expanded irregular crown of gold-white pressure spray with dark ochre inner details, 2 breaking amber arcs and sharp cream foam flecks, 3 a few golden liquid chips fading out. BOTTOM ROW is FOUR sequential frames for an ocean-jade energy arrow impact: 0 sharp white central diamond spark surrounded by deep teal liquid, 1 compact explosive turquoise foamy pressure crown and white slivers, 2 broken spiralling aqua ribbons and small jade fragments, 3 sparse pale blue droplets. These bursts need strong opaque bright centers with crisp dark colored bevels, no huge blurred halo. Same center and scale across all cells, main burst contained in central65% of each cell width and55% of its height, isolated with clear empty gutters. Designed to read at55x50 game pixels. Paint full solid cores then sparse dissipation. No character, no weapons, no glow rectangles, no giant lightning bolts or flat stars. Preserve the supplied reference's hand-painted contour and warm cream highlights.
```

### column

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/effects_v1/column.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/caster.png"]`。

```text
Use case: illustration-story. Production hand-painted animation atlas for Lanternbound, a refined Chinese fantasy side-view action platformer. The first input is the OLD water effect to replace; the second is the fish wizard's rendering/style reference. New EFFECTS ONLY on genuine transparent alpha. NO character, no staff, no landscape, lettering, numbers, borders, visible grid, opaque dark backing or fog rectangles. Clean painterly contours, controlled luminous ivory highlights, deep ocean-blue and polished jade-teal water with pearl-white fine foam. Subtle antique-gold glints only on a few accents. Keep every frame separated by real empty transparent gutters and every silhouette fully within its cell. Strong enough to read on the blue underwater game background, but elegant and fine rather than a wide explosion. Create EIGHT sequential vertical tidal-spell frames in a strict 4 columns by 2 rows 1536x1024 landscape sheet. Each frame shares one center x axis and an invisible ground baseline at91% of its cell height. A narrow rising water column whose silhouette looks like two intertwined graceful Chinese wave-scrolls. A dense luminous turquoise inner current is enclosed in delicate translucent cobalt curved sheets; pearl-white foam curls along thin scalloped rims; small clear spherical droplets catch pin-point highlights. In the upper crest there is a beautiful S-shaped breaking wave with an ivory lip, with smaller nested wavelets echoing the big curl. Bottom gathers into a compact carved-wave-like spiral pool. Accurately painted shiny curved surfaces and a few fine gold flecks travel with the current, no decorative object or shell. Frame0 low coiled tide bud, 1 half-height spiral unrolling upward, 2 full slender pillar with a first curling crest, 3 strongest full-height graceful foamy crest, 4 alternate full-height intertwined spiral, 5 full-height flow starting to separate, 6 separated thin curved cascading streams, 7 low dissolving foam curls and elegant droplets. Full-height frames occupy about80% cell height and at most70% cell width, ample clear padding. Same camera, scale and baseline. It will render about84x224 pixels, keep large readable contour and reserve fine accents for the rim. No opaque wide mass, no flat white triangle jet, no generic blue tube.
```

### sweep 初稿

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/effects_v1/sweep.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/caster.png"]`。

```text
Use case: illustration-story. Production hand-painted animation atlas for Lanternbound, a refined Chinese fantasy side-view action platformer. The first input is the OLD water effect to replace; the second is the fish wizard's rendering/style reference. New EFFECTS ONLY on genuine transparent alpha. NO character, no staff, no landscape, lettering, numbers, borders, visible grid, opaque dark backing or fog rectangles. Clean painterly contours, controlled luminous ivory highlights, deep ocean-blue and polished jade-teal water with pearl-white fine foam. Subtle antique-gold glints only on a few accents. Keep every frame separated by real empty transparent gutters and every silhouette fully within its cell. Strong enough to read on the blue underwater game background, but elegant and fine rather than a wide explosion. Create EIGHT sequential short-range horizontal water-blade frames in a strict 4 columns by 2 rows 1536x1024 landscape atlas. Direction to screen RIGHT, same central pivot and scale in each cell. A beautifully shaped narrow Chinese wave-scroll slash, one flowing jade-blue S-shaped ribbon with a fine ivory crest and slender translucent lower sheet, the outer edge pointed and sharp like a polished watery blade. Sculpt the water with several nested foam curls and a white pearl-like highlight near the leading tip. Silvery edge catches light; use deep cobalt shadows immediately inside the rim so it has luminous dimensional thickness. A few separated spherical droplets trail behind. Frame0 a compact gathered spiral, 1 slender curl extending, 2 graceful ribbon launching right, 3 a complete full-width sharp wave-blade, 4 another flowing full-width crest with curled leading tip, 5 ribbon breaking apart, 6 short delicate broken arcs, 7 sparse pale droplets. Frame3 and4 should read as full but elegant curved blades, not massive opaque seas. Each event occupies central75% cell width and central38% cell height. Negative space under the curve. Crafted hand-painted surfaces, not simple broad strokes or polygon bands. Readable at110x55 game pixels.
```

### fish_details

参考输入：`["C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/effects_v1/details.png","C:\\Users\\liwen\\Desktop\\Lanternbound\\guidengji_game_v1/assets/sea/caster.png"]`。

```text
Use case: illustration-story. Production hand-painted animation atlas for Lanternbound, a refined Chinese fantasy side-view action platformer. The first input is the OLD water effect to replace; the second is the fish wizard's rendering/style reference. New EFFECTS ONLY on genuine transparent alpha. NO character, no staff, no landscape, lettering, numbers, borders, visible grid, opaque dark backing or fog rectangles. Clean painterly contours, controlled luminous ivory highlights, deep ocean-blue and polished jade-teal water with pearl-white fine foam. Subtle antique-gold glints only on a few accents. Keep every frame separated by real empty transparent gutters and every silhouette fully within its cell. Strong enough to read on the blue underwater game background, but elegant and fine rather than a wide explosion. Create EIGHT VFX in a strict 4 columns by 2 rows 1536x1024 landscape sheet. TOP ROW four loopable ground-warning tide sigil frames: the SAME elegant flattened oval seen from side-above, its outer edge defined by a thin CLEAR AMBER danger rim, inside are TWO smoothly interlaced jade-blue curved streams, smaller silver-white foam scallops spaced around the oval and four small pearl beads that move along the streams across frames. Leave the interior mostly TRANSPARENT so ground and player feet remain visible. This is a physical water pattern with carved-wave visual rhythm, not a technological HUD ring. No letters, text, glyph characters or runic numbers. Each oval occupies central80% of cell width and central28% of cell height at an invisible baseline70% down cell; identical width/center in all4 frames. BOTTOM ROW four sequential refined jade-water impact splash frames: 0 a tiny condensed pearl-white contact spark with dark blue rim and 3 curved drops, 1 an elegant compact crown of translucent jade folded water with very fine foam edges, 2 several separated flowing pearl-edged ribbons and tiny droplets, 3 sparse falling spherical drops catching pin-point light. Bottom effects roughly round occupying central65% width and central52% height, no broad glow. Large coherent graceful silhouettes with fine clean accents, designed to remain readable around80x40 game pixels. Every cell must have at least28px truly empty alpha gutter on all sides.
```

### sweep 最终修订

草图生成原件：`exec-cde3490c-0efa-4eaa-a963-ad0ab2b853be.png`。该草图作为编辑目标输入，修订帧内留白，减少边缘切口；最终使用上表列出的原件。上下两行的竖直轴心继续由裁框规范到相同基线。

```text
Use case: precise-object-edit. Production transparent animation sprite atlas, hand-painted Chinese fantasy side-view game. Input image is the EDIT TARGET, a draft of the fish-guard's pearl-edged jade water sweep. Preserve its sophisticated painted water material, ivory carved-foam details, deep blue internal folds and warm tiny gold specular edges. Repair the animation layout: EIGHT frames strictly 4 equal columns by 2 equal rows on 1536x1024 canvas, each cell384x512. Every wave must fit within x=48..336 of its OWN cell, NEVER touching or crossing a cell boundary, at least48px completely transparent side gutters. Consistent vertical pivot in BOTH rows: main moving water ribbon stays centered at y=280 within each cell, bottom of wave aroundy=355, do NOT place second-row waves higher. Frames1 compact curl,2 curl stretches rightward,3 long rising elegant wave crescent,4 full rolling crescent with three finely layered ivory crests,5 crest curls into thinner separated ribbons,6 broken curved ribbons,7 two small fading curved streams,8 very sparse pearl drops. Same left-to-right sweep origin and same perspective per frame, NO opaque glowing backdrop or square light clouds. True transparent background, restrained small transparent glow immediately around ink only. The shape is an elongated low graceful wave blade rather than a fat fireball, ornate yet readable at110x50 gamepixels. No text, borders, character, staff, scenery, ground, gridlines. Fix margins and pivot while preserving the painted style.
```

