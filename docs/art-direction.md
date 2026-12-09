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
- Player: red `#D7263D` with yellow `#F6C431`.
- Rival: violet `#6A3FA4` with pink `#E2508E`.

Nothing else in the world is this saturated, so a kite always reads at a glance. Red against
violet keeps the two kites easy to tell apart, and both show against blue sky and peach haze.
Those two kite colours are also used for each side's score and health bar on the HUD.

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
  (`#3B3036`) that stays readable against the haze.
- **Proportions:** kids 1.46–1.52 m (12–14 years), slim, with slightly large heads and hands
  for readability. The uncle is 1.68 m and heavier.
- **Outfits are painted patterns and flat colour, never photos:**
  - Main boy: beige checked shirt, brown half pants, red checked gamcha, bare feet, black hair.
  - Helper boy: light striped shirt, grey shorts, bare feet, short hair.
  - Rival kid: orange #7 jersey, black sports shorts, white sneakers with red laces, spiky
    brown hair.
  - Neighbour uncle: off-white panjabi, checked lungi, sandals, glasses, receding grey hair.
- **Colour rule:** clothes stay muted and earthy so the kites remain the most saturated things
  on screen. The rival's orange jersey and the gamcha's red are the brightest clothes allowed.

## HUD style

The ornate gold and red frames in `UI and HUD` suit menus and event banners later. The
in-match HUD stays light so it doesn't cover the sky.

- **Panels:**
  - Rounded rectangles, corner radius 14 px (at 1080p), no hard border.
  - Background dusk shadow `#3B3036` at 70% opacity.
  - A thin 2 px sun gold accent line along the top edge.
  - Padding 16 px left and right, 12 px top and bottom.
- **Text:**
  - Body text in Roboto, lime-wash `#F3ECDF` (slightly brighter for legibility).
  - Timer, scores, numbers and banners in Bebas Neue.
- **Shared style for wind, tension and timer:**
  - Same panel, same sun gold accent.
  - Bars are 10 px tall with fully rounded ends, on a lime-wash track at 15% opacity, and the
    fill is sun gold.
  - The wind indicator is a sun gold arrow inside a round dial.
  - The timer turns player red in the last 10 seconds.
- **Team colours:** the player's score and health bar use player red, the rival's use violet.
- **Banners:**
  - Large Bebas Neue in lime-wash with a soft dusk-shadow drop shadow.
  - "CUT!" is sun gold when you cut, and the rival's violet when your kite is cut.
- **Text tints:** on the dark panels, team text uses lightened tints of the kite colours so it
  stays legible: player `#E15C6D`, rival `#A283DB`.
