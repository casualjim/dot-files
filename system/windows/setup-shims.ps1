#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

mise reshim
if ($LASTEXITCODE -ne 0) { throw "mise reshim failed (exit $LASTEXITCODE)." }

# Ask mise so MISE_DATA_DIR, MISE_SHIMS_DIR and settings.shims_dir are respected.
$doctor = mise doctor --json
if ($LASTEXITCODE -ne 0) { throw "mise doctor --json failed (exit $LASTEXITCODE)." }
$shims = ($doctor | ConvertFrom-Json).dirs.shims
if (-not $shims -or $shims.Contains('[redacted]') -or $shims.Contains(';') -or
    -not [IO.Path]::IsPathFullyQualified($shims)) {
    throw 'mise did not report a usable shims directory; user Path was not changed.'
}

# Preserve unexpanded variables and the registry value type in the user's Path.
$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
try {
    $userPath = $key.GetValue('Path', $null, 'DoNotExpandEnvironmentNames')
    $kind = if ($null -eq $userPath) { 'String' } else { $key.GetValueKind('Path') }
    $normalizedShims = $shims.Replace('/', '\').TrimEnd('\')
    foreach ($entry in ($userPath -split ';')) {
        $dir = $entry.Trim().Trim('"')
        if ($kind -eq 'ExpandString') { $dir = [Environment]::ExpandEnvironmentVariables($dir) }
        if ($dir.Replace('/', '\').TrimEnd('\') -eq $normalizedShims) { return }
    }

    $newPath = if ($userPath) { "$shims;$userPath" } else { $shims }
    $key.SetValue('Path', $newPath, $kind)
} finally {
    $key.Dispose()
}

# Tell Explorer and other interested apps to pick up the new user environment.
Add-Type -Namespace DotFiles -Name NativeMethods -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg, IntPtr wParam,
    string lParam, uint flags, uint timeout, out UIntPtr result);
'@
$result = [UIntPtr]::Zero
[void][DotFiles.NativeMethods]::SendMessageTimeout([IntPtr]0xffff, 0x1a, [IntPtr]::Zero,
    'Environment', 2, 1000, [ref]$result)
Write-Host 'Added mise shims to your user Path. Restart Windows Terminal and other open apps to pick it up.'
