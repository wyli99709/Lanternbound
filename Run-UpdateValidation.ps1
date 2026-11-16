param([string]$GodotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$logDirectory = Join-Path $PSScriptRoot 'validation\maze_opening'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
$steps = @(
    @{Name='routes'; Script='maze_update'; Flags=@('--performance-probe','--maze-routes'); Result='UPDATE RESULT 11 checks; failures=\[\]'},
    @{Name='hazards_hud'; Script='maze_update'; Flags=@('--performance-probe','--maze-test'); Result='UPDATE RESULT 11 checks; failures=\[\]'},
    @{Name='connectors'; Script='maze_update'; Flags=@('--performance-probe','--maze-test','--maze-connectors'); Result='UPDATE RESULT 23 checks; failures=\[\]'},
    @{Name='opening'; Script='opening_update'; Flags=@('--performance-probe','--opening-boot-test'); Result='OPENING RESULT 15 checks; failures=\[\]'}
)
foreach ($step in $steps) {
    $logPath = Join-Path $logDirectory ($step.Name + '.log')
    $arguments = @('--headless','--fixed-fps','60','--quit-after','12000','--path',$PSScriptRoot,'--log-file',$logPath,'--script',('res://tests/'+$step.Script+'.gd'),'--') + $step.Flags
    & $enginePath @arguments
    if ($LASTEXITCODE -ne 0) { throw ($step.Name + ' failed') }
    if (Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|^ERROR:|^UPDATE FAIL|^OPENING FAIL') { throw ($step.Name + ' produced errors') }
    if (-not (Select-String -LiteralPath $logPath -Pattern $step.Result)) { throw ($step.Name + ' did not finish') }
}
Write-Output 'Changed areas only: maze routes, hazards, HUD, connectors, opening. Formal saves and first-view record are untouched.'
