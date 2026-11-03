# 青竹山径背景替换 · 2026-10-30

本次接入当前较新的 `guidengji_game_v1` 工程。使用内置 image_gen 重新生成，主题为青竹林、林间薄雾、引路灯、通往远处灵灯台的山径，以及少量紊乱灵光。以林内景深替代原来的大面积群山远景，下方留出角色与预警的阅读空间。

- 新资源：`assets/environment/bamboo_path_story_v2.png`，实际尺寸 **1672×941**，不透明 PNG。
- `data/level_01.json` 的 background 已指向新图，Godot 继续按固定视口、保持比例覆盖显示。
- 新增 menu_background 配置，主菜单与营地继续使用原 `assets/environment/bamboo_background.png`；原图完整保留。
- 素材索引 `assets/asset_manifest.json` 同步更新。完整生成提示词和工具记录见 `validation/background_v2/generation.json`。
- 未调整关卡长度、剧情对话、战斗或数值，未覆盖已有武器、商店与结尾实现。

## 实际验证

Godot **4.7.2** 导入成功；实际图形窗口运行，1280×720 和 **1920×1080** 截图均已检查：新背景可正常显示、地面覆盖底部自然、角色与两类普通敌人的轮廓可辨认、HUD 与提示可阅读，选关菜单仍显示原远景。导入及运行日志未发现 ERROR / SCRIPT ERROR / WARNING。

运行记录：`validation/background_v2/runtime.json`。

截图：

- `validation/background_v2/gameplay_1280.png`
- `validation/background_v2/actors_readability.png`
- `validation/background_v2/gameplay_large.png`
- `validation/background_v2/map_unchanged.png`

截图使用独立的 `user://background_preview_verification.json`，没有写入正式旅程存档；敌人并排画面是隔离的视觉可读性样本，不作为首关通关测试。本次仅替换背景，没有重复执行无关的完整数值与通关验收。

打开本目录 `project.godot`，F5 后进入青竹山径即可查看新图。若要恢复原关卡背景，将 level_01.json 的 background 改回 `assets/environment/bamboo_background.png` 即可。
