# Ghuri

A 3D kite-flying and kite-fighting game set in Bangladesh. Players fly fighter kites
(ghuri) from town rooftops and village fields, and cut rival kites by sawing their
lines with abrasive manja string. A cut kite drifts away.

## Project rules

- **Engine:** Godot 4.x standard build (not .NET). **GDScript only.** Currently Godot 4.7.2.
- **Platform:** PC first. Keep the project Android-ready: Compatibility renderer,
  ETC2/ASTC texture import on, every control goes through the Input Map (no hard-coded keys).
- **Language:** all in-game text is English. No Bangla text anywhere in the game.
- **Assets:** only free tools and free or CC0/CC-BY assets. No paid assets or plugins.
  Record every third-party asset and its licence in `assets/CREDITS.md`.
- **Fonts:** Bebas Neue for titles and banners, Roboto for body and HUD text (both OFL,
  in `assets/fonts/`). Use the theme in `src/ui/theme.tres`, not ad-hoc font loads.
- **Version control:** Git. Commit after each working feature.
- **Reference images:** live in `reference/`, outside `assets/`. They are for mood and shape
  only and must never ship. `reference/.gdignore` keeps Godot from importing them, and
  `.gitignore` keeps them out of git (only `reference/INDEX.md` is committed).
- **Tuning:** every physics and gameplay number lives in an exported field on a
  `Resource` in `tuning/*.tres`, so it can be changed in the Inspector without touching code.
  Don't hard-code tuning numbers in scripts.
- **Workflow:** one feature at a time. Run the game (and the headless tests) after each step
  and report errors with the exact console output.

## Folder layout

```
project.godot          Godot project (Compatibility renderer, Jolt physics, 60 Hz)
CLAUDE.md              This file
docs/                  Art direction (art-direction.md, palette) and screenshots. Godot-ignored
assets/                Shipped assets only
  fonts/               Bebas Neue + Roboto with OFL licences
  sky/                 Poly Haven CC0 sky HDRI
  textures/            ambientCG CC0 surface textures, painted foliage cards, noise
  characters/          The four character glTFs and their painted textures
  CREDITS.md           Third-party asset licences
reference/             Mood/shape references (git-ignored, Godot-ignored). INDEX.md lists them
tuning/                All tuning values as .tres resources (edit these in the Inspector)
src/
  core/                Game autoload (scene flow, command-line flags), sfx helper
  core/tuning/         Resource classes behind tuning/*.tres
  world/               Wind field, location base script, Atmosphere (sky, lights, fog, grade)
  world/props/         Blocks, trees/palms/bamboo, scattered stones and grass, contact
                       shadows, crash dust
  world/surfaces/      Triplanar surface shader and its materials (dirt, grass, plaster...)
  world/locations/     rooftop_town.tscn, field_village.tscn
  characters/          CharacterModel (toon people, animation, arm IK), toon/outline shaders
  kite/                Kite rigid body (aerodynamics, bridle) and its procedural mesh
  line/                KiteLine: Verlet chain string, rendering, cutting
  flyer/               Flyer: person + spool + kite + line + helper; launch, landing,
                       pack-up; player input
  ai/                  AIPilot: drives a Flyer's pull/steer like a player would
  combat/              CutManager: line contact, hooking, sawing damage, cuts, sparks
  match/               Match scene: timer, score, respawns, camera rig
  ui/                  Title screen, HUD, theme
tests/                 Headless simulation tests (run_tests.sh)
tools/                 One-off editor scripts (e.g. writing the Input Map)
  blender/             Blender Python that builds the characters; outfit texture painter
  textures/            Painters for the foliage cards and the noise texture
```

## Phase 1 scope (current sprint)

Goal: a prototype where a 2-minute fight feels satisfying.

- One rooftop and one field, both as simple placeholder shapes.
- One kite: a rigid body that responds to wind, with lift and drag.
- Hold a key to pull the line; release to let it out.
- The string is a chain of segments that bends with the wind.
- Cutting happens when two strings intersect. The cut kite drifts away.
- A simple AI opponent on the next rooftop that flies, approaches the player's line,
  pulls, and tries to cut.
- A 2-minute match timer, a win condition, a restart key, and basic HUD text.

**Done when:** a 2-minute match plays through, the kite responds to wind and input,
cuts work reliably, and the fight feels satisfying to the project owner.

Out of scope for Phase 1: characters, kite selection, shops, missions, multiplayer,
final art, music.

## Sprint 3 (current)

- **3A, look only:** HDRI sky, natural trees, textured ground and walls, four toon characters.
  No physics, rule or menu changes.
- **3B, menus and HUD:** one shared theme, main menu, profile and XP, kite select, pause menu,
  result screen, HUD restyle. No gameplay changes.
- **3C, Phase 2 content:** kite assembly, tails, 5–8 kites with stats, spools, two new
  locations. Physics values change only where a new kite needs them. Describe each new model
  (shape, size, colours) and wait for the owner's approval before building it; after building,
  load it in Godot and ask the owner to check it.

## Look (art direction)

`docs/art-direction.md` sets the look: late afternoon, hazy, warm sun against cool shadows, and
kites as the only saturated colours. Use its 7-colour palette for anything new. The kite red,
violet and their trims are kept for kites, team HUD colours and nothing else.

- **Atmosphere** (`src/world/atmosphere.gd`): one node per location builds everything from
  `tuning/look_rooftop.tres` / `tuning/look_field.tres` (`LookSettings`):
  - the sky (`hdri_sky.gdshader`): a Poly Haven CC0 photo (`sky_panorama`) rotated so its sun
    matches the sun light, clamped, pulled a little toward the palette (`palette_blend`), with
    warm horizon haze and thin procedural wisps that drift with the wind. With no photo it
    falls back to the procedural gradient (`gradient_sky.gdshader`);
  - the sun, the fill light, the ambient;
  - depth fog;
  - tone mapping (Filmic), contrast and saturation, and glow.
  The sun's bearing is measured from the downwind (camera) direction, so it stays to the
  player's left whatever the wind heading. In the editor the scene updates live as you edit
  the settings.
- **Ambient light:** `ambient_energy` only scales `ambient_color`. The sky's share of the
  ambient is set by `ambient_sky_contribution` alone (Godot behaviour). Too much of it washes
  the image out.
- **Contact shadows** (`src/world/props/contact_shadow.gd`): the Compatibility renderer has no
  SSAO, so props lay a soft dark ring on the surface they stand on.
  - BlockProp and TreeProp add one automatically (`contact_shadow`, `contact_spread`). Turn it
    off for slabs, roofs and anything that doesn't touch a floor.
  - Roof floors use an "inside" ring along their parapets.
  - Colour and global strength come from the LookSettings.
- **Surfaces** (`src/world/surfaces/`): BlockProp's `surface` picks a material (dirt, grass,
  worn grass, paddy, concrete, tiles, plaster, brick, tin). `surface.gdshader` maps a CC0
  texture in world space (triplanar), so tiling stays the same size on every block. The texture
  is divided by its own average and multiplied by the block's palette colour, so colours stay
  on palette. Large blotches, dust patches, grime at wall feet, rain streaks and chipped
  plaster (thin walls only) come from the shared noise texture. Blocks share unit meshes scaled
  to size, and one material per surface and colour (instance uniforms run out on the
  Compatibility renderer).
- **Plants** (`src/world/props/tree_prop.gd`): round trees, coconut palms and bamboo built in
  code from a bark shader and alpha-cut leaf cards (`foliage.gdshader`). They sway in the
  vertex shader (`sway.gdshaderinc`), stronger with height. Leaf textures are painted by
  `tools/textures/make_foliage.py`.
- **Scatter** (`src/world/props/scatter_prop.gd`): stones, dry grass and green tufts over an
  area, clumped by noise. One MultiMesh each, no collision.
- **Readability:**
  - **Kite size:** kites are drawn bigger than their physics (`visual_scale`) and never smaller
    than `min_screen_height` of the screen (`tuning/kite.tres`, Visual group). Physics and
    cutting are unchanged.
  - **Kite outline:** a dark border string (`outline_width`) keeps the diamond's shape against
    bright haze.
  - **Strings:** thin, at least `min_pixel_width` pixels wide (`tuning/line_*.tres`).
  - **Team colours:** player red/yellow, rival violet/pink, set on the Player and Rival nodes in
    `match.tscn`.
  - **Foot shadow:** each flyer has a soft blob under its feet.
- **Ground level:** in the field, the playground's top is at y = 0, where people stand; the grass
  sits a few centimetres lower. Keep walkable tops at the spot height so foot shadows aren't
  buried.
- **Locations** are generated, with palette colours, by a script kept outside the repo. Edit the
  scenes directly in Godot.

## Characters

- **CharacterModel** (`src/characters/character_model.gd`, `@tool`): shows one glTF from
  `assets/characters/` with toon shading (`toon.gdshader`: soft light band, cool shade tint, rim)
  and an inverted-hull outline (`outline.gdshader`).
- **Roles:**
  - FLYER, a child of a Flyer: idle, pull, holding poses, launch, cheer and sad, picked from
    the Flyer's kite state and the Match.
  - HELPER, under `Flyer/Helper`: walks or runs, then holds the kite up with both hands.
  - SPECTATOR: the neighbour uncle on the player's roof. He cheers or sulks at cuts and at
    the result.
- **It only reads state.** Two-bone IK (`arm_ik.gd`, a SkeletonModifier3D) puts the right
  wrist on the Flyer's `Hand` marker, where the line is pinned, and turns the fist along the
  line. The left hand holds a spool (latai) built in code, with a thread to the line hand.
  The Flyer's own spool mesh is hidden. The model stands 0.13 m behind the Flyer's origin, so
  the line arm reaches forward instead of folding up to the face.
- **Models:**
  - `tools/blender/make_characters.py` builds, rigs, animates and exports all four (main boy,
    helper boy, rival kid, uncle) in Blender 5.
  - `tools/blender/paint_outfits.py` paints their faces, hair and outfits as flat patterns.
  - Both are run by hand (see Running), and the outputs are committed.
- **Cost:** each visible skinned character costs about 1.7 ms on macOS OpenGL, so keep the
  count small.

## How the simulation works

- **Wind** (`src/world/wind.gd`): base speed and heading, gusts and direction wander from
  noise, stronger with height (power law). `Wind.current.sample(pos)` gives air velocity.
- **Kite** (`src/kite/kite.gd`): `RigidBody3D`. Flat-plate aerodynamics: normal force
  `q * A * Cn(angle of attack)` plus parasitic drag, where `q = 0.5 * rho * |apparent wind|^2`.
  The bridle turns the sail toward the line with a trim angle, so line tension makes the kite
  fly toward its nose. When the line goes slack the bridle loses control: the kite
  weathervanes, spins and drifts. That's the fighter-kite steering loop: slack to turn,
  pull to dash. A/D add direct steering. Cut kites have no tether and drift downwind.
- **Bridle height** (`bridle_height` in `tuning/kite.tres`, 0.5 = neutral): a low bridle
  loses lift and trim, so the kite sinks. A high bridle adds trim and spin and weakens
  self-righting, so it dives and spins. The HUD warns "SINKING" or "DIVING".
- **Line** (`src/line/kite_line.gd`): Verlet particle chain pinned to the hand and the kite
  bridle, with gravity and wind drag on every particle. It's for rendering and contact only.
  Tension is computed by the Flyer from path length vs. paid-out length (spring-damper).
- **Flyer** (`src/flyer/flyer.gd`): the reel. Holding pull reels in (up to a hand tension
  limit, past which the line slips). Releasing lets the kite draw line out at a rate that
  rises with tension.
- **Launch, landing and pack-up** (Flyer, tuning in `tuning/launch.tres`, `LaunchSettings`):
  - The kite has states: NONE, GROUNDED, HELD, HELPER, FLYING, PACKED. It is kinematic
    (frozen) in every state but FLYING. Poses blend smoothly, and on release the kite
    keeps its hand speed (capped), so it never jumps.
  - **Hand launch:** the kite lies at the flyer's feet, downwind. Hold pull to lift it to
    chest height; release to let the wind fill it.
  - **Climb gate:** lift is scaled down until the wind passes `min_launch_wind` and the line
    passes `min_climb_line`. A young kite gets extra trim to hover low while line pays out.
    Past that, fighter kites climb by pulling in the power zone.
  - **Slack drop:** letting line out with tension under `drop_tension_threshold` for
    `drop_delay` makes the kite drop.
  - **Helper launch** (`helper_launch`, toggle with H): a helper walks the kite out
    `helper_distance` downwind (stopping at a roof edge or wall) and holds it up. A tap of
    pull tugs it into the air (`tug_strength`). Afterwards the helper walks back and stands
    `helper_stand_distance` beside the flyer, on the side away from the other flyer.
    On the rooftop the roof edge limits the walk to about 2 m.
  - **Landing:** hold reel to wind in with the bridle eased. The kite glides to the top of
    the window (`landing_elevation_deg`) and comes down to the hand. It lands on a soft floor
    touch, or is caught near the hand. A grounded kite is hauled in along the floor.
  - **Nosedive:** cranking faster than `nosedive_reel_speed` (reel and pull together) for
    `nosedive_time` sends the kite nose-first into the ground: dust, a thud, a camera shake,
    and `nosedive_handling_penalty` off steering and reel speed next match (`Game.add_penalty`).
  - **Pack-up:** after the result the controls lock and the kite steers nose-up. After
    `pack_up_delay` the line winds in by itself (`auto_reel_speed`) until the kite lands,
    then it is hauled in and stowed. While packing, a kite resting slowly against anything
    counts as landed. Long lines take a while (rooftop up to about 30 s).
  - The kite reports touches (`touched`). A floor touch above `crash_speed`, or any touch
    while nosediving, is a crash.
- **Cutting** (`src/combat/cut_manager.gd`): closest points between the two strings, plus a
  side-flip test (with a direction-stable common normal) so fast crossings can't tunnel. On
  contact the lines hook: they are held on their own sides, and both kites are pulled from the
  hook point instead of the hand, so the hook holds. Pressing further in bends the line and
  raises tension. A hook ends only when a line lifts back off to its own side, the hook slides
  off a line's end, or the lines end up far apart. Each line loses health from sliding speed x
  the other line's manja sharpness x its own tension. A line moving along its own length
  (being pulled or let out) spreads the wear and loses less. Pulling while crossed is how you
  win the duel. When health reaches zero the line splits at the contact and the kite drifts
  away. `press_direction()`, `contact_fraction()` and `is_engaged()` tell the AI how to keep
  pressing.
- **Fights need long lines.** With 20 m lines and hands 10+ m apart, most of the other line is
  outside your wind window. Kites launch on 40 m (`start_length` in `tuning/line_*.tres`).
  To get more, let line out: release while the kite pulls.
- **AI** (`src/ai/ai_pilot.gd`, tuning in `tuning/ai_rival.tres`): it only sets `pull` and
  `steer` on its Flyer, the same inputs the player has. Its steering runs every frame and its
  decisions run once per `reaction_time`, with a random aim error. States:
  - WAIT: no kite.
  - CLIMB: gain height. If the line is short, let it out by swinging the kite through the
    power zone with the reel released.
  - HOLD: pause between attacks.
  - APPROACH: sweep the kite across the other line, back and forth, so its own line hooks over.
  - ENGAGED: press into the other line and pull. When losing badly, let line out instead (dheel).
  - RECOVER: the kite is too low, so climb. Danger and safe heights scale with line length.
  - Launching uses the same inputs: lift and release, tap to tug from the helper, let a young
    kite take line, and only swing through the power zone above `swing_floor`.
- **Match** (`src/match/match.gd`, rules in `tuning/match.tres`):
  - It runs in four phases:
    - LAUNCH: kites start on the ground. Controls on, cutting off, clock stopped. It ends when
      both kites are up (`launch_ready_line`, `launch_ready_height`) or after `launch_time_limit`.
    - COUNTDOWN: controls on, cutting off.
    - PLAYING.
    - FINISHED: controls locked; both flyers pack up, then `packed_up` is emitted.
  - The 2-minute clock keeps running through cuts and respawns. A cut scores for the attacker,
    and the victim gets a new kite after `respawn_delay`. Crashes don't score, only lose time.
  - First to `cuts_to_win` (3) wins straight away. Otherwise the most cuts at time-up wins, and
    equal is a draw.
  - A new kite is put on the ground and relaunched (`ground_kite()`). By default it also renews
    the survivor's worn line, so every duel starts even.
  - It emits `phase_changed`, `scored`, `kite_crashed` and `kite_relaunched`.
- **HUD** (`src/ui/hud.tscn`):
  - It shows the clock, score, line out, tension, both line healths, wind (arrow relative to
    the camera), and banners for countdown, FIGHT, CUT, CRASHED and the result.
  - "LINES CROSSED - PULL!" shows while you're hooked. The same callout warns "SINKING",
    "DIVING", "WIND TOO WEAK" (launching) and "REELING TOO FAST!". While reeling, the tension
    bar shows reel speed against the nosedive limit.
  - The status line gives launch, landing and pack-up prompts.
  - Control hints are read from the Input Map.
  - It finds its parent Match itself and only reads it.
  - **Style** (`src/ui/theme.tres`, per `docs/art-direction.md`):
    - Panels (`HudPanel`, `HudPanelTight`): rounded dusk panels at 70% with a sun gold top line.
    - Bars: 10 px, rounded, on a pale track. Tension is sun gold, health bars use team colours.
    - Fonts: Bebas Neue for numbers (`HudNumber`, `ScoreLabel`, `TimerLabel`), Roboto for
      captions (`HudSmall`, `HudCaption`).
    - The wind is a round dial (`wind_arrow.gd`).
    - Team text colours are exported on `hud.gd`.
- **Layout matters.** Flyers stand side by side across the wind (18–22 m apart). From the side,
  only the outer part of the other line is inside your window. Much further apart and nobody
  can reach anybody.

## Controls (Input Map actions)

| Action | Default |
|---|---|
| `pull` | Space, left mouse, gamepad A / right trigger |
| `steer_left` / `steer_right` | A / D, left and right arrows, left stick |
| `reel` (wind in to land; with pull = too fast) | S, down arrow, gamepad left trigger |
| `helper_launch` (toggle helper) | H, gamepad Y |
| `restart` | R |
| `menu` | Esc |

## Running

```
# Editor
/Applications/Godot.app/Contents/MacOS/Godot -e --path .
# Play (title screen)
/Applications/Godot.app/Contents/MacOS/Godot --path .
# Jump straight into a match: -- --location=rooftop|field  [--autopilot] (player flown by AI)
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/match/match.tscn -- --location=field
# Dev: cut the rival's line after N seconds (to check cut effects)
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/match/match.tscn -- --debug-cut=4
# Helper launches for both flyers, and a short match (seconds) to reach the pack-up quickly
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/match/match.tscn -- --helper-launch --match-seconds=20
# Dev screenshots: --screenshot=t1,t2 (seconds) --screenshot-dir=DIR --quit-at=T, and a fixed
# camera in the player's frame: --camera=px,py,pz,tx,ty,tz[,fov] (x right, y up, -z downwind)
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/match/match.tscn -- --location=field --autopilot --camera=1.5,1.45,-2.3,0,1.0,0,42 --screenshot=14 --screenshot-dir=/tmp/shots --quit-at=14.5
# Rebuild the characters (textures first, then models; Blender 5, Python 3 with Pillow + NumPy)
python3 tools/blender/paint_outfits.py
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/make_characters.py -- [main_boy helper_boy rival_kid uncle] [--preview DIR]
# Headless tests (physics sims, faster than real time): flight, line, cut, ai, launch, match
tests/run_tests.sh
tests/run_tests.sh cut     # one test
# One test with options (--verbose, --seed=N, --ai-debug):
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_runner.tscn --fixed-fps 60 -- --test=ai --verbose
```

## Code conventions

- Static typing everywhere (`var x: float`, `:=` where the type is obvious).
- `class_name` for reusable types. One script per node type.
- `##` doc comments on every exported field; they show as Inspector tooltips.
- Physics in `_physics_process` / `_integrate_forces` only, units in metres, seconds, kg, newtons.
- Gameplay code must not depend on the HUD or camera. Those read state; they never drive it.
