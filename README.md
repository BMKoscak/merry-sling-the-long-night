# Merry Sling: The Long Night

A 3D sequel to Merry Sling, made in Godot 4.8 (Forward+, Jolt Physics).

Perchta, the winter witch and Krampus's mother, has stolen the Solstice Star, so the sun no longer rises. Santa's crew slings its way across a frozen Alpine valley and lights three beacons to bring back the dawn.

## Play
Run `build/MerrySling_TheLongNight.exe`. It is a single self-contained file with no install step.

The campaign has 12 levels in three chapters: The Hearth, The Pines and The Peak. It ends with the fight against Perchta at her Ice Citadel.

## Run from source
Open the folder in Godot 4.8 and press F5. You can also run it from the command line:

```
Godot_v4.8-stable_win64.exe --path .
```

## Controls
| Input | Action |
|---|---|
| Point the mouse | Aim: the dotted arc lands where you point (a red ring means a hit) |
| Press LMB and drag down (or hold Space / RT) | Pull: a short drag lobs, a long drag smashes |
| Release | Fire |
| Click in flight | Hero ability |
| RMB | Cancel the pull, or view the fort |
| H | How to play |
| R | Restart |
| Esc | Pause |

## The living valley
Every map is dressed for the festival: lantern posts, string lights, decorated trees, piles of presents, and villagers going about their night. From level 1-2 on, roaming shades raid the village. They snuff lanterns, smash presents, make villagers run in panic, and throw snowballs at your sling. Raiders count as shades you must defeat, and beating one relights every lantern it put out. When you win, each light still burning pays a 2,000-point bonus. Level 1-1 has no raiders and teaches you to aim, pull, release and use a special.

## Silent autotests
The game has a screenshot test harness. Images are saved to `_shots/`, sound is muted, and the save file is never touched.

```
Godot_v4.8-stable_win64.exe --path . --audio-driver Dummy -- --autotest=<mode>
```

Modes:
- `title`, `journey`, `story`, `portraits`, `settings`, `credits`, `howto`, `pause`
- `tutorial`, where a new player plays 1-1 with injected mouse input and follows the coach
- `life`, which watches 1-2 while raiders roam, snuff lights and throw snowballs
- a level id such as `2-1`, which fires one shot
- `win:<level>`, which runs the kill-cam, beacon and results flow
- `bot:<ids>` or `bot:all`, where an aiming bot plays levels for real and prints result, stars and FPS
- `perf:<level>`, which measures the FPS cost of each render feature

## Build
Export with the Godot 4.8 Windows templates installed:

```
Godot_v4.8-stable_win64.exe --headless --path . --export-release "Windows Desktop" build/MerrySling_TheLongNight.exe
```

## Trailer
`build/MerrySling_TheLongNight_Trailer.mp4` (master) and `_web.mp4` (smaller, for sharing). It follows the shape of a cinematic launch trailer: the Blind Dragon Studios logo, slow letterboxed world-building with short story cards, a silent beat and a bold tagline, a gameplay montage cut to the boss theme, the sunrise, then the title and an end card.

To rebuild it (all silent):
1. Record the in-game shots with Godot Movie Maker: `bash _rec/record.sh vista_village vista_pines vista_peak vista_citadel title raider cheer play:1-3:3 play:2-2:3 play:3-1:3 play:3-4:4 finish:1-4`. Shot scripts are in `scripts/debug/trailer.gd`.
2. `cd tools && python trailer_cards.py && python make_trailer.py` (set `FFMPEG` if ffmpeg is not on PATH). The edit itself is `tools/trailer_edit.py`; the Flow clips, fonts and studio logo it uses are in `tools/trailer_assets`.

## Credits
- HDRIs, PBR textures and props: [Poly Haven](https://polyhaven.com) (CC0)
- Fonts: Lilita One and Nunito (SIL Open Font License), the same as the first Merry Sling
- Heroes, enemies, Perchta, the sling, the beacons, the Ice Citadel (`tools/blender_build_citadel.py`) and the game icon (`tools/blender_make_icon.py`) were built procedurally in headless Blender (`tools/blender_build_characters.py`)
- Trees, terrain, sky, aurora and effects were generated procedurally in Godot
- Music: generated with Google Flow Music
- Cutscenes: generated with Google Flow (Omni 1.2 Flash) and converted to Theora `.ogv`
- Voices: Microsoft Edge neural TTS via `edge-tts` (`tools/make_voices.py`)
- Sound effects: synthesized with numpy (`tools/make_sfx.py`)
