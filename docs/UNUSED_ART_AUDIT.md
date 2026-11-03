# 未使用美术素材盘点（2026-10-31）

本次仅列举，没有删除图片、导入文件、原始图集或测试截图。范围为当前工程 assets/、art/；另统计 validation/ 内的图片，不涉及工程外 generated_images。人工检查动态拼接路径、分支替代和旧脚本入口；无字符串命中本身不构成可删除依据。

工程素材图片共 98 张；A/B类历史素材候选 27 张，原始图集另 8 张；测试/试生成/预览图片 232 张。大小只计算原始图片，不包含 .import 与 .godot 缓存。

## A1_旧灯市装备（6 张，4.33 MiB）

六件装备全部改用 shop_equipment_v2，旧版无运行引用

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `art/shop_equipment_v1/01_bamboo_staff_common.png` | 556.4 | 无 |
| `art/shop_equipment_v1/02_mist_staff_fine.png` | 894.1 | 无 |
| `art/shop_equipment_v1/03_returning_light_staff_spirit.png` | 766.5 | 无 |
| `art/shop_equipment_v1/04_bamboo_charm_common.png` | 566.6 | 无 |
| `art/shop_equipment_v1/05_mist_peace_knot_fine.png` | 904.0 | 无 |
| `art/shop_equipment_v1/06_everbright_heart_charm_spirit.png` | 748.7 | 无 |

## A2_旧跑步帧（7 张，0.72 MiB）

当前跑步为 run_1 至 run_6，以下旧帧无运行入口

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `assets/characters/hero/run_a.png` | 124.7 | 无 |
| `assets/characters/hero/run_air.png` | 99.9 | 无 |
| `assets/characters/hero/run_b.png` | 121.5 | 无 |
| `assets/characters/hero/run_c.png` | 98.1 | 无 |
| `assets/characters/hero/run_d.png` | 99.0 | 无 |
| `assets/characters/hero/run_left.png` | 99.4 | 无 |
| `assets/characters/hero/run_right.png` | 99.5 | 无 |

## A3_旧界面与预览（9 张，0.59 MiB）

旧图鉴/出口光柱界面已由 ending_v2 与当前程序界面替代；预览图无运行用途

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `art/ui/codex/codex_scroll.png` | 34.2 | 无 |
| `art/ui/codex/codex_scroll_preview.png` | 27.8 | 无 |
| `art/ui/codex/exit_pillar.png` | 52.3 | 无 |
| `art/ui/codex/exit_pillar_preview.png` | 28.9 | 无 |
| `art/ui/items/bamboo_charm_preview.png` | 72.0 | 无 |
| `art/ui/lamps/codex_preview.png` | 135.9 | 无 |
| `art/ui/lamps/lamp_01_bamboo.png` | 102.9 | 无 |
| `art/ui/lamps/lamp_02_mist.png` | 67.5 | 无 |
| `art/ui/lamps/lamp_03_cloud.png` | 86.6 | 无 |

## B1_旧雾桥灯（1 张，0.54 MiB）

lantern_art.gd 常量仍有旧名称，但 index==1 已改走新海渊灯路径；删除时宜清理过期常量

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `art/ending_v2/lamp_02_mist.png` | 552.8 | 无 |

## B2_旧雾桥选关图（1 张，0.24 MiB）

map_canvas.gd 保留旧路径配置，但 index==1 海渊绘制分支提前返回，实际不再读取

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `art/ui/map/island_02_mist.png` | 245.9 | scripts/map_canvas.gd |

## B3_旧回血图标（1 张，0.08 MiB）

素材清单仍登记 health_orb，当前脚本/场景没有生成或显示入口；删除时应移除清单记录

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `assets/ui/health_orb.png` | 82.3 | 无；asset_manifest 仍登记 |

## B4_旧护符掉落图（1 张，0.04 MiB）

仅闲置 charm_pickup.gd 引用；当前关卡与场景不实例化该脚本，建议同步处理遗留引用

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `art/ui/items/bamboo_charm.png` | 45.9 | scripts/charm_pickup.gd |

## B5_Boss闲置步行帧（1 张，0.21 MiB）

asset_manifest 仍登记 boss.walk，但当前 Boss 通过冲撞移动，未找到该步行帧播放入口；需同步核对清单记录

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `assets/characters/boss/walk.png` | 215.0 | 无；asset_manifest 仍登记 |

## C_原始图集（8 张，11.28 MiB）

仅作裁切来源记录；当前运行加载拆分素材，导出已排除 source_atlases，建议归档后再决定是否删除

| 文件 | 大小 KiB | 字面引用（不代表实际执行） |
|---|---:|---|
| `assets/source_atlases/background.png` | 2187.7 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/boss.png` | 2399.3 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/hero.png` | 1345.9 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/icons.png` | 1282.8 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/melee.png` | 1218.3 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/moth.png` | 971.6 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/shrine.png` | 1053.2 | 无；asset_manifest 仍登记 |
| `assets/source_atlases/terrain.png` | 1088.0 | 无；asset_manifest 仍登记 |

## 测试图片（单独统计）

validation/ 内 232 张图片，合计 221.15 MiB。属于验证截图、动作预览与试生成图，不是关卡运行素材；包含最近验收证据，未放入A/B删除候选。

| 目录 | 张数 | MiB |
|---|---:|---:|
| `validation/` | 40 | 55.84 |
| `validation/animation_preview/` | 22 | 2.33 |
| `validation/background_v2/` | 4 | 7.79 |
| `validation/background_v2/motion/` | 42 | 33.10 |
| `validation/feedback_v1/` | 35 | 25.85 |
| `validation/hero_running_frames/` | 14 | 16.24 |
| `validation/icon_preview/` | 9 | 3.22 |
| `validation/journal/` | 14 | 23.81 |
| `validation/run6_preview/` | 3 | 1.34 |
| `validation/run_brightness/` | 3 | 0.82 |
| `validation/sea/` | 14 | 18.01 |
| `validation/vfx/` | 16 | 24.04 |
| `validation/weapons/` | 16 | 8.77 |

## 明确保留的易误删素材

- assets/environment/bamboo_background.png：仍用于主菜单背景。
- assets/ui/lantern_wheel.png、lamp_mark.png：仍用于快捷栏或技能面板；战斗效果替换不等于图标废弃。
- art/ui/map/island_03_cloud.png、art/ending_v2/lamp_03_cloud.png：第三关尚未制作，但选关和图鉴已展示。
- 当前 assets/sea/、assets/vfx/、art/ending_v2/（除列出的旧雾桥灯）、art/shop_equipment_v2/、art/travel_journal/：保留。

若后续执行删除，B类需同步清理失效引用/记录；先按审核清单复核，再检查导入、选关、灯市、图鉴与两关运行。C类和validation图片单列，不混入历史资源候选。
