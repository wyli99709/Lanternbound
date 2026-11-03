# 海底素材记录

使用内置 imagegen 生成或修改；原始像素直接复制到 assets/sea，运行时 AtlasTexture 裁框，没有离线抠图重绘。

原始文件目录：`C:/Users/liwen/.codex/generated_images/01a186c6-5d3a-7940-b8bf-b8f74e0555be/`。

| 项目文件 | 生成源文件 | SHA256 |
|---|---|---|
| `background.png` | `exec-95ad42be-6510-49f5-9566-b5d7a354b411.png` | `e75a3f220988ae347aaf71815eb540c17b38dd463e05771aae140d110ea0d542` |
| `crab.png` | `exec-cc7b21e9-89e4-4bf7-9b2a-44546cef58a3.png` | `04de89bf51987d0309d066d0987426d5743e230d07359ba004165f605274b167` |
| `shrimp.png` | `exec-d8608127-27f8-4634-8934-d9ccee326163.png` | `64f38202d916a90159f1ce5163a33b7efe5f0c7de2d64e8feed4e629e7fcd4ac` |
| `caster.png` | `exec-d17787b5-5b31-48e9-aa66-d0f7f6270202.png` | `21c3b5b9f5502af280d79e9240053f8dba84c3f244cb191a91c417fa1b954c0f` |
| `dragon.png` | `exec-e44b1422-74d2-44bb-b0de-8a211b74f8f0.png` | `b885a056b665b4b62a173372cecc078a5f531d43df7ba72088e37eb98d8ee9ab` |
| `terrain.png` | `exec-c533a724-2245-494a-8b7f-04ddd1dd5562.png` | `c88be7ba743ffe94e5d0e85ed61e39ff80d7651ad2677fa2d57ccca65c9e5f4d` |
| `tidal_spin.png` | `exec-711205d4-a2bb-4bad-a927-a7d63e5fee90.png` | `9582cd0d9408b51d3db3d282b8f1a78ab63930a838306ace76ffb514a45dfec1` |

风格约束：与原主人公一致的国风手绘 Q 版、清晰剪影和克制细节。背景为蓝色海底沉船与遗宫，禁用第一关山径竹林。怪物分别为青蓝潮甲蟹、橙红巡潮虾兵、青色潮汐鱼卫。螃蟹按最终要求去掉下方眼睛，只保留上方两只眼柄眼。Boss 为非人形青蓝螭龙，四姿态；地形为珊瑚岩、遗宫石台、船板、海底牌楼、珊瑚贝壳与气泡台。

如替换小怪，保持透明 PNG，并同步 `regions.json` 的像素裁框；角色脚点由裁框下沿自动对齐。缩放高度在 sea_enemy.gd 的 height 字典。背景可直接替换 background.png。平台与 Boss 图集更换需同步对应 regions.json 的子框，碰撞由关卡几何控制。
