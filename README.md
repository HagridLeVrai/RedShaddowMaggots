# Project Mercenaries

A free fan game made with Godot 4: turn-based 3D fights between Team Fortress 2 characters who went wrong somewhere. Stretched bodies, hats in the wrong place, a barrel with arms, a very determined boot.

*Working title. Unofficial, non-commercial, not affiliated with or endorsed by Valve.*

![Team selection screen](docs/menu.jpg)

| | |
|---|---|
| ![Big Head attacking Major Gains](docs/fight.jpg) | ![Saxton Hale as a boss](docs/boss.jpg) |

> [!WARNING]
> This repository contains files that belong to other people: models, maps, voices, sounds, music and fonts from **Team Fortress 2 (Valve)**, and models by **fan artists**. They are here only to make a free fan game playable. They are not covered by the licence of this project, and you may not sell them, or reuse them without asking their owners. [THIRD_PARTY.md](THIRD_PARTY.md) lists what belongs to whom.
>
> Valve or an author may ask for their files to be removed at any time. If that is you, please open an issue.

## What is in the game

- 21 freaks and the 9 original classes, each with three moves of their own
- 3 against 3 fights, or 3 against one boss (Big Bullion or Saxton Hale)
- 3 maps: 2Fort, Badwater Basin and Gold Rush
- 3 difficulty levels, and an auto mode
- Windows and web exports

## Run the game

1. Install [Godot 4.8](https://godotengine.org) (free, standard version).
2. Download this repository with **Code > Download ZIP**, or clone it:
   ```sh
   git clone https://github.com/HagridLeVrai/RedShaddowMaggots.git
   ```
3. In Godot, choose **Import**, select `project.godot`, wait for the first import to finish, then press `F5`.

You do not need to own or install Team Fortress 2.

## How to play

Pick three fighters, then a move and a target each turn. Every hit has a timing window: press at the right moment to hit harder.

- Offense beats Support, Support beats Defense, Defense beats Offense.
- Fighting fills the Über meter, which pays for the third move.

| Action | Control |
|---|---|
| Pick a move | Mouse, touch, or `1` `2` `3` |
| Change target | Mouse, touch, arrow keys, or `Tab` |
| Confirm, hit on time | Mouse, touch, `Space`, or `Enter` |

## Test and export

These commands expect Godot to be available as `godot`.

```sh
# Rules only, thousands of simulated fights
godot --headless --path . -s tests/test_coeur.gd
# Five automatic fights in the 3D view
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_complet.gd -- 1 5
# Five fights played with a simulated mouse and keyboard
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_manuel.gd -- 1 5
```

Install Godot's export templates first, then:

```sh
mkdir -p build && touch build/.gdignore
outils/exporter_web.sh build/web
godot --headless --path . --export-release Windows build/ProjectMercenaries.exe
```

The Windows build has never been tried on a real Windows PC, and the web build has never been tried on a real phone. Reports are welcome.

## Rebuild the game files from Team Fortress 2

You only need this to add a character, an object or a map. Everything the game uses is already in the repository.

The scripts are written for Linux. WSL should work on Windows, but has not been tried.

### 1. Install the tools

- [Godot 4.8](https://godotengine.org), available as `godot`
- Python 3, `ffmpeg`, `xvfb` and Node.js
- The packages below

```sh
python3 -m venv venv && . venv/bin/activate
pip install numpy pillow moderngl
npm install --prefix ~/game-tools meshoptimizer
export NODE_MODULES_JEU=~/game-tools/node_modules
```

### 2. Gather the source files

Make one folder outside the project, called `tf-files` here, with this layout:

```
tf-files/
├── maps/        ctf_2fort.bsp, pl_badwater.bsp, pl_goldrush.bsp
├── resource/    tf2build.ttf, tf2secondary.ttf
├── models/
├── materials/
├── sound/
└── vsh/         content packed in a Versus Saxton Hale map (vsh_*.bsp)
```

**From Team Fortress 2.** The maps and fonts are plain files in the `tf` folder of the game. The rest is inside `.vpk` archives, which `outils/vpk.py` can extract. This takes several gigabytes.

```sh
TF="path/to/Team Fortress 2/tf"
python3 -I outils/vpk.py "$TF/tf2_misc_dir.vpk"             '^(models|materials)/' -x "$TF" tf-files
python3 -I outils/vpk.py "$TF/tf2_textures_dir.vpk"         '^materials/'          -x "$TF" tf-files
python3 -I outils/vpk.py "$TF/tf2_sound_misc_dir.vpk"       '^sound/'              -x "$TF" tf-files
python3 -I outils/vpk.py "$TF/tf2_sound_vo_english_dir.vpk" '^sound/'              -x "$TF" tf-files
```

**From a Versus Saxton Hale map.** Extract the content packed in one of the `vsh_*.bsp` maps that come with the game, for example with Valve's `bspzip`. Put it in `tf-files/vsh`, then copy its `models` and `materials` over those of `tf-files` as well.

**From the Steam Workshop.** Subscribe to these four Source Filmmaker items, and copy their `models` and `materials` into `tf-files`:

- [Miss Pauling HWM](https://steamcommunity.com/sharedfiles/filedetails/?id=297189835)
- [Buff Soldier](https://steamcommunity.com/sharedfiles/filedetails/?id=3618625017)
- [Muscly Pyro](https://steamcommunity.com/sharedfiles/filedetails/?id=216023500)
- [Female Pyro](https://steamcommunity.com/sharedfiles/filedetails/?id=2858113067)

### 3. Convert everything

```sh
outils/preparer.sh tf-files
```

This writes the fonts, sounds, models, maps and menu portraits into the project, over the existing ones.

## Code layout

Everything the player sees is in English. The code, its comments and the detailed developer notes in [LISEZMOI.md](LISEZMOI.md) are in French.

| Folder | Content |
|---|---|
| `coeur/` | Rules, character sheets and texts, with no graphics |
| `vue/` | Everything you see and hear: characters, stage, camera, menus |
| `outils/` | Converters from Source formats (`.mdl`, `.vtf`, `.bsp`, `.vpk`) to Godot, and export scripts |
| `tests/` | Automatic checks and screenshot tools |
| `web/` | Web page of the browser version |
| `modeles/`, `cartes/`, `sons/`, `polices/`, `interface/` | Converted game files, see [THIRD_PARTY.md](THIRD_PARTY.md) |

Working with an AI assistant? Give it [AGENTS.md](AGENTS.md) first.

A character is a sheet in `coeur/loufoques.gd` plus a recipe in `vue/silhouettes.gd`, which says what to stretch and what to put on it.

## Credits

- **Team Fortress 2**, its characters, maps, sounds, music and fonts: Valve
- **Inspiration**: the videos of Eltorro64Rus and STBlackST. The first idea came from [Red Shadow Maggots](https://github.com/jackyyang09/Red-Shadow-Maggots); none of its code, art or texts are used here.
- **Saxton Hale**: model by Maxxy, voice by MegapiemanPHD, Versus Saxton Hale mode by LizardOfOz
- **Miss Pauling**: fan model by Crazyb2000 (Alfred Turner)
- **Buff Soldier**: fan model by American Badass
- **Muscly Pyro**: fan model by Constructor, rig by MaxL, idea by Py-Bun and Uberchain
- **Female Pyro**: fan model by Alaxe
- **Chicken Kiev**, the head of Pootis: Psyke, The Heartsman, Lintu and The Ronin
- **Fallback font**: Roboto, under the SIL Open Font License (see `polices/`)

Details, links and file names are in [THIRD_PARTY.md](THIRD_PARTY.md).

## Licence

The code, rules, texts and documentation of this project are under the [PolyForm Noncommercial License 1.0.0](LICENSE.md). You may use, change and share them for any non-commercial purpose, as long as you keep the licence and the copyright notice. **Commercial use is not allowed.**

This licence does not cover the Team Fortress 2 files or the fan models, which stay the property of Valve and of their authors.
