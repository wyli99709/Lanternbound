param(
    [string]$GodotPath = 'D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe',
    [ValidateSet('Saves', 'Interactions', 'Visible', 'Regression', 'All')]
    [string]$Check = 'All'
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $GodotPath).Path
$validation = Join-Path $PSScriptRoot 'validation/ranged'
$run = Join-Path $validation ('logs/' + [DateTime]::UtcNow.ToString('yyyyMMdd_HHmmss_fff'))
$official = Join-Path $env:APPDATA 'Godot/app_userdata/归灯记'
$officialFiles = @('journey.json','journey.json.bak','presentation.json')

function Get-SaveHashes {
    foreach ($name in $officialFiles) {
        $path = Join-Path $official $name
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            "$name $((Get-FileHash -LiteralPath $path).Hash)"
        } else {
            "$name absent"
        }
    }
}

function Invoke-Check($Name, $Project, $Options, $UserArgs, $Marker) {
    $log = Join-Path $run "$Name.log"
    Write-Host "=== $Name ==="
    & $engine --path $Project --log-file $log @Options -- @UserArgs
    if ($LASTEXITCODE -ne 0) { throw "$Name exited $LASTEXITCODE. See $log" }
    $errors = Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|^ERROR:|\bFAIL\b' |
        Where-Object { $_.Line -notmatch 'Failed to read the root certificate store' }
    if ($errors) { throw "$Name produced errors. See $log" }
    if ($Marker -and !(Select-String -LiteralPath $log -Pattern $Marker -Quiet)) {
        throw "$Name did not report completion. See $log"
    }
}

New-Item -ItemType Directory -Path $run -Force | Out-Null
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$before = @(Get-SaveHashes)
$before | Set-Content -LiteralPath (Join-Path $run 'official-before.txt')
try {
    $env:APPDATA = Join-Path $run 'appdata'
    $env:LOCALAPPDATA = Join-Path $run 'localappdata'
    New-Item -ItemType Directory -Path $env:APPDATA, $env:LOCALAPPDATA -Force | Out-Null
    Invoke-Check 'import' $PSScriptRoot @('--headless','--editor','--import') @() ''
    if ($Check -in @('Saves','All')) {
        Invoke-Check 'save_slots' $PSScriptRoot @('--headless') @('--save-slots-test') 'SAVE SLOTS RESULT'
        Invoke-Check 'save_slots_restart' $PSScriptRoot @('--headless') @('--save-slots-restart') 'SAVE SLOTS RESULT'
    }
    if ($Check -in @('Interactions','All')) {
        Invoke-Check 'interactions' $PSScriptRoot @('--headless','--fixed-fps','60','--quit-after','6200') @('--ranged-test') 'RANGED RESULT'
    }
    if ($Check -in @('Visible','All')) {
        Invoke-Check 'visible' $PSScriptRoot @('--fixed-fps','60','--resolution','1280x720','--quit-after','6200') @('--ranged-visible') 'RANGED RESULT'
    }
    if ($Check -in @('Regression','All')) {
        # Existing regression scripts use fixed res://validation paths. A local
        # project copy gives them their own reports and test saves.
        $project = Join-Path $run 'regression_project'
        New-Item -ItemType Directory -Path $project -Force | Out-Null
        $folders = @('art','assets','data','scenes','scripts','tests')
        foreach ($folder in $folders) {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $folder) -Destination (Join-Path $project $folder) -Recurse
        }
        foreach ($file in @('project.godot','default_bus_layout.tres')) {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $project
        }
        New-Item -ItemType Directory -Path (Join-Path $project 'validation') | Out-Null
        Invoke-Check 'regression_import' $project @('--headless','--editor','--import') @() ''
        Invoke-Check 'rules' $project @('--headless','--quit-after','1800') @('--rules') 'RULES:'
        Invoke-Check 'feedback' $project @('--headless','--fixed-fps','60','--quit-after','3600') @('--feedback-test') 'FEEDBACK CHECKS'
        Invoke-Check 'animation_preview' $project @('--fixed-fps','60','--quit-after','1800') @('--anim-preview') 'ANIM PREVIEW done'
        Invoke-Check 'weapons' $project @('--headless','--fixed-fps','60','--quit-after','3600') @('--weapon-test') 'WEAPONS:'
        Invoke-Check 'armor' $project @('--headless','--fixed-fps','60','--quit-after','24000') @('--armor-test') 'ARMOR RESULT'
        Invoke-Check 'progress' $project @('--headless','--fixed-fps','60','--quit-after','9000') @('--progress-test') 'PROGRESS RESULT'
    }
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $after = @(Get-SaveHashes)
    $after | Set-Content -LiteralPath (Join-Path $run 'official-after.txt')
    if (Compare-Object $before $after) { throw 'An official save hash changed during verification.' }
}
Write-Output ("Checks complete. Logs: " + $run)
