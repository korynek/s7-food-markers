# Puts the original Interface.bba back into YOUR copy of the game (intro videos play again). Game closed.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\intro-uninstall.ps1 [-GamePath "<game folder>"]
param([string]$GamePath)
. (Join-Path $PSScriptRoot "common.ps1")
$GamePath = Resolve-GamePath $GamePath
Assert-Ready
Restore-Original (Join-Path $GamePath "Base\BBA\Interface.bba") "Interface.bba"
