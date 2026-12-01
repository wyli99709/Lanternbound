# 玄砚接入与验收说明

日期：2026-11-30（首版）/ 2026-12-01（v3 普攻重制）。工程根目录：`C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1`。本说明对应玄砚接入与三段普攻重制，后续维护请延续本文的文件与参数约定。

## 范围

男性刀客玄砚，ID `xuanyan`。新建存档可选阿烁/玄砚，三个槽位独立成长。已有霜枝档仍加载霜枝。地图、机制、敌人、Boss、任务、结算及阿烁玩法沿用现有内容。绛禾（jianghe）已从工程彻底移除；若需旧版，从标签 `backup/pre-xuanyan-20261130` 恢复。

v1 首版包含待机、起跑/停跑桥接、12 帧跑动循环、一段跳/二段跳、空中挥刀、地面/空中受击、攻击后的低位/高位收刀衔接（idle/run 变体）。刀已画入所有正式帧，接入时不叠加第二把武器，也没有拔收剑状态。专属武器、防具、灵技、灯印及觉醒后续开发；当前 `supports_equipment/supports_awakening/supports_lamp_mark=false`、技能列表为空，人物/装备/技能/灯市界面显示"后续开放"占位，玄砚存档中不会出现阿烁的装备或技能数据。

### v3 三段普攻重制（2026-12-01）

v2 原三段（跨步横斩/沉腰上撩/踏步下劈）试玩反馈"没有挥刀爽感"，v3 重制为：**一段双手过顶劈、二段单手水平半圆、三段垫步回身整圆斩**（各 12 帧，收势统一回低位前守备）。素材出自 `../角色素材候选/玄砚_普攻重制_v3_20261130`（骨架布局 `制作工具/普攻姿态布局.json` → Codex image_gen 上色 → `制作工具/slice_v3.py` 切帧归一化）。归一化流水线：红色溢边邻域修复、全局统一比例 ×1.2227（鲁棒身高校准到 313 源像素）、逐格脚底锚定（图集三行地板不一致）、躯干链式稳定锚点；帧尺寸 768×640、原点 [384,576] 不变。空中挥刀仍用 v2 的 `attack_air` 8 帧；待机/跑动/跳跃/受击/收刀等其余 80 帧不变。

## 文件与接口

以下 `res://` 路径相对工程根目录。

| 文件 | 职责和接口 |
| --- | --- |
| `data/character_registry.json` | 角色注册、名称、能力开关、操作文字、选择顺序；`selectable` 只约束新建。玄砚 `selection_order=1`。 |
| `scripts/content_db.gd` | `DB.xuanyan_animation/xuanyan_combat` 数据加载；沿用 `create_player(character_id) -> CharacterBody2D` 与 `selectable_character_ids()`。 |
| `scripts/xuanyan_player.gd` | 继承 `player.gd`，覆盖视觉、输入、三段/空中刀击、收刀衔接、起停桥接、受击与动画采样，复用现有移动/碰撞/环境/死亡。 |
| `scripts/xuanyan_motion.gd` | `duration(clip)`、`sample(clip, seconds, loop)`、`entry_phase(clip, index)`、`display(hero, clip, index)` 设置完整帧、脚底锚点和比例。 |
| `data/xuanyan_animation.json` | 16 组动作、帧顺序/时长、锚点/比例、跑步周期距离（187.2）和头像区域。v2 帧沿用 v2 清单时长；v3 三段时长取自 v3 姿态布局 `frame_ms`。 |
| `data/xuanyan_combat.json` | 三连与空中普攻的倍率、有效帧、判定框、输入缓存与受击时长。v3 调试值。 |
| `assets/characters/xuanyan/*.png` | 116 张采用的透明帧（v2 80 帧 + v3 三段 36 帧），保留原始像素，逐张 SHA256 与素材清单一致。 |
| `assets/asset_manifest.json` | `actors.xuanyan` 的纹理路径、尺寸、SHA256（anchor [384,576]、world_scale 0.5），并提供 `idle/run_1/jump/hurt` 别名供存档卡与选角卡使用。注意：v2 包内有共享复用帧（如旧 attack_1_01 与 idle_01 同内容），更新哈希必须按条目 scoped 替换。 |
| `scripts/character_select_view.gd` | 数据驱动，无需改动；自动列出阿烁/玄砚。 |
| `scripts/game_session.gd` | 沿用 `create_slot/open_slot/leave_slot/commit`；新建只允许可选角色，旧档验证仍接受全部有效已注册角色。 |
| `scripts/basic_character_view.gd` | 玄砚的人物/能力/营地/灯市占位页面（能力开关全关时自动启用）。 |
| `scripts/portrait.gd` | 玄砚头像从 `xuanyan_animation.portrait_region_px` 圆形取样。 |
| `scripts/field_hud.gd` | 玄砚普攻键显示"刀"，不显示阿烁技能栏；V/B 键进入占位面板。 |
| `data/opening.json` | 玄砚序章分支 `xuanyan_title/xuanyan_body`（负刀寻灯）。 |

## 文件与接口

以下 `res://` 路径相对工程根目录。

| 文件 | 职责和接口 |
| --- | --- |
| `data/character_registry.json` | 角色注册、名称、能力开关、操作文字、选择顺序；`selectable` 只约束新建。玄砚 `selection_order=1`。 |
| `scripts/content_db.gd` | `DB.xuanyan_animation/xuanyan_combat` 数据加载；沿用 `create_player(character_id) -> CharacterBody2D` 与 `selectable_character_ids()`。 |
| `scripts/xuanyan_player.gd` | 继承 `player.gd`，覆盖视觉、输入、三段/空中刀击、收刀衔接、起停桥接、受击与动画采样，复用现有移动/碰撞/环境/死亡。 |
| `scripts/xuanyan_motion.gd` | `duration(clip)`、`sample(clip, seconds, loop)`、`entry_phase(clip, index)`、`display(hero, clip, index)` 设置完整帧、脚底锚点和比例。 |
| `data/xuanyan_animation.json` | 16 组动作、帧顺序/时长、锚点/比例、跑步周期距离（187.2）和头像区域。由 v2 包 `素材清单.json` 生成，逐帧时长取自清单 ms 值。 |
| `data/xuanyan_combat.json` | 三连与空中普攻的倍率、有效帧、判定框、输入缓存与受击时长。首版调试值。 |
| `assets/characters/xuanyan/*.png` | 116 张采用的透明帧，保留原始像素，逐张 SHA256 与素材清单一致。 |
| `assets/asset_manifest.json` | `actors.xuanyan` 的纹理路径、尺寸、SHA256（anchor [384,576]、world_scale 0.5），并提供 `idle/run_1/jump/hurt` 别名供存档卡与选角卡使用。 |
| `scripts/character_select_view.gd` | 数据驱动，无需改动；自动列出阿烁/玄砚。 |
| `scripts/game_session.gd` | 沿用 `create_slot/open_slot/leave_slot/commit`；新建只允许可选角色，旧档验证仍接受全部有效已注册角色。 |
| `scripts/basic_character_view.gd` | 玄砚的人物/能力/营地/灯市占位页面（能力开关全关时自动启用）。 |
| `scripts/portrait.gd` | 玄砚头像从 `xuanyan_animation.portrait_region_px` 圆形取样。 |
| `scripts/field_hud.gd` | 玄砚普攻键显示"刀"，不显示阿烁技能栏；V/B 键进入占位面板。 |
| `data/opening.json` | 玄砚序章分支 `xuanyan_title/xuanyan_body`（负刀寻灯）。 |

## 控制器与动画约定

`setup_character_visuals()` 不挂载阿烁换装、长棍或战斗动作层；隐藏的 `Node2D run_rig` 仅满足公共受击/闪烁引用。

刀击在 `update_locomotion()` 内、`move_and_slide()` 之后结算，使用本帧移动后的位置，避免起跳/落地取消后残留旧位置伤害。每段创建独立 `Hit`，只在配置的有效帧查询敌方受击层 `16`；`blade_reaches()` 检查地形层 `1` 遮挡；公共 `deal_hit(..., false, false, hit)` 处理伤害，不触发阿烁灯印。

跳跃采样按 v2 清单 `jump_sampling` 的物理相位模式：起跳蓄力帧 0/1（各 40ms）快速经过，之后按垂直速度选 帧2(<-310)/帧3(<-80)/帧4(±80 顶点)/帧5(下落)；帧 6/7 仅在实际接地后的落地缓冲播放。二段跳用 `jump_second`，空中挥刀结束后统一切 `jump_first` 第 6 帧（下落姿态）。动画选择不重置二段跳次数。

起跑/停跑桥接为输入驱动：从静止按住方向进入 `start_run`，播完从 run 第 3 帧（索引 2）继续；松开输入待滑动停稳进入 `stop_run`，播完回待机。攻击后按清单 `phase_links` 衔接：第一/三刀 → `recover_low_idle/run`，第二刀 → `recover_high_idle/run`；`recover_*_run` 末帧与 run 第 1 帧相同，之后从 run 第 2 帧继续。

全局物理保持原值：跑速 260、初跳 -720、二段跳 -650、重力 1800、最大落速 1100、土狼时间 .08 秒、跳跃缓存 .1 秒。

### 初始战斗参数（v3 调试值，先实玩再调）

初始生命 100、攻击 12；等级上限与成长曲线（每级 +15 生命、+2 攻击）与阿烁共用，无初始装备加成。v3 三段发力帧压缩至 20–25ms 制造快挥节奏，有效帧取发力段；二段收势上挑、三段转体终结倍率最高。

| 攻击 | 时长 | 有效索引 | 倍率/初始伤害 | 判定框 / 脚底偏移 | 击退 |
| --- | --- | --- | --- | --- | --- |
| 一段 双手过顶劈 | .435 秒 | 5–7 | 1.00 / 12 | 130×175 / (62,-98) | 30 |
| 二段 单手水平半圆 | .455 秒 | 3–6 | 1.15 / 14 | 165×115 / (68,-86) | 26 |
| 三段 垫步整圆斩 | .455 秒 | 6–9 | 1.45 / 17 | 195×165 / (45,-95) | 60 |
| 空中（v2 帧沿用） | .32 秒 | 3–5 | 1.10 / 13 | 130×160 / (55,-100) | 30 |

索引从 0 开始，横向偏移随朝向镜像。提前输入缓存 .14 秒；按住 J 不自动排入下一段。实际扣血遵循原有敌人防御/易伤规则。后续先修改玄砚数据并实玩，不要修改阿烁全局物理、地图或 Boss 参数来掩盖角色问题。

## 存档约束

沿用 schema 2、`slot_01/slot_02/slot_03`，`profile.character_id` 固定绑定，不在已有槽切换角色。等级、经验、灵砂、解锁、任务、灯盏、结算各自独立，沿用 `.tmp` 原子写入、`.bak` 恢复和失败保护。正式用户目录仍为 `%APPDATA%\Godot\app_userdata\归灯记\`，未修改项目名称或用户数据路径。原阿烁档保留原等级、经验、装备与三章进度；霜枝仍加载 `ranged_player.gd`。

绛禾角色注册与素材已删除；若存在历史绛禾存档将无法通过校验（当前用户目录中没有绛禾存档）。

## 验收

脚本、沙盒用户目录、日志和截图位于工程外：`C:\Users\liwen\Desktop\Lanternbound\.backups\xuanyan-qa-20261130\qa\`（`Run-Case.ps1 -Case xuanyan/restart/visible`）。测试全程使用沙盒 APPDATA，不读写真实存档；真实 `slot_01.json/slot_02.json` 在测试前后做 SHA256 比对保持不变。

- v1 首版（2026-11-30）：无头 129 项、重启持久化 8 项、可视 147 项全部通过（三关、Boss、全界面、逐字段读回）。
- v3 普攻重制回归（2026-12-01）：无头 40 项、重启 4 项、可视 42 项全部通过。覆盖角色选择、玄砚建档、跑动起停桥接、三连伤害 12/14/17 与 attack_1/2/3 切片、低位/高位/run 收刀衔接、空中挥刀一次性、受击分支、Boss 终结与任务结算、阿烁槽对照、跨进程持久化、真实档 SHA256 保护、36 帧 SHA256 逐一核对。

数量与证据见 [ACCEPTANCE_RESULT.json](ACCEPTANCE_RESULT.json)。旧 v1 全量验收档案随 `.backups` 清理移除，本轮为重建后的精简回归。
