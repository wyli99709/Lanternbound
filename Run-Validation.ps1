param([Parameter(Mandatory=$true)][string]$GodotPath)
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
$steps = @(
    @{Name='feedback'; Args=@('--','--feedback-test')},
    @{Name='animation_preview'; Args=@('--','--anim-preview')},
    @{Name='rules'; Args=@('--headless','--','--rules')},
    @{Name='playthrough'; Args=@('--','--test-drive')},
    @{Name='playthrough_clean'; Args=@('--','--test-drive','--clean')},
    @{Name='playthrough_replay'; Args=@('--resolution','1920x1080','--','--test-drive','--replay')}
)
foreach ($step in $steps) {
    $logPath = Join-Path $PSScriptRoot ('validation\' + $step.Name + '.log')
	$stepArguments = @('--path',$PSScriptRoot,'--log-file',$logPath) + $step.Args
	$process = Start-Process -FilePath $enginePath -ArgumentList $stepArguments -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw ($step.Name + ' failed with exit code ' + $process.ExitCode) }
    $engineErrors = Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|^ERROR:|^FAIL ' | Where-Object { $_.Line -notmatch 'Failed to read the root certificate store' }
    if ($engineErrors) {
        throw ($step.Name + ' produced engine errors; inspect ' + $logPath)
    }
}
Write-Output 'Verification finished. See validation/*.json and *.log. Tests used verification.json, never journey.json.'
