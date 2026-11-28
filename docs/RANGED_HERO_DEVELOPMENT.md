# C 方案女性远程角色开发与 Codex 交接方案

修订日期为 2026-11-27。本版采用 C「霜枝」的原有 24 帧与新增受击、空中射箭 30 帧，共 54 帧，并取代此前使用临时复用动作的草案。

## 1. 已确认目标与首版范围

玩家选择 C 方案的白衣银发女性弓手，正式名称统一为“霜枝”，内部角色 ID 固定为 `shuangzhi`。配置、UI、素材和交接任务统一使用该名称。

交付首版可操作角色、开局选档和独立成长保存。霜枝可以在青竹山径、沉灯海渊、云顶归灯分别正常移动、起跳、二段跳、射箭造成伤害、受到伤害、死亡和重试。三关共用现有地形、敌人、Boss、解锁链、主线任务和结算。

用户已明确将验收目标定为三关逐关交互正常。连续打通三关、通关时长、最终伤害平衡进入后续试玩阶段。首版完成已有基础动作和普攻，技能、觉醒、可更换装备后续接入。

以下是本方案补充的首版默认值，均应集中在配置中方便调整。

- 三个存档槽，每槽建档时选择阿烁或霜枝，支持同角色多档。
- J 可点按或按住连射，朝角色面向水平射箭，空中可以射箭。
- 地面射击时短暂停步，起跳可取消正在进行的射击。空中射击继续使用原有重力与空中移动。
- 单次射击周期暂定 0.60 秒，放箭发生在 0.40 秒，伤害为基础攻击的 1.6 倍，箭速 840，最大射程 640，单位沿用工程的世界像素与秒。
- 使用同一张成长表。霜枝 1 级基础 HP 为 100、攻击为 12，每级 HP +15、攻击 +2，上限 10 级，初始经验和灵砂为 0。
- 首版固定服装和弓作为人物外观。霜枝的装备与已学技能集合从空集合起步。

## 2. 工程、基线与存档副本

### 2.1 本地根目录

| 用途 | 已存在的绝对路径 |
| --- | --- |
| 本次开发工程 | `C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1` |
| Godot 入口 | `C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1\project.godot` |
| 主场景 | `C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1\scenes\main.tscn` |
| 已选素材目录 | `C:\Users\liwen\Desktop\Lanternbound\角色素材候选\弓手_20261127` |
| 源码回退提交 | `bbdec9437153e79c6ec16b2baffcfd6cd32ab0cc` |
| 回退标签 | `backup/pre-ranged-hero-20261127` |
| 当前开发分支 | `codex/ranged-hero-prototype` |
| 本机已安装引擎 | `D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe` |

后文 `res://` 资源路径均相对于上表的 `guidengji_game_v1`。同级的 `guidengji_game` 是较早工程，实际开发使用 `guidengji_game_v1`。

2026-11-27 写方案时，HEAD 为上述基线提交，代码尚处于新角色接入前状态。本方案文件是工作区中的开发文档。执行实现前先查看实际 `git status`，保留此后玩家新增的修改。

### 2.2 既有阿烁实验档

正式旧档的 Godot 路径为 `user://journey.json`。本机对应 `C:\Users\liwen\AppData\Roaming\Godot\app_userdata\归灯记\journey.json`，同目录有 `journey.json.bak` 和 `presentation.json`。

已保存副本的绝对目录为 `C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1\validation\pre_ranged_20261127`，包含上述三个文件。该目录被 Git 忽略，交接到其他机器时须另行传递需要的测试副本。

当前副本为 10 级阿烁，经验 31100、灵砂 5746、三关通关记录齐全，拥有已学习技能、武器护符防具、强化、灯火、成绩和灯市标记。迁移应完整复制 profile，保留其未知扩展字段。

方案核对时，正式 `journey.json` 与副本 SHA256 相同。

```text
6D23227CB018584BE9D16784D81DBE0BF60AE72C862C9E27AAFDEB900462B095
```

该哈希记录核对时刻，实际实现前应重新计算并复制一份最新旧档。迁移以玩家当时正式旧档为来源，测试以副本为来源。完成迁移并选择阿烁槽位后，应能继续使用原先已经通关、养成齐全的阿烁。

## 3. 已选素材与实际规格

### 3.1 使用 C 的透明修订版

最终源图的绝对路径为

```text
C:\Users\liwen\Desktop\Lanternbound\角色素材候选\弓手_20261127\C_霜枝_动作图集_v2.png
```

该文件为 1536 × 1024 的 RGBA PNG，六列四行，共 24 帧。SHA256 为

```text
2EB629FAB41776A207BEA6BA524BBE4665E6173A010A68DA9D8546752EDBC8D1
```

同目录可用文件如下。

| 已存在文件或子目录 | 用途 |
| --- | --- |
| `C_霜枝_动作图集.png` | 初版原图，供追溯 |
| `C_霜枝_动作图集_v2.png` | 本次采用的透明边缘修订版 |
| `C_霜枝_逐帧\` | 从 v2 导出的 24 张独立 PNG |
| `C_霜枝_动作预览.gif` | 四类动作审阅预览，1200 × 400 |
| `C_霜枝_出弓关键帧.png` | 拉弓姿态预览 |
| `裁片与锚点记录.json` | 读取 `C_霜枝` 条目，含源图、网格尺寸和 alpha 范围 |
| `build_previews.ps1` | 现有审阅预览导出方法，可参考切图规则 |
| `生成提示词.json`、`C_透明边缘修订提示词.txt` | 基础素材生成与修订记录 |
| `C_补全动作_20261127\` | 新增受击与空中射箭图集、30 张独立帧、动作清单与预览 |

GIF 带地面基准线、文字和审阅播放节奏，游戏运行使用独立透明 PNG。源素材目录位于 Git 工程外，实现时先将选定 C 原图复制到工程内，再导出运行时帧并随 Git 保存。

### 3.2 基础 24 帧映射

| 图集行，按 0 起算 | 已存在独立帧名 | 运行时输出名 | 帧内容 |
| --- | --- | --- | --- |
| 0 | `待机_01.png` 至 `待机_06.png` | `idle_01.png` 至 `idle_06.png` | 六帧呼吸与细微重心变化 |
| 1 | `跑动_01.png` 至 `跑动_06.png` | `run_01.png` 至 `run_06.png` | 接触、承重、腾空，左右腿轮换 |
| 2 | `跳跃_01.png` 至 `跳跃_06.png` | `jump_01.png` 至 `jump_06.png` | 蓄力、蹬地、上升、最高点、下落、落地缓冲 |
| 3 | `射箭_01.png` 至 `射箭_06.png` | `shoot_01.png` 至 `shoot_06.png` | 搭箭、抬弓、拉弦、靠位、放弦、收势 |

已导出的待机、跑动、射箭帧尺寸为 256 × 256，跳跃帧为 256 × 272。跳跃裁片从原图 y=496 开始取高 272，保留名义第三行上方 16 px 留白。若重新从图集提取，列 x 为 `列序号 × 256`，其他三行 y 分别为 0、256、768。

### 3.3 新增受击与空中射箭 30 帧

补全素材的绝对目录为

```text
C:\Users\liwen\Desktop\Lanternbound\角色素材候选\弓手_20261127\C_补全动作_20261127
```

已生成以下两个独立透明图集，人物身份参照已选 C v2 图集。原有 C 图集与这两个图集合计 54 帧。

| 文件 | 实际尺寸与排布 | 用途 |
| --- | --- | --- |
| `C_霜枝_受击图集.png` | 1536 × 1024，六列三行，18 帧 | 普通受击、重击踉跄、空中受击 |
| `C_霜枝_空中射箭图集.png` | 1536 × 1024，六列两行，12 帧 | 收腿上升与顶点射箭、伸腿下落射箭 |
| `逐帧\` | 从上述图集原像素提取的 30 张 PNG | 开发时的补全动作来源 |
| `动作补全清单.json` | 包含五个 clip ID、每帧来源矩形、alpha 范围和源图哈希 | 技术切图与来源校验 |
| `C_霜枝_受击动作预览.gif` | 三组受击并排的循环审阅预览 | 检查受击与恢复动作 |
| `C_霜枝_空中射箭预览.gif` | 两种空中姿态并排的循环审阅预览 | 检查拉弓、靠位、放弦与收势 |
| `build_supplement_previews.ps1` | 复用父目录预览工具的技术切图与 GIF 编码脚本 | 重新导出审阅文件 |
| `C_霜枝_受击_生成提示词.txt`、`C_霜枝_空中射箭_生成提示词.txt` | 本轮生成提示词 | 素材追溯 |

补全图集的 SHA256 依次为

```text
C_霜枝_受击图集.png
F6732C5C5559E094CE4CED41F6076958858C3C2C94F5EFDA1AE1931EDF1D8C36

C_霜枝_空中射箭图集.png
09955933E5178B5DBA2FD683174B9EC3EA2E9D830D93AB0D12C80A6856A13A5D
```

补全帧采用以下命名，源目录为本节的 `逐帧\`。

| clip ID | 图集行，按 0 起算 | 已存在独立帧与运行时文件名 |
| --- | --- | --- |
| `hurt_light` | 受击图集第 0 行 | `hurt_light_01.png` 至 `hurt_light_06.png` |
| `hurt_heavy` | 受击图集第 1 行 | `hurt_heavy_01.png` 至 `hurt_heavy_06.png` |
| `hurt_air` | 受击图集第 2 行 | `hurt_air_01.png` 至 `hurt_air_06.png` |
| `shoot_air_up` | 空中射箭图集第 0 行 | `shoot_air_up_01.png` 至 `shoot_air_up_06.png` |
| `shoot_air_down` | 空中射箭图集第 1 行 | `shoot_air_down_01.png` 至 `shoot_air_down_06.png` |

受击图集高度不能被三整除，切图边界采用 `floor(row*1024/3)`，各行高度依次为 341、341、342。空中射箭每格为 256 × 512。精确矩形以动作补全清单为准。

这些补全帧目前处于用户查看动画验收阶段。GIF 使用独立的审阅播放速度与布局，运行时动画按第 6、7 节的物理与攻击时序播放。受击和空中射箭接入使用本节的专用帧。

### 3.4 运行时帧整理

新增 `res://tools/import_shuangzhi_frames.py`，输入工程内三个 C 源图，输出统一的 512 × 512 透明帧及动作元数据。这里只进行裁片、固定比例缩放、锚点整理和编码，沿用已经选定的形象。

- 保存基础源图到 `res://art/characters/shuangzhi/source_atlas_v2.png`，两个补全源图分别复制到同目录的 `hurt_atlas.png` 与 `air_shoot_atlas.png`。
- 输出帧到 `res://assets/characters/shuangzhi/`。
- 参照阿烁的 512 × 512 画布、`anchor_px=[256,456]` 和 `world_scale=0.5` 作为目标体型。每个源图采用各自固定的导出比例，使三套素材的头身尺寸一致。阿烁现有 idle alpha 范围约为 `(111,142,393,462)`，可辅助比对画面高度。
- 地面待机、承重和落地帧校准鞋底，检查贴合碰撞脚底。腾空帧按照髋部与躯干关系定位，保留屈腿的合理高度。
- 原图已经画出跳跃高度差。整理时消除图集排版造成的整个人平移，运行时由物理角色提供实际升降，避免叠加两套跳跃轨迹。
- 全套统一到同一目标人物尺寸，逐帧调整锚点解决偏移。左右朝向翻转 `visual`，身体与受击碰撞保持稳定。
- 分别测量地面、上升空中和下落空中三组放弦帧的弓把前方出箭点，按 clip 写入动作元数据。射箭时按 `visual.to_global(像素点 - anchor_px)` 转为世界坐标，朝向翻转自然包含在该变换中。
- 元数据保存每帧来源矩形、整理偏移、统一缩放、出箭点、肖像取样区域。三个源图分辨率和角色排版不同，应分别以头部与躯干尺寸对齐到同一运行时比例。构建应可重复运行，并校验全部 54 帧均有非空 alpha。
- PNG 导入设置随资产提交，使用邻近帧复核发辫、手指和弓弦细节的一致性。

## 4. 已存在代码入口与耦合

以下函数和调用在本次方案核对时实际存在。行号会随实现改变，优先按函数名定位。

| 现有文件 | 相关入口与当前行为 |
| --- | --- |
| `res://scripts/content_db.gd` | Autoload 名为 `DB`，加载 combat、progression、equipment、level_registry、asset_manifest，`pose(group,frame)` 要求 `art.actors[group].frames[frame].path` |
| `res://scripts/game_session.gd` | Autoload 名为 `Session`，`_ready()` 选择测试路径后直接 `load_game()`，正式路径为单个 journey.json |
| `res://scripts/game_session.gd` | `initial_profile()` 默认阿烁的 dash、装备和强化槽，`reward()` 二级自动加入 lamp_mark |
| `res://scripts/game_session.gd` | `valid_save(value)` 目前只接受 schema_version=1，并要求 weapon、charm |
| `res://scripts/game_session.gd` | `load_game()` 会补阿烁 travel_clothes，失败后创建初始 profile，成功读档也清空 checkpoint |
| `res://scripts/game_session.gd` | `commit()` 使用 .tmp 校验、.bak 备份、rename 提交，`rollback()` 从 committed 还原 profile 与 checkpoint |
| `res://scripts/actor.gd` | `build_actor(size,center,body_layer,hurt_layer)` 创建 visual、sprite、HurtBox，图片与比例从 DB.art.actors[group] 读取 |
| `res://scripts/player.gd` | 当前阿烁控制器，`_ready()` 写死 hero 并安装防具、持棍、跑动和特效，`_physics_process()` 包含通用移动与阿烁输入 |
| `res://scripts/run_rig.gd` | 六帧跑动按实际位移推进，默认每帧 19 px，现有阿烁脚步事件在下标 1 和 4 |
| `res://scripts/level.gd` | 第一关 `_ready()` 中 `player = Player.new()`，并设置 floor_snap_length=5 |
| `res://scripts/sea_level.gd` | 继承 level.gd，第二关 `_ready()` 自行 `Player.new()`，有 `environment_current(hero)` |
| `res://scripts/cloud_level.gd` | 继承 level.gd，第三关 `_ready()` 自行 `Player.new()`，设置 PLATFORM_ON_LEAVE_DO_NOTHING |
| `res://scripts/main.gd` | `_ready()` 直接进序章或地图，`confirm_new()/new_game()` 是覆盖单档的旧流程 |
| `res://scripts/main.gd` | `start_run(id)`、`load_level()`、`retry()`、`discard_level()` 管理关卡和重试，retry 重新 load_level |
| `res://scripts/main.gd` | `show_menu()/build_hud()/_process()/render_dialogue()/backdrop()` 含阿烁名字或图片引用 |
| `res://scripts/field_hud.gd` | 固定列出 Glyph.TECHNIQUES 与 AWAKENING，普攻图标和说明也按阿烁绘制 |
| `res://scripts/portrait.gd`、`equipped_hero_portrait.gd` | 肖像固定读取 hero，完整人物肖像还会添加阿烁防具和持棍 |
| `res://scripts/travel_journal.gd`、`shop_view.gd` | 直接索引阿烁装备、技能、金身，空装备 profile 需要角色入口分流 |
| `res://scripts/opening_view.gd` | 固定 hero 图片和锚点，序章第三页文案在 data/opening.json |
| `res://scripts/boss_finish_sequence.gd` | `take_snapshot(actor,petal_body)` 读取 sprite，并在 held_weapon 有效时复制武器 |
| `res://scripts/level.gd` | 胜利流程直接使用 player.run_rig、sprite、visual、clear_action，角色必须满足这些字段和方法 |

三关场景实际上在代码中创建玩家。`res://scenes/actors/player.tscn` 可保留兼容，角色接入须改上表三处创建入口。

## 5. 新增文件与职责

下列路径是待实现目标，写方案时尚未存在。绝对前缀均为 `C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1\`。

| 待新增资源路径 | 职责 |
| --- | --- |
| `res://data/character_registry.json` | ashuo 与 shuangzhi 的 ID、显示名、玩家脚本、art_group、装备能力、可用技能与初始配置 |
| `res://data/shuangzhi_combat.json` | 射击阶段时长、放箭时刻、伤害倍率、速度、射程 |
| `res://data/shuangzhi_animation.json` | 整理后的帧元数据、别名、播放参数、出箭点和肖像区域 |
| `res://scripts/ranged_player.gd` | 继承 player.gd，处理霜枝的输入、射击、动作选择和取消 |
| `res://scripts/ranged_arrow.gd` | 玩家箭，进行连续线段碰撞和一次命中结算 |
| `res://scripts/save_slots.gd` | 不切换当前游戏状态的槽位扫描、读写、备份恢复和确认删除 |
| `res://scripts/save_select_view.gd` | 三槽列表、状态、选择与空槽入口，复用 main 的按钮和主题 |
| `res://scripts/character_select_view.gd` | 空槽的两个可选角色、形象和基础操作说明 |
| `res://scripts/ranged_character_view.gd` | 霜枝人物页、基础属性、普攻说明和后续能力状态 |
| `res://tools/import_shuangzhi_frames.py` | 可重复的技术切图与锚点整理 |
| `res://art/characters/shuangzhi/source_atlas_v2.png` | 工程内已选基础原图 |
| `res://art/characters/shuangzhi/hurt_atlas.png` | 工程内 18 帧受击原图 |
| `res://art/characters/shuangzhi/air_shoot_atlas.png` | 工程内 12 帧空中射箭原图 |
| `res://assets/characters/shuangzhi/` | 54 张运行时帧及所需肖像、普攻图标等技术裁片 |
| `res://tests/save_slots.gd` | 隔离存档下的迁移、切档、失败恢复与重启验证 |
| `res://tests/ranged_hero.gd` | 三关逐关角色交互与关键界面验证 |
| `res://Run-RangedValidation.ps1` | 分别运行上述检查，收集日志、结果与视觉证据 |

扩展 `assets/asset_manifest.json` 的 `actors.shuangzhi`。继续保持 `DB.pose(group,frame)` 的现有结构，为 `idle/jump/hurt/run_1..run_6` 提供有效别名，并为九组 clip 的六帧提供可寻址的帧键。`hurt` 别名映射到 hurt_light 的首帧。所有别名都映射到含 `path` 的对象。

## 6. 角色注册与玩家接入接口

### 6.1 DB 新增接口

```gdscript
func character_def(character_id: String) -> Dictionary
func create_player(character_id: String) -> CharacterBody2D
```

`character_def()` 从 registry 取得配置，未知 ID 返回空字典。`create_player()` 从已验证的角色配置读取 `player_script`，加载脚本并 new，失败返回 null 并给出可见错误。

registry 至少有两条有效配置。

- `ashuo` 使用 `res://scripts/player.gd`，art_group 为 `hero`，支持现有装备、技能和觉醒。
- `shuangzhi` 使用 `res://scripts/ranged_player.gd`，art_group 为 `shuangzhi`，本阶段技能集合为空，装备能力关闭。

配置字段约定如下。`skills` 表示主动技能 ID，`lamp_mark` 通过独立的被动能力标志判断。

```json
{
  "schema_version": 1,
  "characters": {
    "ashuo": {
      "display_name": "阿烁",
      "player_script": "res://scripts/player.gd",
      "art_group": "hero",
      "supports_equipment": true,
      "supports_awakening": true,
      "supports_lamp_mark": true,
      "skills": ["dash", "lantern_wheel", "tidal_spin", "sunfall"],
      "initial_skills": ["dash"]
    },
    "shuangzhi": {
      "display_name": "霜枝",
      "player_script": "res://scripts/ranged_player.gd",
      "art_group": "shuangzhi",
      "supports_equipment": false,
      "supports_awakening": false,
      "supports_lamp_mark": false,
      "skills": [],
      "initial_skills": []
    }
  }
}
```

三关将 `Player.new()` 换为 `DB.create_player(Session.character_id())`。保留各关设置 arena、出生点、floor snap、平台继承速度和加入 actors 的顺序，且在添加节点触发 _ready 前设置 arena。

创建失败时关卡初始化及时返回，main.load_level 在创建 HUD 前检查 player 有效性并显示错误，避免随后访问空玩家节点。

### 6.2 player.gd 的最小扩展

沿用现有阿烁脚本作为公共控制器，只抽出需要派生的三个位置，默认方法仍执行原有逻辑。

```gdscript
func setup_character_visuals() -> void
func read_combat_input(delta: float) -> void
func can_jump() -> bool
```

- `_ready()` 从当前角色定义取得 art_group，调用 build_actor 后调用 `setup_character_visuals()`。默认方法安装现有阿烁防具、持棍、跑动和 PlayerVFX，霜枝覆写后安装自己的跑动与基础纹理。
- `_physics_process()` 的攻击和技能输入块改为调用 `read_combat_input(delta)`，默认方法完整保留阿烁连击输入、空攻次数、技能与金身规则。
- 跳跃条件中的状态白名单移入 `can_jump()`。默认返回现有 idle、air、golden_avatar 判断，霜枝可以允许射击时触发跳跃取消。
- 移动、重力、coyote、jump buffer、二段跳、浅水减速、环境流、平台移动扣除、受击和死亡流程继续复用同一实现。
- 霜枝覆写 `pose()/update_locomotion()/can_walk()/update_action()/perform_jump()/clear_action()` 等确有角色差异的位置。取消射击时清空未放箭标记和计时，复用父类受击收尾。
- `can_walk()` 在霜枝地面射击时返回 false，空中射击时允许普通空中移动。这样地面拉弓帧有稳定支撑，空中仍服从物理。
- `pose()` 与最终帧选择使用 shuangzhi 的锚点和动画表。第三关现有 jump_pose_offset 是阿烁的鞋底修正，霜枝先依据自己的已整理锚点验证，避免重复套用。

### 6.3 玩家必须满足的既有接口

| 字段或方法 | 直接调用方与要求 |
| --- | --- |
| `arena, hp, dead, facing, position, velocity` | 地图、敌人、拾取、镜头和结算，行为沿用现有玩家 |
| `visual:Node2D, sprite:Sprite2D, run_rig:Node2D` | 胜利、受击和快照使用，必须是有效节点 |
| `held_weapon` | 霜枝可以为 null，Boss 快照现有代码已检查有效性 |
| `state, action_time, cooldowns` | HUD 和动作状态，霜枝可用 ranged_attack 状态，cooldowns 字典可为空 |
| `jump_buffer, coyote, jump_count` | 云顶下穿平台会直接改写这三个字段 |
| `clear_action(interrupted := false)` | 受击、死亡、切场和结算取消射击，保证放箭事件最多一次 |
| `take_damage(amount,direction=1,knock=0,burst=false)->bool` | 所有关卡敌人的共同入口，返回实际是否接受伤害 |
| `fall_into_abyss()` | 海渊、云顶坠落，保留胜利后保护落脚行为 |
| `is_on_floor()/add_collision_exception_with()/remove_collision_exception_with()` | CharacterBody2D 接口，云顶平台使用 |

身体尺寸继续为 `Vector2(38,128)`，中心为 `Vector2(0,-64)`。身体层为数值 2，受击区域层为数值 8，世界碰撞 mask 为 1。敌人受击区在三关均使用数值 16。以上为位掩码数值。

### 6.4 跑动与其他帧播放

让 run_rig.gd 支持初始化参数 `art_group`、`with_equipment`、`footstep_frames`，默认值保留 hero、true、[1,4]。霜枝设置 shuangzhi、false、[0,3]，从自己的六张完整跑动帧读取。

霜枝同样按实际自主位移推进跑步。使用扣除移动平台运输位移后的距离，初始可沿用每帧 19 px，根据鞋底反馈再微调。站在移动云台上应播放待机。

待机初始每帧约 0.35 秒。跳跃按物理事件与纵向速度选择起跳、上升、最高点、下落和落地帧，二段跳重新进入对应上升姿态。落地缓冲约 0.10–0.14 秒，同时保持输入响应。

霜枝的帧显示优先级为死亡或受击、射击、落地、空中、跑动、待机。先完成物理更新，再决定本帧最终纹理，避免地面跑动覆盖正在播放的拉弓帧。

受击帧接入规则如下。

- 霜枝覆写 take_damage 时保留第 6.3 节的四参数接口，调用父类并以返回值判断本次是否实际接受伤害。只有成功受击才重置受击动画。
- 受击发生在空中时选择 `hurt_air`。地面普通伤害选择 `hurt_light`，地面重击选择 `hurt_heavy`。重击视觉判断初始可使用伤害达到 24 的阈值，字段 `heavy_hurt_damage` 放在 shuangzhi_combat.json，后续可按具体招式配置调整。
- 小怪和 Boss 的攻击都经过上述真实受伤入口，invulnerable 拒绝的伤害不会重启动画。
- 沿用现有 `hurt_lock_seconds=0.18`、`hurt_invulnerability=0.65` 和击退规则。六帧受击动作按实际硬直进度映射，审阅 GIF 的慢放时长不改变游戏中的硬直。
- 受击中断尚未放箭的射击，并使专用受击帧优先显示。落地、恢复操作和再次起跳的衔接依据物理状态处理，避免恢复帧将人物瞬移到地面。


## 7. 远程普攻和箭的规则

### 7.1 射击状态机

地面 shoot、空中 shoot_air_up 和 shoot_air_down 三组均为六帧，初始持续时间依次为 `[0.10,0.10,0.10,0.10,0.06,0.14]` 秒。进入第五帧时产生一支箭，使用跨过放箭时刻的检测，保证低帧率跨帧时仍只触发一次。

空中起手按当前纵向速度选择 clip，上升与顶点使用 shoot_air_up，下落使用 shoot_air_down。一次射击保持已选择的 clip 与计时，纵向速度跨过最高点时保留动作连贯性。空中射击途中落地则取消未放出的箭并转入落地动作，已经放出的箭继续独立飞行。按住 J 可在落稳后重新开始地面射击。

点按 J 开始一整次射击，按住 J 在上一周期结束后开始下一周期。按钮释放时完成已开始的动作，起跳、受击、死亡和关卡清理可以取消动作。放弦前取消不产生箭，放弦后的箭作为已独立生成的投射物继续处理，死亡和清场时统一清理。

地面和空中都沿当前角色面向水平发射。首版采用手动移动与跳跃调整高度，数据中无需加入自动锁敌或寻路。伤害在放箭时从当前角色 stats 计算并保存到箭对象，后续读取目标槽位或升级都不会改变已经飞出的箭。

### 7.2 箭对象接口

```gdscript
# ranged_arrow.gd
var arena
var owner_actor
var direction: Vector2
var damage: int
var speed: float
var max_range: float
```

ranged_player 创建箭后，设置上述参数与世界位置，再加入该关 `shots` 容器。三关都有 shots，`level.gd.clear_shots()` 遍历其子节点，死亡、换场、清波和 Boss 结算可以统一回收。

每个物理 tick 沿上一位置到下一位置进行连续射线检测，碰撞 mask 使用 `1 | 16`，同时检测 bodies 与 areas，并取最近碰撞。碰到世界地形结束飞行，碰到有效敌人 HurtBox 调用该 Area2D 所属敌人节点的 take_damage。发射点附近也检查身体到箭头之间是否有阻挡，覆盖近身敌人和贴墙情况。

| 项目 | 首版值或行为 |
| --- | --- |
| 箭速 | 840 |
| 最大飞行距离 | 640 |
| 寿命上限 | 由射程和速度计算，距离与寿命任一结束均回收 |
| 伤害 | `maxi(1,roundi(Session.stats().attack*1.6))`，发射时固化 |
| 命中次数 | 最近碰撞对象一次，随后回收 |
| 技能附加效果 | 本阶段为普通攻击，使用目标正常伤害入口 |
| 连击统计 | 只有目标 HP 确实减少才调用 `Session.note_hit()` |
| 无效时机 | 主人失效、死亡、cutscene、胜利、离开关卡时回收 |

现有 `hit.gd.targets()` 适合近战重叠查询，霜枝高速箭应使用连续检测，覆盖一帧跨过瘦小目标的情况。海渊敌人把 HurtBox 声明为局部变量，按射线返回的 Area2D 与其父节点解析命中对象，可以覆盖三关的敌人实现。

第一关 enemy.gd 的 take_damage 返回 void，海渊与云顶实现返回 bool。三关统一依据调用前后的目标 HP 差确认伤害与命中统计。

当前地图碰撞包含单向平台。实测从平台上射击、空中跨台射击与遮挡行为，避免箭射进平台内部或穿过实体墙。准星、箭头和命中反馈使用已选弓手风格，固定弓外观属于人物素材。

## 8. 成长、能力与人物界面

Session 新增以下只读能力入口。

```gdscript
func character_id() -> String
func character_name() -> String
func available_skills() -> Array
func supports_equipment() -> bool
```

- `initial_profile(character_id:String="ashuo")` 按角色初始化。阿烁保留现有装备、dash 和强化配置。霜枝 profile 包含 character_id，learned_skills=[]，skill_levels={}，owned_equipment=[]，equipped={}，enhancement_levels={}，并初始化空的通关、领奖和成绩集合。
- `stats()` 从同一 progression 表计算基础属性，装备和强化按当前角色的实际集合累加。读取空集合时使用安全默认值。
- `reward(xp:int,sand:int)->int` 继续返回升级增加的最大生命值，关卡据此回血。自动 lamp_mark、技能等级补全和觉醒计算按当前角色能力执行。
- `learn_skill()/upgrade_skill()/equip()/enhance()/purchase_equipment()` 在底层校验角色支持。霜枝本阶段返回失败及适当提示，保持 profile 和材料数量。
- `achievement_ready()` 对霜枝的技能、觉醒、防具类成就返回尚待开放。可用技能集合为空时，不能因为遍历空数组就判定“学齐技能”。
- 任务、三灯图鉴、通关解锁、灵砂、评级和行旅类成就继续读写当前槽 profile。技能与防具类成就的尚待开放状态应体现在成就页。

主要界面改动如下。

| 文件或入口 | 霜枝显示行为 |
| --- | --- |
| main.show_menu / build_hud / _process | 使用当前名字、等级、HP、EXP、灵砂，主菜单提供选档入口 |
| field_hud.gd | 显示 J 射箭、K 二段跳，B 人物信息、V 后续能力说明，避免读取未创建的阿烁技能槽 |
| portrait.gd | 使用霜枝肖像区域，肖像取样按人物配置调整 |
| equipped_hero_portrait.gd | 显示霜枝固定外观，装备覆盖只为具备装备能力的角色安装 |
| main.open_bag / open_character / show_camp | 霜枝打开 ranged_character_view，查看属性、经验与操作说明 |
| main.open_skills / open_awakening | 显示本阶段能力说明 |
| main.show_shop | 霜枝显示当前能力阶段与灵砂，购买路径受 Session 检查 |
| main.render_dialogue | 对话主角说话人、颜色和文案按当前角色显示 |
| main.backdrop / opening_view.gd | 角色贴图和锚点按当前角色，沿用现有序章主线与跳过记录 |

将开场及任务简介中主角专有名改为可替换占位字段，Boss 原有台词逐条保留语义。对主角“他／她”使用角色专属的一小段序章文案。相关数据为 `res://data/opening.json`、`level_01.json`、`level_02.json`、`journey_progress.json`，查找其具体 speaker 和文字字段。全局 opening_seen 继续使用独立 presentation 文件。

## 9. 多存档结构与 Session 接口

### 9.1 文件布局

正式模式使用以下 Godot 路径。

```text
user://journey.json                    旧阿烁原始档
user://journey.json.bak                旧档备份
user://presentation.json               全局序章观看状态
user://saves/slot_01.json
user://saves/slot_01.json.bak
user://saves/slot_02.json
user://saves/slot_02.json.bak
user://saves/slot_03.json
user://saves/slot_03.json.bak
user://saves/legacy_import.json         旧档接入完成标记
user://saves/legacy_import.json.bak     接入标记备份
```

槽位文件本身携带列表需要的元信息，选档页扫描固定三槽即可。每槽使用独立 tmp 与 bak。slot ID 由程序固定枚举，文件路径只由这三个 ID 拼接。

以下 JSON 是霜枝新档结构示例，时间为示例，创建时取实际 UTC 时间。

```json
{
  "schema_version": 2,
  "slot_id": "slot_02",
  "revision": 1,
  "created_at_utc": "2026-11-27T12:00:00Z",
  "updated_at_utc": "2026-11-27T12:00:00Z",
  "profile": {
    "character_id": "shuangzhi",
    "level": 1,
    "xp": 0,
    "materials": {"spirit_sand": 0},
    "learned_skills": [],
    "skill_levels": {},
    "owned_equipment": [],
    "equipped": {},
    "enhancement_levels": {},
    "cleared_levels": [],
    "first_clear_claims": [],
    "shop_flags": [],
    "journey_progress": {
      "lamps": [],
      "quest_claims": [],
      "achievement_claims": [],
      "milestone_claims": [],
      "results": {}
    }
  },
  "checkpoint": {}
}
```

沿用 checkpoint 的序列化兼容，但正式读档清空关内 checkpoint、run_stats 和 run_result。进入已选角色的旅程地图后，重新选关从入口开始。第一关死亡从关卡起点重来，第二、三关同一趟运行中的检查点重试继续按现有逻辑处理。

### 9.2 save_slots.gd 的职责和返回值

`save_slots.gd` 为 RefCounted，配置存档根目录及一个纯校验 Callable。扫描和校验临时数据，不改写 Session.profile。

```gdscript
func configure(root_path: String, validator: Callable) -> void
func list_slots() -> Array[Dictionary]
func read_slot(slot_id: String) -> Dictionary
func write_slot(slot_id: String, value: Dictionary, create_only: bool=false) -> Dictionary
func remove_slot(slot_id: String) -> Dictionary
```

读写返回统一的 `{ok:bool,data:Dictionary,recovered:bool,error:String}`。读取成功的 data 为完整槽位数据，失败的 data 为空。传入的 validator 应为纯校验逻辑，读取候选槽位时也能工作，不能依赖活动 profile 或执行成长修补。

SaveSlots 仅接收 schema 2 的槽位文件，并检查数据内 slot_id 与访问槽位相同。schema 1 的文件由 Session 的旧档接入流程转换后写入，保留给旧验证模式的单文件读写仍走其兼容分支。

列表每项包含 `slot_id/status/character_id/level/cleared_count/updated_at_utc/error`。status 取 empty、valid、recovered、corrupt。主文件或备份存在但均校验失败时使用 corrupt。只有主文件与备份都不存在时作为 empty。.tmp 是未完成提交的临时产物。

建档的 create_only 会再次检查槽位为空。删除需在 UI 确认后调用，范围为该固定槽位的主文件、备份和临时文件，操作结果有错误时显示实际残留状态。

### 9.3 Session 对外新增接口

```gdscript
var active_slot_id: String = ""
var slot_root: String = "user://saves"
var legacy_save_path: String = "user://journey.json"

func uses_slots() -> bool
func list_slots() -> Array[Dictionary]
func import_legacy_if_needed() -> bool
func create_slot(slot_id: String, character_id: String) -> bool
func open_slot(slot_id: String) -> bool
func delete_slot(slot_id: String) -> bool
func has_unsaved_growth() -> bool
```

`save_path` 继续表示当前实际写入文件，且只有成功激活槽位后才改为该槽路径。`active_slot_id`、profile、committed、checkpoint 和 run_* 必须作为同一份会话切换。

`has_unsaved_growth()` 比较当前 profile 与同槽 committed.profile。关内 checkpoint 的变化按现有重新选关规则处理，独立于长期成长待保存检查。

`create_slot()` 与 `open_slot()` 都先准备和验证候选数据，成功后再整体激活并发出一次 changed。失败保留原活动槽、存档路径和内存状态，通过 save_error 返回错误。新建成功的档案立即成为当前档，并明确进入所选角色的开场或旅程地图。

`import_legacy_if_needed()` 在已经完成导入或未找到任何旧文件时返回 true，需要处理的导入失败返回 false 并设置 save_error。`delete_slot()` 处理当前活动槽时先检查待保存成长，确认删除成功后再清空该活动会话。文件操作部分失败则扫描并显示真实剩余状态。

`commit()->bool`、`load_game()->bool`、`rollback()->void`、`begin_run(id="level_01")->bool`、`reward()->int`、`add_sand()->void` 继续提供现有接口。活动槽存在时，load_game 读当前槽，commit 写当前槽，rollback 使用同一槽的 committed 快照。

`new_game()->bool` 的无参数调用保留给现有隔离验证模式。正式模式的界面创建走 create_slot，旧的 main.confirm_new/new_game 覆盖单档流程替换为选空槽流程。正式模式在未激活槽位时执行 commit 或 new_game 返回明确错误。

### 9.4 校验与写入

valid_save 需要按版本和角色校验。

- schema 1 保留旧阿烁结构的兼容，缺少 character_id 时仅在该旧版分支按 ashuo 解释。
- schema 2 必须有有效 slot_id、认识的 character_id、合法字段类型和非负 revision，且 slot_id 与访问文件一致。
- 检查 profile 的数组、字典、等级范围、非负经验与材料、装备所属槽位和持有关系、技能所属角色等。霜枝空装备、空技能是合法初始状态。
- 已满 10 级的旧阿烁仍可能保留高经验值，本机副本为 31100，迁移保留该数值。
- 旧阿烁缺 armor 的修补仅用于 ashuo，补 travel_clothes 的逻辑也按角色执行。
- 未知版本或未知角色显示错误。读取损坏槽位时保留其占位和恢复入口。

现有 valid_save 中的 `for key in initial_profile()` 需要改为按版本定义必需键，避免 initial_profile 新增 character_id 后误拒绝全部旧档。load_game 中的角色专属修补在候选数据上完成，通过最终校验后才激活。

沿用现有 tmp 校验、有效主文件备份、rename 提交方法。写入成功才更新 revision、updated_at_utc 和 committed。主文件损坏时使用有效 bak 恢复，并保留 recovered_backup 状态，下一次提交以恢复后的有效数据建立备份。

一次进程中的保存、创建、切档操作串行执行，并防止重复点击。创建或写入失败均提供可重试错误。在 reward/add_sand 等已经获得成长但提交失败的场景，保留当前档内待保存成长并显示未保存状态。切到另一槽、回到选档前先重试提交，成功后再清理旧会话，避免静默丢失成长。

### 9.5 旧档首次接入

1. 先检查 legacy_import 标记和槽 1 的 existing 文件。检测和解析旧档从 journey.json 开始，主文件无效时读取 journey.json.bak。
2. 读取并完整复制有效旧 profile，添加 character_id=ashuo，通过角色校验与原有合法修补后，写入 schema 2 的 slot_01。保留装备、强化、skill_levels、shop_flags、灯火、领奖和成绩等全部原有字段。
3. 槽 1 已被占用时保留现有槽。若无法确认它就是本次导入结果，给出明确状态，避免覆盖已有角色。
4. 成功导入的槽头记录 `legacy_source_sha256`，再写 legacy_import.json 完成标记，标记也使用临时文件提交。
5. 若写槽成功但写标记失败，下次识别槽头来源哈希并补写标记，继续使用已经导入的槽。
6. 有完成标记后，玩家确认删除槽 1 也不会触发再次自动导入。旧原始档与 bak 留作回退来源。
7. 迁移失败留在选档页显示错误与重试入口。旧档坏且备份有效时标明备份来源，两个旧文件都坏时保留错误信息并允许在其他空槽创建新角色。

legacy_import 标记也应校验并保留有效备份。已有标记及其备份都损坏时显示恢复错误，避免将损坏标记当成第一次导入。来源哈希比较应覆盖“槽 1 已导入后继续游玩”的状态，只比较导入时保留的槽头来源字段。

## 10. 启动、选档与界面顺序

正常启动在 Session._ready 中完成路径配置、槽扫描与必要迁移，暂不自动把某个角色当成活动会话。main._ready 初始化主题后进入 show_save_slots。

```text
启动
  -> 选档页
     -> 已有档卡片 -> open_slot 成功 -> 该角色旅程地图
     -> 空槽 -> 角色选择 -> create_slot 成功 -> 序章或旅程地图
     -> 删除 -> 显示角色和等级的确认 -> 删除目标槽 -> 刷新列表

角色旅程地图
  -> 按原有关系选关、整备、任务和图鉴
  -> 选择存档 -> 保存当前成长 -> 清理关卡和旧会话 -> 选档页
```

main 新增 `show_save_slots()/show_character_select(slot_id)/activate_slot(slot_id)/create_character(slot_id,character_id)`。角色选择页放两个可选角色，说明各自基础攻击和首版能力阶段。

选档卡显示肖像、名字、等级、已通关章数和最后保存时间。坏档显示错误或备份恢复状态。UI 的错误回调返回选档页或当前人物页，避免走现有 show_error 中默认“返回旅程地图”的单一路径。

切档集中处理以下运行状态。复用 discard_level、remove_world_ceremony、clear_ui，并清空或重建 dialogue_open、对话数组、overlay、panel_open、HUD、toast、victory_portal、current_level_id。释放 Input 按住状态，关卡内的 shots、拾取物、timer 和 tween 随旧场景退出。下一档从清晰的菜单状态开始。

main.show_menu 仍表示已选角色的旅程地图。未激活任何槽时调用它转回选档页。show_camp 现有 rollback 会读取 committed，进入营地前必须先处理任何未保存成长，避免将待保存奖励还原掉。

## 11. 分开执行的验证

### 11.1 存档与迁移检查

新增命令行参数 `--save-slots-test`，使用 `res://validation/ranged/save_slots/` 作为全部测试文件根。测试启动第一步配置 slot_root、legacy_save_path、presentation_path，然后才调用迁移和加载。

以 pre_ranged 副本复制得到旧档 fixture，测试结束核对原正式 journey.json 和 bak 的哈希。测试数据仅在该隔离根内读写。

必须覆盖以下情况。

- schema 1 的实际阿烁副本导入后，除新增角色元信息与既有合法修补外，profile 深度相等。
- 重新运行迁移、导入后重新启动、导入槽已存在、写完槽后标记失败，均保留已经导入的数据。
- 新建霜枝，获取经验和灵砂，commit 后从磁盘重读，再启动一次独立 Godot 进程确认可继续。
- 阿烁和霜枝之间交替读取，角色、成长、装备、通关、任务领奖和灯火互相独立。
- 同角色两槽、满槽、重复点击建档和已有槽的 create_only 检查。
- 主文件坏且备份好、两个都坏、未知角色、槽 ID 不匹配、创建失败、写入失败、切档失败。
- 升到二级后霜枝技能集合仍为空，学习、购买、换装、强化入口在底层也保持 profile。
- 霜枝空技能集合的成就检查、空装备 stats 和全局序章记录。
- 确认删除只处理目标槽文件，旧导入标记保留。

### 11.2 三关角色交互检查

新增 `--ranged-test`，所有文件位于 `res://validation/ranged/interactions/`。可以为这一份测试档配置三关已解锁，通过正常的角色创建入口和 main.start_run(id) 分别进入三关。报告写明它是逐关 fixture 验证。

| 场景 | 必查交互 |
| --- | --- |
| 青竹山径 | 左右移动与翻转、脚底贴地、浅水减速、二段跳上竹台、地空射击、击中竹木傀和灯蛾、正常小怪死亡及掉落、敌人命中玩家、死亡后第一关起点重试 |
| 沉灯海渊 | 平地与高低台、环境流和机关交互、箭与遮挡、海渊小怪命中与受击、坠渊死亡、本次运行检查点重试 |
| 云顶归灯 | 二段跳登台、站在移动台上待机、散云、S+K 下穿、飞行怪与地面怪交互、坠落重试、峰顶 Boss 允许受伤阶段的箭命中 |

另外覆盖三关 Boss 的实际受伤入口与玩家被攻击的入口。可以在隔离测试中准备合理关卡状态进入该战斗区域，采用实际攻击和碰撞验证，记录受伤前后 HP。测试脚本直接修改 HP 的步骤只能用来准备 fixture，不能作为命中成功的证据。

检查点与结算保护还要覆盖新角色 clear_action、run_rig、sprite、held_weapon=null 的兼容，验证最后一击演出、传送阵与任务领奖不发生脚本错误。可在测试中准备低血量 Boss 加速该局部流程，报告明确说明准备条件。

### 11.3 视觉验收

headless 检查规则和状态，另外运行可见窗口保存选档、选角色和霜枝三关画面。录制实际操作片段，至少覆盖跑停循环、反向跑动、起跳和落地、二段跳、连续射箭、受击和死亡重试。

逐帧核对鞋底与台面、人物大小、头身变化、发辫完整性、弓弦与箭头位置。受击覆盖普通、重击和空中三组，空中射箭覆盖上升与下落两组，检查其与原有跑跳动作的衔接。运行截图必须来自接入后的游戏，素材审阅 GIF 用于形象和动作参考。

### 11.4 阿烁关联回归

首先运行现有 `--rules`。因修改了共同移动和视觉初始化，还应按实际触及范围运行 `--feedback-test`、`--anim-preview`、`--weapon-test`、`--armor-test`、`--progress-test`。现有 `--test-drive` 是第一关完整流程，需要在共同移动或阿烁输入有未解决回归时使用。

保留现有隔离验证模式的单文件 save_path 和 `Session.new_game()` 用法。新参数优先于 --performance-probe 等路径分支选择，且从 Session._ready 第一行相关判断起就指向隔离根。现有测试模式也不得扫描或迁移正式槽位。

Run-RangedValidation.ps1 应支持存档、三关交互和可见检查分别运行，逐项检查进程退出码、结果标记、SCRIPT ERROR 和 ERROR 日志。不要以进程正常退出代替断言通过。

以下是待新增脚本完成后的建议调用方式。首次导入会重建 .godot 缓存。

```powershell
$projectPath = 'C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1'
$godotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godotPath --headless --editor --path $projectPath --quit
& $godotPath --headless --path $projectPath -- --save-slots-test
& $godotPath --headless --fixed-fps 60 --path $projectPath -- --ranged-test
```

运行旧测试时可将该进程的 APPDATA 指向工程内 `validation/ranged/legacy_appdata`，运行后恢复环境变量。这样原有 user:// 验证档也位于隔离目录。测试启动脚本负责创建目录，正常启动使用玩家实际 APPDATA。

## 12. 推荐实现顺序与完成条件

1. 复核 Git 状态与最新旧档，记录新副本哈希。读取本方案和相关函数，确认后续已有修改。
2. 复制 C v2 基础图和两个补全图集到工程，完成全部 54 帧整理、manifest 与角色 registry。提供待机、跑动、跳跃、地空射箭和受击的工程内预览。
3. 实现 SaveSlots 与 Session 的角色化 schema、独立槽和旧档导入，先通过存档检查。
4. 增加三处玩家创建分发和 player 的最小扩展，接入 ranged_player 与 ranged_arrow。
5. 接通选档、角色选择、人物信息、HUD、肖像、对话及序章。校验霜枝空技能、空装备在所有入口的行为。
6. 完成三关逐关交互、关联阿烁回归和可见动画检查，修复错误后再整理交付。
7. 保存实现提交，在 `res://validation/ranged/` 写结果报告和运行证据。报告列出通过项、测试 fixture 条件、伤害暂定值以及新增专用动作的验收结果。

完成时应可以从启动选档页点击“阿烁”进入原实验档，也可以在空槽选择霜枝从青竹山径开始。关闭游戏再开，两个角色的长期成长各自保留。霜枝在三个关卡的基本碰撞、移动、攻击、受击与重试均有可复核的验证结果。

## 13. 可直接交给 Codex 的任务文本

```text
请在 C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1 实现本目录
docs\RANGED_HERO_DEVELOPMENT.md 的 C 方案女性远程角色首版。

先完整读取方案，再复核当前 Git 状态和正式旧档。已有回退标签为
backup/pre-ranged-hero-20261127，开发分支为 codex/ranged-hero-prototype。

玩家选定的源图是
C:\Users\liwen\Desktop\Lanternbound\角色素材候选\弓手_20261127\C_霜枝_动作图集_v2.png
配套基础独立帧在同目录 C_霜枝_逐帧。
新增受击、空中射箭图集和 30 张独立帧在
C:\Users\liwen\Desktop\Lanternbound\角色素材候选\弓手_20261127\C_补全动作_20261127
合计使用 54 帧。人物正式名称为霜枝，内部 ID 为 shuangzhi。

完成角色基础帧动画、远程普攻、三槽选档、独立成长保存和旧阿烁档接入。
先按方案暂定数值实现，技能与可更换装备进入后续阶段。

新角色的验收按三关分别测试正常跑跳、造成伤害、受到伤害、死亡和重试。
用隔离档准备第二、三关测试入口，交付时说明 fixture 条件。
保存原正式旧档及备份，验证迁移前后 profile，并保证测试文件全部隔离。

完成后提供 Git 提交、启动方式、可见动画证据、逐项验证结果与剩余美术问题。
```
