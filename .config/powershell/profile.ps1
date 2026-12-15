# Dot-source from a PowerShell 7 profile. Keep the host's prompt and built-in aliases.
if (-not (Test-Path Function:\mise) -and (Get-Command mise -CommandType Application -ErrorAction Ignore)) {
    (& mise activate pwsh) | Out-String | Invoke-Expression
}

if (Get-Module PSReadLine) {
    Set-PSReadLineOption -MaximumHistoryCount 20000
    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
}

if (-not (Get-Command ll -ErrorAction Ignore)) {
    Set-Alias -Name ll -Value Get-ChildItem
}
