# Sprints 8 and 9: audit

Written 22 December 2026, before any change. It covers the reference folders, the images
behind the wind and weather visuals, and the face guide. Assumptions are logged in
`docs/decisions.md`.

## 1. Reference folders and what each one improves

The brief names `reference/ui`, `reference/props`, `reference/characters` and
`reference/environment`. On disk they are `reference/UI and HUD`, `reference/Props`,
`reference/Characters` and, for the environment, `reference/Sky and Ground` plus
`reference/Locations` (no folder is called "environment"). The Mac's file system ignores case,
so `reference/props` and `reference/characters` open the same folders.

| Folder | Files | Improves |
|---|---|---|
| UI and HUD/Icons | 7 | Button icons and HUD chips: glowing glyphs on a radial burst with a bright rim. The model for the weather card, the chase marker and the workshop icons. |
| UI and HUD/Kite Selection | 15 | Kite Shop and the new **Workshop** tab (an equipment screen with slots around a large hero), the **rivalry board** (heraldic area banners, a territory map). |
| UI and HUD/Mission and event banner | 11 | Festival banner, the HUD **warning banners** (gusty wind), the rivalry titles (hanging banners, ornate plates). |
| UI and HUD/Menu Background | 17 | Main menu hero (already used in Sprint 4 B). |
| UI and HUD/Phone mode and filter | 15 | Layouts for a later phone build; not used here. |
| UI and HUD/Fonts | 5 | Display type (Shrikhand and Bebas Neue are in use). |
| Props/Trees, crops and others | 32 | Tree, palm, bamboo and banana **sway**, paddy and grass **bending in gusts**. |
| Props/Vehicles or vehicles view | 19 | The placeholder **bicycle** for the chase (a plain roadster with a basket). |
| Props/Village Walls and home | 21 | Not used: props wait for the props sprint. |
| Characters/Main Character | 7 | The main boy's face, hair, plaid shirt and gamcha (**Part G**). |
| Characters/Town Boy | 3 | The helper boy's face and build. |
| Characters/Rival kid | 3 | The rival's face. |
| Characters/Neighbor Uncle | 4 | The uncle's face, glasses and panjabi. |
| Characters/More Character | 9 | Background people; not used. |
| Sky and Ground (environment) | 38 | **Weather states**: clear and cloudy skies, clouds, light and fog; the grass ground. |
| Locations/Town Rooftop | 19 | Rooftop **flags**, the **festival sky** full of kites, crowded roofs. |
| Locations/Roads, Playground or fields | 16 + 25 | The **chase**: landing spots on lanes, roads and open fields. |

## 2. Wind and weather: the images used

**Flags.** None of the folders has a close-up flag, so the flags come from the rooftop scenes:
- `Locations/Town Rooftop/89b0bdb0e53e1bd165a5491d5503c630.jpg`: a small green flag on a thin
  pole over a whitewashed roof. This sets the size (about 0.9 x 0.55 m on a 3 to 4 m pole) and
  the faded colour.
- `Locations/Town Rooftop/5b6926d3c19f035655a3f7cc2da35243.jpg`: a flag on a far roof under a
  sky of kites. Flags are small, high, and on the far roofs too.

**Trees and plants:**
- `Props/Trees, crops and others/26d21cdb8c216d90205d6194f23c7f6e.jpg` (a mango tree in the
  paddy): a heavy crown that sways as one mass and barely moves the trunk.
- `.../951e68656800f44b7265ebd0b466b1db.jpg` (a banana plant): big leaves that flap.
- `.../3899069d39d9f579e273bacda9fd7530.jpg` and `.../f88708130ff4d170efe762ee30498ff7.jpg`
  (bamboo): tall, thin stems that bend a lot from the base.
- `.../479f0945a26aabf4b38a2b593867e9fc.jpg` and `.../12d3aaae59648a0e88a7770c7eb4718b.jpg`
  (ripe paddy): heads that lean and ripple in waves, for the grass bending in gusts.
- `Sky and Ground/f7bb193e350b742fe85905d8959589f1.jpg`: a row of palms against a hazy sun.
  The fronds stream downwind while the trunks stay still.

**Clear sky:**
- `Sky and Ground/67e598ba17f92129f2f7f05d3882c62c.jpg`: blue sky with white cumulus.
- `Sky and Ground/057838f93e72522a23bd012eab4ff284.jpg`: a high mackerel sky over a tiled roof.
- `Sky and Ground/7cce3b4f3cfd8cfa5bb6bf516353b399.jpg`: a pale blue sky over a field, with
  hard sunlight.

**Cloudy sky and its light:**
- `Sky and Ground/0258d96702ff7920cfa8d101e727bc39.jpg`: grey overcast over a ripe paddy. The
  light goes flat and cool and the shadows soften.
- `Sky and Ground/4664b94e31e3707caf5180198ca08773.jpg`: a low cloud deck over a sugarcane
  field.
- `Sky and Ground/f33f2841eeb8bcc77fbf034cb4106931.jpg`: storm clouds building over a town
  (the rooftop's cloudy mood).
- `Sky and Ground/dd43dae198fba8ddfab33cfb38a98312.jpg`: a dark band of cloud over a green
  field. Its patchy light is the reference for the drifting cloud shadows.
- `Sky and Ground/242597a8075b6e00dfa4f81ea6568fe4.jpg`: a wet road under grey cloud, with fog
  in the distance.

**Kite season:**
- `Locations/Town Rooftop/7aa0c8fbe397ad6f8a313c38fdb7ebde.jpg`: a sky full of kites over a
  crowd.
- `Locations/Town Rooftop/1ea88f3b738160a02512cfca1c4c8cb3.jpg`: rooftop flyers at sunset with
  many kites up.
- The festival skies were made in Sprint 7 from `Sky and Ground/365239c3602377c90c7e4bf80890f88e.jpg`
  (a red sun over palms) and `.../425d380585dc7a3967b33240b4ab607b.jpg` (a road in fog).

**The bicycle** (Part C): `Props/Vehicles or vehicles view/3029b3d2c75ce497a4e29afd2d942c4f.jpg`
(a blue roadster with a front basket, parked on a field lane), with
`.../0be2298c500c8393897f2b8913356b6f.jpg` and `.../eb720c52e9d53b4f0cff0991b3e9d300.jpg` for
a boy riding one on a lane.

## 3. Faces: the images used and what to copy

- **Main boy:** `Characters/Main Character/Gemini_Generated_Image_p3amu9p3amu9p3am.jpeg` (happy,
  sad, focused), `.../Gemini_Generated_Image_nmcwcmnmcwcmnmcw.jpeg` (side view) and
  `.../main character.webp`.
- **Helper boy:** `Characters/Town Boy/Full-Body Teen Character Portrait.webp`.
- **Rival:** `Characters/Rival kid/Gemini_Generated_Image_xyrt1rxyrt1rxyrt.jpeg`.
- **Uncle:** `Characters/Neighbor Uncle/neighbour.jpeg`.

**Why the boy still reads as an avatar**, comparing `docs/screenshots/faces_after.jpg` with
the expression sheet:
- **Head shape:** ours is a wide sphere. The reference is a narrower oval: the cheeks taper
  to a small, pointed chin, and the head is about 0.78 as wide as it is tall.
- **Eyes:** ours are small and set wide, with lots of white. In the reference they're larger,
  almond-shaped and closer together, and the dark brown iris fills most of the opening.
- **Mouth:** ours is a single line. The reference has two lips: a darker upper lip, a fuller
  lower lip with a soft shadow under it, and mouth corners that turn with the expression.
- **Outline:** a thick dark line goes round the jaw and cheeks, which reads like a sticker.
- **Nose:** ours is a smudge. The reference has a straight bridge, lit on one side, and wider,
  rounded nostrils.

**Features to copy:**
- **Eye shape and lids:**
  - almond eyes, slightly hooded, with a thick dark upper lid line that runs a little past
    the outer corner;
  - a soft lower lid with a warm shadow under it;
  - a visible crease above the lid;
  - a large dark brown iris with a darker rim and a lighter brown ring round the pupil, one
    small soft catchlight up toward the light, and no hard white disc;
  - heavy, straight, dark brows close to the eyes.
- **Skin tone variation:**
  - warm brown, a little redder on the cheeks, the nose tip and the ears;
  - lighter on the forehead's centre, the nose bridge and the chin top;
  - darker and cooler round the eye sockets, under the cheekbones, along the jaw and on the
    upper lip;
  - a faint grain, not a flat colour.
- **Hair clumps:** thick, tousled black clumps that grow out and down from the crown, with
  pointed, curling tips and a few loose strands round the ears. A fringe of separate locks falls
  on the forehead. A soft blue-grey sheen on the upper clumps, and dark gaps between clumps.
- **Expression lines:**
  - **happy:** smile lines from the nose to the mouth corners, raised cheeks that squeeze the
    lower lids, and crinkles at the outer eye corners;
  - **focused:** brows pulled down and together, two short vertical lines between them, and
    narrowed eyes;
  - **sad:** inner brow ends raised, a slight fold on the forehead, and mouth corners down.
- **Mouth shape:** a wide, open grin showing the upper teeth (happy); a pressed, slightly
  downturned mouth with the lower lip pushed up (sad); a firm flat mouth (focused).
- **Helper boy:** a longer face than the main boy's, the same almond eyes, a straight nose,
  short neat hair with a side part.
- **Rival:** a cockier mouth (one corner up), sharper brows, a lighter skin.
- **Uncle:** a broader, older face, a moustache, the folds and lines kept, round glasses.

## 4. What is already in place (from Sprints 1 to 7)

- **Wind:** noise gusts (`gust_strength`, `gust_period`), a heading wander, plant sway through
  the `wind_sway` global shader value, and the wind card's dial and m/s.
- **UI:**
  - slanted buttons with a bevel, edge glow on hover, squash on press, a sheen sweep, framed
    icons;
  - the segmented tension bar with a red glow, the icon chips, the warning plate that slides
    in;
  - the diagonal slash wipe.
- **Characters:**
  - sculpted heads with three blend shapes (happy, focused, sad) tied to the match;
  - painted faces, fold maps, plaid and stripes, hand IK on the spool and the line.

So Part F adds to these rather than replacing them, and Part G reworks the head shape and the
painted face where the comparison above shows the gaps.
