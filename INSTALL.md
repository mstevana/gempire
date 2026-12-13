# Galactic Empire Remake: install, play, uninstall

**Draft.** Items marked "(to check)" have not been verified yet.

This is a fan remake of two DOS games by Coktel Vision, **Galactic Empire** (1990) and
**Advanced Galactic Empire** (1991). Both games are in one app, and you pick one when it starts. The remake is
built with the free **Godot** game engine, version **4.7**.

You do **not** need DOSBox or the original DOS games. Everything the remake needs is in the download.
(The repository also has the original files and reverse-engineering notes, but only for reference.)

There are two ways to play:

- **Quick start (Windows):** download the ready-to-run build, unzip it, double-click `GalacticEmpire.exe`.
  Nothing else to install, no Godot needed. See "Quick start" right below.
- **From the source (Windows, macOS, Linux):** download the project files and the free Godot program, and run
  the project in Godot. Sections 1 to 5 cover this step by step. Use it on macOS or Linux, or to play the
  newest version of the project before a new build is published.

---

## Quick start (prebuilt Windows download)

**You need:** Windows 10 or 11, 64-bit, and a graphics card with **Vulkan** support (see section 1). About
**100 MB** for the download and **200 MB** for the unpacked game. The game later stores up to about
**200 MB** of caches in your user profile (section 7).

1. Open the **Releases** page of the project: **https://github.com/mstevana/gempire/releases**
2. Under the newest release, in **Assets**, download `gempire-windows-x64-<date>.zip` (about 100 MB).
3. Right-click the ZIP and choose **Extract All...**, for example into `C:\Games`. You get the folder
   `C:\Games\gempire-windows-x64\` with two files, `GalacticEmpire.exe` and `GalacticEmpire.pck`. Keep them
   together: the `.pck` file holds the game data.
4. Double-click **`GalacticEmpire.exe`**. The game select screen opens. The controls are in section 6.
5. **Windows SmartScreen:** the first time, Windows may show "Windows protected your PC", because the program
   is not signed by a publisher. Click **More info**, then **Run anyway**. Only do this for a ZIP you
   downloaded from the project's own Releases page.

The first start, and the first visit to some places, can pause for a few seconds while the graphics card
compiles its shaders and the game builds its city cache. This happens only once.

**Shortcut with options:** right-click `GalacticEmpire.exe` → **Show more options** → **Create shortcut**, then
open the shortcut's **Properties** and add the options at the end of **Target**, after ` -- `, for example:

```
"C:\Games\gempire-windows-x64\GalacticEmpire.exe" -- --game=age --skip-intro
```

The options are the same as in section 5 (`--game=ge|age`, `--skip-intro`, `--hud=...`).

**Update:** download the new ZIP and replace the folder. Saves and settings are stored elsewhere (section 7)
and are kept.

**Uninstall:** delete the `gempire-windows-x64` folder (and the ZIP), then the saves, settings and caches
folder `%APPDATA%\Godot\app_userdata\Galactic Empire Remake\` (section 7; copy the `ge` and `age` folders first
if you want to keep your saved games). Nothing is installed in Windows and nothing is added to the Start menu.

**Problems?** The game writes a log to `%APPDATA%\Godot\app_userdata\Galactic Empire Remake\logs\godot.log`.
Section 10 lists the usual fixes (graphics driver, settings).

---

## 1. What you need

Sections 1 to 5 are for playing from the source with Godot. For the prebuilt Windows download, see
"Quick start" above (the graphics card note below applies to it too).

| | |
|---|---|
| **Operating system** | Windows 10 or 11, 64-bit (the main target). macOS and Linux should work but have not been tested (see sections 8 and 9). |
| **Graphics card** | Must support **Vulkan**. Most cards from 2016 or later do (NVIDIA GTX 600 series or newer, AMD Radeon HD 7000 / RX series or newer, Intel HD 500 series or newer integrated graphics). Update your graphics driver first. The game has been tested on an AMD Radeon RX 6800 XT. A mid-range card is recommended, because the 3D city in Advanced Galactic Empire is detailed. Exact minimum: (to check). |
| **Disk space** | About **3.5 GB free during setup**: the download is about 1.5 GB (to check: the exact ZIP size), and the unpacked folder is about 1.6 GB. After setup you can delete the ZIP. Godot itself takes about 150 MB. On first start the project builds about 0.1 to 0.5 GB of import data (to check), and the game later saves about 75 MB of city cache and about 100 MB of shader cache. |
| **Internet** | Only for the downloads. The game runs offline. |
| **Input** | Keyboard and mouse. A gamepad also works. |

---

## 2. Download the game files

The project is at **https://github.com/mstevana/gempire**.

### Option A: download a ZIP (easiest)

1. Open https://github.com/mstevana/gempire in your web browser.
2. Click the green **Code** button, then **Download ZIP**.
3. The file `gempire-main.zip` is large (about 1.5 GB, to check), so the download can take a while.
4. Create a folder for games without spaces or special characters in its path, for example `C:\Games`.
5. Right-click `gempire-main.zip` and choose **Extract All...**, then choose `C:\Games` as the destination.
6. You should now have `C:\Games\gempire-main\`, with a folder named `remake` inside it.
   This guide uses `C:\Games\gempire-main` from here on. If you chose a different place, use your own path.

> Tip: avoid extracting into OneDrive, Dropbox or similar synced folders. The project has thousands of files,
> and syncing slows everything down.

### Option B: with Git (for people who already use Git)

```
cd C:\Games
git clone https://github.com/mstevana/gempire.git gempire-main
```

Later you can update with `git pull` inside that folder. With the ZIP, you would download a new ZIP and
replace the folder. Saves are stored somewhere else (section 6), so they are kept either way.

---

## 3. Download Godot 4.7.2 (Windows)

The project was made with **Godot 4.7.2 (stable)**. Use the **standard** version, **not** the ".NET"
version, which you don't need. Godot does not need to be installed: it is a single program that you unzip.

1. Go to the official site: **https://godotengine.org/download/windows/**
   - If the page offers a newer version than 4.7.2, use the archive at
     **https://godotengine.org/download/archive/** and open **4.7.2-stable**. Newer 4.7.x versions should also
     work (to check). Don't use 4.8 or later until it has been tested: opening the project there can upgrade
     its files. Don't use 4.6 or older: the project needs 4.7.
2. Download **Godot Engine - x86_64** (standard, not .NET). The file is named like
   `Godot_v4.7.2-stable_win64.exe.zip` (about 60 MB, to check).
3. Create a folder, for example `C:\Games\Godot`, and extract the ZIP there. You get two files:
   - `Godot_v4.7.2-stable_win64.exe`, the program you will use;
   - `Godot_v4.7.2-stable_win64_console.exe`, the same program with an extra text window for error messages.
     It is useful for troubleshooting.
4. **Windows SmartScreen:** the first time you run it, Windows may show "Windows protected your PC". The file
   comes from the official Godot site, so click **More info**, then **Run anyway**. Only do this for a file you
   downloaded from godotengine.org yourself.

There is nothing else to install. Godot does not add itself to the Start menu. You can create a shortcut
yourself (section 5).

---

## 4. First start: open the project in Godot

The first time, open the project in the Godot editor. Godot then "imports" it, which means it prepares all the
textures, models and sounds.

1. Double-click `Godot_v4.7.2-stable_win64.exe`. The **Project Manager** window opens.
2. Click **Import** (at the top).
3. Browse to `C:\Games\gempire-main\remake\`, select the file **`project.godot`**, and click **Open**.
4. Click **Import & Edit**. In some versions the button is named **Import** (to check the exact label in 4.7).
5. **Wait.** The first import processes thousands of files and can take **several minutes** (to check: about
   how long). A progress bar is shown. Don't close the window, even if it seems stuck.
   - Godot may show warnings in the "Output" panel at the bottom during the first import. They are usually
     harmless.
6. When the editor is ready, press **F5**, or click the **Play** button (the ▶ triangle at the top right).
   The game opens in its own window.

Next time, you open the Project Manager, double-click **Galactic Empire Remake** in the list, and press **F5**.
Or skip the editor entirely and use the shortcut in section 5.

**The first game start is slower:** Godot compiles the graphics "shaders" for your graphics card. The first
level, and the first time some effects appear, can pause for a few seconds. This only happens once. The results
are saved for next time.

---

## 5. Play without opening the editor (shortcut / command line)

After the project has been imported once (section 4), you can start the game directly.

**Create a desktop shortcut:**

1. Right-click the desktop and choose **New → Shortcut**.
2. As the location, paste the following line (adjust the two paths if yours are different):
   ```
   "C:\Games\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Games\gempire-main\remake"
   ```
3. Click **Next**, name the shortcut "Galactic Empire Remake", and click **Finish**.

Double-clicking it opens the **game select** screen directly.

**Start a specific game directly** (skips the select screen): add ` -- --game=ge` or ` -- --game=age` at the
end. The space, two dashes and space before `--game` are required:

```
"C:\Games\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Games\gempire-main\remake" -- --game=age
```

- `--game=ge` starts Galactic Empire (1990).
- `--game=age` starts Advanced Galactic Empire (1991).

Other useful options, also placed after the ` -- `:
- `--skip-intro` skips the intro animation.
- `--hud=modern`, `--hud=classic` or `--hud=remade` picks the cockpit type for this run only.

The full list (mostly for testing) is in `remake/README.md`, section "Run".

> If the shortcut starts with errors about missing or "not imported" resources, open the project once in the
> editor (section 4) and let the import finish, then try again (to check: whether a run without the editor
> imports by itself).

---

## 6. Playing

### Choosing a game
The game opens on a **select screen** with one card per game: **Galactic Empire** and
**Advanced Galactic Empire**. The last game you played is pre-selected. Choose one by clicking it, by pressing
**Enter**, or by pressing **1** / **2**. **Esc** quits.
In a game, **Esc → Switch game** returns to this screen.

### Basic controls (keyboard and mouse)

| Key | Action |
|---|---|
| W A S D + mouse | move and look |
| E | talk, pick up, use (doors, teleporters, terminals) |
| Left click | fire the selected weapon |
| F | use the selected tool |
| Tab / Q | change tool / weapon |
| I | inventory |
| J | journal (current goal, clues) |
| F5 / F9 | quick save / quick load |
| Esc | menu: save, load, **Options**, **Keys**, language, switch game, quit |
| Alt+Enter | switch between window and full screen |
| F1 | key help |

Every key can be changed in **Esc → Options**. **Esc → Keys** lists all the keys. A gamepad works too.

### Display toggles

| Key | What it does |
|---|---|
| **F2** | Switches the look: modern HUD, **classic cockpit** (the original 1990/91 look: original models, colours and pixels), or remade cockpit. The choice is remembered. |
| **F3** | Advanced Galactic Empire only: turns the "rust-glow" city on or off (the detailed remade capital city, on by default). It changes only the looks, not the gameplay. |
| **F12** | Shows or hides the frame-rate counter (top right). |

**Esc → Options → Display** also has window mode, vsync, a frame-rate cap, 3D resolution, UI size, the
frame-rate counter, and **Anti-aliasing** (Off, FXAA, SMAA, MSAA 2x, MSAA 4x (default), MSAA 8x, TAA,
FSR 2). On a slower computer, try lowering **3D resolution**, setting anti-aliasing to **FXAA** or **Off**,
and turning off the rust-glow city (F3).

The complete control table and the details are in `remake/README.md`, section "Controls".

---

## 7. Where your saves and settings are kept

The game does **not** store saves in the project folder. Godot keeps them in your user profile:

```
%APPDATA%\Godot\app_userdata\Galactic Empire Remake\
```

To open it, press **Win + R**, paste the line above, and press Enter. On a typical PC it is
`C:\Users\<your name>\AppData\Roaming\Godot\app_userdata\Galactic Empire Remake\`.

Inside it:

| File / folder | Contents |
|---|---|
| `settings.cfg` | display, audio and general settings (shared by both games) |
| `controls.cfg` | your key and gamepad bindings |
| `ge\` | Galactic Empire: `save_01.json` ... (save slots), `autosave_N.json`, the game's own `settings.cfg` (language etc.) |
| `age\` | Advanced Galactic Empire: the same for the second game |
| `cache\` | rebuildable data, for example `cache\age_city\`, the pre-built rust-glow city (about 75 MB). Deleting it is safe: the game rebuilds it (the first city load is then slower). |
| `shader_cache\`, `vulkan\` | compiled shaders for your graphics card (about 100 MB together). Safe to delete: they are rebuilt (the first minutes then stutter again). |
| `logs\` | `godot.log`, the log of the last run (useful when reporting a problem) |

**To back up your saves,** copy the `ge` and `age` folders.

The prebuilt game (Quick start) and a run from the source with Godot use this same folder, so they share saves
and settings. The Godot editor also keeps its own settings and project list in `%APPDATA%\Godot\` (outside the
game folder); the prebuilt game does not use them.

---

## 8. macOS (not tested)

Godot 4.7 runs on macOS, and Vulkan works there through Apple's Metal (Godot includes the translation layer).
The remake has **not been tested on a Mac** (to check).

1. Get the project files as in section 2 (ZIP or `git clone`). Unzip, for example into your home folder:
   `~/Games/gempire-main`.
2. From https://godotengine.org/download/macos/ (or the archive for **4.7.2-stable**), download the standard
   `Godot_v4.7.2-stable_macos.universal.zip` (to check the exact name). Unzip it and drag **Godot.app** into
   **Applications**.
3. The first time, macOS may say the app "cannot be opened". In that case, right-click (or Control-click)
   Godot.app, choose **Open**, then **Open** again. On recent macOS you may instead have to go to
   **System Settings → Privacy & Security** and click **Open Anyway** (to check).
4. Import and run as in section 4: **Import →** `remake/project.godot` **→ Import & Edit**, then **F5**
   (on some Macs **Fn+F5**, to check).
5. To run without the editor, open Terminal:
   ```
   /Applications/Godot.app/Contents/MacOS/Godot --path ~/Games/gempire-main/remake -- --game=age
   ```
6. Saves and settings: `~/Library/Application Support/Godot/app_userdata/Galactic Empire Remake/`.

Function keys (F2, F3, F12) may need **Fn** held down on Mac keyboards.

---

## 9. Linux (not tested)

Godot 4.7 runs on 64-bit Linux with a Vulkan driver (Mesa for AMD/Intel, the proprietary NVIDIA driver).
The remake has **not been tested on Linux** (to check).

1. Get the project files as in section 2, for example into `~/Games/gempire-main`.
2. From https://godotengine.org/download/linux/ (or the archive for **4.7.2-stable**), download the standard
   `Godot_v4.7.2-stable_linux.x86_64.zip` (to check the exact name). Unzip it, then make the program
   executable:
   ```
   chmod +x Godot_v4.7.2-stable_linux.x86_64
   ```
3. Start it, then import and run as in section 4.
4. To run without the editor:
   ```
   ./Godot_v4.7.2-stable_linux.x86_64 --path ~/Games/gempire-main/remake -- --game=ge
   ```
5. Saves and settings: `~/.local/share/godot/app_userdata/Galactic Empire Remake/`.

You can check Vulkan support with `vulkaninfo` (package `vulkan-tools`).

---

## 10. Troubleshooting

**"Your video card drivers seem not to support the required Vulkan version" / Godot won't open / black window**
- Update your graphics driver from the NVIDIA, AMD or Intel website (not only through Windows Update).
- On laptops with two graphics chips, make Godot use the dedicated one: **Settings → System → Display →
  Graphics**, add `Godot_v4.7.2-stable_win64.exe`, and choose **High performance**.
- As a last resort, you can try the OpenGL fallback by adding `--rendering-driver opengl3` to the shortcut,
  **before** the ` -- `:
  ```
  "C:\Games\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Games\gempire-main\remake" --rendering-driver opengl3
  ```
  **Note:** the project is built for Godot's "Forward+" (Vulkan) renderer and has not been made for or tested
  with OpenGL. Expect missing effects, wrong visuals, or no start at all (to check). On Windows,
  `--rendering-driver d3d12` (Direct3D 12) is another option to try (to check).

**The first start, or the first visit to a level, pauses or stutters**
- This is normal. Godot compiles shaders for your graphics card the first time, and the game builds the
  Advanced Galactic Empire city cache on the first visit. Later starts are faster.

**The import or the game is very slow, or files are reported missing**
- Antivirus software can slow down or block the first import (thousands of small files). If it is very slow,
  you can add an exclusion for the project folder and the Godot folder in your antivirus.
  Only do this for files you downloaded from the official sites above.
- Make sure the ZIP was fully extracted. Opening `project.godot` from inside the ZIP without extracting it
  does not work.
- Don't place the project in a OneDrive / Dropbox folder (section 2).

**I want to see error messages**
- Start `Godot_v4.7.2-stable_win64_console.exe` instead of the normal exe. A text window shows what Godot is
  doing.

**Settings went wrong (black screen after changing display options, etc.)**
- Close the game, delete (or rename) `settings.cfg` in the saves folder (section 7), and start again. Your
  saves in `ge\` and `age\` are not affected.

**The project opens in Godot but the version warning says it was made with a different version**
- Use Godot **4.7.2** (section 3). Don't let a newer Godot convert the project.

**Known issues:** the remake is a work in progress. The open tasks and known issues are listed in `TODO.md` in
the project folder.

---

## 11. Uninstall

Nothing is installed in Windows and nothing is written to the registry (to check: Godot is a portable
program, but a first run may still leave a Windows "recent apps" entry or a SmartScreen record, both harmless).
To remove everything, delete these three folders:

1. **The project folder:** `C:\Games\gempire-main` (and `gempire-main.zip`, if you kept it).
2. **Godot:** the folder where you unzipped it, for example `C:\Games\Godot`. Skip this if you use Godot for
   other things.
3. **Saves, settings and caches:** `%APPDATA%\Godot\app_userdata\Galactic Empire Remake\`. Press **Win + R**,
   paste the path, and press Enter. This **deletes your saved games** (the `ge` and `age` folders), so copy them
   first if you want to keep them. It also deletes the city cache (about 75 MB) and the shader cache.
   - If you don't use Godot for anything else, you can delete the whole `%APPDATA%\Godot\` folder (Godot's own
     editor settings, project list and shader cache), and `%LOCALAPPDATA%\Godot\` (the Godot editor keeps a documentation cache there; the prebuilt game does
     not create it).

Any shortcut you created can simply be deleted.

macOS: delete the project folder, Godot.app, and `~/Library/Application Support/Godot/` (or just its
`app_userdata/Galactic Empire Remake` subfolder).
Linux: delete the project folder, the Godot program, and `~/.local/share/godot/` (or just
`app_userdata/Galactic Empire Remake`); also `~/.config/godot/` and `~/.cache/godot/` if you don't use Godot
otherwise.

---

## 12. Credits and more information

- Original games: *Galactic Empire* (1990) and *Advanced Galactic Empire* (1991), Coktel Vision.
- Remake: a personal, non-commercial project.
- Details about the remake, every option and every key: `remake/README.md`. Open work: `TODO.md`.
- Godot Engine: https://godotengine.org
