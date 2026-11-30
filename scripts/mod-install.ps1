# Installs the food mod into YOUR copy of the game: Maps.bba with the mod appended to the map script of
# the skirmish map Moorach and of the 12 campaign missions. Run with the game closed.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\mod-install.ps1 [-GamePath "<game folder>"]
param([string]$GamePath)
. (Join-Path $PSScriptRoot "common.ps1")
$GamePath = Resolve-GamePath $GamePath
Assert-Ready
$name = "Maps.bba"
$gameFile = Join-Path $GamePath "Base\BBA\$name"
$bak = Save-Backup $gameFile $name
Assert-Replaceable $gameFile $name

# extract the original map scripts (small) from the backup
$src = Join-Path $Data "work\maps_src"
if (Test-Path -LiteralPath $src) { Remove-Item -LiteralPath $src -Recurse -Force }
Invoke-Py (Join-Path $Tools "bba_unpack.py") $bak $src --only "Local.lua" | Out-Null

$targets = @("Maps\Skirmish\s00_m12_Moorach\Local.lua")
$targets += Get-ChildItem -LiteralPath (Join-Path $src "Maps\Campaign") -Directory -Filter "c00_*" |
    ForEach-Object { "Maps\Campaign\$($_.Name)\Local.lua" }
if ($targets.Count -ne 13) { throw "Expected 13 map scripts, found $($targets.Count)." }

# map script + CRLF + mod, byte for byte
$mod = [IO.File]::ReadAllBytes((Join-Path $Root "mod\food_mod.lua"))
$out = Join-Path $Data "work\maps_mod"
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Recurse -Force }
$overrides = @{}
$args2 = @()
foreach ($t in $targets) {
    $file = Join-Path $out $t
    New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
    $base = [IO.File]::ReadAllBytes((Join-Path $src $t))
    [IO.File]::WriteAllBytes($file, [byte[]]($base + [byte[]](13, 10) + $mod))
    $overrides[$t] = $file
    $args2 += @("--override", "$t=$file")
}

$built = Join-Path $Data "build\$name"
New-Item -ItemType Directory -Force (Split-Path $built) | Out-Null
Invoke-Py (Join-Path $Tools "bba_patch.py") $bak $built @args2
Test-Built $built $overrides "Local.lua"
Install-Built $gameFile $built $name
