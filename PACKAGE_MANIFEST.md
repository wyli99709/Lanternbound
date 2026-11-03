# 历史试玩包清单（2026-10-23）

本文件仅记录当时交付的压缩包，不代表当前源码版本。当前版本为 `0.2.0-dev.20261103`，以根目录 `VERSION.txt` 和 `docs/VERSION_HISTORY.md` 为准。本次版本保存没有重新生成此压缩包或独立 EXE。

## 包信息

```text
文件名：Guidengji_Team_2026-10-23_703b841.zip
包内根目录：guidengji_game/
代码基线：703b841
Git 标签：w-exit-fix
打包日期：2026-10-23
引擎：Godot 4.7.2
```

## 包内文件

| 路径 | 内容 | 数量 |
| --- | --- | --- |
| `project.godot` | Godot 工程入口，主场景 `scenes/main.tscn` | 1 |
| `export_presets.cfg` | Windows Desktop 导出预设 | 1 |
| `Start-Game.ps1` | 本机启动脚本 | 1 |
| `README.md` | 现有技术说明 | 1 |
| `IMPLEMENTATION_NOTES.md` | 实现记录 | 1 |
| `TEAM_GUIDE.md` | 给队友的玩法、技能、经济、素材位置说明 | 1 |
| `VERSION.txt` | 版本快照 | 1 |
| `PACKAGE_MANIFEST.md` | 本清单 | 1 |
| `scenes/` | 主场景及导入文件 | 6 |
| `scripts/` | 全部 GDScript、`.uid`、跑动 shader | 38 |
| `data/` | 7 个 JSON 数据文件 | 7 |
| `assets/` | 角色、环境、UI、原始图集、素材清单 | 87 |
| `art/` | 三灯、青竹护符、竹简图鉴、通关光柱 | 23 |

打包前白名单文件共 **168 个**，约 **18.84 MB**；加入本清单后共 **169 个**。压缩后体积以实际 zip 为准。

## 不包含

| 路径 | 原因 |
| --- | --- |
| `.godot/` | 本机导入缓存，约 43 MB；首次导入自动生成 |
| `validation/` | 验证截图和日志，约 33 MB；不是运行必需 |
| `.git/` | 工程快照不附带版本库 |
| `tests/` | 开发测试脚本，不是运行必需 |
| `Run-Validation.ps1` | 依赖 `tests/` 和 `validation/` |
| `build/` | 没有随包 EXE |
| 空的模板目录 | `export_templates/`、`feature_templates/` 等为空 |

## 校验

- `project.godot` 的 `run/main_scene` 指向 `res://scenes/main.tscn`；
- `scenes/main.tscn`、全部 `scripts/*.gd`、`data/*.json`、`assets/`、`art/` 均在包内；
- 首次导入 Godot 后，`.godot/` 会由引擎自动生成；
- 未在包内运行整轮游戏测试；只做文件完整性和导入检查。

外部 SHA256 校验文件与 zip 放在同一目录。
