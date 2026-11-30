# Puts the original Maps.bba back into YOUR copy of the game. Run with the game closed.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\mod-uninstall.ps1 [-GamePath "<game folder>"]
param([string]$GamePath)
. (Join-Path $PSScriptRoot "common.ps1")
$GamePath = Resolve-GamePath $GamePath
Assert-Ready
Restore-Original (Join-Path $GamePath "Base\BBA\Maps.bba") "Maps.bba"
