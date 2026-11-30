# s7-food-markers

Food markers for **The Settlers 7 - History Edition** (singleplayer). Version **1.2**.

Press **Ctrl+Shift+G** in a game: every building with a food setting gets an icon of that food above it,
and a small table in the top left counts the buildings per type and food and shows your food stock and how
it changed over the last 30 seconds, 1 minute and 3 minutes.

> **Disclaimer.** Unofficial fan mod, not affiliated with, endorsed or supported by Ubisoft or Blue Byte.
> Use at your own risk: the scripts change game files on your computer (with a backup and SHA256 checks).
> Singleplayer only. The author is not a programmer and does not understand the game files in depth; the code,
> scripts and this guide were written by the AI model **Claude Opus 5.5** (Anthropic) following the author's
> instructions, and the author tested the result in the game.

---

## Install guide (step by step)

### What you need

- The Settlers 7 - History Edition, version **1.12.1395**, installed with Ubisoft Connect
- Windows 10 or 11
- about **3 GB** of free disk space while installing (1.3 GB stays as a backup of the original file)
- Python 3 (free). If you do not have it yet:
  1. Open the Start menu, type `PowerShell` and open **Windows PowerShell**.
  2. Paste this and press Enter:
     ```powershell
     winget install Python.Python.3.13
     ```
  3. Close PowerShell and open it again (so it finds Python).
  4. Check it:
     ```powershell
     python --version
     ```
     You should see `Python 3.13.x` (any Python 3 version should work; 3.13 is the tested one).

### 1. Download

1. On the GitHub page of this project click **Code** and then **Download ZIP**.
2. Extract the ZIP into a folder you can find again, for example `C:\Games`. It contains the folder
   `s7-food-markers-main` with `README.md`, `mod`, `scripts` and `tools` inside.

### 2. Open PowerShell in that folder

Open the folder `s7-food-markers-main` in File Explorer, click into the address bar, type `powershell` and press Enter.
A PowerShell window opens in that folder. All commands below are run in this window.

### 3. Close the game

The game must be closed completely (the scripts refuse to work while `Settlers7R` is running).

### 4. Install the mod

```powershell
powershell -ExecutionPolicy Bypass -File scripts\mod-install.ps1
```

What you will see (about 15-20 seconds; paths depend on your folders):

```
Backup of the original: ...\data\backup\Maps.bba
wrote ...\data\build\Maps.bba: 858 entries, 13 replaced
Installed Maps.bba  SHA256 176FCDBA69E55CAECB036F75B8B68B85317179DF6694805DB0E0B6F541581B0D
```

The backup line appears only the first time.

If your game is not in `C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\games\thesettlers7`, add the
game folder at the end of the command (Ubisoft Connect shows it under the game's properties: *Open folder*):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\mod-install.ps1 -GamePath "D:\Games\thesettlers7"
```

The same `-GamePath "..."` works for every script below.

### 5. Optional: skip the intro videos

Skips the Ubisoft and Blue Byte videos at game start. Independent of the mod: works with or without it.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\intro-install.ps1
```

You will see `intro patch written: ...`, `wrote ...` and `Installed Interface.bba  SHA256 56D1E881...`.

### 6. Play

Start the skirmish map **Moorach** or any mission of the **campaign** and press **Ctrl+Shift+G**.
Press it again to hide the markers. Other maps are not changed.

### 7. Check what is installed

```powershell
powershell -ExecutionPolicy Bypass -File scripts\status.ps1
```

Each file shows `original`, `installed by this tool`, or `unknown (not original, not from this tool)`.

### 8. Restore the original files

Close the game first.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\mod-uninstall.ps1
```
```powershell
powershell -ExecutionPolicy Bypass -File scripts\intro-uninstall.ps1
```

Restore both before playing **multiplayer**. The mod does nothing in multiplayer, but changed files may not
pass the game's version check.

### After a game update or "Verify files"

Ubisoft Connect may put the original files back (after an update or when you choose **Verify files**).
The markers then disappear. Just run step 4 (and 5) again.
If Ubisoft releases a new game version, the scripts refuse it because the original file has changed;
the mod then needs an update.

### Common errors

| message | what to do |
|---|---|
| `Python 3 not found` or `python is not recognized` | Install Python (see *What you need*) and open a new PowerShell window. If typing `python` opens the Microsoft Store, install with `winget` as shown. |
| `running scripts is disabled on this system` | Use the commands exactly as written, including `-ExecutionPolicy Bypass`. |
| `The game is running (Settlers7R)` | Close the game. If it still appears, end `Settlers7R` in Task Manager. |
| `Game folder not found` | Add `-GamePath "<your game folder>"` (step 4). |
| `... is not the original of version 1.12.1395` | In Ubisoft Connect choose **Verify files** for the game, then install again. Other game versions are not supported. |
| `... is neither the original nor installed by this tool` | Something else changed the file. Use **Verify files**, then install again. |
| `Access to the path ... is denied` | Run PowerShell as administrator (right-click *Windows PowerShell* > *Run as administrator*) and `cd` into the project folder. |
| `There is not enough space on the disk` | Free about 3 GB and run the command again. |

If anything goes wrong, **Verify files** in Ubisoft Connect always restores the original game files.

---

## What the mod shows

- Food can be set on 5 types of base buildings: **Residence**, **Noble Residence**, **Farm**, **Lodge** and
  **Mountain Shelter**. The mod covers all of them.
- Plain food = plain food icon, fancy food = fancy food icon, no food = no icon. This also applies to the
  Noble Residence, where plain food is the default.
- Workshops have no food setting of their own; they use the setting of the base building they are attached
  to, so the icon is shown only above the base building.
- Top-left panel: `Food ON/OFF` and one row per building type with food set: name | plain icon + count |
  fancy icon + count. Types without any food set are hidden.
- Live: a change in the building's food panel shows within 0.5 s.
- Stock section below the table, one row for **Plain** food (Bread + Fish) and one for **Fancy** food (Meat):
  - `now`: the current stock, the same number as in the game's top bar
  - `last 30 s`, `last 1 min`, `last 3 min`: the real change of the stock over that much game time
    (stock now minus stock then), green when it grows, red when it falls, gray when it stays the same
  - the columns start filling when you turn the panel on; until a column has its full time, its header
    shows the time it covers so far (for example `last 0:45`)
- Maps: skirmish **Moorach** and all **12 campaign missions**.

## Tested and not tested

| what | status |
|---|---|
| version 1.1 on Moorach: icons on all 5 building types, counts, live update, hiding rows without food, toggle key | tested in the game |
| version 1.1 in campaign mission 12 | tested in the game (1.0 also with a loaded save) |
| version 1.1 in campaign mission 12 with saving and loading | tested in the game (4 loads in one session, no errors) |
| stock section (Plain / Fancy, change over time) on Moorach and in campaign mission 12 | tested in the game |
| campaign missions 1-11 | not tested (same kind of script) |
| intro skip | tested in the game |
| install, restore, reinstall after "Verify files", refusing unknown files | tested on a copy of the game files, Python 3.13 |
| other screen resolutions than 1920x1200 | not tested (panel position may differ) |
| multiplayer | not tested; the mod switches itself off there; restore the originals before playing online |

Expected SHA256 of the game files after installing: `Maps.bba` = `176FCDBA69E55CAECB036F75B8B68B85317179DF6694805DB0E0B6F541581B0D`,
`Interface.bba` without intro = `56D1E881D81C609E161F875C7BCC8137BE93F719F41D357725107AD71F3AAF11`.

## Known issues and limits

- Ctrl+Shift+G is a developer-mode key of the game. It works for the mod in the retail version but cannot be changed.
- The mod writes diagnostic lines starting with `FOODMOD` to the game log
  (`Documents\THE SETTLERS 7 - History Edition\Logfiles`).
- The panel position is tuned for 1920x1200 (`TEXT_X`, `TEXT_Y` in `mod\food_mod.lua`).
- The icon height is the same for all building types (`ICON_Z` in `mod\food_mod.lua`).
- With many Noble Residences there are many bread icons (plain food is their default).
- The stock counts goods as soon as they are produced, also before they reach a storehouse. The change
  columns include one-time costs and gains too (recruiting, trade, rewards).
- After the skipped videos the camera fly-in with the logo stays (the game checks the profile there).
  It can be clicked away after 10 s.
- The game may occasionally freeze (the picture stops, the music goes on). If it happens, end it with
  Task Manager (Ctrl+Alt+Del > Task Manager > end `Settlers7R`) or press Win+R and run
  `taskkill /im Settlers7R.exe /f`.

---

## Technical details

### Project layout

| path | what it is |
|---|---|
| `mod/food_mod.lua` | the mod (Lua); appended to the map script of each supported map |
| `scripts/mod-install.ps1`, `mod-uninstall.ps1` | install / restore `Base\BBA\Maps.bba` |
| `scripts/intro-install.ps1`, `intro-uninstall.ps1` | install / restore `Base\BBA\Interface.bba` (intro skip) |
| `scripts/status.ps1` | shows what is installed |
| `scripts/common.ps1` | shared checks: game folder, known original hashes, backup, install, restore |
| `tools/bba_format.py` | reading the `.bba` archive format (directory crypto, entry table) |
| `tools/bba_unpack.py` | extracts files from a `.bba` archive (read-only) |
| `tools/bba_patch.py` | writes a copy of an archive with some files replaced |
| `tools/intro_patch.py` | the 34-byte change of the main menu script for the intro skip |
| `tools/test_tools.py` | self-test of the archive tools on one of your archives |
| `data/` | created by the scripts: `backup/` (original files), temporary `build/` and `work/`; never commit it |

### What the install script does

1. Checks that the game is closed, Python exists, and the game file is the original of 1.12.1395 (SHA256).
2. Copies the original to `data\backup\` (first time only).
3. Extracts the needed map scripts from the backup and appends the mod (intro: changes 34 bytes of one menu script).
4. Builds a new archive in `data\build\`; every other file is copied byte for byte from the original.
5. Checks that the changed files inside the new archive have exactly the intended content.
6. Replaces the game file, checks its SHA256 after writing, and deletes the temporary files (the backup stays).

The scripts change only `Base\BBA\Maps.bba` (mod) and `Base\BBA\Interface.bba` (intro) inside your own game
folder, plus the project's `data\` folder. You can also set the game folder with the environment variable
`S7_GAME_PATH` instead of `-GamePath`.

### How the mod works

- It hooks the per-frame update of the game's street-warning overlay and draws its own icons and panel in
  the same way the game draws street warnings.
- It reads the food **set** on each base building (what the building panel shows), not the food currently
  consumed.
- In this game's Lua, calling `pcall` throws an error, so the mod catches errors with a coroutine. If the
  mod hits an error it shows it in the panel and switches itself off; the game keeps running.
- An error escaping a per-frame hook can keep the loading screen up forever, which is why the mod does
  nothing until the loading screen is gone.
- The stock is read once per second of game time (while the panel is on) and kept for 3 minutes; each change
  column is the stock now minus the stock that many seconds ago.

---

## Make your own mod

This project can be a starting point for your own small, personal singleplayer changes.
This is how we built it, in our own words:

1. **Research first, change nothing.** We copied the game's `.bba` archives to a separate folder and
   unpacked the copies with `tools/bba_unpack.py` (for example `python -I tools\bba_unpack.py <copy of
   Maps.bba> <output folder> --only Local.lua`). Map scripts are plain Lua and easy to read. We wrote down
   every finding together with the file and function that proves it, and kept guesses separate.
2. **A tiny prototype, step by step.** Each test changed one visible thing: first only a line of text,
   then the key, then one icon, then all icons, then live updates. After each step the game was started
   once and the result checked before the next step.
3. **Logs instead of guessing.** The mod writes `FOODMOD ...` lines to the game log. When something did not
   show up, the log told us how far the code got.
4. **Backups and a way back.** Never edit the original files. The scripts keep a backup, check every file
   by SHA256 and can always restore the original. Ubisoft Connect's **Verify files** is the last resort.

Where to change things:

- `mod/food_mod.lua`: `TYPES` (which building types are scanned and their labels), `ICON_Z` (icon height),
  `RESCAN_MS` (update interval), `TEXT_X`/`TEXT_Y` (panel position), the colors in `C`, `STOCK` (which goods
  are summed in the stock rows), `WINDOWS` (the time spans of the change columns).
- `scripts/mod-install.ps1`: `$targets` (which map scripts get the mod).
- To build something new, start from a copy of `mod/food_mod.lua`, keep the structure (error protection,
  waiting for the loading screen, singleplayer check) and change what it shows.

Keep it personal and singleplayer: do not share unpacked or modified game files, only your own code.
Make a backup before every test. Read the legal notes below.

---

## Legal notes

- `tools/bba_format.py` contains the keys and steps to decrypt and encrypt the directory of `.bba`
  archives. It is a port of S7Packer (MIT). Circumventing technical protection measures may be restricted
  in some countries. Use it only on your own legally obtained copy of the game.
- Modifying game files may break Ubisoft's license terms (EULA).
- This project contains no game files. Exceptions: `tools/intro_patch.py` contains the 34 replacement bytes
  of the menu script (references to entries of its string table) and SHA256 hashes of original files.

## Feedback and bug reports

Feedback is welcome. You can report a bug or share an idea through **GitHub Issues** of this repository
(tab *Issues* > *New issue*). I will try to answer, but nothing is guaranteed: there is no promised
support, no promised fixes and no deadlines.

A good bug report contains:

- the mod version (see *Versions* below) and the game version (1.12.1395 unless Ubisoft updated it)
- your screen resolution
- the map or campaign mission
- the steps that make the problem happen, and what you expected instead
- optionally the lines starting with `FOODMOD` from the game log
  (`Documents\THE SETTLERS 7 - History Edition\Logfiles`)

Please do **not** attach game files (`.bba` archives, unpacked game scripts, savegames) and do not post
personal data (your name, e-mail, user folder paths like `C:\Users\<name>`, account details).
Remove such things from logs and screenshots before posting.

## Versions

- **1.2**: stock section (Plain / Fancy food: stock now and change over the last 30 s, 1 min, 3 min);
  the mod waits after loading screens and stays idle while the game shuts down
- **1.1**: all 5 base building types (added Farm, Lodge, Mountain Shelter), English text, panel as a table with icons
- **1.0**: Residence and Noble Residence

## License and credits

- License: MIT, see [LICENSE](LICENSE).
- The archive tools are based on **S7Packer** by **Eisenmonoxid** (MIT), a rewrite of **SettlersArchiver**
  by **kitune**. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
