# Story, festivals and audio: plan

The plan for the third prompt: a short home-to-rooftop story that teaches the whole kite
process, timed festival events, and music and ambience.

- **Rules:** each feature lives in its own script. No props, no new kite models, no online
  features. All text and voice stay English.
- **Decided:** the owner asked for decisions without approval stops, so everything below is
  decided except two things:
  - the festival kites' handling numbers wait for the owner's approval (as the prompt says);
    the kites ship with the Classic physics until then;
  - any Bangla voice: not added; see the question at the end.

## 1. Story: five chapters

The story is set on the rooftop: the boy's home is the building under it.

- **Cast** (speaker names in English):
  - YOU: the main boy, the player;
  - UNCLE: the neighbour uncle, who teaches;
  - LITTLE BROTHER: the helper boy;
  - RIVAL: the rival kid, on the next roof.
- **Steps:** every chapter is one real step of the game, and every step needs the player to
  do the real thing before the story goes on.
- **Flow:** the chapters run one after the other in one scene, with a title card between
  them, as the real game runs (walk, gear check, wind, launch, fight, landing, pack-up).
- **Replay:** from the Story menu any finished chapter can be played again. A chapter
  started on its own first sets up what came before (see "Starting a chapter").

| # | Chapter | The real game step | What the player must do to go on |
|---|---|---|---|
| 1 | **Home** | The walk to the spot (`IntroWalk`): up the stairwell, out of the stair room's door, to the player spot, then turn with the wind at your back | Hold pull to climb and walk (in the story the boy walks only while it's held). Done at the spot |
| 2 | **Tie It Right** (assembly) | The gear check (`GearCheck`): the kite's parts in order, spine, bow, bridle and flying line (since the Sprint 3C run; it was kite, bridle, line and spool) | Fit each part with pull after Uncle explains it, one at a time. Done when all four are on (the tail waits for the wind) |
| 3 | **Read the Wind** | The wind card (dial, m/s, STEADY / GUST / LULL), the tail matched to the wind (gear check item 4; since the Sprint 3C run a real tail, `docs/tail-table.md`), and the launch wind (`min_launch_wind`, "WIND TOO WEAK") | Pick the tail for today's wind (steer to choose short, medium or long; pull to tie it on; a wrong pick is explained and tried again). Then the wind drops into a lull and rises again: press pull when the card says STEADY (a press in the lull: "not yet") |
| 4 | **First Flight, First Fight** | The hand launch (hold pull to lift, release), the climb (let line out, pull in the power zone), the fight (cross lines, pull to saw, `CutManager`) | Launch (or a helper launch with H), get 30 m of line out, then cut the rival's kite once. The rival is the AI with gentler tuning. If your line is cut, you get a new kite and go again |
| 5 | **Bring It Home** | Landing (hold reel with the nose up; reeling too fast nosedives, `nosedive_reel_speed`), the haul-in, the pack-up | Hold reel to land the kite without a nosedive (a nosedive: the kite goes back up and you try again). Then keep reeling until it's packed. The end |

### Starting a chapter

- **1:** the walk from home.
- **2:** at the spot, the walk skipped.
- **3:** the gear check with four items ticked.
- **4:** the launch, the tail tied on, in a steady wind.
- **5:** Uncle gets the kite up for you (the AI flies your kite to 30 m while he talks), then
  hands it over.

### How it fits the game

- `StoryMatch extends Match` (`src/story/story_match.gd`; `src/match/story_match.tscn`
  inherits `match.tscn`), like `LocalMatch` and `OnlineMatch`. It overrides the hooks, and
  `StoryDirector` (`src/story/story_director.gd`) runs the steps: the dialogue, the task,
  the check that it's done.
- The director drives the real systems:
  - the walk (a hold-to-walk mode on `IntroWalk`);
  - the gear check (one item at a time, and the tail picked from three);
  - the wind (a story wind with a lull);
  - the phases (it holds the launch until you're ready, starts the rival when it's time);
  - the end. The result screen isn't used: a "chapter complete" card instead.
- No clock in the story fight, and no score to win: one cut ends it. The story gives no XP
  and saves nothing but its own progress.
- Its numbers go in `tuning/story.tres` (`StorySettings`):
  - text speed;
  - the line to let out;
  - the lull's wind and how long it lasts;
  - the gentle rival's AI (`tuning/ai_story.tres`: slower reactions, a bigger aim error,
    longer pauses between attacks).
- **Progress:** in the save file (`user://profile.cfg`, a `story` section: how many
  chapters are done). It is this PC's, like the settings: not on the online account, and
  kept when an account's progress comes in.
- **Main menu:** a STORY entry opens a chapter list: number, title, a tick when done, a lock
  until the one before is done. Play, then Back.

### Built (Part B): what changed from the plan

- **Kite and spool:** the story always uses the starter kite and Plain Cotton, whatever is
  chosen in the shop, so the lessons match what's on screen.
- **Chapter 3** ties the tail and presses START first, then teaches the lull at the launch,
  where the wind card is on screen.
- **Losing in chapter 4** makes the rival's line start weaker each time (100, 70, 45, 25 %), so
  nobody gets stuck.
- **Landing in chapter 5:** holding reel alone crashed 3 of 12 test landings on the rooftop (the
  kite swung sideways into the roof on the last metres). With the nose kept up 12 of 12 were
  clean, so the story does that for you while you reel without steering. A kite left lower than
  6 m by the fight is flown back up by Uncle first. After both changes 14 of 14 full runs landed
  without a crash. The normal match has no such aid: there you steer.
- **Text check:** every line, task, choice and card fits (two rows at most in the dialogue
  box), no key is left unfilled and no line is missing.

## 2. Dialogue format

- **Lines** are short English sentences, one or two rows at most. They're kept in a
  resource, `src/story/story_script.tres`: chapters, then steps. Each step has its lines
  (`SPEAKER: text`), the task hint, and a line for when it's done. Hints name the keys from
  the Input Map (`{pull}`, `{reel}`, `{steer}`, `{helper}`), never hard-coded keys.
- **The dialogue box:**
  - bottom centre, a cut-corner panel from the shared theme;
  - the speaker's name in Bebas Neue, with a colour per speaker;
  - the line in Roboto;
  - a NEXT key cap and a SKIP button. Skip jumps past the rest of the step's lines, never
    the task.
  - Lines type out (`chars_per_second`); pull or a click shows the whole line, then the
    next.
  - While a line is up the controls are off, and the press that closes it isn't taken as a
    pull.
- **The task** shows in a plate above the box, for example "HOLD SPACE TO LIFT YOUR KITE".
- **The chapter title card:** "CHAPTER 3" in Bebas Neue, the title in Shrikhand, one line
  in Roboto, on a slanted band that slashes in like the banners. At the end, "CHAPTER
  COMPLETE".
- **All of it in the theme:** new type variations in `tools/ui/make_theme.gd`
  (`DialoguePanel`, `DialogueSpeaker`, `DialogueText`, `TaskPlate`, `ChapterNumber`,
  `ChapterTitle`, `ChapterLine`). No font loads or size overrides in the scenes.

Two sample lines per chapter:

| Chapter | Lines |
|---|---|
| 1 Home | UNCLE: "Up here! The wind won't wait all afternoon." / YOU: "Coming, Uncle! Kite, spool... got everything." |
| 2 Tie It Right | UNCLE: "A fighter kite is a bamboo spine, a bent bow and thin paper. Tie the bow tight." / UNCLE: "Knot the bridle at the middle mark. Too low, it sinks. Too high, it dives." |
| 3 Read the Wind | UNCLE: "The arrow shows where the wind blows. The number shows how hard." / UNCLE: "Hear that? Nothing. Launch in a lull and it just flops. Wait for it." |
| 4 First Flight, First Fight | UNCLE: "Hold it up to your chest... now let go, and let the wind take it." / RIVAL: "Nice kite! Shame about what's going to happen to it." |
| 5 Bring It Home | UNCLE: "Hold S to reel in. Slow, and keep the nose up." / UNCLE: "That's how it's done. Same time tomorrow?" |

(In the game the S comes from the Input Map, like every key in a line.)

## 3. Festival calendar

| Festival | Dates | Why |
|---|---|---|
| **Pohela Boishakh** (Bengali New Year) | 14 to 20 April (seven days from the day itself) | 14 April is Pohela Boishakh in the Bangladeshi calendar. A week, so a player who misses the day still sees it |
| **Winter Kite Festival** | 15 December to 15 January | The winter kite season. It ends with Shakrain, Old Dhaka's rooftop kite festival in mid-January |

- **Reading the date:** `Time.get_date_dict_from_system()`, the date on the player's own PC,
  in its own time zone. A festival is on from the first day 00:00 to the end of its last
  day. A window that runs over the new year (15 December to 15 January) is checked against
  this year's start and last year's. The date is read when the game starts, again whenever
  the main menu opens, and every minute while it stays open, so a session that crosses
  midnight changes over. A match started during a festival keeps its festival look until
  it ends.
- **Outside the window:**
  - festival kites stay in the shop as locked cards with the date they come back ("Returns
    April 14");
  - a festival kite chosen during the event goes back to the Classic Fighter once the event
    ends (the choice is kept, so it comes back next year);
  - in the last 14 days before a festival the main menu shows "starts in N days"; at other
    times there's no banner.
  - It's an offline game, so a changed PC clock simply moves the calendar: no check against
    the internet.
- **During a festival:**
  - a banner on the main menu: the festival's name, "festival kites unlocked", and a live
    countdown to the end ("ENDS IN 4 DAYS 06:12:33"), with a button to the kite shop;
  - its kites unlock for everyone, no XP needed;
  - the locations change (section 5).
- **Testing:** `--date=YYYY-MM-DD` pretends the date (never saved, like `--dev-xp`).
- **Today (11 December 2026):** the winter festival starts in 4 days, so the banner will
  say so.
- **Code:**
  - `Festivals` (`src/core/festivals.gd`, an autoload) is the festival manager;
  - the calendar is `tuning/festivals.tres` (`FestivalCalendar` of `FestivalEvent`s: name,
    start month and day, length, kites, looks, sky kites, banner colour);
  - festival kites live in `tuning/kites.tres` with the event's id in a new `festival`
    field.
  - The server already accepts any kite that needs no XP. The festival dates stay a client
    rule (no online changes in this prompt).

## 4. Festival kites

Every festival kite keeps the Classic shape (no new kite models) with its own paper colours,
its own assembly, a tier frame, card stats and a short story. Its own assembly means the gear
check's "spine" line describes its frame, and its "tail" line names its own tail
instead of the wind advice. The handling below is a proposal for the handling table:

- **Provisional, in the game since 22 December 2026:** the owner decided the festival kites fly
  on these values now, marked provisional, and later sprints build on them. Each has its own
  `tuning/kite_<id>.tres` with `provisional = true`; the shop says "Handling on trial". The
  Winter Heavyweight's extra launch wind is `launch_wind_offset`.
- **The winter kite's long tail** is described in the gear check and shown on the card, and
  is drawn once the tail table is approved.

**Handling table (provisional: in the game, not yet signed off):**

| Kite | Festival | Tier | Paper (body / top / flap) | How it handles (proposal) | Card: weight / wind / cut |
|---|---|---|---|---|---|
| **Boishakh Sun** | Pohela Boishakh | Rare | white / red / red (the New Year's red and white) | Light paper and a thin bow: quick to turn and twitchy, climbs in a light spring breeze. Mass 0.22 kg (-12%), slack steering 350 °/s (+10%), idle spin 14 °/s | 0.35 / 0.75 / 0.5 |
| **Procession Owl** | Pohela Boishakh | Epic | yellow / black / white (the owl masks of the New Year procession) | A steady glider: holds its line in gusts and is slower to dash. Self-right 1.2 (+33%), taut steering 120 °/s (-14%), drag 0.08 (+14%) | 0.6 / 0.45 / 0.55 |
| **Winter Heavyweight** | Winter | Epic | navy / white / white, a long white tail | **Heavier frame** (double spine, thick bow) and a **longer tail** (2 m, as agreed): steady in strong winter gusts, slower to turn, needs more wind to launch, hardly spins. Mass 0.34 kg (+36%), inertia 0.04 (+33%), self-right 1.3, taut 115 °/s (-18%), slack 260 °/s (-19%), idle spin 4 °/s, launch wind +1 m/s | 0.85 / 0.35 / 0.6 |
| **Shakrain Night** | Winter | Legendary | black / gold / orange (the fire-breathers and fireworks of Shakrain night) | An attacker: fast dashes, harder to hold still. Sail 0.38 m² (+5%), trim 20° (+2°), slack steering 360 °/s (+12%) | 0.5 / 0.7 / 0.8 |
| **Fog Runner** | Winter | Rare | pale grey / sky blue / white (winter morning fog) | A light-air kite for still winter afternoons: climbs in light wind, gets pushed about in gusts. Sail 0.40 m² (+11%), mass 0.23 kg, overspeed from 10 m/s (-1) | 0.3 / 0.8 / 0.45 |

The Classic Fighter's numbers for comparison: mass 0.25 kg, sail 0.36 m², trim 18°, steering
140 °/s taut and 320 °/s slack, self-right 0.9, idle spin 10 °/s. (The regular shop already has
a "Festival Star"; it stays a normal kite.)

## 5. Festival skies and decorations

- **Skies:** each festival has its own look per location: full `LookSettings` copies
  (`tuning/look_<place>_<festival>.tres`). `Atmosphere` takes the festival's look when a
  festival is on. The moods come from `reference/Sky and Ground`. There is no
  `reference/environment`, so these are the closest.
- **Decorations:** with no props allowed, they are a sky full of kites, the sight both
  festivals are known for. `FestivalSky` (`src/world/festival_sky.gd`) flies a few dozen
  distant kites over the town or the village. They use the Classic kite mesh in festival
  colours, one MultiMesh per colourway, with thin strings down to the far roofs. They bob
  and swing in the wind and never take part in the fight.

| | Rooftop town | Village field |
|---|---|---|
| **Pohela Boishakh** (spring, before the monsoon) | Clearer air and a deeper blue sky (less horizon haze), big white cumulus (more and brighter clouds), a higher, stronger sun, a little more saturation. References: the blue skies with cumulus, and the storm clouds building over a city. About 25 kites in red, white and yellow over the roofs | The same spring sky over the paddy, with a soft green-gold grade. About 15 kites over the village |
| **Winter Kite Festival** | A hazy winter afternoon: a lower, paler sun, a small disc in thick warm haze, denser fog, cooler shadows, a little less saturation. References: the road in fog, the orange sun disc in haze. About 40 kites in every colour (Shakrain's sky) | Winter fog over the fields (fog closer in), a low orange-red sun behind the palms. References: the red sun over palms, the hazy sun over a field. About 12 kites |

### Built (Part C): what changed from the plan

- **The shop** has a Festival tab for the five kites instead of mixing them into the grid. The
  tab stays all year, with the return dates.
- **Pohela Boishakh** uses a second CC0 sky photo (Kloofendal 48d Partly Cloudy, Poly Haven): big
  white cumulus on deep blue. The winter sky is the game's own gradient sky, with the pale sun
  disc of the references in view.
- **The far kites** get less of the fog than the houses do. With all of it, the winter haze hid
  them.
- **The gear check** gives a festival kite's own frame and tail in its two lines.
- **Tested:** the first and last day of each festival, the new year in the middle of the winter
  one, the kites, the banner, the shop, and both skies in both places.

## 6. Audio

**Candidates**, as planned; what went in is under Built (Part D). The licences were read on
each source's own page on 11 December 2026.

| Use | Track | Author | Source | Licence | Length |
|---|---|---|---|---|---|
| Music: menus, the walk and gear check, the story, the result screen | **Bombay Summer** (bansuri, sitar, tabla, harmonium, tanpura; "a warm, meditative piece capturing a subcontinental summer evening") | Shane Ivers | silvermansound.com/free-music/bombay-summer (a direct MP3, no account) | **CC BY 4.0**: credit "Music: Bombay Summer by Shane Ivers - https://www.silvermansound.com". Games allowed; it can't be sold or shared as music on its own | 2:04 |
| Field ambience: wind in trees, insects, birds | **Countryside** (#97) | Joseph Sardin | bigsoundbank.com/countryside-s0097.html | **CC0 1.0** | 1:52 |
| Wind under everything | **Wind in Tall Grass** (#908) | Joseph Sardin | bigsoundbank.com/wind-in-tall-grass-s0908.html | **CC0 1.0** | 1:26 |
| Stronger wind (winter, high on the roof) | **Wind in shrub** (#907) | Joseph Sardin | bigsoundbank.com/wind-in-shrub-s0907.html | **CC0 1.0** | 3:01 |
| Town birds (rooftop) | **Birds in the City #1** (#3575) | Joseph Sardin | bigsoundbank.com/oiseaux-en-ville-1-s3575.html | **CC0 1.0** | 1:28 |
| Crowd on the roofs around (louder during festivals) | **Outdoor Market #1** (#2728) | Joseph Sardin | bigsoundbank.com/outdoor-market-1-s2728.html | **CC0 1.0** | 3:20 |
| Second crowd layer | **Outdoor market #2** (#2729) | Joseph Sardin | bigsoundbank.com/outdoor-market-2-s2729.html | **CC0 1.0** | 2:10 |
| Cheer from the roofs when a kite is cut (festivals) | **Shouts and Applauses of Teens #1** (#236) | Denis Chardonnet (as listed) | bigsoundbank.com/shouts-and-applauses-of-teens-1-s0236.html | **CC0 1.0** | 0:05 |
| Applause at a win | **Applause: 150 People** (#19) | Joseph Sardin | bigsoundbank.com/applause-150-people-s0019.html | **CC0 1.0** | 0:25 |

- **The two market recordings** are from a French market. They play far off and low-passed,
  as the noise of the roofs around, so no words come through. If any do, they go quieter or
  get cut.
- **Looked at and not used:**
  - **FreePD:** closed in 2025.
  - **OpenGameArt:** refuses automated downloads from here. The owner could fetch from a
    browser.
  - **Freesound:** downloads need an account (the owner's to make).
  - **Dhaka field recordings from Saint Mary's University's studio site:** a fair, streets,
    hawkers. They'd be ideal, but no licence is stated, so they're all rights reserved.
- **Where the audio goes:**
  - **Buses:** Master → Music, Ambience, Effects (`default_bus_layout.tres`). The
    synthesised effects move to Effects.
  - **Settings:** a Music and an Ambience slider under the volume, saved with the other
    settings.
  - **Music:** `Music` (`src/core/music.gd`, an autoload) plays Bombay Summer in the menus,
    the story and the result screen, and fades between scenes. It's quieter while a
    dialogue line is up.
  - **Ambience:** `Ambience` (`src/world/ambience.gd`, a node in the match) loops wind,
    birds and crowd per location, with each layer's volume in `tuning/audio.tres`. During a
    festival the crowd is louder, and a cut brings a cheer from the roofs.
- **Credits:** every track goes in `docs/credits.md` before it goes into the game: source,
  author, licence. It also goes in `assets/CREDITS.md`, which ships, and the CC BY credit
  also shows in the game's Settings.

### Built (Part D): what changed from the plan

- **Bombay Summer is out.** Its site now asks visitors to prove they aren't a bot, and I don't
  work around that. Two tracks by Kevin MacLeod (incompetech.com, CC BY 4.0) replace it:
  - **Vadodora Chill Mix** in the menus and on the result screen.
  - **Dhaka** in the story, on the walk and in the gear check, where it suits the place.
  - To go back to Bombay Summer: download it in a browser, put it in `assets/audio/music/`, add
    its line to `docs/credits.md` and set it in `tuning/audio.tres`.
- **The fight has no music**, only the wind, the birds, the crowd and the lines
  (`quiet_fight`).
- **All eight BigSoundBank sounds** went in as planned. The markets go through a low-pass
  filter on a Crowd bus of their own, inside Ambience.
- **The wind layers follow the gusts** (`gust_db`), so you can hear a lull coming.
- **Layers:** the rooftop has wind, birds and people far off, with stronger wind in winter. The
  field has wind and insects, with people only during a festival. A cut brings a cheer and a win
  brings applause, at festivals only.
- **Levels were set by measuring the files**, not by ear. Each one is in `tuning/audio.tres`.
- **Tests:** group `audio`: the buses, the sliders, which music plays where, each place's
  layers, and that every audio file has a source and a licence in both credit files.

## 7. Bangla voice

None is planned. All voice and text stay English. **Question for the owner:** should the
story or the festivals have any Bangla voice? For example, the traditional shout when a kite
is cut. Nothing is added unless you say yes.

## Build order

- **B:** the story.
- **C:** the festivals.
- **D:** the audio.
- **Then the testing:**
  - the story start to finish (headless, with the director's steps driven by real input);
  - every festival with a test date (kites unlocked, sky and banner);
  - a test that measures every line in the dialogue box and reports any that don't fit, and
    any missing line or hint.

Each part is committed after it runs clean.
