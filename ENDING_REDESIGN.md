# 归灯美术与动效重构

2026-11-27 流程已更新：三关 Boss 战后先播放斩杀演出，生成动态金色传送阵，靠近按 W 后才进入评级；任务领取灯笼和灵砂后只播放灯台归藏。局内图鉴吸灯已取消。当前实现见 [击杀与传送阵](docs/BOSS_FINISH_PORTAL.md) 和 [任务与通关评级](docs/JOURNEY_TASKS_RESULTS.md)。以下为 2026-10-29 的历史美术与验收记录，不代表当前结算流程。

2026-10-29。按用户最终确认的完整范围实现：三灯美术、头顶卷轴、山海图鉴、归灯演出、通关结算、过渡与 HUD 层次。所有部分都作为本次交付内容。

## 完整体验

1. Boss 倒下后收起战斗 HUD、任务提示和旧光柱，保留真实关卡与角色。
2. 头顶竹木长卷由中央展开，三灯依次显现；青竹灯沿弧线伴随萤光飞入第一格，轻轻摆动并点亮。约 3.7 秒后淡出。
3. 转入竹林暮色灯台场景。灯火飞向灯龛，萤光流动、灯芯呼吸；归藏落款出现。
4. 保存成功后自然显示“灯火归来，山径重明”的结算。文字与操作分层出现；可看三灯长卷、逛灯市、回望山径或返回地图。
5. 三灯图鉴使用连续的竹径、雾桥、云顶山水长卷。三盏灯有不同造型和配色，已归藏状态暖光呼吸，未归藏显示灯影。点击条目查看对应故事与获取提示。
6. “回望山径”返回真实关卡，保留干净的头顶图鉴及最少操作入口；Enter 再看结算。原图鉴状态仍只由 cleared_levels 决定。

三盏灯为同一青竹 / 雾桥 / 云顶主题的新卡通 UI 美术，原图片保留用于版本回溯。所有新背景、卷轴、灯图均为内置 image_gen 生成的原创素材；没有导入其他游戏的图像。

## 操作与可靠性

- 演出中 Enter 直接完成归藏并看结算；W 完成归藏后返回地图。
- 图鉴 Esc 合上后回到原界面。结算 W / Esc 返回地图。
- 重玩仍完整演出，不重复发经验、灵砂或装备；首关 Boss 仍只点亮青竹灯。
- 保存失败显示专门的重试界面，冻结战斗，不提前写通关状态；恢复写入后只提交一次。
- 所有测试使用 ending_verification.json / verification.json / shop_verification.json，未改正式 journey.json。
- 第二、三关内容与灯市价格、掉落、成长机制保持现有规则。

## 验证

- 归灯专项 28 项通过：零灯、一灯、全灯、锁定条目、头顶尺寸与边界、完整分阶段演出、HUD 清理、图鉴返回、重玩、Enter/W 跳过、回望山径、存档失败及重试、无重复奖励。
- 战斗/成长等既有规则 50 项通过。
- 灯市图形与真实鼠标专项 37 项通过；测试必须使用图形模式，headless 不提供本测试所需的鼠标悬停行为。
- 真实移动、攻击、跳跃、技能输入完成首关 clean 通关，正常触发新演出和结算；Boss 两种动作均执行并成功躲避。
- 图形窗口检查 1280×720、960×540、1920×1080；截图逐阶段检查。测试与日志放在沿用 Git 忽略的 validation/ 下。

复跑：
Godot --path . -- --ending-test
Godot --headless --path . -- --rules
Godot --path . -- --shop-test
Godot --headless --path . -- --test-drive --clean

## 文件

- scripts/victory_scroll.gd：头顶卷轴与灯火入位。
- scripts/ending_view.gd：暮色归灯、结算及保存重试。
- scripts/lantern_codex.gd：山海长卷式三灯图鉴。
- scripts/lantern_art.gd / .gdshader：三灯展示、灰影、柔光与摆动。
- scripts/main.gd / level.gd：衔接、输入、保存状态与 HUD 层次。
- art/ending_v2/：六张新美术、生成提示词与资源校验清单。
- tests/ending.gd：独立存档的归灯专项。

## 参考研究

参考的是视觉层次、藏品叙事、柔光与舒缓过渡的思路；实现为本游戏原创画面。

- Hades 图鉴示例：https://attackofthefanboy.com/guides/hades-keepsakes-guide-who-to-give-nectar-to/
- Hollow Knight 猎人日志示例：https://steamcommunity.com/sharedfiles/filedetails/?id=873948268
- Ori 官方画廊：https://www.orithegame.com/media/
- Spiritfarer 官方画廊与介绍：https://thunderlotusgames.com/games/spiritfarer/
