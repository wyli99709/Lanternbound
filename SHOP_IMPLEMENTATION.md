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

data/equipment.json：六件商品与价格、品质、图标、评语。
scripts/game_session.gd：交易、存档事务、灵品解锁接口。
scripts/shop_view.gd：灯市布局与购买详情。
scripts/equipment_icon.gd / equipment_glow.gdshader：共享品质光效。
scripts/equipment_tooltip.gd / paper_border.gd：纸卷悬停说明与装饰。
art/shop/market_background.png：原创背景，内置 image_gen 生成，提示词见同目录 BACKGROUND_PROMPT.txt。
art/shop_equipment_v2/：用户确认的六张透明装备图，原始提示词保留。
