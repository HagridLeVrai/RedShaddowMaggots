# Instructions for AI assistants

Read this file before changing anything. It holds the decisions already made on this project, the way to work on it, and the traps that have already cost time.

- [README.md](README.md): what the game is, how to run it and how to rebuild its files
- [LISEZMOI.md](LISEZMOI.md): detailed developer notes, in French
- [THIRD_PARTY.md](THIRD_PARTY.md): what belongs to Valve and to fan artists

## The project in short

A free, non-commercial fan game: turn-based 3D fights with warped Team Fortress 2 characters. Godot 4.8, GDScript, `gl_compatibility` renderer, exported to Windows and the web. The working title is "Project Mercenaries".

The tone is absurd TF2 fan video humour: stretched bodies, cosmetics that make no sense, deadpan texts.

## Working rules

1. **Do exactly what is asked, no more.** Do not widen a request to similar cases, and do not deliver something else instead. If something cannot or should not be done, say so plainly.
2. **Look before you deliver.** Any visual change needs screenshots, seen from close up and in every pose: idle, attack, hit, victory, death, menu. Held objects are the usual problem.
3. **One assistant at a time.** Pull before you start. Commit and push when you finish, so that the next one starts from your work.
4. **Update this file** when a decision is made or a new trap is found.
5. **This repository is public.** Never commit personal details, email addresses, local paths, passwords or keys.

## Decisions already made

### Language
- Everything the player sees is in English: names, texts, menus, loading screen.
- Code, comments, file names and `LISEZMOI.md` are in French. Keep it that way.

### Content
- The game was written from scratch. Do not reuse code, art or texts from the original Red Shadow Maggots.
- Prefer real TF2 models and cosmetics to home-made props when they exist.
- The game stays free. Nothing in it may be sold.
- Any new third-party file must be credited in `THIRD_PARTY.md`, in the README and in `CREDITS` (`vue/accueil.gd`).

### Limits followed so far
Set by the assistant that wrote the first version, for copyright reasons. The project owner has the last word.
- No characters or files from other games or films, and no leaked Valve files.
- No copies of characters created by YouTubers: the game invents its own in the same spirit.

### Characters
These looks are approved. **Do not change them** unless you are asked to:

| Name in game | Id in the code |
|---|---|
| Olympic Mosquito | `moustique` |
| Agent Meringue | `gateau` |
| Major Gains | `biscoteau` |
| Big Head | `tete` |
| Mister Lamppost | `lampe` |
| Ten to Noon | `pendule` |
| Uncle Keg | `tonneau` |

Other settled points:
- Heavy Fairy (`baguette`) has a normal, smiling face, not a distorted one.
- Pootis (`pootis`) has the "Chicken Kiev" bird head and normal legs.
- Miss Pauling (`pauling`) uses the Workshop fan model, on the Scout's scooter.
- Buff Soldier (`torse_nu`) is shirtless.
- Muscly Pyro (`costaud`) and Female Pyro (`pyrof`) hold the fire axe with both hands.
- Saxton Hale's face (`hale`) must not stretch when he talks.
- Archimedes (`colombe`) stands upright and level, about twice the size of a real pigeon.
- American Boot (`botte`) is only a boot, about twice its normal size.
- American Boot, Major Gains and Big Head have unmodified voices. The other characters keep their voice pitch.
- Beelzebroil (`belzebroche`) was removed from the game. It stays in `RESERVE`.
- Credits have their own screen, opened by a button in the menu.

## Where things are

| To change | Look at |
|---|---|
| Rules, turns, damage | `coeur/combat.gd`, `coeur/combattant.gd` |
| Difficulty | `coeur/partie.gd` |
| Characters: stats, moves, texts | `coeur/loufoques.gd`, `coeur/mercenaires.gd` |
| Characters: look, objects, expressions | `vue/silhouettes.gd` (data), `vue/loufoque.gd` (applies it) |
| Models, animations, deaths | `vue/modele_tf2.gd` |
| How a fight plays out on screen | `vue/combat_3d.gd`, `vue/gags.gd` |
| Camera | `vue/camera_combat.gd` |
| Menu and credits | `vue/accueil.gd` |
| Sounds | `vue/son.gd` |
| Conversion of TF2 files | `outils/` |

`coeur/` never depends on `vue/`: the rules must run without graphics.

### Add a character
1. Write its sheet in `coeur/loufoques.gd` (role, health, three moves) and add its id to `ORDRE`.
2. Write its recipe in `RECETTES`, in `vue/silhouettes.gd`. Start from the closest existing one.
3. If it needs a new object, add it to `outils/convertir_tout.py` and convert it from your own TF2 files (see the README).
4. Run `outils/portraits.sh`, then the tests below.

## Traps

- **Camera and maps.** The maps only contain what the cameras can see. If you change a camera shot, walls may be missing: record the views again and rebuild the three maps. `LISEZMOI.md` explains how.
- **Moving attacks and group attacks** must go through `CameraCombat.plan_action`, which keeps the attacker and all targets in frame.
- **Long sounds** (minigun, flames) use `Son.tenir` and `Son.lacher`, never `Son.bruit`. Otherwise each burst piles up on the previous one.
- **Expressions** above 1 tear the face. Some characters do it on purpose. `mimique` in a recipe sets the maximum.
- **Taunts and stuns** must be converted on top of a standing pose, such as `stand_MELEE+taunt_laugh`. Otherwise the body lies on its side at the start and at the end.
- **TF2 fonts** have no "Œ" and an unreadable "%". Pass texts through `Style.lisible`.
- **Tests run with `-s`**: type actors as `Node3D`. Naming their class breaks compilation, because the `Son` autoload does not exist there.
- **`.import` files** belong in the repository. Do not delete those of the three maps: their settings are not the default ones.
- **Harmless messages** in headless mode: "material is null" and "resources still in use at exit".
- **Web size.** The web build weighs about 63 MiB. Characters in `RESERVE` are excluded from it in `export_presets.cfg`: remove their lines there if you bring them back.

## Checks

Open the project once first, or run `godot --headless --path . --import`. Run what matches your change:

```sh
# Rules
godot --headless --path . -s tests/test_coeur.gd
# Automatic fights in the 3D view: first seed, number of fights
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_complet.gd -- 1 5
# Fights played with a simulated mouse and keyboard
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_manuel.gd -- 1 5
# Menu, click by click
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/accueil.gd
# Camera: how much of each attack leaves the frame (should stay close to 0)
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/cadrage.gd -- 0 1
# The minigun sound always stops
godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/minigun.gd
# Screenshots without a screen (Linux, xvfb): scene, seconds, output folder
outils/captures.sh combat_3d 4,6,8 /tmp/captures
```

`tests/gags.gd` makes a contact sheet of a single move, which is the quickest way to check an animation. Its options are at the top of the file.

## Not checked yet

- Sounds have not been checked by ear by the assistants that wrote the code.
- The Windows build on a real Windows PC, the web build on a real phone, and the frame rate.
- The authors of the four Workshop models have not been asked for permission.
