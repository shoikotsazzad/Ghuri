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
- **Each frame that changes anything has one strength and one weakness, of the same size.**
  Because of that, every frame's gains and losses add up to zero. So:
  - no frame is better than the standard frame on all three values;
  - no frame beats another frame on all three values.
- **Each frame** moves a value by 10% or less.
- **Tails are physics, not percents.** Since the Sprint 3C run a tail is a real tail (see
  `docs/tail-table.md`): its mass is added to the kite, its drag pulls on it, and past the
  flap each tenth of strength costs steering and adds steadiness. Its gain, steadiness in
  gusty wind, is not one of the three values, so the effect line shows only its costs: the
  weight (the tail's mass against the kite's) and the wind response (the steering it costs).
  The right tail for the wind is the trade: too little wobbles in gusts, too much weighs the
  kite down in light air.
- **Paper is looks only.** The papers are the kite's own colourways (three for each regular
  kite, two for the festival kites).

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

The frames change only the spine and bow's colour and thickness, never the kite's shape.

## The tails

| Tail | What it ties on | Effect line (Classic Fighter, 0.30 kg) |
|---|---|---|
| Matched to the wind (standard) | the tail that suits today's wind from the kite's own range | none: the kite flies as tuned |
| Paper flap only | nothing below the flap | none |
| Ribbons | 1-2 ribbons, 1.0-3.0 m in 0.5 m steps (inside the kite's range) | one 1.5 m ribbon: weight +5%, wind response -6% |
| Bow chain | 3-7 bows (inside the kite's range) | five bows: weight +11%, wind response -13% |
| No tail (Night Hawk only) | the flap comes off too | none |

## Every frame

| Frame | Weight | Wind response | Cut strength | Total |
|---|---|---|---|---|
| Split Bamboo | +0% | +0% | +0% | 0 |
| Thin Bamboo | -8% | +0% | -8% | 0 |
| Double Spine | +0% | -8% | +8% | 0 |
| Cane Bow | +8% | +8% | +0% | 0 |
| Smoked Bamboo | -6% | -6% | +0% | 0 |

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
`user://profile.cfg`, as `{"frame", "paper", "tail", "tail_count", "tail_length"}` (the paper
is the colourway's number, "" for the kite's own). It stays on this PC (the online account
doesn't hold it), like the seen unlocks. An unknown part falls back to standard; a save from
before the colourways (a paper named after a kite) or the physical tails (the "flap" tail)
loads as the standard.
