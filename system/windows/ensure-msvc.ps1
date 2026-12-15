#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

$installerDir = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer'
$vswhere = Join-Path $installerDir 'vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere -PathType Leaf)) {
    throw 'Visual Studio Installer is missing. WinGet must install Visual Studio Build Tools first.'
}

function Get-BuildToolsInstallPath([string[]] $Requires) {
    # Match the current stable WinGet package, not a side-by-side VS 2022 installation.
    $query = @('-products', 'Microsoft.VisualStudio.Product.BuildTools', '-version', '[18.0,)', '-latest', '-property', 'installationPath')
    if ($Requires) { $query += @('-requires') + $Requires }
    & $vswhere @query
    if ($LASTEXITCODE -ne 0) { throw "vswhere failed (exit $LASTEXITCODE)." }
}

$installPath = Get-BuildToolsInstallPath
if (-not $installPath) { throw 'Visual Studio Build Tools 2026 or later was not found after the WinGet package step.' }

$target = if ('ARM64' -in @($env:PROCESSOR_ARCHITECTURE, $env:PROCESSOR_ARCHITEW6432)) { 'ARM64' } else { 'x86.x64' }
$components = @(
    'Microsoft.VisualStudio.Workload.VCTools'
    "Microsoft.VisualStudio.Component.VC.Tools.$target"
    'Microsoft.VisualStudio.Component.Windows11SDK.26100'
)
if ((Get-BuildToolsInstallPath $components) -eq $installPath) { return }

$installerArgs = @('modify', '--installPath', "`"$installPath`"", '--quiet', '--norestart')
foreach ($component in $components) { $installerArgs += @('--add', $component) }
$installer = Start-Process -FilePath (Join-Path $installerDir 'setup.exe') -ArgumentList $installerArgs -Verb RunAs -Wait -PassThru
if ($installer.ExitCode -eq 3010) {
    Write-Warning 'Restart Windows before using the C++ build tools.'
    return
}
if ($installer.ExitCode -ne 0) { throw "Visual Studio Installer failed (exit $($installer.ExitCode))." }
if ((Get-BuildToolsInstallPath $components) -ne $installPath) {
    throw 'Visual Studio Installer finished, but the requested MSVC workload or Windows SDK is missing.'
}
