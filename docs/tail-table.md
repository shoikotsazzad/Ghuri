# Tail table

Which tails each kite can carry, and what a tail does in flight. Approved in advance by the
owner for the Sprint 3C completion run (decision 80). The sizes come from the 3C design notes
(`docs/sprint3c-design.md`).

## The styles

Tails hang from the bottom corner and flutter in the wind.

- **Paper flap:** the small paper triangle every kite has, 0.17 x the kite's height below the
  bottom corner. Quickest turns.
- **Ribbons:** 1 or 2 strips, 6 cm wide, 1-3 m long, in the kite's trim colour, tied below
  the flap. A pair is always the same length. Steadier.
- **Bow chain:** 3-7 paper bows (18 x 10 cm) on a thread, 30 cm apart, ending in a loop. Its
  length follows from its count: 0.3 m from the flap to the first bow, 0.3 m per bow after
  that, and a 0.1 m loop (3 bows 1.0 m, 5 bows 1.6 m, 7 bows 2.2 m). The steadiest and the
  slowest to turn; made for gusty wind.

Every kite keeps its flap (it is part of the model), except the Night Hawk, which may fly
without one. Below the flap a kite carries one other style at most: ribbons or a bow chain.

## Per kite

Lengths are real sizes, kept in the physics data like the kite itself. In flight the kite and
its tail are drawn 1.6x bigger (`visual_scale`); the tail's effect on flight uses its real
size, so the drawn size changes nothing.

| Kite (real size) | Paper flap (count, length) | Ribbons (count, length each) | Bow chain (bows, length) |
|---|---|---|---|
| Classic Fighter (1.50 x 1.55 m) | 1, 0.26 m | 1-2, 1.0-2.5 m | 3-5, 1.0-1.6 m |
| Twin Eyes (1.40 x 1.45 m) | 1, 0.25 m | 1-2, 1.0-2.0 m | not allowed |
| Four Colours (1.45 x 1.70 m) | 1, 0.29 m | 1-2, 1.0-3.0 m | 3-7, 1.0-2.2 m |
| Green Corners (1.70 x 1.65 m) | 1, 0.28 m | 1-2, 1.5-3.0 m | 4-7, 1.3-2.2 m |
| Festival Star (1.55 x 1.60 m) | 1, 0.27 m | 1-2, 1.0-2.5 m | 3-7, 1.0-2.2 m |
| Night Hawk (1.30 x 1.50 m) | 0-1, 0.26 m | 1, 1.0-1.5 m | not allowed |
| Festival kites (Classic shape) | 1, 0.26 m | 1-2, 1.0-2.5 m | 3-5, 1.0-1.6 m |

- **Why the limits differ:**
  - **Twin Eyes:** no bow chain, and ribbons stop at 2 m. Its light frame can't carry much tail
    in the weak wind it is made for.
  - **Night Hawk:** one short ribbon at most, no bow chain, and it can drop the flap. It stays
    the twitchy expert's kite.
  - **Green Corners:** longer minimums, because a short tail barely changes anything on its
    big sail.
  - **Four Colours and Festival Star:** the full range. One is the kite to learn on, the other
    has the festival look.
  - **Classic:** the middle of the range.
- **The rival** (the Classic shape in violet and pink) flies the tail matched to the wind, like
  the player's standard build.
- **The Winter Heavyweight** (a festival kite) flies its own long white tail: two ribbons of
  2.0 m. It can be changed in the workshop like any other.

## Choosing a tail

The workshop's tail row (in the shop) has five choices:

- **Matched to the wind** (the standard): at the gear check the flyer ties the tail that suits
  today's wind from the kite's own range, as a real flyer would. A kite flown this way flies as
  tuned.
- **Paper flap only**, **Ribbons** (count and length, in 0.5 m steps) or **Bow chain**
  (count), each inside the kite's range. A tail outside the range of the kite in use is put
  back inside it, and a style the kite can't carry is locked on its button.
- **No tail**: shown only for the Night Hawk, the one kite that may drop its flap.
- Saves from before the tails were physical (the old "flap" tail) load as the standard.

## What a tail does

Numbers in `tuning/tails.tres` (`TailSettings`).

- **Drag and steadiness.** Each part adds drag area: the flap 0.010 m², a ribbon 0.012 m² a
  metre, a bow 0.014 m², the bow chain's thread 0.001 m² a metre. The tail's **strength**
  (0-1) is `1 - exp(-drag area / 0.04 m²)`. Above the flap's own strength (0.22), each 0.1 of
  strength:
  - turns the kite 2% slower (slack and taut steering),
  - cuts its slack spin by 7%,
  - and makes it right itself 6% harder.
- **Weight and pull.** Ribbons weigh 8 g a metre, bows 5 g each and the thread 2 g a metre,
  added to the kite's mass. The tail's drag past the flap's acts on the kite as extra drag, so
  a long tail flies a little lower in the window and climbs a little slower.
- **What the wind needs.** The wind asks for a strength of `(base wind - 3) / 7` (0 at 3 m/s,
  1 at 10 m/s): 0.50 on the rooftop, 0.57 in the field, 0.69 on a cloudy rooftop.
  - **Too little tail** (strength more than 0.15 under the need): the kite wobbles. A roll
    disturbance of up to 120 deg/s for a full shortfall (0.4 past the margin), a third of it
    between gusts and all of it in a gust, changing at about 1.6 Hz.
  - **Too much tail in light wind** (strength more than 0.15 over the need, with a need under
    0.3, below about 5 m/s): the tail's weight and drag hold the kite down, and it loses up to
    15% of its lift (all of it 0.4 past the margin).
- **Measured** (the `kites` test, the Classic): in a gusty 7.8 m/s wind the flap alone rolls
  about 0.28 rad/s RMS against 0.01 with the matched tail; in a light 4.6 m/s wind two 2.5 m
  ribbons hold it about 3 degrees lower than the flap alone.
- **After the launch** a short message says how the tail suits the wind: "Tail too short for
  this wind: the kite wobbles in the gusts.", "Too much tail for this light wind: it weighs the
  kite down." or "The tail suits the wind." It shows after the first launch of a match, and
  after later launches only when the tail is wrong. In two-player each player's shows beside
  their own card.
- **The story's tails** (chapter 3, "Read the Wind"): short is the flap alone, medium one 1.0 m
  ribbon, long one 1.5 m ribbon. The right one is the nearest strength to the wind's need (long
  on the rooftop's 6.5 m/s).

| Tail | Strength | Mass |
|---|---|---|
| None (Night Hawk only) | 0.00 | 0 |
| Paper flap only | 0.22 | 0 |
| Flap + 1 ribbon 1.0 / 1.5 / 2.0 / 2.5 / 3.0 m | 0.42 / 0.50 / 0.57 / 0.63 / 0.68 | 8-24 g |
| Flap + 2 ribbons 1.0 / 1.5 / 2.0 / 2.5 / 3.0 m | 0.57 / 0.68 / 0.77 / 0.83 / 0.87 | 16-48 g |
| Flap + bow chain 3 / 4 / 5 / 6 / 7 bows | 0.73 / 0.81 / 0.87 / 0.91 / 0.94 | 17-39 g |

**Matched tails, for example:** the Classic on the rooftop (6.5 m/s, need 0.50) ties one
1.5 m ribbon; in the field (7.0 m/s, 0.57) one 2.0 m ribbon; on a cloudy rooftop (7.8 m/s,
0.69) two 1.5 m ribbons. In light air (under about 4.5 m/s) the flap alone.
