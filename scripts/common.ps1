# Shared settings and checks, dot-sourced by the other scripts.
# The scripts only read and write files inside YOUR game folder (-GamePath) and inside .\data of this project.
$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot
$Data = Join-Path $Root "data"
$Tools = Join-Path $Root "tools"
$DefaultGamePath = "C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\games\thesettlers7"

# SHA256 of the original archives of The Settlers 7 History Edition 1.12.1395
$KnownOriginal = @{
    "Maps.bba"      = "745A6A535BE9B026557F4588B6F5EB13D4534FB4C400E0297BD96660705934D1"
    "Interface.bba" = "766AE21EF06709309A68FB5BB792B0FD56373C668F02140122EEF181917B0B94"
}

function Get-Sha([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

function Resolve-GamePath([string]$GamePath) {
    if (-not $GamePath) { $GamePath = $env:S7_GAME_PATH }
    if (-not $GamePath) { $GamePath = $DefaultGamePath }
    if (-not (Test-Path -LiteralPath (Join-Path $GamePath "Base\BBA"))) {
        throw "Game folder not found: $GamePath (expected Base\BBA inside). Use -GamePath ""<your game folder>""."
    }
    return $GamePath
}

function Assert-Ready {
    if (Get-Process -Name Settlers7R -ErrorAction SilentlyContinue) { throw "The game is running (Settlers7R). Close it and run the script again." }
    if (-not (Get-Command python -ErrorAction SilentlyContinue)) { throw "Python 3 not found. Install it (for example: winget install Python.Python.3.13)." }
}

function Invoke-Py {
    python -I @args
    if ($LASTEXITCODE) { throw "python $($args[0]) failed (exit $LASTEXITCODE)" }
}

# Copies the original archive out of the game folder once and checks it is the supported version.
function Save-Backup([string]$GameFile, [string]$Name) {
    $dir = Join-Path $Data "backup"
    $bak = Join-Path $dir $Name
    if (Test-Path -LiteralPath $bak) {
        if ((Get-Sha $bak) -ne $KnownOriginal[$Name]) { throw "Backup $bak is damaged (SHA256 differs). Delete it and use 'Verify files' in Ubisoft Connect." }
        return $bak
    }
    if ((Get-Sha $GameFile) -ne $KnownOriginal[$Name]) {
        throw "$GameFile is not the original of version 1.12.1395. If you changed it, use 'Verify files' in Ubisoft Connect first. Other versions are not supported."
    }
    New-Item -ItemType Directory -Force $dir | Out-Null
    Copy-Item -LiteralPath $GameFile -Destination $bak
    if ((Get-Sha $bak) -ne $KnownOriginal[$Name]) { throw "Backup copy of $Name has a wrong SHA256." }
    Write-Host "Backup of the original: $bak"
    return $bak
}

function Get-StateFile([string]$Name) { Join-Path $Data "state\$Name.installed.sha256" }

# The game file may be replaced only when it is the original or our own earlier install.
function Assert-Replaceable([string]$GameFile, [string]$Name) {
    $state = Get-StateFile $Name
    $mine = if (Test-Path -LiteralPath $state) { (Get-Content -LiteralPath $state).Trim() } else { "" }
    $cur = Get-Sha $GameFile
    if ($cur -ne $KnownOriginal[$Name] -and $cur -ne $mine) {
        throw "$GameFile is neither the original nor installed by this tool (game update?). Nothing changed."
    }
}

# Replaces the game file, verifies the copy, then deletes the built file and work files (the backup stays).
function Install-Built([string]$GameFile, [string]$Built, [string]$Name) {
    Assert-Replaceable $GameFile $Name
    $state = Get-StateFile $Name
    $want = Get-Sha $Built
    Copy-Item -LiteralPath $Built -Destination $GameFile -Force
    if ((Get-Sha $GameFile) -ne $want) { throw "SHA256 after copying differs! Run the uninstall script or 'Verify files' in Ubisoft Connect." }
    New-Item -ItemType Directory -Force (Split-Path $state) | Out-Null
    Set-Content -LiteralPath $state -Value $want -Encoding ascii
    Remove-Item -LiteralPath $Built
    $work = Join-Path $Data "work"
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
    Write-Host "Installed $Name  SHA256 $want"
}

function Restore-Original([string]$GameFile, [string]$Name) {
    $bak = Join-Path $Data "backup\$Name"
    $state = Get-StateFile $Name
    $cur = Get-Sha $GameFile
    if ($cur -eq $KnownOriginal[$Name]) {
        Write-Host "$Name in the game is already the original."
        if (Test-Path -LiteralPath $state) { Remove-Item -LiteralPath $state }
        return
    }
    $mine = if (Test-Path -LiteralPath $state) { (Get-Content -LiteralPath $state).Trim() } else { "" }
    if ($cur -ne $mine) { throw "$GameFile was not installed by this tool. Nothing changed. Use 'Verify files' in Ubisoft Connect." }
    if (-not (Test-Path -LiteralPath $bak) -or (Get-Sha $bak) -ne $KnownOriginal[$Name]) {
        throw "Backup $bak is missing or damaged. Nothing changed. Use 'Verify files' in Ubisoft Connect."
    }
    Copy-Item -LiteralPath $bak -Destination $GameFile -Force
    if ((Get-Sha $GameFile) -ne $KnownOriginal[$Name]) { throw "SHA256 after copying differs! Use 'Verify files' in Ubisoft Connect." }
    Remove-Item -LiteralPath $state
    Write-Host "Original $Name restored  SHA256 $($KnownOriginal[$Name])"
}

# Checks that each replaced file inside the built archive has exactly the intended content.
function Test-Built([string]$Built, [hashtable]$Overrides, [string]$Filter) {
    $chk = Join-Path $Data "work\verify"
    if (Test-Path -LiteralPath $chk) { Remove-Item -LiteralPath $chk -Recurse -Force }
    Invoke-Py (Join-Path $Tools "bba_unpack.py") $Built $chk --only $Filter | Out-Null
    foreach ($name in $Overrides.Keys) {
        if ((Get-Sha (Join-Path $chk $name)) -ne (Get-Sha $Overrides[$name])) { throw "Built archive check failed for $name. Nothing installed." }
    }
    Remove-Item -LiteralPath $chk -Recurse -Force
}
