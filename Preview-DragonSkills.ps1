param([string]$GodotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$previewDirectory = Join-Path $PSScriptRoot 'validation\dragon_skills_v2'
New-Item -ItemType Directory -Path $previewDirectory -Force | Out-Null
& $enginePath --path $PSScriptRoot --script res://tools/preview_dragon_skills.gd --log-file (Join-Path $previewDirectory 'interactive.log') -- --sea-preview
if ($LASTEXITCODE -ne 0) { throw 'Dragon skill preview failed; see validation/dragon_skills_v2/interactive.log.' }
