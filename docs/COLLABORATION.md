# 双人协作操作说明

共享仓库：https://github.com/wyli99709/Lanternbound

当前游戏基线：`v0.2.0-dev.20261103`，Godot **4.7.2**。网页用于查看历史、讨论改动和合并 PR；两个人在各自电脑上的完整工程中开发与试玩。

## 第一次取得工程

仓库所有者继续使用现有本地工程；队友接受仓库邀请后，在自己选择的工作目录打开终端执行：

```sh
git clone https://github.com/wyli99709/Lanternbound.git
cd Lanternbound
```

然后用 Godot 导入这个目录中的 `project.godot`。首次导入会重新生成缓存，素材已经随 Git 保存。网页的 Download ZIP 适合查看快照；持续协作使用 clone，保留 Git 历史与远程连接。

正式玩家存档与序章观看状态各自保存在本机 `user://`，不会随仓库同步。

## 每次开始新任务

先保存编辑器中的文件，并把旧任务的修改提交在原任务分支上。工作区没有未提交内容后：

```sh
git switch main
git pull --ff-only origin main
git switch -c codex/task-name
```

把 `codex/task-name` 换成此次任务的名字，例如 `codex/map-route` 或 `codex/shrimp-ai`。两人使用不同任务分支。分支切换会改变当前工程目录的文件内容；切换前停止游戏并关闭或重新加载 Godot，避免编辑器把旧内容写回。

## 保存并上传自己的改动

在工程目录打开终端，先用 `git status` 检查文件，再执行：

```sh
git add -A
git commit -m "说明这次完成的改动"
git push -u origin codex/task-name
```

Commit 只保存本地版本；Push 才上传。进行中的功能也可以提交并上传到自己的任务分支，尚未合并的任务不会改变 `main`。本项目继续排除 `.godot/`、`validation/`、`build/` 和临时文件；`.uid` 与纹理 `.import` 设置需要保留。

## 在网页合并

在仓库网页打开 Pull requests → New pull request，确认：

```text
base: main  ←  compare: codex/task-name
```

说明改动与局部验证方法，请另一人检查。需要试玩时，另一人先保存自己任务，再 fetch 并切到该任务分支检查。确认后在网页合并 PR。合并更新的是 GitHub 的 `main`；两人随后在本地切回 `main` 并执行 `git pull --ff-only origin main`，再从最新共同版本建立下一项任务分支。

不要用强制推送覆盖共同历史。出现“main 已分叉”时先检查分支和提交，不通过强制覆盖来消除提示。

## 自己没做完，main 已经更新

保持在自己的任务分支，保存文件并提交当前工作，然后：

```sh
git fetch origin
git merge origin/main
```

这把最新共同版本合入自己的任务分支。解决冲突、检查受影响区域后，再 push。单纯在任务分支执行 pull，不会自动带入其他分支上已合入 `main` 的工作。

## 发生冲突

由当前任务分支的作者处理，并请相关改动的作者解释意图。用 `git status` 查看冲突文件，编辑最终内容并删除冲突标记，再：

```sh
git add 冲突文件的路径
git commit
git push
```

文本冲突需要理解双方功能后整理；“全部保留”可能造成重复变量或重复执行。图片冲突需要选择一份或重新制作最终图片。`.tscn` / `.tres` 的节点和引用整理后，要在 Godot 中检查相关场景。没有文字冲突也需要检查功能之间的配合。

如果合并前工作区干净、修改均已提交，可用 `git merge --abort` 取消尚未完成的合并。不要丢弃未提交工作来消除冲突。

## 验证与版本

日常只验证本次修改及直接受影响的区域。局部验证入口为 `Run-UpdateValidation.ps1`；`Run-SeaValidation.ps1` 默认也是局部检查。无需每次从第一关完整跑到第二关。

共同版本达到一个可回退节点时再创建版本标签。`VERSION.txt` 和 [版本记录](VERSION_HISTORY.md) 记录版本范围；GitHub 的 Commits 查看全部提交，Tags 查看里程碑。历史标签定位当时的内容，保持不移动。
