# 音频接入

素材来源：`D:\Godot\pre`，按 `音匣导出清单_20261113_1200.csv` 接入。
素材已复制到项目中，运行和导出不依赖外部目录。
原始清单保存在 `assets/audio/source_manifest.csv.txt`，使用 txt 后缀避免 Godot 将 CSV 识别为翻译表。

## 背景音乐

当前音乐来源：`D:\WinDesktop\Final Music\try`，已复制到项目中。

| 原文件 | 项目文件 | 播放位置 |
| --- | --- | --- |
| 土系.mp3 | assets/audio/bgm/menu.mp3 | 主界面、初始剧情、旅程地图、营地和灯市 |
| 木系.mp3 | assets/audio/bgm/level.mp3 | 地图一：青竹山径 |
| 水系.mp3 | assets/audio/bgm/level_02.mp3 | 地图二：沉灯海渊 |
| 须弥山.mp3 | assets/audio/bgm/level_03.mp3 | 地图三：云顶归灯 |

四首音乐均循环播放。同一曲目在菜单页面间切换、同一关重试时不重头播放；按 `current_level_id` 为每张地图选曲，返回主界面时恢复土系音乐。关卡内弹窗和结算演出继续使用所在地图的音乐。

## 清单对应关系

音效保存在 `assets/audio/sfx`，保留原清单编号作为文件名。

| 编号 | 事件标识 | 实际触发 |
| --- | --- | --- |
| 01 | ui_click | 所有 BaseButton 的 pressed 事件，支持鼠标和键盘确认 |
| 02 | 已替换 | O 技能现使用第二批 08.wav，第一批 02.wav 不再播放 |
| 03 | dash | U 踏灯击成功释放 |
| 04 / 05 | step_left / step_right | 人物地面跑步动画的左右脚落地帧 |
| 06 | jump | 起跳和二段跳 |
| 07 | land | 从空中接触地面 |
| 08 / 09 / 13 | hit_1 / hit_2 / hit_3 | 三段普通攻击实际造成伤害；同一攻击同一目标去重 |
| 10 / 11 / 14 | swing_1 / swing_2 / swing_3 | 三段普通攻击开始，挥空也播放 |
| 12 | boss_charge | 第一关 Boss 从蓄力切入冲刺 |
| 15 | wheel_catch | 回灯轮返回人物身边并回收；超时消失不触发 |
| 16 | lantern_wheel | I 回灯轮成功释放 |

未学习、冷却中或被状态限制的技能不会播放释放音效。

## 第二批音效（pre2）

按 `音匣导出清单_20261114_1824.csv` 接入；CSV 原文为 GB18030，已转换为 UTF-8 保存于 `assets/audio/source_manifest_2.csv.txt`。
音效保存在 `assets/audio/sfx2`。13 号已按后续确认启用为浪潮释放音效。

| 编号 | 事件标识 | 实际触发 |
| --- | --- | --- |
| 01 | dragon_column_hit | 第二关 Boss 水柱实际造成伤害 |
| 02 | dragon_wave_hit | 第二关 Boss 浪潮实际造成伤害 |
| 03 | dragon_jet_hit | 第二关 Boss 水流吐息实际造成伤害 |
| 04 | boss_cast | 第一关 Boss 横扫、冲刺进入实际攻击阶段；保留第一批冲刺专用音效 |
| 05 | boss_hit | 第一关 Boss 攻击实际造成伤害 |
| 06 | dragon_column_cast | 第二关 Boss 水柱预警结束、柱体激活；二阶段两根水柱分别触发 |
| 07 | cooldown_ready | 已按后续要求替换为 `打击乐2.wav`；角色技能冷却从正值归零时播放，同一帧多技能完成合并一次提示，暂停期间不触发 |
| 08 | tidal_spin | 替换 O 技能原释放音效 |
| 09 | dragon_pearl_hit | 第二关 Boss 龙珠弹爆炸实际伤害到角色；撞墙、超时或无敌未扣血不播放 |
| 10 | dragon_dive_cast | 第二关 Boss 潜水突袭进入潜水阶段 |
| 11 | dragon_jet_cast | 第二关 Boss 水流吐息预警结束、喷流激活 |
| 12 | dragon_pearl_cast | 第二关 Boss 龙珠弹实际发射 |
| 13 | dragon_wave_cast | 已按后续确认启用 `13_水系魔法、气流掠过.wav`，浪潮实际释放时播放一次 |
| 14 | mob_hit | 三关小怪近战和飞行物实际造成伤害时播放 |

水柱与吐息在预警阶段被打断时不播放释放音。所有命中音均遵守原来的伤害判定和去重逻辑，无敌拒绝伤害不播放。

## 播放与音量

`GameAudio` 为音频自动加载单例。使用 16 个战斗音效声道和 4 个 UI 声道支持叠加播放。
暂停时战斗音效随游戏暂停，UI 点击和 BGM 保持播放；离开关卡时清理残留战斗音效。

可在 `default_bus_layout.tres` 调整 Music（-16 dB）、SFX（-5 dB）、UI（-12 dB）三条总线。
脚步音在 SFX 基础上额外降低 10 dB。以上为初始混音，可按实际听感微调。

## 验证

```powershell
godot --headless --fixed-fps 60 --path . -- --audio-test
```

验证存档写入 `validation/audio/save.json`。检查覆盖三关音乐切换、阿烁操作与伤害去重、前两关 Boss 释放与命中、海渊新版爪击的震屏和音效、云顶小怪近战与风弹、无敌拒绝伤害及暂停。
