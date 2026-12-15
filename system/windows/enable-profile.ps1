#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

$startup = $PROFILE.CurrentUserAllHosts
$line = '. (Join-Path $env:APPDATA ''dot-files/profile.ps1'')'
if (Test-Path -LiteralPath $startup) {
    if ($line -in (Get-Content -LiteralPath $startup)) { return }
} else {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $startup) | Out-Null
}
Add-Content -LiteralPath $startup -Value "`r`n$line"
