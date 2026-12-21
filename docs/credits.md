# Audio credits

Every music track and recorded sound in the game: its source, author and licence. An entry goes
in here before the file goes into the game. (All other assets: `assets/CREDITS.md`.)

Checked on 22 December 2026, on each source's own page.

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
streets around, so that no words come through.

## Made in the game

The sound effects (the lines sawing, a line snapping, thuds, button clicks) are synthesised at
runtime by `src/core/sfx.gd`.
