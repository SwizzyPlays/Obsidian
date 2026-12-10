# Obsidian

**One plugin, nine games.** Obsidian is a plugin for RGH / JTAG Xbox 360 consoles that adds mod support to
the Call of Duty series and Borderlands 2. It loads with the console, works out which game you started, and
switches on the right features for it. Everything a game needs lives in one `obsidian` folder inside that
game's folder, laid out the same way for every game.

- GSC mod loading, with Obsidian's own script compiler on the games that shipped without one
- A ready-made GSC mod menu for every supported Call of Duty
- A pregame menu on the main menu and in lobbies (R3 + L3)
- Custom menu backgrounds, loading screens and weapon camos from your own `.dds` pictures
- A purple front-end theme
- cfg button binds and macros
- **Obsidian GSC Studio**, a Windows editor that checks, compiles and sends your scripts to the console

> Made for private matches, system link and offline play. Don't use it to ruin other people's games.

---

## Contents

- [Supported games](#supported-games)
- [Features by game](#features-by-game)
- [Requirements](#requirements)
- [Installing](#installing)
- [Using it](#using-it)
- [Custom pictures and camos](#custom-pictures-and-camos)
- [Writing GSC mods](#writing-gsc-mods)
- [Obsidian GSC Studio](#obsidian-gsc-studio)
- [Troubleshooting](#troubleshooting)
- [Building from source](#building-from-source)
- [Repository layout](#repository-layout)
- [Credits](#credits)
- [License](#license)

---

## Supported games

Obsidian only switches on for the exact title update listed. A game on any other update is left alone, so
the plugin never touches a build it doesn't know.

| Game | Title update | Status |
|---|---|---|
| Call of Duty 4: Modern Warfare | TU4 | Working |
| Call of Duty: World at War | TU7 | Working |
| Call of Duty: Modern Warfare 2 | TU9 | Working |
| Call of Duty: Black Ops | TU11 | Working |
| Call of Duty: Modern Warfare 3 | TU24 | Working |
| Call of Duty: Ghosts | TU17 | Working, weapon camos still in progress |
| Call of Duty: Advanced Warfare | TU17 | Working |
| Call of Duty: Black Ops II | TU18 | Early stage (loads already-compiled scripts only) |
| Borderlands 2 | TU14 and disc | Working (in-game trainer) |

## Features by game

| | COD4 | WaW | MW2 | BO1 | MW3 | Ghosts | AW |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| GSC mods | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Script compiler built into the plugin | game's own | game's own | ✓ | game's own | ✓ | ✓ | ✓ |
| GSC mod menu included | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Pregame menu (R3 + L3) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Purple menu theme | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Custom main menu background | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – |
| Custom loading screen | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – |
| Custom mod menu background | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Custom weapon camos | – | 1 at a time | 8 | 11 | 11 | in progress | – |
| Instant class change | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

Borderlands 2 has its own in-game trainer with cfg support (`resources\bl2\buttons_default.cfg`).
Black Ops II is at the first stage only: the plugin accepts already-compiled scripts placed under
`obsidian\gsc`; the menu and compiler come later.

### Pregame menu

Drawn by the plugin on the main menu and in lobbies. It closes itself when a match starts.

| Section | What it does |
|---|---|
| Host | Force host, instant start, join in progress, max players |
| Players | Lobby list with kick (host only) |
| Movement | Bounces, easy elevators, no fall damage, jump height, gravity |
| Visual | Field of view |
| Account | Gamertag changer with colour codes |
| Stats & Unlocks | Unlock all, prestige and level (applied on your next spawn; not on every game) |

The exact options differ a little from game to game, because each engine exposes different settings.

---

## Requirements

- An RGH or JTAG Xbox 360 with Dashlaunch
- A supported game on the title update listed above
- Xbox 360 Neighborhood (or any other way of copying files to the console)

## Installing

1. Copy `Obsidian.xex` to the console, for example `Hdd:\Plugins\Obsidian.xex`.
2. Add it as a plugin in Dashlaunch: `plugin1 = Hdd:\Plugins\Obsidian.xex` (any free slot works).
3. From the release, open the folder for your game and copy its `obsidian` folder into that game's folder
   on the console, next to the game's `default_mp.xex`.
4. Make sure the game is on the title update in the table above.
5. Restart the console and start the game. A "Welcome to Obsidian" popup means the plugin picked it up.

After step 3 a game folder looks like this:

```
<game folder>\
  default_mp.xex
  obsidian\
    gsc\        scripts (the mod menu lives in maps\mp\gametypes\obsidian.gsc)
    images\     your .dds pictures
```

**Modern Warfare 2 only:** the MW2 compiler needs two extra files in `obsidian\gsc`:
`iw4mp_stock_scripts.bin` (the game's own scripts) and `iw4mp_canonical.txt`. The stock scripts file comes
from your own copy of the game and is not part of the release.

## Using it

| Where | Controls |
|---|---|
| Pregame menu | **R3 + L3** opens and closes it. D-pad up/down to move, **A** to select, left/right to change a value, **B** to go back. |
| GSC mod menu | Opens in a match, host only. The bind is shown on screen when you spawn. |
| Picture debug list | Hold **LB + RB + Back** on any menu to list the pictures that screen draws. |

While the pregame menu is open, the game does not see that controller's buttons.

Changing class in a match gives you the new class straight away on every game; there is no option to turn
on.

---

## Custom pictures and camos

Put DXT1 or DXT5 `.dds` files in `<game folder>\obsidian\images`. The plugin shrinks a picture when the game
is short on memory, so large files are safe, but small ones load faster.

| File | Shows as |
|---|---|
| `obsidian_mainmenu_bg.dds` | Main menu and lobby background |
| `obsidian_loadscreen.dds` | Map previews and loading screens |
| `obsidian_modmenu_bg.dds` | Background of the GSC mod menu (256×256 recommended) |
| `obsidian_camo_*.dds` | Weapon camos, see below |

### Weapon camos

Each picture replaces one of the game's own camos on every gun that wears it.

| Picture | MW2 | MW3 | BO1 |
|---|---|---|---|
| `obsidian_mainmenu_bg` | Woodland | – | Dusty |
| `obsidian_camo_ice` | Digital | – | Ice |
| `obsidian_camo_red` | Blue Tiger | – | Red |
| `obsidian_camo_olive` | Urban | – | Olive |
| `obsidian_camo_classic` / `snow` / `multicam` / `digital` | – | Classic / Snow / Multicam / Digital Urban | – |
| `obsidian_camo_plasma` | Desert | Hex | Nevada |
| `obsidian_camo_shards` | – | Choco | Berlin |
| `obsidian_camo_neon` | Arctic | Snake | Tiger |
| `obsidian_camo_gold` | Fall | Gold | Sahara |
| `obsidian_camo_purple` | – | Blue | ERDL |
| `obsidian_camo_amethyst` | – | Autumn | Warsaw |
| `obsidian_camo_lava` | Red Tiger | Red | Siberia |

Notes:

- **Black Ops:** camos are applied when you open the mod menu in a match.
- **World at War:** one custom weapon texture at a time (`primary_texture.dds` / `secondary_texture.dds`).
- **Ghosts:** camo replacement is still being worked on.
- A camo picture repeats across the gun, so seamless (tiling) pictures look best.

### Switches

Create an empty text file in `<game folder>\obsidian\` to turn a feature off. Ghosts currently has:

| File | Turns off |
|---|---|
| `iw6_pics_off.txt` | Custom pictures and camos |
| `iw6_theme_off.txt` | The purple menu theme |
| `iw6_pregame_off.txt` | The pregame menu |

---

## Writing GSC mods

Scripts go in `<game folder>\obsidian\gsc`, using the same paths the game uses (`maps\mp\gametypes\...`).
The included menu is `maps\mp\gametypes\obsidian.gsc`; its colours and title are at the top of the file.

| Game | How scripts are compiled |
|---|---|
| COD4, World at War, Black Ops | The game compiles raw `.gsc` itself when a match loads. |
| Modern Warfare 2 | The plugin compiles your scripts on the multiplayer main menu into `compiled.cpk`, or GSC Studio does it on the PC. |
| Modern Warfare 3, Ghosts, Advanced Warfare | The plugin compiles raw `.gsc` when the game starts. The game's name list (`iw5_tokens.txt`, `iw6_tokens.txt`, `s1_tokens.txt`) must be in `obsidian\gsc`. |
| Black Ops II | Already-compiled scripts only, for now. |

The MW2 compiler supports everything the stock scripts use, plus the usual Infinity Loader extras
(`#define`, `#ifdef`, `cond ? a : b`, `[a, b, c]` array literals, hex numbers). Not supported yet:
`#animtree` and animations.

Compile results, warnings and free memory are written to the log (see Troubleshooting).

## Obsidian GSC Studio

`tools\gsc_compiler\gsccompile.exe` is a Windows editor for the mods:

- Syntax checking as you type, using the selected game's parser
- Compilers for MW2, MW3, Ghosts and Advanced Warfare (the same code the plugin runs, so the errors match)
- One-key inject to the console through Xbox 360 Neighborhood; there is no address to type
- Tabs, find, go to line, a console folder browser, and automatic search for the games on the console

| Key | Action |
|---|---|
| F7 | Check every script in the folder |
| F6 | Compile |
| F5 | Save, check or compile, and send to `<game folder>\obsidian\gsc` on the console |

Command line:

```
gsccompile.exe -compile <gsc folder> [-game mw2|mw3|ghosts|aw|cod4|waw|bo1] [-nopause]
```

The Studio needs the Xbox 360 SDK's `xbdm.dll` to find your default Neighborhood console. See
`tools\gsc_compiler\README.txt` for the full guide.

---

## Troubleshooting

**The log is the first place to look:** `<game folder>\obsidian\obsidian_log.txt`, rewritten on every boot.

| Problem | What to check |
|---|---|
| No "Welcome to Obsidian" popup | The Dashlaunch plugin path, and that the game is on the listed title update. |
| Mod menu doesn't open | You must be host. Look in the log for compile errors. |
| MW2 scripts don't load | `iw4mp_stock_scripts.bin` and `iw4mp_canonical.txt` must be in `obsidian\gsc`. |
| MW3 / Ghosts / AW scripts don't load | The game's `*_tokens.txt` must be in `obsidian\gsc`. |
| A picture doesn't show | The file name, and that it is DXT1 or DXT5. The log says when a picture was skipped for lack of memory. |
| A camo doesn't change | The log names every camo it replaced and every one it couldn't find. |
| Crash or freeze | Send the log, and say what you were doing when it happened. |

When reporting a problem, attach `obsidian_log.txt` and name the game and title update.

---

## Building from source

Visual Studio 2010 with the Xbox 360 SDK.

1. Open `obsidian.sln`.
2. Build **Release | Xbox 360**.
3. The plugin is written to `build\Release\bin\Obsidian.xex`.

GSC Studio is built separately with `tools\gsc_compiler\build.sh` (zig, or any MinGW with the same file
list). It has to be a 32-bit build to load the SDK's `xbdm.dll`.

## Repository layout

```
src\                    the plugin
  game\<game>\mp\       one folder per game (iw3 COD4, t4 WaW, iw4 MW2, t5 BO1, iw5 MW3,
                        iw6 Ghosts, s1 AW, t6 BO2, bl2 Borderlands 2)
resources\<game>\       what goes on the console for each game (the obsidian folder)
tools\gsc_compiler\     Obsidian GSC Studio
docs\                   research notes for each game
```

`resources\LAYOUT.md` describes the per-game layout in detail.

---

## Credits

- Built on top of [CoD Xe](https://github.com/Lierrmm/codxe) by Michael Oliver (MIT License, see `LICENSE`).
- Developed with help from [Claude](https://claude.com), Anthropic's AI model.

## License

MIT. See `LICENSE`.

Obsidian is not affiliated with or endorsed by Activision, Infinity Ward, Treyarch, Sledgehammer Games,
Gearbox Software or Microsoft. All game names are trademarks of their owners. No game files are included.
