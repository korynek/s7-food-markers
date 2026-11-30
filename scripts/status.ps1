# Shows what is installed in YOUR copy of the game. Changes nothing.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\status.ps1 [-GamePath "<game folder>"]
param([string]$GamePath)
. (Join-Path $PSScriptRoot "common.ps1")
$GamePath = Resolve-GamePath $GamePath
foreach ($name in "Maps.bba", "Interface.bba") {
    $cur = Get-Sha (Join-Path $GamePath "Base\BBA\$name")
    $state = Get-StateFile $name
    $mine = if (Test-Path -LiteralPath $state) { (Get-Content -LiteralPath $state).Trim() } else { "" }
    $what = if ($cur -eq $KnownOriginal[$name]) { "original" } elseif ($cur -eq $mine) { "installed by this tool" } else { "unknown (not original, not from this tool)" }
    Write-Host ("{0,-14} {1}" -f $name, $what)
}
