# Asset credits

Every third-party asset shipped with the game, with its source and licence.

| Asset | Path | Author | Licence | Source |
|---|---|---|---|---|
| Bebas Neue (titles) | assets/fonts/BebasNeue-Regular.ttf | Dharma Type / The Bebas Neue Project Authors | SIL OFL 1.1 (assets/fonts/OFL-BebasNeue.txt) | https://github.com/google/fonts/tree/main/ofl/bebasneue |
| Roboto (body, HUD) | assets/fonts/Roboto-Variable.ttf | The Roboto Project Authors | SIL OFL 1.1 (assets/fonts/OFL-Roboto.txt) | https://github.com/google/fonts/tree/main/ofl/roboto |
| Bark texture (tree trunks) | assets/textures/bark014_*.jpg | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/a/Bark014 |
| Sky: Hilly Terrain 01 (Pure Sky), 2K HDR | assets/sky/hilly_terrain_01_puresky_2k.hdr | Poly Haven (Dimitrios Savva, Jarod Guest) | CC0 1.0 | https://polyhaven.com/a/hilly_terrain_01_puresky |

Foliage textures in `assets/textures/foliage/` are original, painted from simple shapes by
`tools/textures/make_foliage.py` (no photos, no third-party art). Trees, palms and bamboo are
built in code (`src/world/props/tree_prop.gd`).

All other visuals are procedural geometry made in code. Sound effects are
synthesised at runtime (`src/core/sfx.gd`). No recorded audio files.
