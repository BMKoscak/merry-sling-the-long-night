<div align="center">

<img src="docs/banner.svg" alt="Merry Sling: The Long Night, a 3D physics slingshot game set in a frozen Alpine valley" width="100%"/>

<br/>

<img src="icon.svg" alt="Merry Sling: The Long Night game icon" width="96"/>

# 🎄 Merry Sling: The Long Night

### A 3D Christmas physics-slingshot adventure: sling Santa's crew across a frozen Alpine valley and bring back the dawn.

[![Engine](https://img.shields.io/badge/Godot-4.8-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org)
[![Physics](https://img.shields.io/badge/Physics-Jolt-ff6b35?style=for-the-badge)](https://github.com/jrouwe/JoltPhysics)
[![Renderer](https://img.shields.io/badge/Renderer-Forward%2B-8a5bff?style=for-the-badge)](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
[![Platform](https://img.shields.io/badge/Platform-Windows-0078D6?style=for-the-badge&logo=windows&logoColor=white)](#-play)
[![Levels](https://img.shields.io/badge/Levels-12-2dffb0?style=for-the-badge)](#%EF%B8%8F-the-campaign)

[![Last commit](https://img.shields.io/github/last-commit/BMKoscak/merry-sling-the-long-night?style=flat-square&color=ffb347)](https://github.com/BMKoscak/merry-sling-the-long-night/commits/main)
[![Stars](https://img.shields.io/github/stars/BMKoscak/merry-sling-the-long-night?style=flat-square&color=ffd36b)](https://github.com/BMKoscak/merry-sling-the-long-night/stargazers)
[![Issues](https://img.shields.io/github/issues/BMKoscak/merry-sling-the-long-night?style=flat-square)](https://github.com/BMKoscak/merry-sling-the-long-night/issues)
[![Repo size](https://img.shields.io/github/repo-size/BMKoscak/merry-sling-the-long-night?style=flat-square)](https://github.com/BMKoscak/merry-sling-the-long-night)

**[▶ Play](#-play)** · **[🎮 Controls](#-controls)** · **[🗺️ Campaign](#%EF%B8%8F-the-campaign)** · **[🛠️ Build](#%EF%B8%8F-build-from-source)** · **[🎬 Trailer](#-trailer)** · **[🙏 Credits](#-credits)**

</div>

---

## 📖 Table of contents

<details open>
<summary><b>Click to expand or collapse</b></summary>

- [✨ About the game](#-about-the-game)
- [🌟 Features](#-features)
- [▶ Play](#-play)
- [🎮 Controls](#-controls)
- [🗺️ The campaign](#%EF%B8%8F-the-campaign)
- [🏘️ The living valley](#%EF%B8%8F-the-living-valley)
- [🛠️ Build from source](#%EF%B8%8F-build-from-source)
- [🧪 Silent autotests](#-silent-autotests)
- [🎬 Trailer](#-trailer)
- [📁 Project structure](#-project-structure)
- [🙏 Credits](#-credits)
- [❓ FAQ](#-faq)

</details>

---

## ✨ About the game

> *The sun no longer rises.*

**Merry Sling: The Long Night** is the 3D sequel to *Merry Sling*, a destruction-physics slingshot game built in **Godot 4.8** with **Forward+** rendering and **Jolt Physics**.

**Perchta**, the winter witch and Krampus's mother, has stolen the **Solstice Star**. Santa's crew slings its way across a frozen Alpine valley and lights **three beacons** to bring back the dawn.

Aim, pull, release, and watch it all fall apart.

## 🌟 Features

| | Feature |
|---|---|
| 🎯 | **Physics-driven destruction.** Crates, kegs, planks and ice break under Jolt Physics. |
| 🗺️ | **12-level campaign** in three chapters, ending with a fight against Perchta at her Ice Citadel. |
| 🦸 | **Heroes with special abilities.** Click in mid-flight to trigger them. |
| 🏘️ | **A living, festive valley.** Lantern posts, string lights, presents, panicking villagers and raiding shades. |
| 🌌 | **Procedural night sky.** Custom shaders for aurora, moon, terrain, foliage and cracks. |
| 🎬 | **Cinematic cutscenes and trailer** made with Google Flow. |
| 🎵 | **Original soundtrack, neural voices and synthesized SFX.** |
| 🤖 | **Built-in aiming bot and screenshot test harness** for QA and performance checks. |

## ▶ Play

1. Get `MerrySling_TheLongNight.exe`. It is a single self-contained file with no install step.
2. Run it.
3. Light the beacons.

> [!NOTE]
> Builds are kept out of git and published on the **[Releases page](https://github.com/BMKoscak/merry-sling-the-long-night/releases)**. If you build it yourself, the output goes to `build/MerrySling_TheLongNight.exe`.

## 🎮 Controls

| Input | Action |
|---|---|
| 🖱️ **Point the mouse** | **Aim.** The dotted arc lands where you point (a red ring means a hit). |
| 🖱️ **Press LMB and drag down** (or hold `Space` / `RT`) | **Pull.** A short drag lobs, a long drag smashes. |
| 🖱️ **Release** | **Fire.** |
| 🖱️ **Click in flight** | **Hero ability.** |
| 🖱️ **RMB** | Cancel the pull, or view the fort. |
| `H` | How to play |
| `R` | Restart |
| `Esc` | Pause |

<details>
<summary>💡 <b>Pro tips</b></summary>

- A **short drag lobs** and a **long drag smashes**. Pick the one that suits the target.
- Watch for the **red ring**. It means the shot will hit.
- Use your **hero ability** in flight.
- Beating a raider **relights every lantern it snuffed**, and every light still burning pays **+2,000 points** when you win.

</details>

## 🗺️ The campaign

Twelve levels across three chapters: **The Hearth**, **The Pines** and **The Peak**.

```mermaid
flowchart LR
    A["🔥 Chapter 1<br/>The Hearth"] --> B["🌲 Chapter 2<br/>The Pines"] --> C["🏔️ Chapter 3<br/>The Peak"] --> D["❄️ Ice Citadel<br/>Perchta"] --> E["🌅 Dawn"]
    style A fill:#ff8c42,color:#000
    style B fill:#2d6a4f,color:#fff
    style C fill:#4a6fa5,color:#fff
    style D fill:#8a5bff,color:#fff
    style E fill:#ffd36b,color:#000
```

<details>
<summary>🔥 <b>The Hearth</b>: learn the ropes</summary>

Level 1-1 has no raiders and teaches you to aim, pull, release and use a special. From 1-2 on, raiders roam the village.

</details>

<details>
<summary>🌲 <b>The Pines</b></summary>

The second chapter of the campaign, set among the pines of the valley.

</details>

<details>
<summary>🏔️ <b>The Peak</b>: the road to the Citadel</summary>

The final chapter, ending at the **Ice Citadel** and the fight against **Perchta**.

</details>

## 🏘️ The living valley

Every map is dressed for the festival: lantern posts, string lights, decorated trees, piles of presents, and villagers going about their night.

From **level 1-2** on, roaming shades raid the village. They:

- 🏮 snuff lanterns
- 🎁 smash presents
- 😱 make villagers run in panic
- ❄️ throw snowballs at your sling

Raiders count as shades you must defeat. Beating one **relights every lantern it put out**. When you win, **each light still burning pays a 2,000-point bonus**.

## 🛠️ Build from source

**Requirements:** [Godot 4.8](https://godotengine.org/download) (stable). Export also needs the Windows export templates.

```bash
git clone https://github.com/BMKoscak/merry-sling-the-long-night.git
cd merry-sling-the-long-night

# run the game
Godot_v4.8-stable_win64.exe --path .
```

Or open the folder in the Godot editor and press **F5**.

**Export a release build:**

```bash
Godot_v4.8-stable_win64.exe --headless --path . --export-release "Windows Desktop" build/MerrySling_TheLongNight.exe
```

## 🧪 Silent autotests

The game has a screenshot test harness. Images are saved to `_shots/`, sound is muted, and the save file is never touched.

```bash
Godot_v4.8-stable_win64.exe --path . --audio-driver Dummy -- --autotest=<mode>
```

<details>
<summary><b>All test modes</b></summary>

| Mode | What it does |
|---|---|
| `title`, `journey`, `story`, `portraits`, `settings`, `credits`, `howto`, `pause` | Screenshot the matching screen |
| `tutorial` | A new player plays 1-1 with injected mouse input and follows the coach |
| `life` | Watches 1-2 while raiders roam, snuff lights and throw snowballs |
| `<level id>` (e.g. `2-1`) | Fires one shot |
| `win:<level>` | Runs the kill-cam, beacon and results flow |
| `bot:<ids>` or `bot:all` | An aiming bot plays levels for real and prints result, stars and FPS |
| `perf:<level>` | Measures the FPS cost of each render feature |

</details>

## 🎬 Trailer

`build/MerrySling_TheLongNight_Trailer.mp4` is the master, and `_web.mp4` is a smaller version for sharing. It follows the shape of a cinematic launch trailer: the Blind Dragon Studios logo, slow letterboxed world-building with short story cards, a silent beat and a bold tagline, a gameplay montage cut to the boss theme, the sunrise, then the title and an end card.

<details>
<summary><b>Rebuild the trailer</b> (all silent)</summary>

1. Record the in-game shots with Godot Movie Maker:
   ```bash
   bash _rec/record.sh vista_village vista_pines vista_peak vista_citadel title raider cheer play:1-3:3 play:2-2:3 play:3-1:3 play:3-4:4 finish:1-4
   ```
   Shot scripts are in `scripts/debug/trailer.gd`.
2. Build the cards and the edit:
   ```bash
   cd tools && python trailer_cards.py && python make_trailer.py
   ```
   Set `FFMPEG` if ffmpeg is not on your PATH. The edit itself is `tools/trailer_edit.py`. The Flow clips, fonts and studio logo it uses are in `tools/trailer_assets`.

</details>

## 📁 Project structure

```text
merry-sling-the-long-night/
├── assets/      # audio, characters, fonts, HDRIs, models, textures, video
├── scenes/      # Godot scenes (main.tscn, autoload, data, game, ui, world)
├── scripts/     # GDScript gameplay, UI and debug/trailer scripts
├── shaders/     # aurora, cracks, foliage, moon, night sky, terrain
├── tools/       # Blender, audio, voice and trailer pipelines (Python)
├── docs/        # README artwork
└── project.godot
```

## 🙏 Credits

- 🌍 **HDRIs, PBR textures and props:** [Poly Haven](https://polyhaven.com) (CC0)
- 🔤 **Fonts:** Lilita One and Nunito (SIL Open Font License), the same as the first Merry Sling
- 🧊 **3D art:** heroes, enemies, Perchta, the sling, the beacons, the Ice Citadel (`tools/blender_build_citadel.py`) and the game icon (`tools/blender_make_icon.py`) were built procedurally in headless Blender (`tools/blender_build_characters.py`)
- 🌲 **Procedural in Godot:** trees, terrain, sky, aurora and effects
- 🎵 **Music:** generated with Google Flow Music
- 🎞️ **Cutscenes:** generated with Google Flow (Omni 1.2 Flash) and converted to Theora `.ogv`
- 🎙️ **Voices:** Microsoft Edge neural TTS via `edge-tts` (`tools/make_voices.py`)
- 🔊 **Sound effects:** synthesized with numpy (`tools/make_sfx.py`)

A **Blind Dragon Studios** game.

## ❓ FAQ

<details>
<summary><b>What is Merry Sling: The Long Night?</b></summary>

A 3D Christmas slingshot and destruction-physics game made in Godot 4.8. Santa's crew fights to restore the sunrise.

</details>

<details>
<summary><b>Which platforms does it run on?</b></summary>

The included export preset targets Windows desktop. The project is open Godot source, so you can add other export presets yourself.

</details>

<details>
<summary><b>Do I need to install anything to play?</b></summary>

No. The release build is a single self-contained `.exe`.

</details>

<details>
<summary><b>Can I report a bug?</b></summary>

Yes. Open an [issue](https://github.com/BMKoscak/merry-sling-the-long-night/issues). Many problems can be reproduced with the silent autotests above.

</details>

---

<div align="center">

**If this game brightened your long night, please ⭐ the repo!**

<sub>Keywords: Godot 4 game · 3D slingshot game · physics destruction game · Christmas game · Santa game · Jolt Physics · indie game · Forward+ · Merry Sling</sub>

</div>
