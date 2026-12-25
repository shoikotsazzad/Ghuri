# Credits

Everything that ships with Ghuri: each third-party file with its source, author and licence,
and the files made for the game. An entry goes in here (and in `assets/CREDITS.md`, the copy
that ships) before the file goes into the game. `python3 tools/check_credits.py` checks that
every shipped file is listed in both, that every listed file exists, and that every licence is
one we may ship.

Third-party entries checked on 22 December 2026, on each source's own page. Original entries
checked on 25 December 2026.

## Fonts

All SIL Open Font License 1.1; each licence text ships beside its font.

| Font | File | Author | Licence | Source |
|---|---|---|---|---|
| Bebas Neue (the clock, scores, numbers, card titles) | `assets/fonts/BebasNeue-Regular.ttf`, `assets/fonts/OFL-BebasNeue.txt` | Dharma Type / The Bebas Neue Project Authors | SIL OFL 1.1 | https://github.com/google/fonts/tree/main/ofl/bebasneue |
| Roboto (body text and the HUD) | `assets/fonts/Roboto-Variable.ttf`, `assets/fonts/OFL-Roboto.txt` | The Roboto Project Authors | SIL OFL 1.1 | https://github.com/google/fonts/tree/main/ofl/roboto |
| Shrikhand (the logo, titles, headings, banners) | `assets/fonts/Shrikhand-Regular.ttf`, `assets/fonts/OFL-Shrikhand.txt` | Jonny Pinhorn | SIL OFL 1.1 | https://github.com/google/fonts/tree/main/ofl/shrikhand |

## Surface textures

All CC0 1.0 (public domain) from ambientCG, the colour and normal maps at 1K. The game divides
each colour map by its own average and tints it with a palette colour (`surface.gdshader`).

| Texture | File | Author | Licence | Source |
|---|---|---|---|---|
| Bark014 (tree trunks) | `assets/textures/bark014_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Bark014 |
| Ground103 (the field's playground) | `assets/textures/ground103_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Ground103 |
| Grass004 (field, paddy) | `assets/textures/grass004_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Grass004 |
| Ground037 (worn grass) | `assets/textures/ground037_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Ground037 |
| Concrete036 (roofs, the street) | `assets/textures/concrete036_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Concrete036 |
| Tiles142 (the player's roof) | `assets/textures/tiles142_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Tiles142 |
| Plaster007 (walls, parapets) | `assets/textures/plaster007_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Plaster007 |
| Bricks105 (brick buildings) | `assets/textures/bricks105_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Bricks105 |
| CorrugatedSteel005 (tin roofs) | `assets/textures/corrugatedsteel005_*.jpg` | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/CorrugatedSteel005 |

## Skies

| Sky | File | Author | Licence | Source |
|---|---|---|---|---|
| Hilly Terrain 01 (Pure Sky), 2K HDR | `assets/sky/hilly_terrain_01_puresky_2k.hdr` | Poly Haven (Dimitrios Savva, Jarod Guest) | CC0 1.0 | https://polyhaven.com/a/hilly_terrain_01_puresky |
| Kloofendal 48d Partly Cloudy (Pure Sky), 2K HDR (Pohela Boishakh) | `assets/sky/kloofendal_48d_partly_cloudy_puresky_2k.hdr` | Poly Haven (Greg Zaal, Jarod Guest) | CC0 1.0 | https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky |

## Music

| Track | Author | Licence | File | Used for | Source |
|---|---|---|---|---|---|
| Dhaka (ISRC USUAN1400003) | Kevin MacLeod | CC BY 4.0 | assets/audio/music/dhaka.mp3 | Story, the walk and the gear check | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Dhaka.mp3 |
| Vadodora Chill Mix (ISRC USUAN1400050) | Kevin MacLeod | CC BY 4.0 | assets/audio/music/vadodora_chill_mix.mp3 | Menus and the result screen | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Vadodora%20Chill%20Mix.mp3 |

CC BY 4.0 asks for this credit. It's also shown in the game, under Settings:

> "Dhaka" and "Vadodora Chill Mix" by Kevin MacLeod (incompetech.com)
> Licensed under Creative Commons: By Attribution 4.0
> http://creativecommons.org/licenses/by/4.0/

The tracks are unchanged. The game only sets their volume and fades them.

## Ambience and crowds

All CC0 1.0 (public domain), from BigSoundBank. No credit is required.

| Sound | Author | Licence | File | Used for | Source |
|---|---|---|---|---|---|
| Countryside (#97) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/countryside.ogg | Field: insects and birds | https://bigsoundbank.com/countryside-s0097.html |
| Wind in Tall Grass (#908) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/wind_grass.ogg | Wind, both places | https://bigsoundbank.com/wind-in-tall-grass-s0908.html |
| Wind in shrub (#907) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/wind_shrub.ogg | Stronger wind, winter festival | https://bigsoundbank.com/wind-in-shrub-s0907.html |
| Birds in the City #1 (#3575) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/city_birds.ogg | Rooftop: birds | https://bigsoundbank.com/oiseaux-en-ville-1-s3575.html |
| Outdoor Market #1 (#2728) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/crowd_market_1.ogg | Rooftop: people far off | https://bigsoundbank.com/outdoor-market-1-s2728.html |
| Outdoor market #2 (#2729) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/crowd_market_2.ogg | Field in a festival: people far off | https://bigsoundbank.com/outdoor-market-2-s2729.html |
| Shouts and Applauses of Teens #1 (#236) | Denis Chardonnet (as listed) | CC0 1.0 | assets/audio/ambience/cheer.ogg | A cheer at a cut during a festival | https://bigsoundbank.com/shouts-and-applauses-of-teens-1-s0236.html |
| Applause: 150 People (#19) | Joseph Sardin | CC0 1.0 | assets/audio/ambience/applause.ogg | Applause at a win during a festival | https://bigsoundbank.com/applause-150-people-s0019.html |

The two market recordings play quietly and through a low-pass filter, as the noise of the
streets around, so that no words come through. None has Bangla speech.

## Code

| Code | File | Author | Licence | Source |
|---|---|---|---|---|
| Nakama Godot client (online play) | `addons/com.heroiclabs.nakama/*` | Heroic Labs | Apache 2.0 | https://github.com/heroiclabs/nakama-godot (commit 6dc7b39, licence in `addons/com.heroiclabs.nakama/LICENSE`) |
| Godot Engine 4.7.2 (the engine inside every export) | (the exported game) | Juan Linietsky, Ariel Manzur and contributors | MIT | https://godotengine.org/license |

Godot's MIT licence asks that its copyright notice goes with the game. The engine also carries
third-party code under its own licences (FreeType, Jolt Physics, mbedTLS and others, listed in
Godot's `COPYRIGHT.txt`); its licence page explains which of them need a notice. Both notices
are in the game's Settings, under the music credit.

## Made for the game

Original work, made by this project's own scripts or by hand. No photos or third-party art.

| What | File | Author | Licence | Source |
|---|---|---|---|---|
| The four characters (models, rigs, animations) | `assets/characters/*.gltf`, `assets/characters/*.bin` | This project | Original | `tools/blender/make_characters.py` (Blender) |
| Character textures (outfits, faces, expression lines, hair, folds) | `assets/characters/textures/*` | This project | Original | `tools/blender/paint_outfits.py`; the "7" on the rival's jersey is drawn with Bebas Neue |
| Foliage cards | `assets/textures/foliage/*` | This project | Original | `tools/textures/make_foliage.py` |
| Noise texture | `assets/textures/noise_rgb.png` | This project | Original | `tools/textures/make_noise.py` |
| Icons, plain and kite-framed | `assets/ui/icons/*` | This project | Original | `tools/ui/make_icons.py` |
| Toggle and slider textures | `assets/ui/toggle_*.png`, `assets/ui/knob*.png` | This project | Original | `tools/ui/make_ui_textures.py` |
| Location thumbnails | `assets/ui/location_*.jpg` | This project | Original | Screenshots of the game itself |
| Game icon | `icon.svg` | This project | Original | Drawn by hand as an SVG |
| Credit files | `assets/CREDITS.md`, `addons/com.heroiclabs.nakama/VERSION.md` | This project | Original | This list |

Also original and built in code, so not files: the trees, palms and bamboo
(`src/world/props/tree_prop.gd`), the stones and grass (`scatter_prop.gd`), the kites, lines and
spools, the menu sunset (`src/ui/sunset_backdrop.gd`) and every sound effect (synthesised at
runtime by `src/core/sfx.gd`).

## Tools (not shipped)

Used to make or test the game; none of them ships with it.

- Godot Engine 4.7.2 editor (MIT).
- Blender 5 (GPL; what it makes from our own scripts is ours).
- Python 3 with Pillow (MIT-CMU) and NumPy (BSD).
- Nakama 3.42.0 (Apache 2.0) and PostgreSQL (PostgreSQL Licence), in Docker Compose for local
  online tests only. Not hosted.
- Lua 5.4 (MIT), to check the server modules (`luac -p`).
