#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

function Initialize-Wsl {
    $wsl = Join-Path $env:SystemRoot 'System32/wsl.exe'
    $platform = Get-CimInstance Win32_OptionalFeature -Filter "Name = 'VirtualMachinePlatform'"
    $platformEnabled = $platform.InstallState -eq 1
    & $wsl --version *> $null
    if ($LASTEXITCODE -eq 0 -and $platformEnabled) { return }

    Write-Host 'Installing WSL 2 for Podman. Windows may ask for administrator approval.'
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        & $wsl --install --no-distribution
        $installExit = $LASTEXITCODE
    } else {
        $installExit = (Start-Process -FilePath $wsl -ArgumentList '--install', '--no-distribution' `
            -Verb RunAs -Wait -PassThru).ExitCode
    }
    if ($installExit -notin 0, 1641, 3010) { throw "WSL installation failed (exit $installExit)." }
    if ($installExit -in 1641, 3010 -or -not $platformEnabled) {
        throw 'WSL setup requires a restart. Restart Windows and rerun mise bootstrap to finish Podman setup.'
    }
}

# WinGet can update the registry Path after bootstrap has already started.
$env:Path = (@($env:Path, [Environment]::GetEnvironmentVariable('Path', 'Machine'),
    [Environment]::GetEnvironmentVariable('Path', 'User')) | Where-Object { $_ }) -join ';'
$podman = (Get-Command podman.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Path
if (-not $podman) {
    throw 'Podman was not found on Path. Reopen PowerShell and rerun mise bootstrap.'
}

# Work with the user's configured provider (WSL by default). Do not switch existing connections.
$json = & $podman machine list --format json
if ($LASTEXITCODE -ne 0) { throw "podman machine list failed (exit $LASTEXITCODE)." }
$machines = @($json | ConvertFrom-Json)
if ($machines.Count -eq 0) {
    $provider = & $podman machine info --format '{{.Host.VMType}}'
    if ($LASTEXITCODE -ne 0) { throw "podman machine info failed (exit $LASTEXITCODE)." }
    if ($provider -eq 'wsl') { Initialize-Wsl }

    $name = 'podman-machine-default'
    & $podman machine init --rootful=false $name
    if ($LASTEXITCODE -ne 0) { throw "podman machine init failed (exit $LASTEXITCODE)." }
} else {
    $machine = $machines | Where-Object Default | Select-Object -First 1
    if (-not $machine -and $machines.Count -eq 1) { $machine = $machines[0] }
    if (-not $machine) {
        throw 'Multiple Podman machines exist with no default detected. Select a default Podman machine connection before rerunning bootstrap.'
    }
    if ($machine.Running) { return }
    $name = $machine.Name
}

& $podman machine start $name
if ($LASTEXITCODE -ne 0) { throw "podman machine start failed for '$name' (exit $LASTEXITCODE)." }
