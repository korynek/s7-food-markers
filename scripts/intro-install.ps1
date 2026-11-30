# Optional, independent of the mod: skips the Ubisoft and Blue Byte intro videos by patching the main
# menu script inside YOUR Interface.bba. Run with the game closed.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\intro-install.ps1 [-GamePath "<game folder>"]
param([string]$GamePath)
. (Join-Path $PSScriptRoot "common.ps1")
$GamePath = Resolve-GamePath $GamePath
Assert-Ready
$name = "Interface.bba"
$gameFile = Join-Path $GamePath "Base\BBA\$name"
$bak = Save-Backup $gameFile $name
Assert-Replaceable $gameFile $name

$entry = "Script\local\menu\panel\menu\sectionMenus\mainMenu.lua"
$src = Join-Path $Data "work\interface_src"
if (Test-Path -LiteralPath $src) { Remove-Item -LiteralPath $src -Recurse -Force }
Invoke-Py (Join-Path $Tools "bba_unpack.py") $bak $src --only "sectionMenus\mainMenu.lua" | Out-Null
$patched = Join-Path $Data "work\mainMenu_nointro.lua"
Invoke-Py (Join-Path $Tools "intro_patch.py") (Join-Path $src $entry) $patched

$built = Join-Path $Data "build\$name"
New-Item -ItemType Directory -Force (Split-Path $built) | Out-Null
Invoke-Py (Join-Path $Tools "bba_patch.py") $bak $built --override "$entry=$patched"
Test-Built $built @{ $entry = $patched } "sectionMenus\mainMenu.lua"
Install-Built $gameFile $built $name
