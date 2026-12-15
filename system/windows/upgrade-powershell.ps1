$ErrorActionPreference = 'Stop'

# Run this from inbox Windows PowerShell so this script doesn't hold pwsh.exe open.
winget.exe upgrade --id Microsoft.PowerShell --exact --source winget --disable-interactivity --accept-package-agreements
switch ($LASTEXITCODE) {
    0 { return }
    -1978335189 { return } # 0x8A15002B: no applicable update (already current).
    default { throw "WinGet could not upgrade PowerShell (exit $LASTEXITCODE). Close open PowerShell 7 sessions and retry from Windows PowerShell." }
}
