# UI upgrade and character look: audit (Part A)

Read before this audit: `CLAUDE.md`, `docs/art-direction.md`, and every subfolder of
`reference/UI and HUD`, `reference/Characters` and `reference/Props` (168 images). The current
build was screenshotted for comparison: main menu, kite shop, profile, pause, result, launch and
fight HUD, gear check, and face close-ups of the main boy and the rival.

Reference images are cited as `folder/first 6 characters of the file name`, for example
`Kite Selection/45aaeb` is `reference/UI and HUD/Kite Selection/45aaebcf614ed3577264307e10b7a942.jpg`.
They stay mood and shape only: nothing from them is traced or shipped.

## 1. Reference subfolders and what each can improve

### reference/UI and HUD

| Subfolder | What it shows | Screens it can improve |
|---|---|---|
| Fonts (5) | Logo lettering: a chiselled serif with spurs (088c96, 780c93), a chrome bevel with a sword (9e70cb), a condensed poster face (09c427) | GHURI logo (bevel and glint), screen titles, banner and score numbers. Bebas Neue already matches the condensed look, so no new font |
| Icons (7) | Skill-icon packs: square tiles with radial bursts (340796, 8b8472, 914361), round medallions with coloured rims (9a62a8), glowing orbs (ed3ec9); two mobile home screens with diamond buttons and icon tab bars (7677e7, b3b9f5) | Every button icon, badges, HUD chips, shop tabs, gear-check slots |
| Kite Selection (15) | Equipment screens with the hero in the middle, slots round it, a light shaft and a glowing name plate (45aaeb, 149ea9); tall arched cards (9130f1); a metal inventory grid (d1c2fe); card posters with number badges (5bfb8d, e98d1d); heraldic pennants (7524dc); ribbon plates (f440bd); a character select with arrows (866b79); dark glass cards (8114bb); RPG HUDs (59e54f, 800eda) | Kite shop, gear check, profile badges, result plates, HUD |
| Menu Background (17) | Rooftops (photos), painterly kites with long tails in a blue sky (750440, 84cd69, b4f637), an illustrated Dhaka sunset skyline (9b1eb2), anime skies, two Pohela Boishakh collages with Bangla text, one blank image | Main menu hero and backdrop; festival menu later |
| Mission and event banner (11) | Ornate red and gold plates (42c62e, 6ba54f), chunky arcade titles (4b791d, 727ce6), a sci-fi "Mission complete" frame (512378), stacked event cards (a9824b), festival illustrations (ae1f98, b8240c), a torch, a hanging scroll (c55782) | Match banners, result titles, pause title, festival and event banners later |
| Phone mode and filter (15) | Stage spotlight (438ba0), warm window light (573fba, cb7354), film light leak (809bf0), ribbed-glass gradients (76ef78, fe02e4), gold frames, torn paper, polaroids; two blank images | Pause backdrop, result spotlight, a photo mode and share card later |

### reference/Characters

| Subfolder | What it shows | Characters it can improve |
|---|---|---|
| Main Character (7) | Semi-realistic painted main boy: front, side, back, a turnaround, an expression sheet (p3amu9: happy, sad, focused), lungi and cap variants | Main boy: face, skin, hair, gamcha drape, expressions |
| More Character (9) | A younger boy in a red shirt, denim shorts and sandals (kwnrxz, ng5cw9, pw00h7); girls in salwar kameez and kurta | Helper boy (face, smile). The girls are not in the game |
| Neighbor Uncle (4) | Uncle in a cream panjabi and checked lungi, glasses, grey hair; a navy panjabi with a gamcha | Uncle (face, lungi check) |
| Rival kid (3) | Illustrated rival: orange #7 jersey with piping, black shorts, white sneakers with red laces, spiky brown hair, a latai in hand (m6xw06 front) | Rival: face (thick brows, smirk), hair, jersey details |
| Town Boy (3) | A teen in a white tee, jeans and a cross-body bag; polo and shirt variants | Not in the game. A realism reference for skin |

### reference/Props (read only; no props are built)

| Subfolder | Useful for the UI |
|---|---|
| Trees, crops and others (32) | Pylons and wires against the sunset (3e31d6, d347ab, 34d589) for the menu skyline |
| Vehicles or vehicles view (19) | Painted rickshaws (73c178, 3d6e62, b1882b): colours and patterns for festival badges |
| Village Walls and home (21) | Wrought-iron window grills (5ccbc4, b1701c) as a frame ornament; rooftop clotheslines (dee3bb, 62e62c) and tanks (07a75d) for the skyline |

## 2. Reference images per screen

| Screen | Copy ideas from |
|---|---|
| Main menu | Menu Background/9b1eb2 (sunset skyline in layers, sun disc in haze); Menu Background/84cd69, 750440, b4f637 (kite with a long tail, glow, far kites); Props/Trees 3e31d6, d347ab and Props/Walls dee3bb, 07a75d (pylons, wires, clotheslines, tanks in the skyline); Phone mode/438ba0 (light rays); Icons/7677e7 (button column with icon frames, diamond buttons); Fonts/9e70cb (bevel and glint on the logo) |
| Kite shop | Kite Selection/45aaeb (big preview under a light shaft, glowing name plate, slots); Kite Selection/9130f1 (arched tier cards); Kite Selection/d1c2fe (metal slot frames for spools); Kite Selection/866b79 (arrows to step through kites); Kite Selection/149ea9 (tabs with icons, tier pips); Kite Selection/5bfb8d, e98d1d (number badges) |
| Profile | Icons/9a62a8 (medallion badges); Kite Selection/7524dc (pennant badge shape); Kite Selection/149ea9 (stat header with icons, one big number); Icons/ed3ec9 (glow round the level ring); Kite Selection/8114bb (dark glass cards) |
| Pause | Phone mode/76ef78, fe02e4 (ribbed-glass gradient behind the menu); Mission banner/512378 (framed panel, glowing title, confirm button); Mission banner/c55782 (title hanging from the top) |
| Result | Mission banner/512378 (glowing title in a frame); Mission banner/4b791d, 727ce6 (chunky outlined result word); Phone mode/438ba0 (winner's kite in a spotlight); Kite Selection/f440bd, Mission banner/6ba54f (score plate, XP ribbon); Mission banner/b8240c (confetti colours on a win); Icons/9a62a8 (badges earned) |
| Launch HUD (and fight) | Kite Selection/59e54f (round portrait with bars on the line card, round key prompts); Kite Selection/800eda (control hints as round icon chips); Icons/ed3ec9 (glowing warning chips); Mission banner/4b791d (LAUNCH!/FIGHT!/CUT! banners that slide in); Mission banner/512378 (score bar with edge lights); Icons/7677e7 (kite-shaped frames). The folder has no sports HUD, so the score pill and tension segments also come from the chosen button style |
| Gear check | Kite Selection/45aaeb (the five checks as equipment slots that light up); Kite Selection/149ea9 (slot column with item icons); Kite Selection/d1c2fe (corner-bracket frames); Kite Selection/f440bd (rows as ribbon plates); Mission banner/512378 (START in a glowing frame) |

**Today's screens:** tidy but calm. Every panel and button is the same slate rectangle with a thin
border; the menu buttons are flat bars; the HUD callout ("DIVING") has no backing; the result card
is a plain list.

## 3. Faces: what makes the reference natural, and what we do now

Reference: Main Character/p3amu9 (expressions), 6sqevh and `main character.webp`; Rival kid/m6xw06.
Ours: `docs/screenshots/faces_before.jpg` (main boy above, rival below).

| | Reference | Ours now |
|---|---|---|
| Head shape | Round face, full cheeks, short soft chin, big ears that stick out | A stretched sphere (`build_head`) with a narrow jaw and a long chin; ears are tiny balls under the hair |
| Eyes | Large almond eyes; a big dark iris; the upper lid shades the top of the iris; a lid crease; a light lower rim; two catchlights; warm off-white whites with shaded corners | Painted on a smooth sphere, small and set high; little white; no socket, so no shadow; one tiny catchlight |
| Brows | Thick and bushy, drawn as strokes; they move with the expression | Thin strokes, fixed |
| Nose | Short and broad; a rounded tip with a highlight; soft nostrils | A separate small ball; the outline draws a dark ring round it, so it reads as a long cone |
| Mouth | A full lower lip, a darker upper lip, shaded corners; teeth and smile folds when happy | A thin painted line, fixed (only the helper smiles) |
| Skin | Warm brown in zones: redder cheeks, nose and ears; darker eye sockets and upper lip; lighter forehead, nose bridge and cheekbones; faint pores and freckles; warm shadows | One flat colour; the toon shade tint is cool violet-grey, which greys skin in shadow; a hard light band; the rim light reads as sheen |
| Hair | Big messy volume; separate clumps with curled tips; a fringe of clumps over the forehead; stray strands; a blue-grey sheen on top | A cap plus about 150 straight, stiff clumps of one dark colour standing off the head; the outline merges them into one helmet; no highlight |
| Expression lines | Happy: cheeks lift, lower lids rise, smile folds. Sad: inner brows up, mouth corners down. Focused: brows knit with a furrow, eyes narrow, lips pressed | None: one fixed face (no shape keys) |
| Gamcha | A thick drape round the neck with folds and fringe | A flat red ring and band |

**Planned for Part C:**
- Sculpt the face into the head mesh: sockets, brow ridge, cheekbones, nose, lips, a rounder lower
  face and bigger ears. With no separate nose ball there is no outline ring.
- A 2048 px face texture: skin zones, pores, bigger eyes, thick brows.
- A skin version of the toon shading: a softer band, warm shadow and terminator, no rim on the face.
- Hair: fewer, bigger, curved clumps with a fringe, lighter tips and a highlight band.
- Shape keys `happy`, `focused` and `sad` on a denser face, set from the Match (launch: focused, our
  cut: happy, a loss: sad).
- The skeleton and bone names stay the same, so the hand IK and the spool and line grips don't change.

## 4. Icon and button style: three options

![Style options](ui-style-options.png)

- **A. Arcade Slash:** slanted dark-glass buttons with a bright edge that glows on hover, a light
  sweep when selected, and icons in diamond (kite-shaped) frames; slanted HUD chips and a slanted
  score pill with team-colour blocks.
- **B. Rickshaw Festival:** chunky rounded sticker buttons with a thick cream outline and a hard
  shadow, marigold and teal fills, icons in petal medallions taken from rickshaw art.
- **C. Golden Crest:** notched plates with a thin gold double border, a warm inner glow, and icons
  on square sunburst tiles; a rich card-game look, the calmest of the three.

Recommended: **A**. It is the closest to a modern sports or arcade HUD, edge glows and chips come
naturally to it, and the diamond frame repeats the ghuri shape on every icon. B's medallions could
still serve as festival badges later.

**Chosen: A.** Built in Part B:

- **Theme** (`tools/ui/make_theme.gd`): one slant (`SLANT` 0.32, a StyleBoxFlat skew) for buttons,
  chips, the scoreboard, toasts, warning plates, bars and the banner band; cut corners for panels
  and cards; buttons as slanted glass with a top-light, a darker foot, an edge, an accent bar off
  the left end and an orange glow on hover; plate types for warnings (`CalloutPlate`,
  `DangerPlate`, `InfoPlate`) and the banners (`BannerPlate`).
- **Icons** (`tools/ui/make_icons.py`): 42 original glyphs, each also in a kite-shaped frame for
  buttons (swapped in by `UiFx`). The Kenney icons are gone.
- **Motion:** the light sweep is clipped to each button's slanted face (`ButtonFx.face_shape`);
  the scorer's number jumps on a cut; the warning plate slides in from the side; the banner band
  slashes in; the screen wipe is a diagonal slash with a kite mark.
- **Widgets:** slanted status chips and tension blocks (red glow at danger), a level ring with a
  halo and ticks, kite-shaped badge medals, a wind chip (steady, gust, lull, too weak).
- **Menu hero:** wide and fine sun rays, a flare streak, a glow behind the kite, a farthest
  skyline layer, a radio mast with a blinking light, lit windows, warm rims on roof edges.

## 5. Part C: the character look (done)

Close-ups: `docs/screenshots/faces_after.jpg` (main boy and rival: neutral, happy, focused, sad),
`faces_after_helper_uncle.jpg` and `hands_pull_after.jpg` (idle and pull, side and front).
Compare with `faces_before.jpg`.

| Brief | What was built |
|---|---|
| Painted eyes, lids, catchlights | Eyes painted into a sculpted socket: lid crease, upper lid shading the iris, a light lower rim, soft lashes, streaked iris, two catchlights, warm whites |
| Defined brows, nose and cheek shading, natural lips | Brows drawn as strokes; the nose and lips are sculpted into the head (no separate nose ball, so no outline ring) and shaded in the paint |
| No plastic sheen | Skin has its own shading: low shine, no rim, a softer band, a warm shade |
| Skin with soft variation, warmer cheeks, nose and forehead | Skin zones and soft noise in the 2048 px face texture; a little less saturation in the shader so warm light doesn't turn it orange |
| Hair in sculpted clumps and strands | Chunky locks that hug the scalp, curl and taper, with a fringe, strays, lighter tips and a sheen band |
| Happy, focused, sad | Shape keys on the head, set by CharacterModel: focused at the launch and while hooked, happy after a cut or a win, sad after being cut or a loss |
| Checked and striped clothes with folds | Plaid shirt and gamcha, striped brick shirt, faintly striped panjabi, checked lungi; fold maps on every top and bottom |
| Keep the outline, the toon shading and the hand IK | Unchanged. The skeleton and bone names are the same; the left fist still holds the spool handle and the right fist the line |

Also fixed on the way: the uncle's glasses (thin rims with a bridge and arms, no outline, which
had made them look like goggles), and his lungi showing through the panjabi at the belly.

**Performance:** blend shapes on the whole joined body cost about 1 ms per character in the
Compatibility renderer, because every surface of a mesh with blend shapes pays for them. The
head is now a mesh of its own, the only one with blend shapes: four characters on the field
cost about 4 ms in all (74 fps against 107 with no characters, vsync off, on the dev Mac).

## Notes

- **Icons:** the reference icons can't ship, so the icons are our own: `tools/ui/make_icons.py`
  draws them (kite, latai, wind, crossed lines, trophy, helper, ratchet, tail, bridle...) in the
  chosen style into `assets/ui/icons`. The Kenney icons are gone.
- **Colours:** kite red and violet stay reserved for kites and team colours. The UI keeps orange,
  teal, gold and cream on slate.
- **Bangla text:** the festival collages carry Bangla text; only their motifs and colours can be
  borrowed.
- **One theme:** the style is built in `tools/ui/make_theme.gd` and the code-drawn widgets, never
  per button.
- **Blank images:** Menu Background/download.png, Phone mode/download (2).png and download (3).png
  are black.
