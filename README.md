# 归灯记 · 山海归途

Godot 4.7.2 / GDScript 单机项目，版本 `0.2.1-dev.20261128`。包含青竹山径、沉灯海渊、云顶归灯三关，以及角色独立的三个存档槽。

新建档可选阿烁（长棍）或绛禾（剑）。阿烁原有成长、技能与装备保持原样；绛禾首版包含待机、背剑/持剑跑动、二段跳、拔收剑、地面三连、空中挥剑、地面/空中受击。绛禾可更换装备、技能、灯印和觉醒后续开发。已有霜枝档仍按霜枝加载。

## 启动

用 Godot 项目管理器导入本目录 `project.godot`，按 F5。主入口 `scenes/main.tscn`，无需 Python、网络或第三方插件。

```powershell
& 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --path 'C:\Users\liwen\Desktop\Lanternbound\guidengji_game_v1'
```

也可运行 `Start-Game.ps1 -GodotPath '引擎路径'`，加 `-Editor` 打开编辑器。

## 操作与存档

- A/D 或方向键：移动；K：跳跃，腾空再按一次二段跳。
- 绛禾 J：点按衔接三段剑击；空中 J 挥剑，每次腾空一次。起跳可取消出招，静止一段时间后自动收剑。
- E：机关交互；云顶 S+K：下穿单向云台；W：进入胜利传送门。
- B/C：人物面板；V：能力面板；Esc：暂停。
- 阿烁保留 J 普攻和 U/I/O/L/H 原有技能、觉醒及解锁条件。

启动先选档。空槽进入角色选择；已占用槽继续其原角色。等级、经验、灵砂、关卡解锁、任务、灯盏及结算随槽独立保存。每次重新进关仍遵循原有入口和本次运行安全落点规则。

正式存档位于 `%APPDATA%\Godot\app_userdata\归灯记\`。旧 `journey.json` 的阿烁旅程沿用现有迁移机制接入 `saves/slot_01.json`，原文件保留。不要删除该目录来重置开发环境。

## 维护

`scripts/` 为运行代码，`data/` 为玩法配置，`scenes/` 为主场景，`assets/` 和 `art/` 为当前运行所需资源；`.godot/` 是自动重建的缓存。

[绛禾接入与验收说明](docs/JIANGHE_DEVELOPMENT.md) 记录文件、接口、参数、存档约束及验收范围；[最终验收结果](docs/ACCEPTANCE_RESULT.json) 记录检查数量和证据位置。

旧测试、预览、生成源图、废弃候选和历史方案已清理。验收脚本、日志与截图在工程外 `../.backups/pre-jianghe-cleanup-20261128/qa/`，游戏不依赖该目录。

清理前 Git 回退点：`backup/pre-jianghe-cleanup-20261128`（`d5935a0`）。未入库的候选和正式存档另有经 SHA256 校验的外部回退包，详见接入说明。
