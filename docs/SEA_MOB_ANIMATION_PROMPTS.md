# 沉灯海渊小怪动作图集

使用内置 ImageGen 生成透明 PNG。六张图集位于 `assets/sea/mobs/`，脚点、武器发射点和裁框在 `data/sea_mob_frames.json`。每个行走图集含六张步态关键帧、预备起跳和腾空两帧。每个攻击图集含八张蓄力、命中和收招帧。

## 通用提示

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
