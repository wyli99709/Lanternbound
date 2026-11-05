# 沉灯螭龙待机序列帧 v1

使用内置 image_gen 工具，以现有 `assets/sea/dragon.png` 的左上待机造型为参考生成。
成品：`assets/sea/dragon/idle_v1.png`，透明 PNG，4 列 × 2 行，共 8 帧，2.4 秒循环。
`scripts/dragon_idle.gd` 保存切片、播放速度和落脚锚点；`sea_enemy.gd` 在 Boss 静止待机时播放。
帧内胸腹、头颈、须发和尾鳍有独立的绘制变化，脚底对齐；不再叠加整图正弦浮动。

## 预览

在工程目录运行（引擎路径按本机情况调整）：

```powershell
.\Preview-DragonIdle.ps1
```

左侧为原版，右侧为新版，底部为八张序列帧。空格暂停，左右方向键逐帧查看，F 翻转，R 重播。
直接运行引擎时，使用 `--script res://tools/preview_dragon_idle.gd -- --sea-preview --capture`
可将八张预览存入忽略目录 `validation/dragon_idle/`。
静止待机可以随时被蓄力打断，现有战斗中的待机间隔不会为了播放完整循环而延长。
呼吸相位在不同待机间隔之间接续，避免每次都重播前两帧。

## 本地验证

- Godot 导入与脚本检查。
- 第二关局部检查：31 项通过。
- 现有 Boss 输入战斗通过：执行了全部五种招式，潮珠反弹 3 次。
- 引擎渲染了八帧新旧对照图，并在 `validation/dragon_idle/idle_comparison.gif` 导出循环预览。
- 美术动作幅度、循环节奏与原有攻击姿态的风格衔接仍以实际观看反馈为准。

## 生成提示词

```text
Use case: identity-preserve.
Asset type: production 2D game sprite sheet, eight sequential frames of ONE idle animation.
Input image 1 is the existing dragon character reference sheet. Use ONLY the TOP-LEFT closed-mouth, four-feet-planted standing pose as the identity and base pose. Other quadrants only clarify the same character design; do NOT use their attacking or crouching poses.
Create a clean transparent PNG sprite sheet in a precise 4 columns x 2 rows grid, preferably 2048 x 1024 pixels. Each equal square cell contains one complete left-facing dragon, chronological reading order left to right then next row. NO text, NO frame numbers, NO grid lines, NO floor, NO shadows, NO checkerboard painted into image.
Preserve exactly the original compact stocky Chinese sea dragon silhouette and hand-painted game illustration style: turquoise teal scales, cream belly, long ivory antler-like horns, golden alert eye, navy blue mane, purple fins and upward-curled tail, two long slender cream whiskers, golden glowing lantern pendant centered on the chest, four sturdy legs with ivory claws. Preserve the original face, body proportions, scale pattern, anatomy, colors, linework and lighting. Closed mouth. No new ornament, no wings, no water orb, no attacks.
Animation: restrained grounded guardian breathing, total cycle 2.4 seconds, eight unique consecutive poses sampled evenly around a seamless loop. Feet remain planted at EXACTLY the same cell coordinates, ground baseline 88 percent cell height; same character center, same scale and camera in every frame, entire horns and tail within each cell with comfortable transparent margins. Roughly 80 percent cell width.
Frame 1 neutral; 2 early inhale; 3 chest and shoulder rise slightly; 4 maximum inhale (only a small rise of head, chest gently expanded); 5 begins exhale; 6 chest and head settle; 7 relaxed low point; 8 gently returns toward frame 1. Mane, whiskers and tail fin follow with a slight natural delayed sway, not a full-body translation. Tail curls remain structurally consistent. Lantern stays attached and varies brightness subtly. Modest but readable motion at game size. No blinking this first cycle. Keep all paw contacts and horn shapes consistent across cells; preserve all four limbs and two horns, never add or remove body parts. The final frame must flow smoothly back into the first. These are hand-drawn animation frames with local anatomical changes, not identical pictures shifted or stretched. Transparent alpha background.
```

## 透明边缘修整提示词

```text
Use case: precise-object-edit / background-extraction.
Edit target: this eight-frame 4x2 dragon idle sprite sheet.
Change ONLY the transparency and exterior edges: remove ALL stray red, yellow, blue and gray halo pixels, fog, smudges, glow spills and semitransparent debris OUTSIDE the actual inked character silhouettes in ALL eight frames. Make the outside perfectly transparent, clean antialiased silhouette edges. Remove the soft gray cloud behind each dragon. The only glow allowed is the small gold light INSIDE the chest pendant. No external aura or shadows.
Preserve the dragons themselves, original linework, body colors, breathing poses, four paws, head, horns, whiskers, mane, purple curled tail, cell locations and scale. Do not redesign, don't rearrange the grid, don't move characters. Preserve all thin whiskers and tail tips. Background is genuine alpha transparency, not black or white or a checkerboard pattern. Exactly the existing 4 columns x 2 rows, no text or grid lines.
```
