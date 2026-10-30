# 局内武器换装 · 2026-10-30

人物装备竹心短棍、镇雾竹杖、归明灯杖后，局内显示对应武器。复用已经确认的 `art/shop_equipment_v2/01..03` 透明图片，不另做攻击特效。修灯短棍继续使用原人物图片。

## 实现

- `scripts/held_weapon.gd` 挂到玩家主体 Sprite2D 和跑动 Sprite2D 下。监听图片帧切换及已成功保存的 `Session.changed`，同步装备。
- 原人物图片里已经包含短棍。`data/weapon_visuals.json` 校准全部 13 个使用中的动作帧：握持点、棍轴方向、原短棍区域与手掌区域。
- 运行时缓存每个动作的遮罩，隐藏原短棍，叠加独立装备，再用原图手掌遮住握柄。原始 PNG 不修改。武器的长短和握持位置经过逐帧实机检查，装饰朝向按动作调整，避开脸部。
- 玩家父节点控制朝向、呼吸、落地缩放、受伤闪烁和淡出，武器同步继承；跑动切帧按原本位移驱动。
- 保存失败不触发换装事件，人物继续显示已提交的武器；重新生成玩家时读取当前存档装备。
- 没有改动碰撞体、攻击范围、伤害计算、技能与冷却、强化、商店价格或解锁条件。灵品仍需要未来第三关首个休整点解锁。

`held_weapon.gdshader` 只处理遮罩，保留原人物颜色。Godot 4 的 fragment 输入 `COLOR` 已包含纹理和调制色，不能再重复乘一次纹理，见 [Godot 官方着色器文档](https://docs.godotengine.org/en/4.5/tutorials/shaders/shader_reference/canvas_item_shader.html)。

## 维护

当前角色帧统一为 512×512，脚底锚点为 (256,456)。以后替换人物动作图或武器图时，需要对应调整 `weapon_visuals.json` 并重新查看截图。未校准的新动作或未配置的新武器会回退到原人物图，避免错误握持；现有全部动作均已覆盖。

## 验证

图形运行：

```powershell
& 'D:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe' --path . -- --weapon-test
```

使用独立 `user://weapon_verification.json`，不操作正式旅程存档。25 项检查通过，涵盖四种武器的全部动作帧同步、人物原色、左右朝向、真实目标命中伤害、保存失败、存档重载、重新进关及切回初始装备。

截图输出到 `validation/weapons/`：三把新武器的实机对比 `equipped_comparison.png`、每种武器的 13 动作总览 `*_poses.png`、待机和第三击截图、左向实机画面。总览按 `idle, run_1..6, jump, attack_windup, attack_1, attack_3, cast, hurt` 从左至右逐行排列。灵品截图来自测试夹具，不改变正式解锁条件。

另已通过原有 50 项规则检查、32 项移动与关卡反馈检查，以及第一关完整游玩回归（普通清怪、Boss 对话、两种攻击执行与躲避、归灯结算及重复结算保护）。
