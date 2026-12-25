# Asset credits

Every third-party asset shipped with the game, with its source and licence. The full list,
with the original work, is `docs/credits.md`; `python3 tools/check_credits.py` checks both.

| Asset | Path | Author | Licence | Source |
|---|---|---|---|---|
| Bebas Neue (titles) | assets/fonts/BebasNeue-Regular.ttf, assets/fonts/OFL-BebasNeue.txt | Dharma Type / The Bebas Neue Project Authors | SIL OFL 1.1 (assets/fonts/OFL-BebasNeue.txt) | https://github.com/google/fonts/tree/main/ofl/bebasneue |
| Roboto (body, HUD) | assets/fonts/Roboto-Variable.ttf, assets/fonts/OFL-Roboto.txt | The Roboto Project Authors | SIL OFL 1.1 (assets/fonts/OFL-Roboto.txt) | https://github.com/google/fonts/tree/main/ofl/roboto |
| Shrikhand (logo, headings, banners) | assets/fonts/Shrikhand-Regular.ttf, assets/fonts/OFL-Shrikhand.txt | Jonny Pinhorn | SIL OFL 1.1 (assets/fonts/OFL-Shrikhand.txt) | https://github.com/google/fonts/tree/main/ofl/shrikhand |
| Bark texture (tree trunks) | assets/textures/bark014_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Bark014 |
| Dirt texture (field playground) | assets/textures/ground103_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Ground103 |
| Grass texture (field, paddy) | assets/textures/grass004_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Grass004 |
| Worn grass texture (field edges) | assets/textures/ground037_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Ground037 |
| Concrete texture (roofs, street) | assets/textures/concrete036_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Concrete036 |
| Floor tiles texture (player's roof) | assets/textures/tiles142_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Tiles142 |
| Plaster texture (walls, parapets) | assets/textures/plaster007_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Plaster007 |
| Brick texture (brick buildings) | assets/textures/bricks105_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Bricks105 |
| Metal sheet texture (tin roofs) | assets/textures/corrugatedsteel005_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/CorrugatedSteel005 |
| Sky: Hilly Terrain 01 (Pure Sky), 2K HDR | assets/sky/hilly_terrain_01_puresky_2k.hdr | Poly Haven (Dimitrios Savva, Jarod Guest) | CC0 1.0 | https://polyhaven.com/a/hilly_terrain_01_puresky |
| Sky: Kloofendal 48d Partly Cloudy (Pure Sky), 2K HDR (Pohela Boishakh) | assets/sky/kloofendal_48d_partly_cloudy_puresky_2k.hdr | Poly Haven (Greg Zaal, Jarod Guest) | CC0 1.0 | https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky |
| Music: Dhaka | assets/audio/music/dhaka.mp3 | Kevin MacLeod (incompetech.com) | CC BY 4.0 | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Dhaka.mp3 |
| Music: Vadodora Chill Mix | assets/audio/music/vadodora_chill_mix.mp3 | Kevin MacLeod (incompetech.com) | CC BY 4.0 | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Vadodora%20Chill%20Mix.mp3 |
| Sound: Countryside | assets/audio/ambience/countryside.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/countryside-s0097.html |
| Sound: Wind in Tall Grass | assets/audio/ambience/wind_grass.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/wind-in-tall-grass-s0908.html |
| Sound: Wind in shrub | assets/audio/ambience/wind_shrub.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/wind-in-shrub-s0907.html |
| Sound: Birds in the City #1 | assets/audio/ambience/city_birds.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/oiseaux-en-ville-1-s3575.html |
| Sound: Outdoor Market #1 | assets/audio/ambience/crowd_market_1.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/outdoor-market-1-s2728.html |
| Sound: Outdoor market #2 | assets/audio/ambience/crowd_market_2.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/outdoor-market-2-s2729.html |
| Sound: Shouts and Applauses of Teens #1 | assets/audio/ambience/cheer.ogg | Denis Chardonnet (as listed) | CC0 1.0 | https://bigsoundbank.com/shouts-and-applauses-of-teens-1-s0236.html |
| Sound: Applause: 150 People | assets/audio/ambience/applause.ogg | Joseph Sardin | CC0 1.0 | https://bigsoundbank.com/applause-150-people-s0019.html |
| Nakama Godot client (online play) | addons/com.heroiclabs.nakama/ | Heroic Labs | Apache 2.0 (addons/com.heroiclabs.nakama/LICENSE) | https://github.com/heroiclabs/nakama-godot (commit 6dc7b39) |
| Godot Engine 4.7.2 (the engine inside the game) | (the exported game) | Juan Linietsky, Ariel Manzur and contributors | MIT (notice in Settings) | https://godotengine.org/license |

Foliage textures in `assets/textures/foliage/` are original, painted from simple shapes by
`tools/textures/make_foliage.py` (no photos, no third-party art). Trees, palms and bamboo are
built in code (`src/world/props/tree_prop.gd`). `assets/textures/noise_rgb.png` is original
noise from `tools/textures/make_noise.py`. Stones and grass tufts are built in code
(`src/world/props/scatter_prop.gd`).

The four characters in `assets/characters/` (main boy, helper boy, rival kid, neighbour uncle)
are original: modelled, rigged and animated by `tools/blender/make_characters.py` in Blender.
Their outfit, face and hair textures are original flat paintings made by
`tools/blender/paint_outfits.py` (no photos, no third-party art). The "7" on the rival's jersey
is drawn with Bebas Neue (SIL OFL 1.1, listed above).

The menu backdrop (sunset skyline) is drawn in code (`src/ui/sunset_backdrop.gd`). The toggle
and slider textures in `assets/ui/` are original, painted by `tools/ui/make_ui_textures.py`.
The location thumbnails (`assets/ui/location_*.jpg`) are screenshots of the game itself.
The icons in `assets/ui/icons/` (plain glyphs and their kite-shaped framed copies in `framed/`)
are original, drawn from simple shapes by `tools/ui/make_icons.py`.

All other visuals are procedural geometry made in code. Sound effects are
synthesised at runtime (`src/core/sfx.gd`). Music and ambience are recordings, listed above and in
`docs/credits.md`. Music credit: "Dhaka" and "Vadodora Chill Mix" by Kevin MacLeod
(incompetech.com), licensed under Creative Commons: By Attribution 4.0
(http://creativecommons.org/licenses/by/4.0/).
