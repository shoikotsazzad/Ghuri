class_name StorySettings
extends Resource
## The story's numbers: how fast lines type out, how long cards and remarks stay up, the line
## to let out, the lull in chapter 3 and the gentle rival in chapter 4.

@export_group("Dialogue")
## How fast a line types out, characters per second.
@export_range(5.0, 400.0, 1.0) var chars_per_second := 48.0
## How long a remark made during play (not a line that stops the game) stays up, s.
@export_range(0.5, 15.0, 0.1) var bark_seconds := 3.4
## A chapter's title card stays up this long unless pull is pressed, s.
@export_range(0.5, 15.0, 0.1) var card_seconds := 3.2
## The "chapter complete" card stays up this long unless pull is pressed, s.
@export_range(0.5, 15.0, 0.1) var complete_card_seconds := 2.2
## A card can't be closed with pull until it has been up this long, s.
@export_range(0.0, 3.0, 0.05) var card_min_seconds := 0.6

@export_group("Walk")
## Chapter 1: Uncle calls down if you stop walking for this long, s.
@export_range(1.0, 60.0, 0.5) var nudge_seconds := 6.0

@export_group("Wind lesson")
## The gust factor the wind drops to in the lull (1 = steady). Under min_launch_wind on purpose.
@export_range(0.0, 1.0, 0.01) var lull_gust := 0.45
## How long the lull lasts once Uncle has pointed it out, s.
@export_range(0.5, 20.0, 0.1) var lull_seconds := 4.0
## How long the wind takes to drop into the lull and to rise out of it, s.
@export_range(0.05, 5.0, 0.05) var wind_ramp_seconds := 0.8
## The wind counts as steady within this much of a gust factor of 1. Keep it equal to the HUD's
## gust_chip_level (hud.gd), so "steady" here is "Steady" on the wind card.
@export_range(0.01, 0.5, 0.01) var steady_margin := 0.12
## After the first launch the story lets go of the wind over this long, back to its own
## gusts, s.
@export_range(0.1, 20.0, 0.1) var wind_release_seconds := 4.0

@export_group("Flying")
## Line to let out before the rival shows up (chapter 4), and that Uncle flies the kite up to
## (chapter 5), m.
@export_range(5.0, 120.0, 1.0) var target_line := 30.0
## Height above the hand at which Uncle hands the kite over in chapter 5, m.
@export_range(1.0, 60.0, 0.5) var hand_over_height := 12.0
## Chapter 5: a kite lower than this above your hand after the fight is flown back up by Uncle
## before you land it, m (a kite this low hits something on the way in).
@export_range(0.0, 40.0, 0.5) var land_from_height := 6.0

@export_group("The rival")
## How the gentle rival flies in chapter 4 (slower to react, a worse aim, longer pauses).
@export var rival_ai: AISettings
## The fight starts after this long even if the rival's kite isn't up yet, s.
@export_range(1.0, 120.0, 1.0) var rival_wait_limit := 30.0
## The rival's line health at the start of each try: the first try, then after one lost
## line, two, three... (the last value repeats). A safety valve, so everyone gets the cut.
@export var rival_health_after_losses := PackedFloat32Array([1.0, 0.7, 0.45, 0.25])
