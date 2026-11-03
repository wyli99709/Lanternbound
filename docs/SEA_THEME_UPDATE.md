# 海渊装备与归灯演出更新

2026-10-31。仅处理海渊主题命名、第二盏灯和通关演出。

| 装备 | 新名称 | 新评语 |
|---|---|---|
| 原镇雾竹杖 | 镇潮玄杖 | 海潮再凶，也得给这根杖让路。 |
| 原雾渡平安结 | 沧海平安结 | 结能镇住风浪，断崖还得自己跳。 |

名称和评语统一来自 data/equipment.json，灯市卡片、详情、行囊、装备提示均同步。保留 mist_staff / mist_peace_knot 内部 ID，原有存档、购买、强化、持武器外观兼容；数值、价格和品质保持。

海渊灯重新生成：贝壳冠、螭龙纹、青蓝琉璃灯身与珍珠灯芯。图鉴、三灯长卷、归位飞灯与结算灯台共用 assets/sea/lamp_02_sea.png。背景 assets/sea/homecoming_sea.png 为海边黄昏灯台、潮汐与归舟，与第一关归灯构图相近，场景主题不同。

第二关流程改为：Boss 倒下 → 长卷展开 → 海渊灯飞入第二格 → 海边灯台重明 → 海渊主题通关结算。共用第一关的演出组件，通过 index 区分章节；不再用五秒程序圆柱灯和普通提示弹窗替代归灯演出。第一关保持原灯与原背景。结算提供三灯长卷、灯市、回望海渊、返回地图；Enter 跳过演出，W 返回地图，保存失败可重试且不重复奖励。

验证：tests/sea_theme.gd 19 项、tests/ending.gd 28 项均通过。实际运行截图见 validation/sea/theme_result.png、theme_scroll.png、theme_shop.png、theme_codex.png；另检查 960×540 和 1920×1080 结算截图。测试使用独立存档，未修改正式旅程。

素材通过 imagegen 生成，原图不经离线修改直接复制。源目录 C:/Users/liwen/.codex/generated_images/01a186c6-5d3a-7940-b8bf-b8f74e0555be/：

- 海渊灯：exec-b4aa5a82-8a8f-4fa0-b76e-258b0eca34cf.png，参考第一盏灯匹配绘制风格，生成独立海洋主题造型，透明背景。
- 海边归灯：exec-ff72576a-baae-4267-a9c4-28ff6e4587f7.png，参考第一关结算构图生成海边场景，左侧灯龛与人物站位、右侧文案留白。

复核入口：Godot --path 项目目录 --fixed-fps 60 -- --sea-preview --sea-theme。正常运行不带这些测试参数。assets 沿用项目忽略规则，复制工程需包含新增两张 PNG。
