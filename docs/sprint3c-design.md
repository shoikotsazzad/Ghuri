# Sprint 3C design notes

The kite, tail, spool and prop descriptions written for Sprint 3C (December 2026), with the
owner's 3C decisions. The owner approved them in advance for the Sprint 3C completion run
(`tools/prompts/main.txt`, decision 80). What was built from them, and any change, is in
`docs/decisions.md`; the tables are in `docs/tail-table.md` and `docs/handling-table.md`.

## The owner's 3C decisions

- **Locked spool:** keep the brass ratchet. Locked spools unlock last, at a higher XP level
  than the other spools. While locked, line can't slip or be let out. The shop text must say
  this plainly.
- **Scale:** store real sizes (for example 1.50 x 1.55 m) in the physics data. The 1.6x flight
  scale applies to the model and visuals only. Wind, weight and cut values must not change when
  the visual size changes.
- **Rival kite:** the rival flies the Classic Fighter shape in violet and pink. That variant is
  never shown in the shop.
- **Hands:** the left hand holds the spool, the right hand pinches the line just above it, in
  every pose, with IK; the line starts at the spool (done in Sprint 3C step 1 and Sprint 4).

## Kites

Every kite is built from separate parts, so the assembly step can put them together: a paper
sail with a slight billow, a bamboo spine, a bamboo bow bent back a little, corner patches, a
paper tail flap and a two-leg thread bridle. Bamboo is pale gold `#C9A86A` and thread
off-white `#EDE6D6`. Sizes are real; the kite is drawn 1.6x bigger in flight.

1. **Classic Fighter** (the red kite references): a square on its point, 1.50 x 1.55 m.
   - Variants: red with a yellow top and flap; red with green corner patches; red with a
     black flap.
   - Feel: the all-rounder.
2. **Twin Eyes** (the cream kite with two red circles): a bit smaller, 1.40 x 1.45 m.
   - Thin cream paper that glows in the sun, with two 0.4 m circles side by side below the bow.
   - Variants: red eyes; pale green with orange eyes; white with deep blue eyes.
   - Feel: light, good in weak wind, a weaker cutter.
3. **Four Colours** (the quartered kite): taller, 1.45 x 1.70 m.
   - Four quarters: red, lime, blue and yellow.
   - Variants: that set; orange, green, navy and cream; the first set in a different order.
   - Feel: steady.
4. **Green Corners** (the green kite with orange and yellow corners): big and wide,
   1.70 x 1.65 m.
   - Green with orange and yellow side corners and a brown flap.
   - Variants: green; deep blue with white and yellow corners; maroon with cream corners.
   - Feel: heavy, good in strong wind, slow to turn, a strong pull.
5. **Festival Star:** 1.55 x 1.60 m, with 0.3 m paper tassels on the side corners.
   - Navy with a gold top, small gold stars and a gold flap.
   - Variants: navy; red with gold stars; green with white stars.
   - Feel: steady, a good cutter.
6. **Night Hawk** (the black kite silhouette): narrow, 1.30 x 1.50 m, with a sharper top.
   - Matt charcoal with the spine and bow showing as thin cream lines.
   - Variants: cream lines; a red flap and bow line; deep navy with silver lines.
   - Feel: the fastest turns, the best cutter, the hardest to keep steady.

## Tails

Tails hang from the bottom corner and flutter in the wind.

- **Paper flap:** the small triangle every kite already has. Quickest turns.
- **Ribbons:** 1-2 strips, 6 cm wide and 1-3 m long, in the kite's trim colour. Steadier.
- **Bow chain:** 3-7 paper bows (18 x 10 cm), 30 cm apart, ending in a loop. The steadiest and
  slowest; made for gusty wind.
- Each kite sets which styles it allows and the count and length ranges (`docs/tail-table.md`).

## Spools

Held in the left hand; the wound thread takes your line colour.

- **Plain:** a wooden drum 22 cm long, end discs 16 cm across, a handle through the middle
  with red tips, matt thread.
- **Glass-coated:** darker wood with two brass bands, and thread with a faint glitter. It cuts
  harder.
- **Locked:** dark red wood with a brass ratchet on one disc. While locked, the line can't slip
  or be let out, so you hold more tension in a duel but can't give line until you unlock it.

## Props

**Village field:**
- **Bamboo fence:** 2 m panels, 1.1 m high. Crooked round posts, two rails and criss-cross
  split-bamboo slats, like the pond-side fence reference. Straw gold, greying toward the
  ground.
- The dirt path and the trees use the existing ground and tree systems.

**Old Dhaka rooftop:**
- **Water tank:** a ribbed tank 1.1 m across and 1.3 m tall with a domed lid and grey pipes, on
  a low brick stand. Faded black, plus a dusty white version.
- **Satellite dish:** 0.9 m, off-white with rust streaks, on a bracket on the low wall, with a
  black cable running down.
- **Clothesline:** two 1.8 m bamboo poles and a sagging 4.5 m wire. It holds a checked lungi, a
  red-and-white gamcha, a shirt, a faded sari and a towel, all swaying in the wind.
- The low walls use the existing blocks.
