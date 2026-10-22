param(
    [Parameter(Mandatory=$true)][string]$GodotPath,
    [switch]$Editor
)
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $GodotPath).Path
if ($Editor) {
    & $enginePath --path $PSScriptRoot --editor
} else {
    & $enginePath --path $PSScriptRoot
}
