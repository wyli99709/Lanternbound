# 沉灯海渊小怪动作图集

使用内置 ImageGen 生成透明 PNG。当前采用的行走、后撤与独立跳跃图集为 `assets/sea/mobs/*_v3.png`，脚点、武器发射点和裁框在 `data/sea_mob_frames.json`。每种怪有八帧行走、四帧后撤、八帧跳跃，并沿用八帧攻击。文末记录本次重做的完整提示；下文初版行走与腾空提示仅保留为制作记录。

## 初版通用提示

按角色描述和动作描述替换两处占位符，每张图集独立生成。

```text
Use case: illustration-story, production-ready sprite atlas for the hand-painted 2D action platformer Lanternbound. The supplied image is an identity and rendering-style reference. Generate a NEW animation sheet of exactly eight full-body drawings of that single character, one pose per cell. {IDENTITY} Same identity and relative proportions on every pose. All faces aim screen LEFT, same 3/4 side view, feet remain on the same invisible baseline around 85% down their cells except the airborne pose. Layout: landscape 3:2 or wider canvas, strict even 4 columns by 2 rows, sequential pose order across top row then bottom row. Each cell has equally sized margins and clear transparent gutters on all sides. Center the torso (the physical animation pivot) at the horizontal center of each cell, or a little to the right for a long weapon extending LEFT, leaving generous room so all limbs, staff, claws, and spear tips stay completely within the cell. Same scale and camera across the sheet. {ACTION} Render crisp polished hand-painted cutouts in the same palette and ink style as the reference. TRUE transparent alpha around each separate drawing. Avoid any ground, shadow under the feet, backgrounds, guide lines, numbers, arrows, letters, textures outside the character, labels, weapon duplicates, cropped silhouettes, or a visible grid.
```

## 潮甲蟹

角色参考为 `assets/sea/crab.png`。输出分别保存为 `crab_walk.png` 与 `crab_attack.png`。

**角色描述**

```text
the reference's squat blue and cream tide crab with two tall eyestalks, small barnacles, a rust-orange sash, a large cream-blue foreground pincer pointing screen LEFT, a small pincer close to its belly, and its jointed blue walking legs. Keep its exact appealing ink outline, warm highlights, muted teal shell and amber eyes.
```

**行走与腾空**

```text
Same scale and camera across the sheet. Walk cycle cells 1 through 6: forward-side legs reach LEFT with rear-side legs pushing; weight settles into those legs; the rear set lifts and visibly folds underneath; the rear set extends left while the first set lifts; the weight settles on the alternate set; the first set steps through to loop back to cell 1. Alternate front and rear pairs clearly, with the shell center stable and pincers held ready. Cell 7: a very low loaded crouch with all leg joints bent for a jump. Cell 8: a jumping crab with legs curled up and its small pincer tucked, as a compact readable silhouette.
```

**攻击**

```text
Same scale and camera across the sheet. Cells in order: 1 ready low, 2 weight rocked back and large pincer starts lifting, 3 pincer rises over shoulder, 4 strong high windup with the huge open pincer above eye level and the feet braced, 5 explosive low FORWARD snap to the LEFT, entire large pincer visibly extended and nearly closed at waist level, 6 follow-through sweeping down in front of the shell, 7 low recovery with large pincer temporarily down, 8 standing guard again. The pincer and shell shapes must visibly change between frames. Keep the crab body center and feet stable within the cell while the claw swings.
```

## 巡潮虾兵

角色参考为 `assets/sea/shrimp.png`。输出分别保存为 `shrimp_walk.png` 与 `shrimp_attack.png`。

**角色描述**

```text
the reference's red-orange chibi shrimp infantryman, long curled red antennae, flame-shaped segmented orange tail, teal shoulder plates, ivory crossed robe, navy trousers and orange boots. He holds one brown wood spear with a single silver leaf point facing screen LEFT. Preserve the warm hand-painted contour and shape from the reference.
```

**行走与腾空**

```text
Same scale and camera across the sheet. Walk cells 1–6 form one cycle: front boot reaches forward heel first and rear boot pushes; weight drops on the front heel; rear boot rises under torso; rear boot passes and reaches left as former front foot trails; weight settles on that alternate boot; rear boot rises under the torso to loop. Pose both visible boots and bent knees distinctly in each keyframe. Use an active forward-leaning infantry walk with subtle tail follow-through, spear held low diagonally toward LEFT in both hands. Cell 7: braced low crouch preparing a leap. Cell 8: airborne pose with both knees lifted and spear tilted slightly upward, recognizable as the same shrimp soldier.
```

**攻击**

```text
Same scale and camera across the sheet. Cells in order: 1 ready, 2 starts to draw the spear back against the shoulder, 3 torso winds back and forward boot braces, 4 a clearly drawn-back aiming pose with spear nearly horizontal at chest height pointing LEFT, 5 fully extended explosive spear thrust straight LEFT at chest height with shoulders driven forward, 6 deep forward follow-through, 7 pulls spear halfway back, 8 returns to guard. Hold one physical spear throughout; make the thrust reach much farther in front of his face in cells 5–6 than in 3–4. No projectiles or painted motion lines. Keep boots and torso anchor consistent from cell to cell.
```

## 潮汐鱼卫

角色参考为 `assets/sea/caster.png`。输出分别保存为 `caster_walk.png` 与 `caster_attack.png`。

**角色描述**

```text
the reference's small teal fish wizard with flowing blue Chinese robe, ivory fin crest and cheek fins, amber eyes, gold sash, bare teal webbed feet, and a crooked brown staff with a small aqua water-flame in the rear hand on the viewer's right. The front hand is on the LEFT. Keep the same hand-painted Chinese chibi game style and proportions.
```

**行走与腾空**

```text
Same scale and camera across the sheet. Animate a real lively grounded biped walk in cells 1–6, showing BOTH webbed feet and knees: leftward heel contact with trailing leg pushing, down/weight pose, passing pose with rear knee lifted in front, alternate heel contact, alternate down/weight pose, and alternate lifted passing pose ready to loop. Strong leg separation and bent knees, weight rocks over the planted foot, robe hem billows alternately in front and back, staff held in rear hand so it does not obscure feet. Face LEFT with a three-quarter side view. Cell 7: crouch to leap with robe bent around knees. Cell 8: floating jump pose, both legs tucked, robe and sash trail down, staff held back.
```

**攻击**

```text
Same scale and camera across the sheet. Cells in order: 1 open stance, 2 draws the staff up near shoulder and bends knees, 3 lifts staff overhead with free hand raised, 4 staff fully raised high behind head in a strong ritual stance, 5 dramatic downward staff sweep and thrust free palm LEFT toward the target, 6 strong lower forward follow-through with robe swinging, 7 catches balance and pulls staff upright, 8 returns to relaxed guard. Maintain the same feet/baseline, staff and teal fin crest in every frame. Only the small cyan orb on staff is painted, all combat effects will be added in the engine.
```

## 虾兵行走图集的留白修订

最终采用扩开帧间间隔的版本。输入为首版行走图集和原角色立绘。

```text
Use case: illustration-story. Edit input image 1, the 4 by 2 animation atlas of the orange shrimp spear guard. Input image 2 is the original character style reference. Keep the eight poses and their order, especially the walking feet, crouch at bottom third, and leaping pose at bottom right. Keep the identical orange chibi shrimp, brown spear with a single silver head pointing left, turquoise shoulder plates, warm hand-painted linework and true transparency. The only important correction is spacing: each of the eight full-body sprites including the whole spear and tail must have at least 25 px of genuinely EMPTY transparent padding at both left and right inside its 384-pixel-wide cell. Scale every sprite down to about 83% of its current width and height around its own feet, using the same scale across all poses. Fit all eight in a strict 4 columns by 2 rows 1536 by 1024 landscape canvas. Clear transparent vertical gutters completely separate adjacent silhouettes including the long spears. Leave all feet on an invisible common per-row baseline, except the tucked airborne pose. No glow outside the silhouettes, ground, text, separator lines, or background.
```

## 2026-11-26 行走、后撤与跳跃重做（当前采用）

本轮六张透明图集使用内置 ImageGen 生成，按角色原立绘保持身份。最终资源均已复制到项目的 `assets/sea/mobs/`，运行时只引用项目内路径。工具生成的原件仍在 `C:/Users/liwen/.codex/generated_images/01a1c954-9124-7343-a4ba-1f40ba2a3c4f/`。

- 每张 `*_walk_v3.png` 为 4 列 × 3 行：前八帧为行走循环，最后四帧为面朝对手的独立后撤步态。
- 每张 `*_jump_v3.png` 为 4 列 × 2 行：蓄力、蹬地、上升、收腿过渡、顶点、下落伸脚、落地缓冲、站稳。
- 三种怪均通过 `data/sea_mob_frames.json` 的逐帧脚点与裁框接入；起落阶段按状态、腾空阶段按实际垂直速度选择帧；行走按实际位移推进。
- 本轮沿用现有八帧攻击图集。下列六段为本次生成采用的完整提示。

### crab_walk_v3.png

保存路径：`assets/sea/mobs/crab_walk_v3.png`。身份参考：`assets/sea/crab.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW locomotion sheet of this exact character. Subject: one blue-teal and cream armored crab, amber eyes on its two eye stalks, large open cream/teal left pincer, small belly pincer, orange sash and barnacles. A low wide shell and six short articulated crab walking legs, with joints and pointed feet like the reference. This is an actual crab with alternating sets of legs. Create twelve separately drawn full-body keyframes in a strict even FOUR columns by THREE rows sprite atlas on a 1536x1536 canvas. The top TWO rows (8 cells in reading order) are ONE seamless WALK cycle toward LEFT. The bottom row (4 cells) is ONE grounded BACKSTEP cycle toward RIGHT while still looking and guarding LEFT. Same scale in every cell. Place the center of pelvis or shell at 60% of cell width and a shared ground baseline at 86% of cell height. Keep feet below the center of gravity. Every complete spear/staff/claw, tail and antenna stays inside its own cell with at least 22 pixels of clear transparent margin. Draw a clear change in actual limb articulation in each frame, not body rotations or duplicated stills. Walking frames 0–7 show a grounded crab scuttling LEFT: alternating tripod contacts, release and lift of the other set by a SMALL amount, short forward leg extension, transfer of shell weight, and the alternate set repeats. The shell stays horizontal, feet stay close to the seabed, foreground large claw holds a steady ready angle. Bottom row frames 8–11: a short grounded RIGHT sidestep while still guarding LEFT, showing rear-side legs stepping back, weight transfer and front legs following. Small deliberate steps without jumping the body. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```

### crab_jump_v3.png

保存路径：`assets/sea/mobs/crab_jump_v3.png`。身份参考：`assets/sea/crab.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW jump sheet of this exact character. Subject: one blue-teal and cream armored crab, amber eyes on its two eye stalks, large open cream/teal left pincer, small belly pincer, orange sash and barnacles. A low wide shell and six short articulated crab walking legs, with joints and pointed feet like the reference. This is an actual crab with alternating sets of legs. Create EIGHT distinct full-body animation keyframes in a strict even FOUR columns by TWO rows sprite atlas on a 1536x1024 landscape canvas. Each cell has identical scale and at least 22 pixels of CLEAR transparent padding on all sides. Character faces LEFT in every frame. This is a restrained horizontal platform hop, with a continuous flow through push-off, rising, falling and landing. Keep the character's pelvis/shell centered horizontally at 60% of each cell width and use the same torso-height reference across all cells, because the engine supplies the real trajectory. Fully contain the single spear, staff, pincers, tails, feet and antennae in every cell. Keyframes 0–7: 0 shallow loading of the crab leg joints while the shell stays horizontal; 1 toe tips push off with rear legs extending down/back; 2 early rise with legs trailing naturally below shell; 3 late rise with two sets of legs offset but still hanging down; 4 apex, legs loosely staggered beneath shell; 5 descent, leading feet reaching down for contact; 6 landing as the leading set flexes and rear legs follow; 7 grounded shell settles at normal height with all leg contacts restored. Keep the crab's six short walking legs recognizable in all poses, no curled ball, no seated humanoid knees, no tucked spider ball. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```

### shrimp_walk_v3.png

保存路径：`assets/sea/mobs/shrimp_walk_v3.png`。身份参考：`assets/sea/shrimp.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW locomotion sheet of this exact character. Subject: one orange-red shrimp infantryman with long antennae, segmented orange tail, teal shoulder armor, ivory cross robe, navy trousers and orange boots, holding ONE brown spear with ONE silver spearpoint toward LEFT. Redraw its lower-body mechanics as a compact side-on biped with knees and boots aligned along the direction of travel, feet landing underneath the pelvis, an athletic narrow profile. Create twelve separately drawn full-body keyframes in a strict even FOUR columns by THREE rows sprite atlas on a 1536x1536 canvas. The top TWO rows (8 cells in reading order) are ONE seamless WALK cycle toward LEFT. The bottom row (4 cells) is ONE grounded BACKSTEP cycle toward RIGHT while still looking and guarding LEFT. Same scale in every cell. Place the center of pelvis or shell at 60% of cell width and a shared ground baseline at 86% of cell height. Keep feet below the center of gravity. Every complete spear/staff/claw, tail and antenna stays inside its own cell with at least 22 pixels of clear transparent margin. Draw a clear change in actual limb articulation in each frame, not body rotations or duplicated stills. Walking frames 0–7: leading-foot heel contact/trailing toe pushes, weight transfer and slightly lowered torso, rear foot lifts and passes the support ankle, passing foot swings forward with a modest bent knee, alternate heel contact, alternate weight transfer, alternate rear foot passes, and alternate swing ready to loop. Use realistic small 25–35 degree side-view strides. FRONT and REAR legs overlap naturally in side view. Keep the torso mostly upright, weapon stable, and head at a nearly constant height. Backstep frames 8–11: the rear foot reaches RIGHT while facing LEFT, weight transfers backward, the front foot closes distance without crossing the other foot, and guard is recovered. Small purposeful steps, one grounded support foot at all times. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```

### shrimp_jump_v3.png

保存路径：`assets/sea/mobs/shrimp_jump_v3.png`。身份参考：`assets/sea/shrimp.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW jump sheet of this exact character. Subject: one orange-red shrimp infantryman with long antennae, segmented orange tail, teal shoulder armor, ivory cross robe, navy trousers and orange boots, holding ONE brown spear with ONE silver spearpoint toward LEFT. Redraw its lower-body mechanics as a compact side-on biped with knees and boots aligned along the direction of travel, feet landing underneath the pelvis, an athletic narrow profile. Create EIGHT distinct full-body animation keyframes in a strict even FOUR columns by TWO rows sprite atlas on a 1536x1024 landscape canvas. Each cell has identical scale and at least 22 pixels of CLEAR transparent padding on all sides. Character faces LEFT in every frame. This is a restrained horizontal platform hop, with a continuous flow through push-off, rising, falling and landing. Keep the character's pelvis/shell centered horizontally at 60% of each cell width and use the same torso-height reference across all cells, because the engine supplies the real trajectory. Fully contain the single spear, staff, pincers, tails, feet and antennae in every cell. Keyframe order is ESSENTIAL: 0 shallow anticipation with both feet naturally under hips and torso leaning slightly forward; 1 toe push-off, support leg extends down/back and leading leg reaches slightly forward; 2 early rise with one leg trailing diagonally downward, one knee slightly bent forward; 3 late rise with both thighs still pointing downward and the leading ankle a little forward; 4 at the apex with narrow staggered legs beneath pelvis, one foot slightly forward and the other slightly back; 5 descent with leading foot extending downward ready for ground contact and rear foot following; 6 initial landing on leading foot with a shallow flex of that knee and torso dipping forward slightly, rear leg still behind; 7 settle into grounded guard, both feet under hips. The knees ALWAYS bend in the forward/back sagittal plane. Use narrow natural silhouettes. The character never does a seated pose, frog pose, spread-knee squat, crossed-leg pose, full leg tuck, or bowlegged stance. No foot should touch the butt. The spear or staff stays controlled in the hands and cloth/tail follows the movement slightly. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```

### caster_walk_v3.png

保存路径：`assets/sea/mobs/caster_walk_v3.png`。身份参考：`assets/sea/caster.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW locomotion sheet of this exact character. Subject: one teal fish wizard with amber eyes, ivory fin crest and cheek fins, a gold sash, dark blue Chinese robe, two bare webbed teal feet, and ONE crooked brown staff with a small aqua orb in the rear hand on the viewer's right. Redraw the lower-body mechanics as a narrow side-on biped, knees and feet bending forward/back along the direction of travel beneath the robe. The robe hangs down over the knees and sways with alternating steps, allowing both ankles to be visible. Create twelve separately drawn full-body keyframes in a strict even FOUR columns by THREE rows sprite atlas on a 1536x1536 canvas. The top TWO rows (8 cells in reading order) are ONE seamless WALK cycle toward LEFT. The bottom row (4 cells) is ONE grounded BACKSTEP cycle toward RIGHT while still looking and guarding LEFT. Same scale in every cell. Place the center of pelvis or shell at 60% of cell width and a shared ground baseline at 86% of cell height. Keep feet below the center of gravity. Every complete spear/staff/claw, tail and antenna stays inside its own cell with at least 22 pixels of clear transparent margin. Draw a clear change in actual limb articulation in each frame, not body rotations or duplicated stills. Walking frames 0–7: leading-foot heel contact/trailing toe pushes, weight transfer and slightly lowered torso, rear foot lifts and passes the support ankle, passing foot swings forward with a modest bent knee, alternate heel contact, alternate weight transfer, alternate rear foot passes, and alternate swing ready to loop. Use realistic small 25–35 degree side-view strides. FRONT and REAR legs overlap naturally in side view. Keep the torso mostly upright, weapon stable, and head at a nearly constant height. Backstep frames 8–11: the rear foot reaches RIGHT while facing LEFT, weight transfers backward, the front foot closes distance without crossing the other foot, and guard is recovered. Small purposeful steps, one grounded support foot at all times. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```

### caster_jump_v3.png

保存路径：`assets/sea/mobs/caster_jump_v3.png`。身份参考：`assets/sea/caster.png`。

```text
Use case: illustration-story. Production animation art for Lanternbound, a hand-painted Chinese chibi 2D platform action game. Input image is a character-identity and ink/paint reference. Make a NEW jump sheet of this exact character. Subject: one teal fish wizard with amber eyes, ivory fin crest and cheek fins, a gold sash, dark blue Chinese robe, two bare webbed teal feet, and ONE crooked brown staff with a small aqua orb in the rear hand on the viewer's right. Redraw the lower-body mechanics as a narrow side-on biped, knees and feet bending forward/back along the direction of travel beneath the robe. The robe hangs down over the knees and sways with alternating steps, allowing both ankles to be visible. Create EIGHT distinct full-body animation keyframes in a strict even FOUR columns by TWO rows sprite atlas on a 1536x1024 landscape canvas. Each cell has identical scale and at least 22 pixels of CLEAR transparent padding on all sides. Character faces LEFT in every frame. This is a restrained horizontal platform hop, with a continuous flow through push-off, rising, falling and landing. Keep the character's pelvis/shell centered horizontally at 60% of each cell width and use the same torso-height reference across all cells, because the engine supplies the real trajectory. Fully contain the single spear, staff, pincers, tails, feet and antennae in every cell. Keyframe order is ESSENTIAL: 0 shallow anticipation with both feet naturally under hips and torso leaning slightly forward; 1 toe push-off, support leg extends down/back and leading leg reaches slightly forward; 2 early rise with one leg trailing diagonally downward, one knee slightly bent forward; 3 late rise with both thighs still pointing downward and the leading ankle a little forward; 4 at the apex with narrow staggered legs beneath pelvis, one foot slightly forward and the other slightly back; 5 descent with leading foot extending downward ready for ground contact and rear foot following; 6 initial landing on leading foot with a shallow flex of that knee and torso dipping forward slightly, rear leg still behind; 7 settle into grounded guard, both feet under hips. The knees ALWAYS bend in the forward/back sagittal plane. Use narrow natural silhouettes. The character never does a seated pose, frog pose, spread-knee squat, crossed-leg pose, full leg tuck, or bowlegged stance. No foot should touch the butt. The spear or staff stays controlled in the hands and cloth/tail follows the movement slightly. Preserve the exact face, species, costume, palette and readable ink contours of the reference. Polished hand-drawn frame animation with clean silhouettes. GENUINE TRANSPARENT ALPHA BACKGROUND with empty inter-cell gutters, no ground or shadow, no glow outside the character, no typography, frame numbers, captions, arrows, separators or scenery. Draw each frame independently and preserve consistent anatomy and character proportions.
```
