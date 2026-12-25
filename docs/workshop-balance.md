# Kite workshop balance

The Workshop tab in the Kite Shop builds the kite you fly from three choices: a frame, a
paper and a tail. The numbers live in `tuning/workshop.tres` (`WorkshopCatalog` of
`WorkshopPart`). The handling test (`tests/run_tests.sh workshop`) checks every build
against the rules below each time it runs.

## The rule

- **Same baseline for every kite.** A build changes a kite's own values by percent, so a
  Cane Bow does the same to the Classic Fighter as to a festival kite.
- **Better** means lighter, quicker in the wind, or sharper in a duel. **Worse** is the
  opposite. The shop's effect line shows better in green and worse in red. The arrow points
  the way the value moves.
- **Each frame and tail that changes anything has one strength and one weakness, of the
  same size.** Because of that, every build's gains and losses add up to zero. So:
  - no build is better than the standard build on all three values;
  - no build beats another build on all three values.
- **Each choice** moves a value by 10% or less. A frame and a tail together can move one
  value by up to 14%.
- **Paper is looks only.** The colourways come from the shop's kites, and each opens with its
  kite.

## What a percent does

| Value | Physics | On the card |
|---|---|---|
| Weight | `mass` and `inertia` x (1 + weight%) | bar + 0.02 per % |
| Wind response | `lift_slope`, `steer_rate_taut_deg`, `steer_rate_slack_deg`, `roll_response` x (1 + wind%) | bar + 0.02 per % |
| Cut strength | `KiteType.cut_scale` = 1 + cut%. It multiplies the line's manja sharpness (`Flyer.sharpness_scale` = spool x kite), which is how hard your line wears the other line. | bar + 0.02 per % |

The build is applied to a copy of the kite and its `KiteSettings`. The shop kite and
`tuning/kite.tres` are never changed.

## The parts

| Part | Weight | Wind response | Cut strength | Strength / weakness |
|---|---|---|---|---|
| Frame: Split Bamboo (standard) | 0 | 0 | 0 | none |
| Frame: Thin Bamboo | -8% | 0 | -8% | lighter / bites less |
| Frame: Double Spine | 0 | -8% | +8% | bites harder / turns slower |
| Frame: Cane Bow | +8% | +8% | 0 | quicker / heavier |
| Frame: Smoked Bamboo | -6% | -6% | 0 | lighter / slower |
| Tail: Paper Flap (standard) | 0 | 0 | 0 | none |
| Tail: Ribbons | 0 | -6% | +6% | firmer in a duel / slower |
| Tail: Bow Chain | +6% | +6% | 0 | quicker / heavier |

The frames change only the spine and bow's colour and thickness, never the Classic shape. The
tails are drawn simply: the flap, two ribbon streamers, or five paper bows on a string.

## Every build

The total is the sum of the gains (lighter, quicker, sharper) minus the losses. It is zero
for every build.

| Frame | Tail | Weight | Wind response | Cut strength | Total |
|---|---|---|---|---|---|
| Split Bamboo | Paper Flap | +0% | +0% | +0% | 0 |
| Split Bamboo | Ribbons | +0% | -6% | +6% | 0 |
| Split Bamboo | Bow Chain | +6% | +6% | +0% | 0 |
| Thin Bamboo | Paper Flap | -8% | +0% | -8% | 0 |
| Thin Bamboo | Ribbons | -8% | -6% | -2% | 0 |
| Thin Bamboo | Bow Chain | -2% | +6% | -8% | 0 |
| Double Spine | Paper Flap | +0% | -8% | +8% | 0 |
| Double Spine | Ribbons | +0% | -14% | +14% | 0 |
| Double Spine | Bow Chain | +6% | -2% | +8% | 0 |
| Cane Bow | Paper Flap | +8% | +8% | +0% | 0 |
| Cane Bow | Ribbons | +8% | +2% | +6% | 0 |
| Cane Bow | Bow Chain | +14% | +14% | +0% | 0 |
| Smoked Bamboo | Paper Flap | -6% | -6% | +0% | 0 |
| Smoked Bamboo | Ribbons | -6% | -12% | +6% | 0 |
| Smoked Bamboo | Bow Chain | +0% | +0% | +0% | 0 |

Smoked Bamboo with a Bow Chain flies like the standard build: a look, not a trade.

## Where it applies

- Single player and local two-player: the build in each player's profile slot. Player 2's
  build can only be the standard one for now, because the shop edits Player 1's.
- The story flies the starter kite with no build.
- Online: both sides fly their shop kites without builds. Each PC wears the other's line
  using the puppet's sharpness, and the lobby carries only the kite and spool ids, so a build's
  cut strength would count on one PC and not the other. The hook for later is in
  `OnlineMatch._setup_gear`.
- Autopilot runs and tests fly the starter kite with no build unless `--workshop=frame,tail[,paper]`
  is given.

## Saving

Each player's build is kept under the `workshop` key of their section in
`user://profile.cfg`, as `{"frame", "paper", "tail"}`. It stays on this PC (the online account
doesn't hold it), like the seen unlocks. An unknown part, or a paper whose kite is still
locked, falls back to standard.
