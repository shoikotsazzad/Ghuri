# Ghuri art direction (v1)

These notes set the look of the game before any final models are made. They come from
`reference/Sky and Ground`, `reference/Kite Pictures`, `reference/Locations` (Town Rooftop,
Playground or fields) and `reference/UI and HUD`. Reference images are for mood only and are
never shipped.

**In one line:** late afternoon in Bangladesh, about an hour before sunset. The air is warm,
dusty and hazy, the sky is the stage, and the kites are the brightest things in it.

![Palette](art-direction-palette.png)

## Colour palette

Seven core colours. Every hex value below was sampled from the golden-hour reference photos
and then softened slightly.

| Colour | Hex | Used for |
|---|---|---|
| Sky blue | `#6A9BC8` | Top of the sky, cool fill light |
| Horizon haze | `#EBC49C` | Bottom of the sky, fog, far distance |
| Sun gold | `#F2A65A` | Sunlight, lit edges, the sun's glow, HUD accent |
| Paddy green | `#66812C` | Grass, paddy fields, trees (darker when far away) |
| Lime-wash | `#E4DACA` | Whitewashed concrete roofs and walls, HUD text |
| Brick | `#A65B3E` | Brick parapets, mud walls, rusty tin |
| Dusk shadow | `#3B3036` | Shadow tint, water tanks, HUD panels |

**Derived colours:**
- **Pastel walls:** lime-wash tinted 15–25% toward sky blue, paddy green, brick or sun gold.
  This gives the mint, pale blue, pink and cream blocks seen in the rooftop photos.
- **Field dust:** `#C9AE8A`, sampled from the playground photos. It sits between lime-wash,
  sun gold and brick.

**Kite colours are kept for kites only:**
- Player: red `#D7263D` with yellow `#F6C431` (the starter kite, Classic Fighter).
- Rival: violet `#6A3FA4` with pink `#E2508E`.

Nothing else in the world is this saturated, so a kite always reads at a glance. Red against
violet keeps the two kites easy to tell apart, and both show against blue sky and peach haze.
Those two kite colours are also used for each side's score and health bar on the HUD.

**Shop kites** (`tuning/kites.tres`) each have their own paper colours, also saturated and also
for kites only. Two rules keep the sides readable whatever the player flies:
- The player's line, score and health bar stay player red. Only the paper changes.
- No player kite uses violet or pink as a main colour; those belong to the rival.

## Sky

- **Time:** late afternoon, sun about 20–25° above the horizon. It is golden but not yet a
  sunset, so the sky overhead stays blue and the kites keep their contrast.
- **Gradient:**
  - Sky blue at the top, fading warmer and paler down to horizon haze.
  - It is brightest on the side of the sky where the sun is.
  - The sun is a large, soft disc with a warm glow, never a hard white dot.
- **Clarity:** hazy, never crystal clear. The horizon has no hard line, and distant tree lines
  and buildings are pale, low-contrast silhouettes.
- **Clouds:** only a few thin, high wisps, warm on their undersides. No heavy monsoon clouds
  for now; those could become a weather variant later.
- **How it's built:** a Poly Haven CC0 sky photo (Hilly Terrain 01, pure sky), turned so its
  sun lines up with the sun light. To keep it on palette it is clamped, pulled about 20% toward
  the palette gradient, and given warm haze at the horizon. Thin procedural wisps drift slowly
  with the wind on top. Without the photo, the procedural gradient alone is the fallback.

## Light direction and mood

- **Sun:**
  - Low, warm, sun gold (light colour about `#FFD3A0`), about 22° up.
  - It sits to the player's left and a little behind, roughly 100–120° from the view direction.
  - Long shadows rake across the roof and field to the right and forward.
  - Kites get a warm lit edge.
- **Never behind the kite.** Shooting into the sun looks great in the photos but makes kites
  unreadable in play.
- **Fill:**
  - A soft, cool sky-blue fill from the opposite side, with no shadows.
  - Shadows are blue-violet (lifted dusk shadow) and never pure black, so shapes keep detail.
- **Shaping:** the warm lit side against the cool shadow side is the main way to give form.
  Textures add detail, never contrast that competes with it.
- **Exposure:**
  - Lower than now, so lime-wash roofs don't blow out to white.
  - Filmic tone mapping, a small saturation lift and gentle glow around the sun.
- **Mood:** calm, nostalgic and festive, like the rooftop after school.

## Ground and rooftop materials

- **All surfaces:**
  - Matte (rough, never shiny or metallic). Tin roofs are the only slight sheen.
  - Tiled CC0 photo textures (ambientCG) give the grain: dirt, grass, concrete, floor tiles,
    plaster, brick and tin. Each texture is divided by its own average colour and tinted with
    the block's palette colour, so it adds detail without changing the palette.
  - Large soft blotches and dust patches break up the tiling. Walls darken toward the floor
    (grime) and carry faint rain streaks. Thin walls such as parapets have chipped plaster
    showing brick at the edges.
  - A few stones and dry grass tufts sit on the field and in roof corners.
- **Rooftop:**
  - Whitewashed concrete floor (lime-wash), slightly dirtier and darker toward the parapet.
  - Parapet walls in pastel lime-wash, some with brick coping.
  - Black water tanks (dusk shadow) and a stair room (chilekotha) with a dark door.
  - Neighbouring roofs are pastel blocks that fade into haze with distance.
- **Field:**
  - Dry, dusty earth in the middle (field dust), worn into grass at the edges.
  - Paddy green fields beyond.
  - Darker green tree lines and palms on the horizon, and haystacks in a muted sun gold.
- **Depth rule:** fog fades everything toward horizon haze.
  - Near: full colour and contrast.
  - Middle distance: softer.
  - Far: a pale silhouette.
- **Grounding:** objects must sit on the ground. The Compatibility renderer (kept for Android)
  has no screen-space ambient occlusion, so this is faked in three ways:
  - Soft directional shadows.
  - A dark gradient where walls meet floors.
  - A soft blob shadow under the flyer and small props.

## Characters

- **Style:** soft toon shading, not photoreal. One light band with a soft edge, shade tinted
  cool violet-grey (never black), a faint warm rim on the lit side, and a thin dark outline
  (`#3B3036`) that stays readable against the haze. On bare skin the outline is a warm dark
  brown (`#4A302A`), and round the face it is half as thick, so the jaw never reads like a
  sticker's edge.
- **Skin** is shaded on its own terms: a softer band, a warm shade, a faint reddish band where
  the light turns (light under the skin), no rim and almost no shine. Its colour is a little
  desaturated in the shader, because the warm sun and the grade push brown skin toward orange.
  Faces read as warm brown, never orange or plastic.
- **Faces are painted, semi-realistic:** narrow oval heads that taper to a small rounded chin,
  with sculpted sockets, brow ridge, nose, cheekbones, lips and chin under a painted texture.
  Eyes are large almonds with a hooded upper lid that cuts a big dark iris (a darker rim, a
  lighter ring round the pupil, one small soft catchlight), a heavy lash line past the outer
  corner and warm off-white whites. Brows are heavy strokes close over the eyes. Two lips: a
  darker upper lip with its bow, a fuller lower one with a shadow under it. The forehead, bridge
  and chin top are lighter; the cheeks and nose tip warmer; the sockets, cheek hollows and upper
  lip cooler.
- **Expressions:** happy (an open grin with the upper teeth, cheeks and lower lids lift, smile
  folds and crinkles at the eye corners), focused (brows knit with two furrows between them,
  lids narrow, lips pressed) and sad (inner brows up with forehead folds, lids droop, corners
  down, the chin pushed up). They should read from the gameplay camera, so they move the face,
  and the lines that come with each fade in with it.
- **Hair** is chunky locks with curled, tapered tips, a crease down each lock, lighter ends and
  a sheen band, never a smooth helmet. The main boy's is a tousled mop with a fringe; the
  helper's is short and side-parted.
- **Proportions:** kids 1.46–1.52 m (12–14 years), slim, with slightly large heads and hands
  for readability. The uncle is 1.68 m and heavier.
- **Outfits are painted patterns and flat colour, never photos.** Every top and bottom has a
  painted fold map, so creases stay in place whatever the pattern's scale.
  - Main boy: blue-beige plaid shirt, brown half pants, red checked gamcha, bare feet, messy
    black hair.
  - Helper boy: brick-red shirt with thin cream stripes, navy denim shorts, sandals, short
    black hair.
  - Rival kid: orange #7 jersey, black sports shorts, white sneakers with red laces, spiky
    brown hair, freckles.
  - Neighbour uncle: off-white panjabi with faint stripes, checked lungi, sandals, thin round
    glasses, a moustache, receding grey hair.
- **Colour rule:** clothes stay muted and earthy so the kites remain the most saturated things
  on screen. The rival's orange jersey and the gamcha's red are the brightest clothes allowed.

## Menus and HUD (Sprint 3B)

Menus and the HUD sit on top of the world as their own layer, so they get their own small
palette: cool slate panels frame the warm late-afternoon scene, a warm orange-red accent echoes
the sun and brick, and teal, which never appears in the world, marks the one thing to look at.
The ornate gold and red frames in `UI and HUD` were mood only; the panels stay plain.

**UI palette** (constants in `tools/ui/make_theme.gd`):

| Colour | Hex | Used for |
|---|---|---|
| Accent | `#EF6A3A` (hover `#FF7F4F`, pressed `#C8512B`) | Primary buttons, panel borders, tension bar, stat bars, FIGHT!/CUT!/LAUNCH!, the crossed-lines callout |
| Cream | `#F7ECD8` | All text (captions at 60–70%) |
| Slate | `#1B2638` at 85% | Panels; cards `#26344B`, hover `#30425F`, insets `#111A28` |
| Teal | `#36C2B0` (light `#5FD8C8`) | The one highlight: XP bar, selected card, toggles, toast borders, info icons, wind arrow |
| Shadow | `#060A12` | Drop shadows and inner shadows |
| Team | player `#D7263D`, rival `#9063CE` | Score chips and health bars (rival violet lifted to read on slate) |

**Shapes** ("Arcade Slash", chosen in the UI audit, `docs/ui-and-characters.md`):
- Everything that acts or alerts leans forward by one slant (`SLANT` 0.32 in
  `tools/ui/make_theme.gd`, about 18 degrees): buttons, status chips, the scoreboard, toasts,
  warning plates, the banner band, bars and the tension blocks. The lean is a StyleBoxFlat
  skew, so every slanted shape has the same angle whatever its height. Code-drawn widgets read
  it from the theme (`slant_percent` under `Slash`).
- Panels and cards don't lean (they are too tall); they have cut corners instead, a big cut at
  top left and bottom right and a small one at the other two. Their edge is a thin accent line
  with a faint cream line 4 px inside it, over a soft inner shadow, a top-light and a drop
  shadow.
- Bars are 10 px tall, slanted, on a pale cream track.
- Icons are original (`tools/ui/make_icons.py`): white glyphs, tinted where needed, and for
  buttons a copy in a kite-shaped frame: a dark glass diamond with a warm glow inside and a
  cream edge. `UiFx` swaps the framed copy in on every button except quiet and card buttons.

**Type** (Sprint 4). One size scale for every screen (`SIZE` in `tools/ui/make_theme.gd`, px at
the 1600 x 900 base): caption 15, small 16, body 19, lead 23, card 28, heading 40, score 44,
title 56, display 80, banner 104, logo 150.
- Shrikhand (a round, festive display face, OFL): the GHURI logo, screen titles, panel headings
  and match banners.
- Bebas Neue: the clock, scores, numbers, card titles and callouts.
- Roboto: body text. Buttons are Roboto Bold in capitals with wide letter spacing; captions are
  Roboto SemiBold in capitals.

**Buttons:** slanted glass. Dark slate (orange for the one main action, teal to confirm) with a
soft top-light, a darker foot, a hairline along the top, a thin edge, and an accent bar standing
off the left end. On hover the edge lights up and the drop shadow turns into an orange glow
round the slanted shape; pressed, the face darkens. Hover also lifts the button a little and
sweeps a light across it, clipped to the slanted face; pressing squashes it. Quiet buttons
(Back, Change kite) are bare until hovered. Every menu button has a framed icon. The `UiFx`
autoload adds the motion, the capitals, the framed icons and the click sounds to every Button,
so no button is styled by hand. Buttons in a row need about 22 px between them for the bar.

**Logo:** the GHURI title is drawn in layers (`TitleText`): a warm glow, a drop shadow, a dark
outer outline, a sun-gold inner outline and a cream-to-gold fill with a glint that passes every
few seconds, plus a small kite on a curling string.

**Shop tiers:** each kite has a rarity frame: Common cream, Rare teal, Epic accent, Legendary sun
gold. Epic and Legendary glow with slow rays; Legendary has a crest. Unlocked cards catch a
sheen every few seconds. A locked kite is its own silhouette (its colours darkened) behind a lock
plate with the XP still needed.

**Screen changes:** a diagonal slash covers every scene change (`UiFx.wipe`, about a quarter of
a second each way): a slate panel leaning like the buttons sweeps in behind a cream line and two
accent bands, a kite mark flashes in the middle while the screen is covered, and the panel
sweeps off to the right.

**HUD layout** (1600 x 900 base):
- **Top centre:** the slanted scoreboard: a player-red block at its left end, YOU, score, clock,
  score, RIVAL, a rival-violet block at its right end. On a cut the scorer's number jumps and
  flashes and the board bumps. The clock turns player red in the last 10 seconds.
- **Top left:** the wind card: a teal arrow in a round dial (relative to the camera), m/s, and a
  chip saying what the wind is doing: Steady, Gust, Lull, or Too weak while launching.
- **Top right:** the rival card: a kite icon in the rival's colours, their line health and a
  status chip with what they're doing ("Coming for your line", glowing when lines are crossed).
- **Bottom left:** your line card: a kite icon in your kite's colours, line out, a segmented
  tension bar (teal, then sun gold, then accent near the slip limit, where it pulses; reel speed
  while landing) and your line's health. Under it, icon status chips: Hooked, Slipping, Ratchet
  locked, Letting out, Reeling in, Bent spar. A kite icon fades while that kite is down.
- **Bottom centre:** the warning plate, then a toast with the next step (fades in and out), then
  the control hints toast (shown at the launch and at FIGHT, fades after 7 s, off when hints are
  off in Settings). The warning plate is slanted with an icon and slides in from the right and
  out to the left: accent with the crossed-lines icon for LINES CROSSED - PULL!, red with a
  warning sign for sinking, diving and reeling too fast, teal with the wind icon for weak wind.
- **Banners:** large Shrikhand in the middle on a slanted dark band with accent rules that
  slashes in from the left as the words pop. Accent for LAUNCH!, FIGHT! and your cuts, the
  rival's violet when your kite is cut.
- **Text tints:** on the dark panels, team text uses lightened tints of the kite colours so it
  stays legible: player `#E15C6D`, rival `#A283DB`.

**Menu backdrop:** the main menu draws its own sunset in code: sky bands, the sun with two layers
of light (wide soft shafts turning slowly, fine rays) and a flat flare streak, soft clouds, a
warm glow behind the hero kite, birds, far kites, and four skyline layers in haze (farthest, far
with a radio mast and its blinking light, middle with a few lit windows, near), with water
tanks, wires and a swaying palm. Roof edges facing the sun catch a warm rim. The layers shift a
little with the mouse. The chosen kite
flies large in front: shaded paper (billow, creases, grain), a string down to the bottom of the
screen, swaying and bobbing in the breeze.
