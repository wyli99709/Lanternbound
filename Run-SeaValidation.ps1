param([string]$GodotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe',[switch]$Full)
$ErrorActionPreference = 'Stop'
if (-not $Full) {
    & (Join-Path $PSScriptRoot 'Run-UpdateValidation.ps1') -GodotPath $GodotPath
    return
}
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$logDirectory = Join-Path $PSScriptRoot 'validation\sea'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
$steps = @(
    @{Name='checks'; Flags=@('--sea-test')},
    @{Name='layout'; Flags=@('--sea-preview','--sea-layout')},
    @{Name='route'; Flags=@('--sea-preview','--sea-route')},
    @{Name='lower_route'; Flags=@('--sea-preview','--sea-route','--sea-low-route')},
    @{Name='feedback'; Script='res://tests/sea_playtest.gd'; Flags=@('--performance-probe')},
    @{Name='boss_input'; Flags=@('--sea-preview','--sea-boss')}
)
foreach ($step in $steps) {
    $logPath = Join-Path $logDirectory ($step.Name + '.log')
    $engineArguments = @('--headless','--fixed-fps','60','--quit-after','20000','--path',$PSScriptRoot,'--log-file',$logPath)
    if ($step.ContainsKey('Script')) { $engineArguments += @('--script',$step.Script) }
    $arguments = $engineArguments + @('--') + $step.Flags
    & $enginePath @arguments
    if ($LASTEXITCODE -ne 0) { throw ($step.Name + ' failed') }
    $errors = Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|^ERROR:|^SEA FAIL|^LAYOUT FAIL|^PLAYTEST FAIL|^ROUTE FAIL|^ROUTE died|BOSS INPUT death'
    if ($errors) { throw ($step.Name + ' produced errors; see ' + $logPath) }
    $resultPattern = switch ($step.Name) {
        'checks' {'SEA RESULT 84 checks; failures=\[\]'}
        'layout' {'LAYOUT RESULT 59 checks; failures=\[\]'}
        'route' {'ROUTE PASS eight distinct sections'}
        'lower_route' {'ROUTE PASS lower wreck detour'}
        'feedback' {'PLAYTEST RESULT 12 UI and camera checks; failures=\[\]'}
        'boss_input' {'BOSS INPUT PASS'}
    }
    if (-not (Select-String -LiteralPath $logPath -Pattern $resultPattern)) { throw ($step.Name + ' did not finish its verification') }
}
Write-Output 'Sea checks passed. Fixtures use validation/sea and validation/performance saves; formal journey save is untouched.'
