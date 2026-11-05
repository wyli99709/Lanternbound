param([string]$GodotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$logDirectory = Join-Path $PSScriptRoot 'validation\dragon_charge_fix'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
$steps = @(
    @{Name='contracts'; Script='res://tests/dragon_skills.gd'; Flags=@('--sea-preview'); Result='DRAGON RESULT 56 checks; failures=\[\]'},
    @{Name='sea_checks'; Flags=@('--sea-test'); Result='SEA RESULT 31 checks; failures=\[\]'},
    @{Name='boss_input'; Flags=@('--sea-preview','--sea-boss'); Result='BOSS INPUT PASS'}
)
foreach ($step in $steps) {
    $logPath = Join-Path $logDirectory ($step.Name+'.log')
    $engineArguments = @('--headless','--fixed-fps','60','--quit-after','20000','--path',$PSScriptRoot,'--log-file',$logPath)
    if ($step.ContainsKey('Script')) { $engineArguments += @('--script',$step.Script) }
    & $enginePath @engineArguments -- @($step.Flags)
    if ($LASTEXITCODE -ne 0) { throw ($step.Name+' failed') }
    if (Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|^ERROR:|DRAGON FAIL|SEA FAIL|BOSS INPUT death') { throw ($step.Name+' produced errors; see '+$logPath) }
    if (-not (Select-String -LiteralPath $logPath -Pattern $step.Result)) { throw ($step.Name+' did not finish') }
}
Write-Output 'Dragon skill validation passed. Saves and logs are isolated in validation/.'
