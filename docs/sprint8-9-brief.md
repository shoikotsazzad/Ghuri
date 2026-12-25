# Sprints 8 and 9: the owner's brief (what is left)

The owner's full brief, kept so that a later session can finish it. Part A (audit) and Part B
(wind and weather) are done: see `docs/sprint8-9-audit.md` and `docs/sprint8-9-report.md`.

## Rules for the whole run

- Read `CLAUDE.md`, `docs/art-direction.md`, `docs/story-festivals-audio.md`,
  `docs/sprint8-9-audit.md` and `docs/decisions.md` first.
- **No questions:** record assumptions in `docs/decisions.md`.
- **Commits:** commit after every feature, in plain words. Never mention Claude or any AI
  platform, and add no Co-Authored-By line. **Never push.**
- **Online code:** don't change it except for hooks these features need.
- **Content limits:** no new kite models; no props (fence, water tank, dish, clothesline);
  English only.
- **Assets:** free tools and CC0 or CC-BY assets only, credited in `docs/credits.md` and
  `assets/CREDITS.md`.
- **Tuning:** every number goes in a `tuning/*.tres` Resource.

## Part C: chase mode (Sprint 9)

- **Where a cut kite lands:** it drifts and comes down on a nearby road, roof or field spot.
  - Landing spots: rooftop, the street at x about 10-14, z -15 to -60; field, open ground
    downwind.
  - Its drift is steered gently toward a spot, and the debris isn't freed while it is chased.
- **HUD:** a recovery marker with a distance arrow.
- **Getting there:**
  - The player runs by default.
  - Holding Shift rides a bike along the road. This needs a new Input Map action, `bike`, with
    `p1_`/`p2_` versions, and a placeholder bike: simple shapes, after reference/props.
  - Rooftop route: the walk path back to the stair door, a wipe to the street door, then the
    street. Field: straight there.
- **Recovery:** reaching the kite opens a recovery prompt: reel in, pack, re-launch. The
  launch step is repeated (hold the spool and the kite again): a wipe back to the spot, then
  `ground_kite()`.
- **Who chases:** works in single player; in two-player each player has their own marker. The
  AI keeps its respawn.
- **Tuning:** `tuning/chase.tres` holds drift speed, chase speed, bike speed and recovery
  time.
- **Tests:** headless checks of the chase states.

## Part D: kite workshop

- **Where:** a Workshop tab in the Kite Shop.
- **Choices:**
  - a frame shape, from the approved shapes (only the Classic shape exists, so frames are the
    approved frame builds of the Classic);
  - a paper colour, from the approved colourways;
  - a tail style: paper flap, ribbons or bow chain, drawn as simple tails.
- **Handling:** each choice changes weight, wind response and cut strength by roughly -10% to
  +10%.
  - No build may win on all three values: each frame has one strength and one weakness.
  - Balance table in `docs/workshop-balance.md`, and an exhaustive test that no build is
    better on all three.
  - The same baseline for every kite.
- **The preview:** before saving, show the effect in English with arrows, green for better and
  red for worse, in the theme. For example: "Weight +5 percent, wind response -3 percent, cut
  strength +4 percent".
- **Limits:** cosmetic plus handling only, no new models.
- **Saving:** in the existing save file under a "workshop" key.

## Part E: neighbourhood rivalry

- **The board:** weekly, with most cuts, longest flight, most wins and best recovery time.
- **Areas:** chosen at setup, for Player 1 and Player 2.
- **Storage:** local only. Each weekly board is stored with its week start date (a Monday) and
  resets every Monday by the system date. The other neighbourhoods are AI entries seeded per
  week and clearly labelled.
- **Online later:** a clear hook (a stub) for a Nakama leaderboard.
- **Your area:** a card with the current title and rank.
- **Tests:** the Monday reset.

## Part F: UI push

- **Buttons:** bevelled frames, an edge light on hover, a press squash and a light sweep on
  focus or selection; icon style from reference/ui. Much of this exists: add the
  selection sweep and more energy.
- **HUD:** the segmented tension meter that glows red, icon chips and the sliding warning
  banners exist; the weather card is done.
- **Screens:** the workshop and chase screens use the same theme, and there is a wipe or
  diagonal slash between screens.

## Part G: faces

- **Reference:** reference/characters guides all four characters. The fix list is in the
  audit, section 3:
  - a narrower oval head;
  - larger almond eyes with upper and lower lids, a soft iris and a small catchlight, with no
    plastic highlight;
  - lips, a nose bridge, warm skin variation, expression lines;
  - sculpted hair clumps and strands;
  - a thinner face outline.
- **Keep:** focused, happy and sad expressions tied to the match; checks and stripes with
  folds; the outline and toon shading; the hand IK (left hand on the spool, right hand
  pinching the line).
- **How:** change `tools/blender/face_layout.py`, `paint_outfits.py` and
  `make_characters.py`, then rebuild (see Running in `CLAUDE.md`).
- **Show:** the main boy and the helper in the walk, the gear check and the pull.

## Tests and report

- **Testing:** run the game after each part. Headless checks for the wind values (done),
  warning thresholds (done), the chase states and the workshop modifiers. Single player and
  two-player must still pass (`tests/run_tests.sh`).
- **`docs/sprint8-9-report.md`:** wind values per state (done), frame time on the rooftop and
  the field (done), the balance table, every assumption, and anything unfinished with the
  reason.
- **Screenshots still wanted:** the chase marker, the workshop with an effect preview, the
  rivalry board, a close-up of the main boy's face, and the helper boy's hands in a pull.
  Done already: the rooftop in clear weather, the field in cloudy weather, the festival sky
  and the gusty-wind warning.
