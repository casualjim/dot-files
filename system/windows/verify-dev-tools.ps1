#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

# Check the same environment that mise gives agents. Do not read or alter any secrets.
foreach ($exe in 'fnox.exe', 'age.exe', 'age-keygen.exe', 'age-plugin-tag.exe',
    'age-plugin-yubikey.exe', 'gopass.exe', 'gpg.exe', 'podman-compose.exe') {
    mise exec -- where.exe $exe | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Windows bootstrap could not find $exe in the mise environment." }
}
Write-Host 'Verified fnox, age plugins, GnuPG, gopass, and Podman Compose on the mise Path.'
