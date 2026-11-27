# 灯市与品质发光实现记录

2026-10-29。基于用户确认的六件 v2 卡通美术，参考暖色纸卷商城的布局语言，使用原创竹木灯笼背景。正式存档未被测试改动。

## 实际行为

- 通关第一关开放灯市；点击装备选中右侧大图详情，鼠标悬停显示品质、类型、属性、相对已装备的差值、价格和幽默评语。
- 凡品绿色、良品紫色、灵品金黄色。Shader 在装备透明轮廓外绘制亮边和柔光，原图与装备本体颜色保留。背包同样显示品质光效和悬停说明。
- 购买一件只扣一次钱，永久拥有；购入不会自动换装，再点击“立即装备”换上。重复购买、灵砂不足、锁定品质均不扣钱。写存档失败回滚材料与装备。
- 保留槽位强化；换护符不会直接回血。背包收藏区滚动显示八件装备，避免超出面板。
- C 区取消青竹护符掉落，也不补 5 灵砂；首关小怪共 192 经验、32 灵砂。Boss 仍只点灯，不发材料或装备。
- 原有旧存档已获得的青竹护符保留。旧存档没有 shop_flags 时也可正常读取。
- 灵品当前可预览，不能购买。未来第三关首个休整点调用 Session.unlock_spirit_at_rest()；仅通关第二关或攒钱都不会提前解锁。第二、三关内容本次未制作。

## 商品

| 品质 | 武器 | 攻击 | 价格 | 护符 | 生命 | 价格 |
| --- | --- | --- | --- | --- | --- | --- |
| 凡品（绿） | 竹心短棍 | +4 | 22 | 青竹护符 | +18 | 20 |
| 良品（紫） | 镇雾竹杖 | +7 | 46 | 雾渡平安结 | +30 | 40 |
| 灵品（金黄） | 归明灯杖 | +10 | 96 | 长明护心符 | +45 | 80 |

价格单位：灵砂。装备基础加成不包含槽位强化。

## 验证

- 灯市图形专项：37 项，0 失败。包括真实鼠标悬停、真实鼠标购买、B / Esc 快捷键、重复交易、存档重开、失败回滚、三关解锁边界、旧存档、取消 C 区掉落、换装不回血。
- 原规则回归：50 项，0 失败。
- 完整首关 clean 自动输入通关 PASS；两种 Boss 招式均执行并成功躲避；C 区无护符，首次通关不赠装备。
- 实际图形窗口与截图检查：1280×720、960×540、1920×1080。商品与详情面板互不重叠；悬停浮层不越出视口、不覆盖指向的装备，下排浮层向上展开；满收藏背包裁剪滚动。
- 图形脚本、Shader 无运行错误。自动输入通关不等同于真人手感或数值平衡验收。

截图与日志保存在 validation/（此目录沿用原 Git 忽略设置）：
shop_overview.png、shop_hover_0.png、shop_hover_1.png、shop_hover_5.png、shop_inventory_top.png、shop_inventory_bottom.png、shop_960.png、shop_1920.png、shop_graphics.log、shop_report.json、shop_regression.log、shop_full_level.log。

复跑：
Godot --path . -- --shop-test
Godot --headless --path . -- --rules
Godot --headless --path . -- --test-drive --clean

测试使用独立 shop_verification.json 或 verification.json；同一存档的测试不要并发运行。

## 主要文件

data/equipment.json：九件商品与价格、品质、图标、评语。
scripts/game_session.gd：交易、存档事务、灵品解锁接口。
scripts/shop_view.gd：灯市布局与购买详情。
scripts/equipment_icon.gd / equipment_glow.gdshader：共享品质光效。
scripts/equipment_tooltip.gd / paper_border.gd：纸卷悬停说明与装饰。
art/shop/market_background.png：原创背景，内置 image_gen 生成，提示词见同目录 BACKGROUND_PROMPT.txt。
art/shop_equipment_v2/：用户确认的六张透明装备图，原始提示词保留。

防具于 2026-11-24 接入独立装备槽。铜纹护甲为凡品，售价 28 灵砂、生命上限 +24。流云银甲为良品，售价 56 灵砂、生命上限 +40。归明金甲为灵品，售价 108 灵砂、生命上限 +60，沿用云顶崖口的灵品解锁条件。原有旅程读取时补入修灯布衣，换装沿用当前生命值的处理规则。

art/shop_armor/ 使用用户确认的国风卡通防具（来源为 art/shop_armor_beast_review/level_v4/）。铜甲保留竹叶、竹节与山纹，银甲保留潮纹、鳞片、贝壳与珍珠，金甲保留羽翎、祥云与小琥珀，三套均无完整灯笼嵌入。价格、生命加成、装备 ID、存档兼容和灵品解锁条件沿用原值。

局内使用完整防具角色帧，覆盖上身、肩臂、腰腿与鞋靴。assets/characters/hero/armor/ 保存三套防具各 42 帧，共 126 帧；art/hero_armor/source/ 保存内置 image_gen 制作的原始动作图，提示词见 art/hero_armor/prompts.json。tools/build_armor_skins.py 逐格提取、等比例归一化并按原姿势的脚底对齐，data/armor_skins.json 保存帧路径和握持点，人工校准值见 data/armor_skin_anchor_overrides.json。

scripts/armor_visual.gd 直接跟随原 Sprite2D 的动作帧，绘制整张穿戴外观，同时通过 self_modulate 隐藏原人物画面，避免旧上衣、裤装、绑腿和鞋靴透出。原 Sprite2D 的动作时钟、变换、朝向、物理与脚底锚点继续使用。武器独立跟随整套外观的握持点，手掌遮挡也取自新穿戴帧。换回修灯布衣时恢复原人物。防具和武器继承同一人物节点的转向、缩放、显隐、受伤闪烁与死亡淡出。

装备栏和营地通过 scripts/equipped_hero_portrait.gd 复用局内相同的整套防具与武器，装备栏人物预览同时放大。

防具验证从正常项目入口传入 `-- --armor-test`。图形模式检查 42 个姿势的左右朝向，核对整套帧完整、旧人物画面隐藏、手掌不引用旧袖口、脚底对齐及渲染后的鞋靴确实改变；同时保留原动作贴图、肢体变换和物理锚点的对照。另覆盖三套防具 × 四种武器 × 42 姿势 × 左右朝向的 1,008 种握持组合。

局内覆盖三套防具 × 三关的九种组合，检查左右跑动、二段跳、空中普攻、左右三段普攻、四个主动技能、可移动金身、受伤闪烁、卸甲与重新装备，逐物理帧核对整套穿戴、武器、姿势、变换和显隐同步，实际核对攻击扣血。坠日斩化为斩击时，整套人物随身体一起隐藏，落地后一起恢复。测试使用完整穿戴的验收标准，不再将“旧鞋靴像素不变”当作通过条件。

验证使用独立 armor_verification.json，结果与截图输出到 validation/feedback_20261124_playtest/。加传 `--armor-record` 可记录九种组合的局内动作帧，用于生成动作对照预览。测试不修改正式 journey.json。

此前局部衣料贴甲版本的 540 项检查结果保留在 validation/armor/approved_v4/，不作为完整穿戴版本的验收结果。完整穿戴图形验证见 validation/feedback_20261124_playtest/runtime.log，2026-11-25 无窗口回归见 validation/feedback_20261125_playtest/armor_report.json（64 项、0 失败）。

2026-11-24 完整穿戴图形验证：574 项检查，0 失败。九种关卡与防具组合累计检查 16,389 个物理帧，均覆盖左右朝向、实际攻击伤害和坠日斩期间整套身体显隐；252 个穿戴姿势视图与 1,008 种武器握持组合通过。布衣武器回归另有 22 项通过。三关动作对照为 combat-comparison.webp，装备栏、营地和姿势总览截图保留在同一验证目录。素材生成提示词见 art/hero_armor/prompts.json。
