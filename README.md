# Project Odyssey

A game on real places drawn by the [painted-map](https://github.com/mapnetic/painted-map) engine. On 6 Dec 2026 a
line was drawn under the first prototype and the game started again from zero (JOURNAL.md, "Where we are"): the
world as it is today, only painted-map's own renders, and flying as a part of it. Since the same day **the game
runs in Godot** (`godot/`), in its own window; the browser version of the flight test (`flight/`) is kept as it
was, as the reference. **What the game is to be**, its story and its decisions: `DESIGN.md` (the design bible: since 12 Dec 2026
Adrian's new one, Operator 3742, the rule over everything before it);
how we got there: `JOURNAL.md`.

## Start it

On Windows: put `odyssey.bat` in a new, empty folder (e.g. `Documents\odyssey`) and double-click it. The first time
it downloads the game (it needs Git, as the poster studio does); every time after, it updates it to the latest
version and starts it with the game's own `start.bat`. `start.bat` double-clicked by itself goes through
`odyssey.bat` first when it is beside the game's folder (so it too opens the latest version; it did not until
9 Dec, and an old copy was played), then downloads Godot the first time (one file of about 85 MB into `godot-engine` beside the game's folder, nothing to
install; the version is pinned in it: 4.7.2) and opens the game. No Godot editor is needed and nothing is imported:
the game runs from a fresh clone.

By hand, anywhere: `godot --path godot` (Godot 4.7 or later).

**The sky is photographed, through the day and the night (12 Dec 2026)**, on the laptop too (GL Compatibility).
**The time is the real one** (12 Dec 2026): the player's own, the clock of the computer the game runs on (its
time zone; in summer the summer time's hour taken off, so its noon is about the sun's; in Romania's time zone the
sun's own hour at the scene, some 19 minutes behind the clock: shown as "by the sun"), moved every 10 s; so when
it is night for the player it is night in the game too. Over remote desktop it is the clock of the computer the
game runs on: the player's own hour when the connection passes on their time zone (Windows: time zone redirection).
**N** an hour on (Shift+N back, Ctrl+N the real hour again), **K** the drawn sky instead and back; **L** the drone's other sight and back: flying the Mother, her camera shows her radar's picture (SAR); flying a quadcopter, its LiDAR (Shift+L calm or vivid); **M** the map filling the screen and back to the drone's camera (one view at a time, below). **The sun follows the
real date too**: its path is the day's (in mid December noon 21° up, sunrise about 7:40 by the sun (7:59 by the
clock), sunset 16:20 (16:39); at midsummer noon 68° up, the night short); the photographed skies follow the sun's height, not
the hour (each is placed by mid October's sun; `_october_hour`). **At night a full moon**, opposite the
sun (it rises at dusk, 52° up at midnight, sets at dawn), drawn with its seas; the fog, the land and the glider lit
by it, dim and cool, the mountains' shade on the fog from it; stars and the Milky Way in the photographed sky.
The sky is fourteen photographs (Poly Haven's, CC0: the *Qwantani* series, one place through a day and a night, and *Rocky Ridge*'s
cirrus at sunrise, where a flight starts, 7:06), each at the hour our sun stands as high as its (`PHOTO_DAY` in
`cockpit.gd`; the photos' noon sun, 50° up, lowered to ours in October, 36°); between two, one fades into the other
(`shaders/photo_sky.gdshader`), each turned so its sun (at night its moon) stands where ours is; the photos' own suns and moons are taken out and the sky draws one sun, where ours is (as two faded, two suns showed). Only the two either side of the hour
are kept in memory, the next one read ahead on another thread. At dawn and dusk the light is dim and cool, the fog
greyer (`fog_sun.w`). The fog's far edge melts into the photographed sky's own colour just above it (no line, no
steps). The skies are made ready by `tools/photo_sky.py` (from the 4k .hdr into `godot/data/skies/<name>.png`,
1-3 MB each, 30 MB in all; the commands are in it): each one's light brought to the others' (Poly Haven evens out
every photo's exposure: a dawn comes as bright as noon), the sun's light, up to half a million times the sky's,
rolled off softly under white (the game draws them without tone mapping), and the photo's low band of grey haze
and clouds (taken from the ground, odd over a sea of fog) replaced by the sky just above it, the sun and its glow
kept. Forward+ (Vulkan's renderer) can be tried on a stronger graphics card: `godot --path godot
--rendering-method forward_plus` (on Windows, from the folder `odyssey`:
`godot-engine\Godot_v4.7.2-stable_win64.exe --path project-odyssey\godot --rendering-method forward_plus`).
Our shaders' colours are tuned on GL Compatibility,
which shows them as they are; Forward+ takes them as linear and brightens them, so they go through `SHOWN`
(`shaders/shown.gdshaderinc`: sRGB to linear first, nothing on GL) and look the same on both.

## The game in Godot (`godot/`)

For now it is the flight test (below): the same flight model and the same air as in the browser, number for
number. Since 7 Dec **it is flown on the map as a whole**, painted-map's render of the land seen obliquely, as
real-time strategy games show theirs ("The map as a whole", below): the glider on it, followed as it flies, and a
click on the land picks a target that the cockpit view can keep its eye on (**G**). The land in the cockpit view is
the scene's final render seen from straight above ("The land from above"). It starts on **the station's console**:
the game is played as Operator 3742, flying probe 45 from orbit. No real names on screen (DESIGN.md): the scene is
shown by its code, `SECTOR 01` (scene.json's `code`). **Where it happens is a mystery, in the files too** (Adrian,
20 Dec 2026: "hide everything that can be hidden and delete everything that can be deleted"): the game's folder
(`godot/`, what ships) holds no place name, no painted-map project's name and no latitude or longitude. The scene
folder is `data/sector01`; its `scene.json` keeps only its code and, instead of an origin, `grid` (its place on the
map tool's grid, in metres: `[sx, ox, oy]`); the map tool's products (roads, water, settlements, contours,
buildings) are written in the grid's metres (`"frame": "grid"`; older ones, in degrees, are refused: "Prepare the
data" again); the sky photos are `sky_<hour>.png`; the sun's path keeps only a latitude (45.5) and its hour ahead of
UTC. What the tools need to make the scene again (its origin, its real name, the projects it came from) is kept in
`tools/scenes/<scene>.json`, outside the game, by `tools/hide.py`, which every export tool calls when it is done
(`python tools/hide.py godot/data/<scene>` by hand). The licences' credits stay (they name the data's makers, not
the place). The scripts' comments still name places: Godot's export writes scripts as binary tokens, without
comments (keep "GDScript export mode" on binary tokens when the export is set up). **No airstrip in
the game** (Adrian, 13 Dec 2026: "take the landing strip out of the landscape entirely"): the scene's strip is
dropped when the game starts (not drawn on the map, in the cockpit view or the LiDAR; R and A both put the Mother
back in the air; landing anywhere says "Landed"); the people still walk round where it was (`people_at`). The
trials keep it, for the take-off and landing they check.

**Two kinds only, and the map from before** (10 Dec 2026, Adrian: "there will be 2 types: the main drone that flies
and quadcopter probes with fixed-point flight ... nothing else"). The glider is the main drone, and it flies: no
point of its own to circle, no P. The quadcopters, dropped from it, are the ones that hold a place (they hover by
themselves 30 m over the ground, and hold their height when nothing asks). The game starts with the glider 5000 m
up (12 Dec; the bible's 10 km later), about 4 km south of the ridge's top (the highest ground the map's finest blocks show, 2215 m), where the map's
camera would be on its line of sight (north, 35 degrees down; `_find_start` in `main.gd`), flying north towards it
over the sea of fog, flown free (its engine off, gliding; no height held: Adrian, 10 Dec, "give the drone more
freedom ... in future the drone will behave like an ordinary airplane"). **The map is the map from before** (Adrian: "a virtually rendered map ...
the map rendered from spatial data from before the game's event"): the area as it was, not what a camera sees now;
its corners framed, its caption "THE MAP FROM BEFORE · from the south, 35° down" and "the area as it was, rendered
from the data gathered before the event". The cockpit view is the live eye. (9 Dec to 10 Dec the glider was "the
mother" with a point of her own, south of the ridge, circling it, her window showing the Blender render as her
camera; dropped with the two kinds.)

- `project.godot`, `main.tscn`: one scene with one script; everything else is made in code. GL Compatibility
  renderer (it runs on an old laptop). No `class_name` and no imported files, so no editor run is ever needed.
- `scripts/scene_data.gd`: a scene read from `data/<name>/` (the ground's heights, the strip, the air, the land's
  extent): the ground's height and slope, the air at any point; **the ground at 2 m where Blender drew it**
  (`fine/`, tiles of 500 m read on other threads ahead of the eye, or here when first needed; 64 kept):
  `surface_at`, what the glider's wheels and the
  quadcopter's feet touch (the 20 m ground where there is none); and its trees (`trees.gd`).
- `scripts/trees.gd`: **the trees as the quadcopter meets them**: the LiDAR's records (2.6 million, read on another
  thread as the scene opens, some 21 MB, and handed to the LiDAR view for its texture: not read twice), found near a
  place by a grid of 25 m squares (made for a 500 m chunk the first time a place in it is asked about; some 25
  microseconds a look); each a crown round its trunk, a cone for a conifer (from its top down to 12 to 40% of its
  height), an ellipsoid for a broadleaf (from 28 to 50% of its height up), a ball for a bush, each tree's lowest
  from its own hash (`crown_base`, the same in `lidar_common.gdshaderinc`), and its trunk under the crown: the shapes the LiDAR's points lie
  on, so what is seen is what is hit; how far a place is outside one, and which way out.
- `scripts/people.gd`: **people on the tracks and paths near the strip** (10 Dec, a probe; Adrian: "the sensor
  would pick the people out and draw them on the screen as red stick figures"): six, set walking when the LiDAR view
  is first on (two together, side by side), on the LiDAR's roads (tracks, paths, the village's lanes; never a main
  road or the railway): at a junction a way picked (straight on, mostly), at a dead end (or 1.2 km from where one
  began) a stop, a moment, round and back; now and then a stop, a look round. **Their walk as a body walks**: steps
  as long as their height and pace have them (some 0.4 of the height), each foot set down on the 2 m ground and kept
  there while the body passes over it (it never slides; it rolls onto its toe, its heel rising, the toe kept), then
  lifted and swung to where it will next be set down (planned on the way ahead); the hips over the feet as high as
  the legs reach, so they fall a little as the feet part and rise as one passes under them (some 3 cm), swaying over
  the foot that bears them and turning with the legs; the knees bent forward to meet the feet (two bones, their
  lengths by the height); the arms swinging against the legs; stopping, the back foot brought beside the front one;
  turning where they stand, a foot at a time. **The drone heard** (flying, within 70 m): they stop, turn to it and
  watch, the head back as it is higher; some wave, some point at it; gone (110 m) or after 40 s, they walk on. Six
  walking: some 0.2 ms a frame. What the sensors make of them (`sense`, from the eye): none behind the ground,
  covered under a tree's crown, known for a person after a second seen within 350 m.
- `scripts/glider.gd`: the flight model (the polar, the engine and its fuel, the ground roll, take-off, landing,
  meeting the ground; `UNBREAKABLE := true` for now: a dive into the ground or a wing down stops it where it is,
  unbroken, A takes it up again; the game starts in the air at 5000 m (`START_ALT` in `main.gd`; A, and R in the game, too), south of
  the ridge's top (above), **flown free**, but **never into the fog** (12 Dec, the bible's `SAFETY LOCK · ALTITUDE FLOOR`, its `MANUAL OVERRIDE` not yet; Adrian: "it will not go
  down under the fog, that's right"): in the game `floor_at` is the cockpit's `fog_top_at`, and she is held
  `FLOOR_OVER` (150 m) over its top, level, free to climb; only the quadcopters go in (the trials fly as before), its height its own as an airplane's (10 Dec: no height held any more,
  nor H); **PgUp, PgDn (or E, Q) only for debugging** (Adrian: "PgUp and PgDn only for debug, to set it at the
  height I want"): it is taken 500 m higher or lower, at most 10 000 m and never under 200 m over the ground,
  level, in seconds, up to 150 m/s, eased in and out (a hand from outside the flight), and there it flies free again,
  its speed kept; the panel says "5240 m → 4500" on the way), flown by the keys or by the mouse (`step_aim`, as War Thunder's instructor: it banks and climbs or dives
  towards where the aim points, as steeply as its speed allows, never into a stall nor past its never-exceed; its
  roll and its climb eased in and out, never a jolt).
- **The keys** (Adrian, 18 Dec 2026: "new controls, as in today's games... quad: Ctrl down vertically, W power +,
  S power -, D A left right... with the mouse, turned, the quad turns the way you look... the Mother: + power +, -
  power -, W A S D the direction... and stop the engine with I whenever you want"; `main.gd` `_process`,
  `quad.gd` `strafe`, `rise`, `side`, `cut_rotors`; `glider.gd` `engine_off`). **The quadcopter:** W S its power
  up, down (ahead); A D sideways (8 m/s at most, its heading the same); Space up, Ctrl down (↑ ↓ too); flown by the
  mouse it turns where you look, and the aim up or down no longer climbs it (Space, Ctrl do); ← → turn it without
  the mouse; X: no power, it stops; **I: its rotors off**, it dives as dropped (they start by themselves 30 m over the
  ground), I again: on now. **The Mother:** + - her power; W S her nose down, up; A D her bank (the arrows too);
  Space the airbrakes; **I: her engine off** (she glides), I again: on. **Enter** sends a quadcopter out and takes it
  back aboard (D till now: D is sideways); **Shift+R** a start in the air (A till now). `tools/trials/controls.gd`
  presses them as the game reads them.
- **Flown by a click, or by hand** (Adrian, 18 Dec 2026: "the option of a click and the drone moves, but also the
  manual option... the autopilot prudent, by hand you can go in more dangerously"; `main.gd` `send`, `take_by_hand`,
  `_auto_step`; `quad.gd` `step_auto`): a click on the map picks the target and sends the drone flown there by
  itself. The quadcopter's autopilot keeps at least 40 m over the ground and 15 m over the tallest tree near its way
  (looked at up to 130 m ahead, four times a second; dropped, its rotors start in time to stop at that height; under
  it, it climbs first), slows as it comes and hovers over the place; lower, closer, among the trees: only by hand.
  The Mother, sent, circles over the place (300 m round) at the height she had. A flight key (W S, the arrows,
  Space) or the mouse moved 60 px takes it by hand, where it is; a right click on the map: no target, by hand. A
  quadcopter sent goes on by itself while the Mother is flown. The fleet's cards say AUTO · TO TARGET.
  **The quadcopter's two modes** (Adrian, 18 Dec 2026: "an exploration mode where it moves slowly... and a sport
  mode where everything goes on speed... at speed it cannot scan"; `quad.gd` `sprint`, `top_speed()`; `main.gd`
  `set_sprint`): **SURVEY**, 65 km/h at most, its LiDAR ready; **SPRINT**, 144 km/h (40 m/s, reached in 10 s; climbing 15 m/s, sinking 10: SURVEY 5 and 4, Adrian: "it climbs too slowly"), its
  scan refused (B: the scanner cannot keep up) but its LiDAR's view left on to see the way (Adrian: "leave the
  LiDAR on in sprint... I cannot see where I go in the fog"), the battery drawn as at SURVEY's full ahead (so a km
  costs less). **Z** switches them; a click sends it sprinting (its autopilot looking 310 m ahead, not 130), and once
  there it is put to SURVEY. Its camera's view says SPRINT or SURVEY over the speed, the fleet's card MANUAL ·
  SPRINT. `tools/trials/modes.gd` checks both speeds, the LiDAR, the battery, and a 2 km trip by a click in 0.7 of
  SURVEY's time (the climbs the same).
  **Its way shown on the map** (Adrian, 18 Dec 2026: "I want to see the way she will follow to get there, the same
  for the quadcopter"; `main.gd` `show_plans`, `_plan_way`; `rts_map.gd` `_draw_plans`): a ghost of each drone sent
  somewhere (its state copied) is flown ahead by its own autopilot, a point a second, every second, from where it
  is: dashed at its height (white the Mother's, blue the quadcopter's), its line on the ground faint under it, the
  Mother's circle round the place, on the ground (drawn at her height it stood far up the map, the map's slant);
  a faint curtain from the way down to the ground, a drop line every 10 s, and her circle a cylinder from her height
  down to the ground (Adrian: "a cylinder or a cone from top to bottom", the height's illusion).
  The quadcopter's trial came there 0.3 s off the time planned. The Mother sent far goes straight to the place
  (`_circle_step`: from two radii off; before, 45 degrees aside all the way in, a long spiral: Adrian's picture).
- **The dive** (Adrian, 18 Dec 2026: from the Mother at 5000 m it "takes for ever" to come down; a pod refused, the
  drone must stay reusable): dropped, the quadcopter folds its arms to its body and dives nose down, at most 75 m/s
  (270 km/h; `Q_DIVE_VT`), its way across held back as before (`Q_FALL_VT`); near the ground its arms unfold and its
  rotors stop it, as before. 4 km in about a minute (two minutes before).
- **The stoop** (Adrian, 18 Dec 2026: "when it falls with its rotors off... simulate the wind, as it has no
  control, wobbly... its nose lower, and when the rotors start it goes level... like an eagle"): diving, its nose
  goes down 25 degrees, 55 at its fastest (`Q_STOOP`), and the air tosses it, its bank this way and that (14 degrees
  at most), its nose up and down (9), its heading wandering, the wind pushing it across up to 3 m/s; its camera
  tipped with it (flown by the mouse too: the view down its nose). Its rotors on, it comes level in a quarter of a
  second.
- **Endless battery, for now** (Adrian, 18 Dec 2026: "for now make the drones' battery endless... while I test";
  `main.gd` `ENDLESS_BATTERY`): the quadcopters' battery is never spent in the game; the trials spend it as ever.
- `scripts/robot.gd`: **BOT-1, the walking robot** (Adrian, 18 Dec 2026: "a biped robot that walks on the ground...
  first person"), in ROVER-1's place in the drones' bar: DEPLOY sets it down on the ground under the Mother, and it
  is walked in the first person, the Mother circling over it (300 m round it, at her height). The mouse turns it
  where you look (down to its feet, 85 degrees; up 75), W S ahead and back, A D sideways, Shift running (9 km/h
  walking, 25 running; faster since 19 Dec 2026), **Space jumping** (Adrian, 19 Dec 2026: "able to jump high into
  the air and go far ahead": 10 m/s up and at least 12 m/s the way the keys ask, some 5 m high and 24 m ahead on
  level ground, less uphill; in the air the keys only turn its way a little; it lands with a squat of its hips, its
  speed halved; its feet drawn up under it meanwhile; `tools/trials/robot.gd` checks it); its eye 1.75 m over the fine ground, its head bobbing 3.5 cm a step (1.4 m); it walks up
  no steeper than 38 degrees, slower uphill, and keeps out of the trees (their trunks, and their crowns where
  they come down to its height: at its knees and its head), sliding along them. Enter: back aboard (at once, for
  now). Under the sea of fog the painted view shows nothing, as for the drones: there it sees by its LiDAR (L).
  Its legs (step 2) step by two-bone IK: each foot set down on the ground and kept there while the other swings
  (lifted 13 cm, a step 1.4 m walking), its hips 0.95 m up, thighs and shins 0.5 m, its knees bent ahead; looking
  down it sees its legs and feet (its chest and hips hidden from its own eye). Its weapon (`scripts/robot_body.gd`)
  is drawn in the first person over the view, in its own little world (a SubViewport: never in the ground or a
  tree), swaying with its steps: the left button fires, held 8 shots a second, each from its eye's line (spread
  0.35 degrees) to the ground or the tree it meets (400 m at most), a tracer, a flash where it struck, a scar
  there fading in 6 s; each shot kicks the aim up 0.6 degrees. It hits only the ground and the trees for now.
- `scripts/wing.gd`: **WING-1, the fast fixed-wing drone** (Adrian, 21 Dec 2026: "an agile and very fast drone that
  flies, has fixed wings and reaches high speeds"; dropped from the Mother, up to some 300 km/h, its camera and its
  LiDAR; "all the aerobatics an aerobatic plane can do"). J (the Mother in the air, 80 m over the ground at least):
  dropped 8 m under her at 140 km/h at least and flown, the Mother circling where it was dropped meanwhile; J again
  (or its card's RECOVER): back aboard at once. It flies on all three axes, its attitude its own frame (ahead, right,
  up), not the Mother's held bank and path: the mouse is its stick (right, left: it rolls, 240 degrees a second at
  the most; back, forward: its wing pulls or pushes, up to 9 g and -6 g, never more than its speed gives: 1 g at its
  stall's 90 km/h); the stick goes back to the middle by itself in about a second; A D roll, ↓ ↑ pull, push, ← → the
  rudder; W S its throttle (1.6 g of thrust: it climbs straight up; 306 km/h level on full); Space its airbrakes;
  I its engine off. Hands off, its wing carries its weight along its own up, so it flies straight where it points,
  the right way up or upside down; its nose follows its way, no faster than 4 radians a second (a hammerhead: slow
  at the top, its nose falls through). Its camera is fixed to it (round the loop, upside down), the right button
  turning the head; the HUD shows its pull in g. Left to itself (another drone flown) it circles where it was left,
  the right way up, 45 degrees banked, its height held. Its card in the fleet: LAUNCH, RECOVER, MANUAL or AUTO ·
  LOITER. `tools/trials/wing.gd` flies it: 306 km/h, a roll in 1.5 s, a loop at 9 g back where it began, 10 s
  upside down hands off, a hammerhead that falls through, never broken.
  Its LiDAR view is its own (Adrian, 18 Dec 2026: "the white lines joining the green points... seen farther than
  the quad's", then "make the trees' crowns opaque... like the houses", then "can we make the ones farther off look
  the same?"): every tree within 450 m of it is drawn as white lines (its crown's web and its trunk, the side
  towards it) and a solid crown, not only those it would hit as for the quadcopter (whose lines reach some 64 m);
  the crowns fade into the ground's grey from 270 m, the lines from 315 m; beyond, the green points as ever. Drawn
  by the LiDAR's 500 m chunks as its points are (`lidar.gd` `set_walker`, `WALKER_FAR`; `lidar_hulls.gdshader` and
  `lidar_crowns.gdshader` with `by_chunk`), some 8000 trees in a forest: the crowns are each crown's points joined
  into faces across the same web, a muted green-grey shaded from the north-west, a little inside the lines; what
  is behind a crown is hidden by it. Set down where you like (Adrian: "spawn it at different points of the map"): a place
  clicked on the map (V) while it walks sets it down there at once, facing on from the Mother, and she flies over
  to circle it; a place picked before DEPLOY: set down there rather than under her.
  The trial `tools/trials/robot.gd`.
- `scripts/fauna.gd`: **the fauna, the deer first** (19 Dec 2026; Adrian: "can we add fauna?" … "yes, start with
  the deer"): eight herds of 3 to 6 (a stag in most, a fawn in some), set down when the LiDAR is first on at the
  forest's edges and in clearings round the one flown (open ground, no trunk within 7 m, trees round, not steep);
  herds left over 2.2 km behind are set down again ahead, out of sight. They graze (heads down, a few steps now and
  then, kept together); BOT-1 on the ground within 90 m (or a quad low over them, under 60 m): they look up, turned
  to it; within 45 m: the herd runs off together, some 35 km/h, 110 to 160 m into the forest, then watches, then
  grazes again. BOT-1's shots are heard: within 250 m they look up, within 135 m they run. The Mother, high up, is
  nothing to them. Not in the painted view: the LiDAR's sensors draw them **orange** (the bible: animals orange,
  people red), as the people: a flickering return from far, then, seen a second within 350 m, each deer's figure
  (body, neck and head down to the grass or up, ears, a stag's antlers, the tail, four legs walking or bounding),
  broken under the trees, and round the herd one bracket: "DEER ×5 · STAG 93% · 67 m". The weapon does not hit
  them. **Then the wolves** (Adrian: "on to the wolves"): two packs of 3 to 6 set down in the forest (trees round,
  a gap among them), trotting some 9 km/h in a file behind the one leading, from place to place in it. A herd of
  deer within 170 m: they hunt it, galloping some 40 km/h; the deer bolt from a hunting wolf within 140 m (from
  any wolf within 60 m); after 20 s, or the herd 260 m off, they give up and rest from hunting a minute and a half:
  nothing is caught. BOT-1 within 130 m (or a quad low): they stop and watch it, heads up; within 55 m they slink
  off at a trot, 170 m; a shot heard within 250 m: they run, 250 m. Drawn as the deer (orange): a lower, longer
  figure, the head carried forward, the ears pricked, the tail hanging or straight out running; "WOLF ×4 · 91%
  · 120 m". **Then the bears** (Adrian: "on to the bears"): three in the forest, alone or a sow with one or two
  cubs at her side; they forage slowly (a few steps nose down, some 2.5 km/h, then still a while, rooting); the deer
  bolt from one within 50 m. BOT-1 within 110 m (or a quad low): they stop and a grown bear rises on its hind legs
  a few seconds to look, then watches on all fours; within 40 m a lone bear lumbers off, 160 m; a sow with cubs
  charges it, a bluff: she stops some 10 m short, stares, then leads the cubs away. A shot heard within 250 m:
  they run. Drawn orange: heavy, a hump over the shoulders, the snout long and low, small round ears; upright on
  its hind legs, the forelegs hanging; "BEAR + 2 CUBS · 92% · 95 m". **Then the birds** (Adrian: "on to the
  birds"): three flocks of 8 to 20 small birds feeding on the ground in clearings (pecking, hopping); BOT-1 within
  45 m (or a quad low) or a shot within 300 m flushes them: up together, a loose flock wheeling off at 20 to 35 m
  over the land, some 45 km/h, down again in another clearing about 350 m away. Two raptors soar in wide circles
  (50 to 110 m across) 70 to 140 m over the land, drifting with the wind, a few wingbeats now and then. Drawn
  orange: a small bird on the ground a body and a pecking head, on the wing two beating wings (from far, a dot each,
  "BIRDS ×17" round the flock); a raptor gliding, broad wings a little raised, fingered tips, a fanned tail,
  "RAPTOR". The trial `tools/trials/fauna.gd`.
- `scripts/quad.gd`: **the quadcopter** (step 5), carried by the glider (two aboard) for a close look: D, in the
  air, drops one under the glider (on the ground: sets it down beside it), and it is flown instead; the glider
  circles over it on its own (300 m round it, at the height it had). **Dropped, it falls** with its rotors folded
  (the glider's speed carried and lost to the air, some 115 km/h straight down at most; the camera looking on as
  the ground comes up); its rotors start by themselves in time to stop it 30 m over the ground (braking at 1.4 g
  at most, planned on the ground under it and where it goes in the next 3 s), or sooner where it is, Space (or ↑);
  then it hovers. **Unbreakable for now**: meeting the ground still falling, or flown into a slope, it stops where
  it is, unbroken (↑ takes it up again). **Among the trees it bounces off them, gently** (Adrian: "let it bounce
  lightly"): a ball of 0.5 m round it meets their crowns and trunks (`trees.gd`); pushed out, its way into the tree
  turned back at 0.3 of it (half a metre a second at least), its way along the tree kept (it slides off a crown met
  aslant), the knock fading in about half a second as its rotors hold it; the speed it is flown at taken down to
  what is left of it ahead, so with W still held it meets the tree again, slower, and bounces off again; sunk onto
  a broadleaf's top it stays on it (a conifer's top is a point: it slides off between the trees). "The quadcopter
  bounced off a tree at 29 km/h", over 7 km/h. What it is about to hit shows in the LiDAR itself: the trees and the ground near it turn amber, then red (the ring of proximity bars round the middle taken out: Adrian, 20 Dec 2026, "we will drop the half-circle proximity alerts; only the sensors' warnings stay, the trees turning red when too near, and the ground"). **Flown by the mouse at first** (D turns the mouse flight on, as V does, and
  the glider's way of flying comes back when it is aboard again). Four rotors: it hovers, turns where it stands (90
  degrees a second), goes up to 65 km/h (gently: the throttle takes 2.5 s from naught to full, and the speed asked
  goes with its square, so half the throttle is a quarter of the speed, some 16 km/h, for tight places), rises 5 m/s and sinks 4, holds its height when nothing asks; its camera (the cockpit
  view) on a gimbal, held level, and the glider seen in it. Its battery lasts about 25 minutes hovering, less flying
  fast; empty, it comes down where it is, lost. It sets down anywhere not too steep (the last 15 m eased) and rises
  again. D again within 500 m of the glider (and 150 m under it): back aboard,
  its battery charged there (6% a minute). **Farther, in the air: a recovery** (Adrian, 14 Dec 2026: "make the mother
  come down after the quad at the recovery"): the Mother comes down to meet it, circling it with her airbrakes out
  (some 11.5 m/s, `RECOVER_SINK`), to 75 m over it, never under her floor over the fog nor under 300 m over the ground
  (`RECOVER_CLEAR`); the quadcopter climbs to her; once they meet it is taken aboard by itself. D again (or CANCEL on
  its card): called off, she climbs back to where she circled. The fleet's card says AUTO · RECOVERY, the timeline
  when they meet, the alerts that it began and was called off; the BINGO counts on it (the two closing at once). R: back to the strip, two again. The same fields and steps as the glider
  (it extends `glider.gd`), so the panel, the map and the cockpit view take either. The panel says "falling",
  "rotors starting", "stopping its fall", "hovering".
- `scripts/main.gd`: the flight: the keys, the mouse (V), the instruments' panel, the banner, the console and the
  cockpit view round the map (which draws the flight), all laid on the ground station's desk.
- **One view at a time** (Adrian, 15 Dec 2026: "so that only one rendering appears on the screen at once"; `main.gd`
  `set_one_view()`): the drone's camera **fills the screen**, with its HUD, and the desk (the map and its windows)
  is hidden and not drawn; **L** turns the camera to the drone's other sight in the same view (the Mother's SAR, the
  quadcopter's LiDAR); **M** shows the map filling the screen (the desk, its windows on it) and the camera is not
  drawn (its eye still laid on the map: what it sees); M again, the camera. So one 3D picture is drawn at a time
  (each live view is a whole render more; a laptop's graphics feel it). The camera's window is fixed then (no edges,
  no filling, not put away: `cockpit.gd` `fixed`), outside the desk; the map's own M (its whole land) is Home there.
  The trials run with it off: the desk and the camera's window as before (`tools/trials/screens.gd` turns it on).
- **The map's screen** (M; Adrian, 15 Dec 2026: "with M the 2.5D map appears with its layers: SAR, forest, water,
  etc., and at the end that beautiful final render; the map is live, but we render absolutely nothing other than it
  when we open it... it is full screen"; then "we don't do the buttons below any more; take out the alerts, the
  timeline, the fleet (it shows at the top now), the flight and the layout panels, as there will be no more panels...
  make the game lighter"; `desk.gd` `lay_map_screen()`): the map alone fills the screen under the drones' bar: no
  bars (`bare`), no other windows; its window fixed (no buttons: `gcs_window.gd` `fixed`). On its left **the layers**
  (`ai_layer.gd`): its ground, **SAR** (the Mother's radar: what she has scanned, black elsewhere; the share of the
  land scanned) or **FINAL RENDER** (the map from before: the area as it was, rendered), H switching them; **SAR
  STRIP**, the SAR's strip map in the lower right corner, shown or not; then the AI's products (roads and railways,
  contours, water, forest, settlements), each shown or not and computed (again) there, drawn over either ground. Its
  small map in the lower left corner. The cautions and warnings (no alerts' window) are said on the banner
  (`alerts.gd` `raised`). Laid again when the game's window changes size.
- `scripts/drone_bar.gd`: **the drones' buttons along the top** (Adrian, 15 Dec 2026: "at the top of the screen we
  have a button for each drone, we click a drone's button and it switches to it, each drone has its own HUD"; "and
  maybe each drone has a status, battery and whatever else"), over the camera's screen and the map's (one view at a
  time). One button per drone, from the fleet's cards (`fleet.gd` `vehicles()`): its name and mode, its battery (the
  Mother's fuel) as a bar with how much and how long it lasts, its height over the ground, its speed, its link to
  the Mother; the one flown in blue, amber a caution, red a warning. A click flies it (`main.gd` `fly_drone()`) and
  shows its camera (from the map's screen too): the Mother, or the quadcopter out; the quadcopter aboard: LAUNCH.
  The spare, the lost ones and the places not filled yet (WING, ROVER) are dim. Flying the Mother with a quadcopter
  out, it is left to itself: it hovers where it is (its battery going down), drawn on the map (`rts_map.gd`
  `aside`); flying it again, she circles over it at her height.
- `scripts/desk.gd` and `scripts/gcs_window.gd`: **the ground station's desk**, as a pilot's remote session to the
  station would show it (`docs/ground_station/GROUND_STATION.md`): a bar on top (REMOTE SESSION, the host, the
  link's round trip, the frames, the operator, local time and UTC) and a taskbar below (LAYOUT: STANDARD, MAP ONLY,
  then a button per window: shown and in front, in front already: put away). Between them the windows, square,
  grey, the one in front marked by a blue line: **TACTICAL MAP** in the middle, **FLIGHT** (the instruments'
  panel) on the left, the camera (**MOTHER · EO 360**, or **QUAD-1 · CAMERA**) on the upper right. Each is moved
  by its title, resized by its edges and corners, snaps to the desk's edges and to the other windows' (within 10 px),
  fills the desk by a double click on its title or its square button, and is put away to the taskbar by its
  line button. Where they were is kept in `user://desk.cfg` for the next start (not in the trials). The map scrolls
  at its edges only when its window fills the desk.
- **The camera's view on the map**, **off since 18 Dec 2026** (Adrian: "delete the cone... we keep only the SAR
  strip"; `main.gd` `seen_on_map`, on only in `seen.gd`) (Adrian, 14 Dec 2026: "draw on the map the area seen by the cameras";
  `cockpit.gd` `ground_seen()`, `rts_map.gd` `_draw_seen()`): what the camera's window shows, laid on the ground of
  the tactical map, as the ground stations draw a sensor's footprint. Rays from the camera through its picture's
  edge (8 a side) and its middle, each followed to where it meets the ground (steps growing with the way, the
  meeting found by halves; 15 km at most); the outline drawn bright, faintly filled, dashed and faint where a ray
  meets no ground (the sky, or beyond 15 km); faint lines from the camera to the picture's corners; the picture's
  middle a cross with whose camera and how far ("MOTHER · 2.8 km"). Worked out 5 times a second (some 6 ms);
  none while the camera's window is put away. Seen from the map's own side (from the south, 35 degrees down) a
  camera looking north 35 degrees down looks along the map's own eye: its middle then lies behind the drone, so the
  cross is drawn over it.
- `scripts/fleet.gd`: **the fleet's window** (FLEET, on the right under the camera): a card per drone, as the
  multi-vehicle stations show them. The Mother's (SOLAR GLIDER: ON THE STRIP, MANUAL, AUTO · ORBIT while a
  quadcopter is out, LOST), QUAD-1's and QUAD-2's (DOCKED · READY or CHARGING, DROPPING, LANDED, MANUAL, LOST and
  why), WING-1's (DOCKED · READY, MANUAL, AUTO · LOITER; LAUNCH, RECOVER), and the fleet's places not aboard yet, dim (WING-2, ROVER-2: DESIGN's 2 + 2 + 2; BOT-1 took ROVER-1's place). On a
  live card: its height (ALT, AGL), speed, heading, climb; its fuel or battery as a bar and how long it lasts as it
  flies now (or when it is charged); its link (the Mother's SATCOM; the quadcopter's to her, and how far from her).
  Grey while all is well, amber a caution (a battery under a quarter, a weak link, 30 m over the ground), red a
  warning (under a tenth, the link lost, lost); the one in control marked blue. A click on a card: the map on that
  drone (on the one flown: following it again); LAUNCH and RECOVER on the quadcopter's card are D's. (Flown by the
  mouse the pointer is held: V lets it go.) The camera's and the panel's windows say which quadcopter is out.
- `scripts/alerts.gd`: **the alerts' window** (ALERTS, under the fleet's): one list for the whole fleet, the newest
  first, each with its time (UTC), its drone and words. Red a warning (a battery or the fuel under a tenth, the
  quadcopter's link lost and why: the ground between or how far apart, a drone lost and why), amber a caution (under
  a quarter, a weak link, the Mother sinking under 150 m over the ground), grey an advisory (launched, recovered,
  charged). A condition raises its alert once and keeps its numbers current while it holds; when it passes it says
  CLEARED (a little past the threshold, so a wavering value does not raise it again and again). Not acknowledged:
  its triangle filled (a warning's blinking), ACK on the right; a click acknowledges it, ACK ALL every one; a click on
  one acknowledged puts the map on its drone. The window's title says how many wait. R empties it. A caution too
  when the quadcopter is at its BINGO (below).
- `scripts/timeline.gd`: **the timeline's window** (TIMELINE, under the map): the next 15 minutes, as things go now,
  on one axis (NOW, +5, +10, +15 and their UTC times), a lane each: the **Mother** (her fuel at a quarter, a tenth,
  empty; gliding or the engine off: none used), the **quadcopter in use** (out: its **BINGO**, the last moment it can
  turn back and still reach the Mother with a tenth left, then 25%, 10%, empty; aboard: charged), the **AI's
  products** being computed (READY), the **light** (the sun's height through the 15 minutes: day, low sun, night;
  SUNSET, DUSK, DAWN, SUNRISE). Grey while all is well, amber and red as the alerts'. What falls beyond 15 minutes is
  written at the lane's end ("empty in 32 min", "sunset in 7 h 29 min"). A click on a lane: the map on its drone.
  The BINGO (`main.gd` `quad_bingo()`): the battery to fly back to within half of DOCK of her, full ahead and climbing
  at once (5 m/s), the longer of the two, at full ahead's draining, plus a tenth. `AIR := false`: the air (the thermals, the wind on the slopes)
  left out for now; the scene still has it, `true` brings it back.
- `scripts/sar_feed.gd` and `shaders/sar_feed.gdshader`: **the SAR's window** (Adrian, 14 Dec 2026: "make separate
  windows for the SAR and the LiDAR"; over the map's lower left, in front of it): what the Mother's radar gives, as a
  strip map, whatever is flown (flying a quadcopter, she goes on scanning over it). The ground from straight above,
  **her way up** (track up), her place near the top and the strip she has scanned trailing below; each pixel's ground
  read from her place, her heading and the window's metres a pixel, its height from the ground's corners, then the
  radar's picture as her camera's 3D view reads it (`radar_view.gdshaderinc`: the scanned mask, the radar's shadow),
  black elsewhere. On it: the ground her swath lights now (outlined), its edges ahead (dashed), her track (the nadir:
  dark), the ground range in km across from her track at its foot, a tick every km along it, the quadcopter where it
  is out; "SCANNING · RIGHT · 1.5–6.9 km" (or not scanning: on the ground, too low). Its reach across follows her
  swath (her height over the ground). O turns it to her left: her track then near its right edge. The title's source:
  "MOTHER · RIGHT · 1.5–6.9 km".
- (`scripts/lidar_feed.gd`, the LiDAR's own window beside the camera, 14 Dec 2026, drawn every second frame:
  taken out on 15 Dec for one view at a time; the LiDAR is the quadcopter camera's other sight again, L.)
  The LiDAR's world is on its own layer (`lidar.gd` `LAYER`, the third): its own copies of the ground's pieces and of
  the 2 m ground (the same meshes, its materials), its trees, buildings and lines, the strip's outline; the camera
  draws all but that layer (`cockpit.gd` `CAMERA_LAYERS`), and with the LiDAR on only it and what both see
  (`LIDAR_LAYERS`: the glider), under the LiDAR's own sky (calm, vivid), no fog.
- `scripts/cockpit.gd`: **the cockpit view** (C), a window on the desk (upper right) with what the glider sees
  from its seat, as it flies. The world in it is the scene's own: the ground's heights as a smooth surface
  (every 40 m, every 2nd of the ground's heights; **round the eye, 4 km each way, at every one of them, 20 m**:
  the crests sharp; a grid of 401 x 401 corners moved with the eye in steps of 40 m, its heights read in its shader
  from the ground's own, each square cut along the diagonal that climbs less as the whole surface's are; from
  2.4 km to 3.8 km it turns into the 40 m surface, so its edge is that surface's and neither a step nor a crack
  shows: `shaders/land_near.gdshader`; the eye kept over both; **nearest the eye, 1 km across, at 2 m: the relief
  the map's own render was drawn from** (Blender's: its rock sculpted, its crest, its couloirs; the next section's
  "The ground at 2 m"), two grids moved with the eye in steps of 40 m: 500 m round it at every point (2 m), and
  round that out to 1 km at every 2nd (4 m), its heights read from the tiles round it (`fine.gdshaderinc`, the
  shaders' global uniforms), turning into the 20 m ground over its last 110 m, so the painting lies on the ground
  it was rendered from: `shaders/land_fine.gdshader`; the coarser surfaces sink their corners under the finer out
  of sight, rather than cut them out, which would cost the graphics card its depth test), and laid on it the
  land seen from straight above
  (`land_<row>_<col>.jpg`): **the scene's final render made once more looking straight down**, 4.2 m per pixel (the same trees, houses, roads and fields, the
  same sun and shadows, the picture's own colours; 30 x 29 km in four pieces, a texture each). From altitude the
  seat's view reads as the map does. Close to the ground it is soft (a pixel is 4 m) and nothing stands on it: the
  trees and the houses are in the picture, not in the world (standing ones: not made).
  Over it, where the map's detailed blocks reach, **the map's painting itself** (1 m a pixel, seen 35 degrees down
  from the south), laid on the ground from the direction it was taken: each point of the ground finds its pixel by
  the map's own formula (`map.json`), so the trees keep their sides and the paths their line, four times sharper
  than from above. Only where that camera saw the ground, and saw it well: how far each row of the picture climbs
  over the ground in front of it (to the south), per 40 m, worked out once; behind the crests and on the steep north
  faces the picture from above, as before (`shaders/land_ground.gdshader`, `land_near.gdshader`, both reading
  `land_paint.gdshaderinc`). **Over the ridge also a painting from the north** (`maps_north/`: the map's camera
  turned to look south, 1 m a pixel, 7.4 x 7.4 km round the ridge, its crest over 1800 m all but its last half kilometre south; for the 3D view alone, not the map): the
  north faces, the north-western wall, seen well; laid the same way (its own frame, `u = -x`), the more the nearer
  the eye looks south; looking down, the two shared out by how well each saw the ground. The painting the more, the nearer the
  eye looks the way that camera did (seen against it, the houses lean and the slopes face away): looking south, the
  picture from above. That picture is brought to the painting's colours place by place (every 80 m, worked out
  once: the painting's colour over its own where the painting saw the ground well, the coarser 4 m map's beyond the
  1 m blocks, filled in from round about behind the crests; beyond the map, its tint for the land beyond), so the
  two never meet with a change of colour and turning round changes only the detail. The land beyond the scene
  takes the same colours at its edge.
  A sky paling to the horizon, with the scene's own sun in it (where its picture is lit from); the far land paling
  into it. **Beyond the scene the real land goes on to the horizon** (9 Dec; `far.json`, `tools/export_far.py`,
  below): 260 km past its edges, on the real heights there (every 100 m within 60 km of the scene's middle, every
  500 m beyond), its picture from above painted from what covers the ground (ESA WorldCover: woods, meadows, fields,
  villages, rock, water) in the render's own colours (learnt from the scene's picture, class by class and height by
  height, lit by the scene's sun; the fields each a colour of the scene's own fields), so the Fagaras, the Bucegi,
  the Barsa plain and Brasov, the Danube's plain stand where they are. Its mesh (`_far_mesh`, 140 000 triangles)
  meets the scene's surface at its edge at its heights (a skirt under it), its squares growing outwards; its shader
  (`land_far.gdshader`) drops it with the earth's curve (from where the scene's flat land ends that way). The eye
  then sees 330 km; the haze thickens with the distance and thins with the height (from 140 km to the horizon at
  1500 m above the sea, to 300 km at 7000 m); nothing nearer than 40 m is drawn when high (the depth's precision).
  Without `far.json`, the scene's edge carried on, smoothed, into the haze as before. **A sea of fog over the
  area** (10 Dec; Adrian: "the fog reaches about to the mountains' tops... over the fog the normal camera works, in
  the fog visibility is 0, it is all white, and in the fog only the LiDAR works"; `FOG` in `cockpit.gd`): its top
  **varying, over all of the land** (`fog.json`, `tools/fog_field.py --cover 80 --radius 1500`; Adrian, 10 Dec:
  first "only 1% seen at every mountain group", then "cover the crests completely, nothing seen, but the waves stay
  ... our rendering capacity is very limited"): a field at 500 m over the scene and the land beyond out to 60 km
  (worked out on the ground at 100 m; drawn between its points by a cubic B-spline, its slope smooth): at each place the highest ground within 1.5 km, smoothed, at least 80 m over
  the ground everywhere (its swells lower it by 35 m at most). So it rises over the mountains in broad swells, the
  relief's shape under it (314 to 2586 m), lit by the sun from their slopes as its small swells are (so the
  mountains under it read from above); past the field's edge, rising out of sight. **Over it nothing of the
  painted land is drawn** (`fog_covers`: the surface's pieces, the land beyond, the strip, the ground round the eye):
  only the fog, the sky, the drones; the land is the LiDAR's and the map's (the archived render, in the story, on
  the operator's computer when a drone lands: DESIGN.md). With `--out-share 0.01` instead of `--cover`, the
  earlier field: 1% of the ground within 5 km out of it at every mountain group, the hills under it. Without `fog.json`, level at 2050 m (`FOG_TOP`). Abrupt: a cloud thinning over
  it up to 4000 m was tried and taken out again (JOURNAL). Its top (Adrian, 10 Dec: "dense and white, like in the Blender render", then "a bit
  3D ... like clouds, with waves that move a bit"): a surface round the eye out to the horizon
  (`shaders/fog_sea.gdshader`), rings finer near the eye, lifted by **soft swells that move**
  (`fog_top.gdshaderinc`, `FOG_SWELLS`): five sizes (a simplex noise: no square lattice to show), from 1.9 km across and 7 m high to 32 m and 0.4 m, the
  middle one billowed (rounded puffs, soft creases between), each drifting its own way at 2 to 18 m/s and the three
  largest slowly changing shape, 20 to 50 m from lowest to highest over a few kilometres; **milky, with no texture**
  (11 Dec, Adrian: "whatever we do, the textures repeat... let's make the fog milky, with no texture"): only the
  broadest swells, 1.9 km, light it, gently (a touch warmer where they face the sun, a touch cooler in their
  hollows); the finer ones shape its top but are not lit, so they don't show; far off, its top melting into the sky's colour at the horizon (no edge), grey-blue too where the mountains keep
  the sun off it (`fog_shade.gdshader`, baked again whenever the sun moves: long shade on the ridges' far sides when
  it is low); each size only where the mesh, or a pixel, is fine enough for it;
  dropping with the earth's curve beyond the scene, as the land there does.
  **Its real shape lit** (11 Dec, Adrian: "all milky, no shadows, the crests of cloud over the peaks don't show"):
  its field's slope, over 700 m (`fog_base` either side), lights it by the sun, its steepest flanks held not much
  darker than the rest; and the shade baked by `fog_shade.gdshader` now has the fog's own mounds in it (lighter,
  softer), while land under its top no longer shades it (only land standing out of it can). With its field's
  gentle slopes its mounds shaded it only when the sun was very low, so they are now heaped higher over the
  ridges (`fog_field.py --heap 1.0`: raised by how much its top stands over its mean 4 km round; only raised, so
  every crest still under it; its highest 3164 m, some 650 m over Piatra Craiului): at 8:00 about 5% of it in their
  shade, at 7:00 about a third. No peaks out of it (Adrian: "we can't render them realistically").
  **Its valleys filled** (Adrian: "raise the fog a bit, I want the valleys to have more of it, even if the peaks are
  less prominent"; `fog_field.py --fill 1.0 --raise 80`: raised by how much it lies under its mean 6 km round, then
  all of it by 80 m): its valleys some 250 m higher, its middle some 190 m, its mounds about as they were.
  **Moving** (Adrian: "I'd like the fog to move"): its two broadest swells (1.9 km, 640 m) lit, gently, and faster
  (14 to 18 m/s, changing shape over 10 to 25 s: a slow time-lapse), so it is seen drifting and churning; the
  finer ones still unlit. **Flat-topped, drawn out by the wind** (Adrian, 11 Dec: "the tops flattened";
  `fog_field.py --flat 1.0`: what its mounds rise over their mean 4 km round eased off, a tanh, to at most 350 m,
  never under the cover asked; over Piatra Craiului a plateau some 4 km across, 150 m over its top, not a dome 700
  m over it; its highest 2808 m): a sea of fog under an inversion is flat-topped. Its two broadest swells stretched
  along the wind (their drift), 2.5 and 2 times: long soft bands, as the wind draws a sea of fog out.
  **Not as thick everywhere** (Adrian: "the fog not as thick everywhere"; `fog_field.py` also writes
  `fog_depth.png`, its depth over the ground at 100 m over all of its field): over the ridges, where it is thin
  (some 100 to 400 m), greyer and a little darker; in the deep valleys, where it is a kilometre or more, whiter.
  **As a volume, Cycles'** (`tools/fog_volume_bake.py`: the land's painted picture and heights under a closed body of
  fog, its top the field, an even fog inside it, 0.004 a metre, some 750 m of sight; lit by an even sky, no sun;
  seen from straight above, 2048 px over its 120 km; about 5 minutes on 4 cores; `fog_volume.png`): over the ridges,
  where it is thin, the land shows through it as a soft grey shadow (the land blurred over 150 m in the bake,
  `--blur`; in the shader a coarser level of it, only its light, a cool grey); in the valleys, white. Its light
  tinted by it (45%), faded far off (from a 300 m to a 2.5 km footprint), where seen slantwise its valleys squeeze into stripes. With it, `fog_depth.png` is not used.
  **Its hollows, Blender's** (`tools/fog_sky_bake.py`: its field as a white surface under an even sky, no sun, so
  it goes with any time of day; its heights lifted 12 times for the bake; one 2048 px picture over all of its
  120 km field, 59 m a pixel, nothing repeating; `fog_sky.png`): where it sees less of the sky, cooler and darker
  (`fog_colour`; mipmapped, so no shimmer far off). **The time of day** (11 Dec, Adrian:
  "under the fog we only have the LiDAR view, so we can play with the sun... even a light day-night cycle"):
  `Cockpit.set_hour`, the sun on its path that day (mid October, latitude 45.5°), 7:00 to 17:00, 8:00 to begin with
  (the sun 14° up, from the east-south-east); **N** an hour later, Shift+N earlier. A low sun lights the fog warmer
  and grazing (its flat top cooler, its broad swells facing the sun brighter, a sheen on it towards the sun), warms
  the sky at the horizon, the glider's light, and, a little, the land's painted colours (`day_land`; night: later).
  **The sky** (`shaders/sky.gdshader`, worked out by where the sun is: Godot's own physical sky came out grey in
  this renderer): deep blue overhead, paling smoothly to the horizon's colour (the same the fog melts into) from the true horizon,
  under level from high up (`dip`, from the eye's height over the fog: no pale band, no straight edge),
  darker overhead the higher the eye (`thin`: from 2.5 km, deep cobalt at 12 km, the band at the horizon narrower), a halo round the
  sun and its disc; when it is low, the horizon warm on its side.
  **The view as a drone's camera gives it** (`shaders/camera_feed.gdshader`, on the cockpit view: a fine vignette, a
  camera's contrast, the colours a hair less full, a lens's fringe at the edges, a faint grain). Opaque: the land's own shaders fade the
  ground into it at its shore (`fog_over`: over its top a thin haze, thinning by e every 12 m, thicker the slanter
  it is seen), so its edge is soft and **rises and falls on the slopes as the swells pass**. The game reckons the
  same swells itself (`fog_top_at`: the same numbers and hash, within a millimetre of what is drawn), so it knows
  when one closes over the eye. **Two worlds** (Adrian: "split everything into 2 worlds rendered separately, one
  over the fog and one under it"): over the fog, the surface's squares wholly under its lowest (`FOG_LOW`, 35 m under
  its top) are not drawn, nor the ground round the eye when all of it is under it (in their own meshes, split at the
  start), and the graphics card does not work out what lies under its top; deep in it nothing of the painted world
  is drawn (it is all white); between the two, and in the LiDAR, all of it (on this machine's software renderer the
  frames over the fog took a third of the time, deep in it a twelfth). The camera's near plane is kept under its top
  just over it. Going down into it the view closes in: 300 m seen at its top, half a metre 20 m down (Adrian:
  "visibility 1 m, or none"), the sky fogged too; deep in it nothing of the painted world is drawn. **The light dies
  out going down** (12 Dec, the bible: "bright white above, cold grey in the middle, very dark grey / heavy gloom at
  the ground"): its colour seen from inside (`fog_inside` in `cockpit.gd`) is white at its top, a cold grey
  (`FOG_GREY`) halfway down to the ground, a heavy gloom (`FOG_GLOOM`) at it, all of it as lit as the hour has it
  (dimmer at dusk, the moon's faint light at night). The LiDAR view has
  none of it (L: it sees through). In it: the airstrip, the thermals within 6 km as
  columns of yellow hoops (with T) (the clouds over them, tried on 8 Dec, dropped: too artificial), and over it the
  heading, the speed, the height and the climb. The big picture
  stays the map; this is the eye. **It looks round:** drag the view and the eye turns (all the way round, up to 60
  degrees, down to straight under the glider), as a picture dragged by the hand; a double click in it looks ahead
  again. **The wheel over it zooms** (the mother's 360-degree camera: up to 8 times, "zoom x2.0" under the speed;
  dragged, the eye turns the finer). While it looks away, the heading tape is the view's (the glider's own a blue mark on it), the nose's mark
  stands where the glider points, and a line at the bottom says which way it looks.
  **V: flown by the mouse**, as War Thunder's mouse aim: the view fills the picture and the game holds the mouse
  (the pointer hidden); the eye looks from the seat where the aim points (a ring in its middle; the head turned in
  the seat, so the horizon tilts as the glider banks) and the glider turns and climbs after it (its nose a small
  wing, as its wings lie in the view). The aim keeps
  near the glider's way: 35 degrees round from its heading at most and 25 up or down from its path (the nose's mark
  stays in the view); as the glider turns, the aim is pulled round with it, so the mouse flies the glider and the
  eye does not wander round on its own. (`BEHIND`, off: the glider seen from behind instead, a model of it, a 15 m
  motor glider; tried, and the seat's view kept.) The right button held looks all round while the aim stays; the wheel zooms (to 8 times); the arrows move the aim too; G turns the aim to the
  target and keeps it there (the height the player's), a move sideways lets it go; W S the throttle, Space the
  airbrakes. V again (or Esc, the console) gives the mouse back and the map.
  **L: the LiDAR view** (`scripts/lidar.gd`; the quadcopter's; in its own window on 14 Dec 2026, back in the camera's view on 15 Dec), the world
  as the probe's sensors see it, no sun, no shadows, in two styles: L once, **calm** (easy on the eyes for long: the ground a solid surface in muted slate greys, paler up
  high, shaded by its slopes as a relief map is; no forests painted on it (under them the LiDAR sees the
  ground all the same: the trees are only their own points, in 3D); into a grey haze far off under a
  grey sky; the trees soft sage, the buildings a soft white; no pulse); L again, **vivid** (on the dark: the
  ground as points coloured by their height, low blue, teal, green, yellow, the summits pale; a pulse); L a third
  time, the land's picture again. **Nearest the eye the ground at 2 m** as in the painted 3D (`lidar_fine.gdshader`:
  the rock's blocks and steps, the couloirs; at its edge the whole surface, 40 m), the trees and buildings standing
  on it. In both: the ground's points on a grid whose step doubles with the distance
  (always about 5 px apart: no shimmer; in the calm style only a faint grain), lines every 50 m of height,
  the forests' green where crowns cover the ground; the trees within 2 km as clouds of points on their crowns (cones
  for conifers, domes for broadleaves, balls for bushes; 2.65 million in the scene, painted-map's own); the
  buildings within 2.6 km **solid** (55 000; their walls and roofs as painted-map draws them, gable, hip, half-hip,
  pyramid, flat, shed; nothing seen through them, the sensor's return off their faces; **their windows** in rows a
  floor apart, 2.8 m, every 3.2 m along, **and their doors** on the long wall facing south, a church's in its west end: so a
  house's way in is seen, for a look inside one day); **the roads** on the ground (the main roads, the streets, the
  tracks, the paths and the railway, OpenStreetMap's through painted-map: in the vivid style as a LiDAR's intensity
  shows them, the asphalt dark between bright painted edges and dashes, gravel and earth paler, a path a thin pale
  line, the railway's two rails bright; in the calm style as a map draws them, paved roads pale with a darker edge,
  the main ones a little warm, tracks greyer, paths dashed, the railway dark; sharp however near, a pale line a pixel
  wide far off, no flicker); the strip as its outline; near the ground the rings a scanning
  sensor draws round itself (they bend with a slope: for landing). **The sweep** runs out from the drone at
  1.2 km/s, every 4 s in the vivid style, and once in either style when **B** asks for a scan, lighting the ground,
  the trees and the buildings as it passes; in the vivid style things dim with the distance (brighter near, a third
  as bright far off: the nearer slope stands out from the one behind); the trees' points round, brighter in their
  middle. **What the drone is about to hit**: the trees, the buildings and the ground within some 90 m of it and at
  its height or over it turn amber, red within 25 m, the trees' points larger (hovering, all round it; the faster
  it goes, only what is ahead, some 5 s of its way; none while it stands on the ground); the ground under it too,
  whatever its height, amber within 25 m of it and red within 10 m (nearer than the trees', so the ground never turns
  red before them). The trees' points: each tree a little its own (a conifer in tiers of branches, a broadleaf
  lobed, its crown's lowest its own), 20 on the crown and 4 up the trunk. A faint **ladder** in the
  middle (the horizon, every 10 degrees off it, tilted as the eye banks), and under it **AGL**, how high over the
  ground under the drone (red under 15 m). **The trees the quadcopter would hit, as white lines**, where they
  start to turn red (Adrian: "where the red obstacles appear, join the points with white vectors, from which the
  collidable surface results ... but only where they start to turn red"): each tree's own points joined, each to
  its nearest round the spiral they are laid on, a web as uneven as the points, on the side of the tree towards the
  drone only (what a sensor sees of it; the shape the quadcopter meets, `trees.gd`, is not drawn: a cone or a dome
  drawn whole made the trees look unreal); **its trunk as four lines** up from the ground to the crown, round it as
  wide as the trunk the quadcopter meets (half a metre), all four drawn so it stands as a column (Adrian: "four
  lines, so it is spatial, not just one line joining the points"), shown whole where the trunk at the drone's height
  turns red; each line coming in where its points turn from amber to red and full by the time they are red (the trees within some 75 m and up
  to 12 m under it, the 256 nearest at most, found again each 4 m it flies; `shaders/lidar_hulls.gdshader`); none
  for the glider, which flies over them. **The people** (`people.gd`, near the strip) as the sensors make them out:
  a red return flickering where one is, from 600 m (none behind the ground); seen a second within 350 m, brackets
  round it and what it is ("HUMAN 87% · 143 m"; one label over another, not on it); within 180 m **its figure as a
  red stick figure**, moving as it moves (head, spine, shoulders, hips, arms, legs, feet), broken where a tree's
  crown covers it ("under trees"); to see them: R (the strip), D (the quadcopter beside the glider), ↑, L, and
  look round: they walk the tracks round the strip, the nearest a few hundred metres off at most.
  **The radio link**: while a quadcopter is out, the ground between it
  and the mother (a crest cutting their line) or too far (25 km) brings **static** in from the picture's edges,
  more as the link goes, no words (in either view: `shaders/link_static.gdshader`). Beyond the scanned land: nothing. Its data
  stays on the graphics card as textures; the land is cut into 500 m chunks and only the near ones are drawn, each
  by a shared mesh that holds nothing but a count of vertices (the shaders read each tree and building from the
  textures). Its data is read the first time L is pressed (some 0.12 s; the trees' records are the scene's, read as
it opens).
  The window is handled as a desktop's windows are: drag it by its title, pull its edges and corners to resize it,
  double click its title (or its square button) to fill the desk and back (over the other windows), its line
  button puts it away (C, or its button on the taskbar, brings it back). Where it was left is remembered for the next start.
  On a weak graphics card (a laptop's own, Intel UHD) it keeps the game fluid by itself: when its frames come
  slower than 36 a second (it was 45: a camera's view is fluid at 36, and its sharpness counts more) it is drawn
  a step plainer (its edges smoothed less, then at 0.8, 0.65 or 0.5 of its pixels, stretched over the window: then
  it says so, "drawn at 65%", under the height), and finer again after 5 s of fast frames, unless that step was
  too slow at a window that large. The land's shader reads only the map's pieces under each pixel, and none where
  the painting is not laid; its textures are filtered anisotropically at 16x (the ground seen at a slant stays
  sharp).
- `scripts/console.gd`: **the station's console**, what the game starts with and the hub it comes back to. The
  station starts up (its lines one by one; a key or a click skips them), greets the operator by the player's own
  clock ("Good evening, Operator 3742."; its clock the player's local time) and signs the operator in by itself (no code to type; a key skips it). Then
  the console: the modules (the probe's feed, i.e. the flight, and the map are online; the view from orbit and the
  archive not yet), probe 45's state, the station's log. Enter opens the probe's feed, M the map; in the flight Esc
  comes back to the console. SHUT DOWN. While it is shown the flight waits. The start's lines and the console's
  foot name **the game's build** (the commit and when it was taken: "build d2af650, 8 Dec 22:53"), so an old copy
  shows itself.
- `scripts/rts_map.gd`: **the map as a whole, the flight's view**, the land seen obliquely by a parallel camera,
  every pixel as wide on the ground (1 m a pixel). It is made of blocks of 7 x 7 km, each rendered on its own
  (`maps/<col>_<row>/`: `0_0` round the strip, `-1_0` west of it along the main ridge, `-1_-1` south of that, the
  ridge's southern half), laid side by side on one
  picture plane, 128 px over each other, where one fades into the other. Under them **a coarser level**
  (`maps/4m_0_0`: 24 x 24 km round Piatra Craiului at 4 m a pixel, on the same plane, its colours matched to the
  blocks'), into which their outer edges fade: drawn coarser under finer, any number of levels. Round them, out to
  the scene's edges (30 x 29 km), the land from above (the cockpit view's textures, 4.2 m a pixel) laid on the
  ground's heights in the same projection, its colours matched to the map's and the map's outer edges faded into
  it: coarser, but the glider can fly anywhere. **It follows the glider** (F; dragging it, or the pointer at the
  window's edge, frees it); the wheel zooms about the pointer, from the whole land to 2 screen pixels for one of the
  map's; M shows the whole detailed map and again goes back to the glider (Home: the whole map); a small map in the
  lower left corner shows the view's frame, and a click there takes the view to that place. On it: **the glider**,
  a model drawn larger than life (its wing at least 52 px), banked and pitched as it flies; faint where the land is
  nearer the eye than it (followed along the eye's ray; the panel says "behind the mountain"); its shadow where the
  sun's ray from it meets the ground; a dashed line down to its place on the ground, its height above it, the way it
  has flown behind it; the strip; the thermals (T) as yellow columns from their foot to their top, their rise at
  both, and a white ring where the glider's height cuts one nearby; the wind in the upper right corner. **A click
  on the land picks a target** (a right click: none): the ground under the pointer, found by following the eye's
  ray down from over every summit to where it first meets the ground (the map's pixels and the scene's metres are
  one frame, `map.json`). The target is a pin on the map, a pillar on its place in the cockpit view with a diamond and how far it is (an arrow at
  the view's edge when it is out of it, a mark on the heading's tape), and on the panel how far, which way and the
  glide it needs (green to 1:25, amber to 1:38, the glider's best, red beyond). **G** keeps the cockpit view's eye
  on it as the glider flies and turns; dragging the view frees it.
- **The Mother's two sights: her camera and her SAR** (13 Dec 2026, Adrian: "the Mother has no other vision than
  the camera in real light, where the clouds and the sun are seen, and the SAR; so under her, with the 360 camera,
  you see strictly what you have scanned"; then "the camera with the clouds and the sun is not seen any more": both,
  then, "the normal camera with the clouds, and when I press L the SAR camera... as till now with the other kinds of
  camera"; `shaders/radar_view.gdshaderinc`): her camera in real light at first; **L** turns it to her SAR (the title
  says "SAR") and back (I on 14 Dec, L again since 15 Dec; the SAR has its own window on the map too, `sar_feed.gd`
  above, the strip map). In the SAR, while she is flown (not a quadcopter) and radar tiles are laid,
  the 3D ground is **her radar picture draped on the relief**
  (a mosaic of the small 8 m copies), **black where she has not scanned**; no sky, no sun, no haze (15 Dec 2026, Adrian:
  "is it realistic that the sun and the sky are seen like that?"; the radar sees only its echoes): the background is
  the unscanned ground's own black (`cockpit.gd` `_radar_env`), so the land not scanned is not seen at all, and the
  horizon's ladder shows where level is; the sea of fog is not drawn (the radar sees through it). **Radar shadow** (Adrian: "do the radar shadow on
  the slopes too"): no echo comes back from the ground the ridges hide from her (she looks from the west, 40° up), so
  it is dark; nor from the steep slopes the map's slanting view (from the south, 35° down) does not see, where the
  picture would be the ridge's in front, stretched. Worked out once from the relief (20 m), in the background, when
  the radar is laid. The quadcopter's camera and the LiDAR are as before.
- **The Mother's radar on the map** (13 Dec 2026, Adrian: "put the radar tiles in the game"; `radar_layer.gd`,
  `shaders/radar_tile.gdshader`): the radar tiles the map tool renders (painted-map's Game map, below), read from its folder
  beside the game's clone (`harta\tiles\radar\v<newest>\4km_1m\`; `-- --harta <folder>`: another), laid over
  the map where the ground truly is (the grid's local metres and the scene's go one to the other by a scale and a
  shift: both linear in latitude and longitude; checked to 0.1 m), and **shown only where the Mother has scanned**:
  **a swath centred under her since 18 Dec 2026** (Adrian: "make the strip in the middle... I want it to be fun, not
  to add more mechanics"; `radar_layer.gd` `CENTRED`, `LOOK_WIDE` 30 degrees either side since a later "narrower" of the same day, more passes
  needed (50 before): at 3000 m over the ground 3.5 km wide, at 4000 m 4.6 km; fly over a place and it is scanned; no O, no nadir gap; the map's label
  "SAR · 3.5 km wide", the SAR window's "BOTH SIDES", her track in its middle). Before it (`CENTRED` false), as
  follows: a **side-looking swath** (Adrian, 14 Dec 2026: "draw the radar's swath on the map"), as a synthetic-aperture radar
  scans: beside her way, from 20 to 60 degrees off straight down (`LOOK_NEAR`, `LOOK_FAR`; 9 km at most,
  `FAR_MOST`), so at 4000 m over the ground from 1.5 to 6.9 km to her side, and neither the ground under her (the
  nadir gap) nor her other side; to her right at first, **O** turns it to her left and back. Painted on a mask of
  the land (20 m cells, its edges soft) a stretch every 100 m she flies (some 3 ms), only while she flies, whether
  she or a quadcopter is flown; **the land she has not scanned is black** (Adrian, 13 Dec 2026: no data
  yet; the small map too, the caption "THE MOTHER'S RADAR"). What she scanned stays, between games too (`user://radar_<scene>.png`;
  a trial starts with nothing). **On the map, the swath** (`rts_map.gd` `_draw_swath()`): the ground it lights now,
  1.2 km of it along her way, outlined in light blue and faintly filled; its two edges ahead, 5 km, dashed (where it
  goes while she flies on straight); a dashed line across the nadir gap; "SAR · RIGHT · 1.5–6.9 km". Circling (over
  a quadcopter) to her right with it to her right, it lights a ring round the circle's middle, not the middle. The caption
  says which radar is laid; **H** hides it (the map from before alone, to compare) and shows it again. The small copies (8 m a
  pixel) are laid at first; near (a small copy's pixel 1.5 screen px or more), the full tiles in view (1 m) are read
  in the background and laid instead, at most 12 at once, given back when out of view. Without tiles the caption
  says so and the game is as before.
- **The Corporation's AI and its products** (13 Dec 2026, Adrian: "make the roads and railways as an AI layer";
  `ai_layer.gd`, `shaders/ai_lines.gdshader`): a menu on the map (CORPORATE AI, in the layers' panel on the map's
  left since 15 Dec 2026; its products drawn over the SAR or the final render). **Compute** orders a product from the radar's picture; it takes time (6 s, and up to 40 s more the more of
  the land is scanned), then it is drawn as a layer of its own, on the screen's pixels (crisp at every zoom), only
  over the ground scanned when it was computed (a copy of the radar's mask then, kept between games:
  `user://ai_roads_<scene>.png`); **Compute again** covers what was scanned since; "shown" turns it off and on. The
  first product: **the main roads** (motorway to secondary, amber, wider the bigger) **and the railways** (white,
  dark dashes near), from the map tool's data (`harta\products\roads_rails.json`, "Prepare the data" in
  the studio's Game map). The AI is not perfect: it misses a share of each class (secondary roads 10%, primary 4%, trunk 2%,
  railways 3%; the same lines every time) and says how sure it is (ROADS 93% CONFIDENCE). Without the data the menu
  says so. The second: **the contours** (Adrian: "make the contours as an AI product"), every 50 m, the major ones
  every 250 m brighter, from Copernicus GLO-30 (the heights a radar measures by interferometry; the menu says
  "HEIGHTS ±4 m (InSAR)"): drawn on the map's own frame as 1 px lines, one list a level (the map tool's segments
  read straight into it, placed by their height), the minor ones only near enough to read them (0.12 screen px a
  map's pixel or more). **Drawn once, moved after** (Adrian, 18 Dec 2026: "the strategic map moves choppily,
  probably because of the layers"; `ai_layer.gd` `_process`): the lines (the lakes, the contours, the rivers, the
  roads: some 633 000 contour segments alone) are drawn into a picture of the view and 256 px round it (a
  `SubViewport` at the screen's own pixels), and the picture is laid on the map; moving the view (a drag, the
  following, the edges) only moves it; it is drawn again only past that margin (in the same frame: no jump), at a
  zoom once the wheel rests 0.15 s (scaled till then), or when a layer is shown, hidden or computed again. The
  contours in runs of 4096 points, each its own node, so the ones off the picture are left out whole. In the
  trial (`tools/trials/map_speed.gd`, `--bare`, `--only <layer>`) the drawing's own time on the processor with all
  the layers went from 76 ms a frame to 7.5 (the map with no layers: 7). The same day ("still choppy; with ROADS
  ticked the roads do not appear and it goes more choppily"): the roads were drawn on the wrong node (none shown, a
  thousand errors printed each time the picture was drawn: the stutter); and the map from before (its pieces, the
  land beyond) is no longer drawn under the radar, which covers it whole. **F9** on the map: its pace at its foot
  (frames a second, the frame's ms, the processor's drawing, the graphics card's), to see where the time goes on a
  given machine. The third: **the water** (Adrian: "make the water as an AI product"): the lakes and reservoirs filled blue
  on the map's frame, the rivers and canals (2.2 px) and the streams (1.1 px) as lines on the screen's pixels, from
  Overture Maps' water (OpenStreetMap's); "LAKES 99% · RIVERS 98% · STREAMS 80% CONFIDENCE": smooth water is black
  to a radar, the streams are worked out from the relief, so the AI misses some 18% of them (3% of the rivers).
  The fourth: **the forest** (Adrian: "make the forest as an AI product"): the tree cover tinted green over the
  radar picture, from the map tool's forest tiles (`harta\tiles\forest\v1\4km_8m`, the same grid as the radar's),
  "FOREST 90% CONFIDENCE · 10 m": drawn on the map's frame (`shaders/ai_forest.gdshader`), only over what the
  product's cover holds. The fifth: **the settlements** (Adrian: "make the villages as an AI product"): the built-up
  areas as a white grain fixed to the ground, no outline, fading out at the area's edge (soft value noise on a
  10 m lattice, dark gaps and bright patches, some blocks brighter; what a 10 m radar makes of houses: nothing individual; far off, its mean,
  so no shimmer)
  (`shaders/ai_settlements.gdshader`, from the map tool's settlement tiles, laid as the forest's), and the towns', villages' and hamlets' places as dots on the screen's pixels, **unnamed** (Adrian, 20 Dec 2026:
  "no names of anything... let where the action happens be a mystery"; `ai_layer.gd`'s NAMED; the hamlets only
  nearer; none over another; those behind a ridge left out): "BUILT-UP AREAS 95% CONFIDENCE · 26 settlements,
  unnamed". No single buildings: a house is a radar pixel; they are for the small drones, once in the area (Adrian,
  13 Dec 2026; the map tool keeps preparing their outlines, `buildings.bin`, for then).
- `shaders/map_piece.gdshader`: the map's pieces fade into what is under them (the coarser level, or the land
  round them) at the blocks' outer edges, and into the block beside them where they overlap.
- `shaders/lidar_ground.gdshader`, `lidar_trees.gdshader`, `lidar_houses.gdshader` (and `lidar_common.gdshaderinc`):
  the LiDAR view's ground, trees and buildings; `lidar_hulls.gdshader`: the trees the quadcopter would hit, as lines.
- `shaders/fog_sea.gdshader`: the sea of fog's top in the painted view (lifted by its swells, lit by the sun);
  `fog_top.gdshaderinc`: its swells, its colour, and its shore on the land (shared with the land's shaders);
  `fog_shade.gdshader`: where the mountains keep the sun off it (baked once).
- `data/<name>/`: `scene.json`, `ground.u16`, `ridge.u16`, `land_<row>_<col>.jpg` (written by `tools/export_flight.py`,
  with `scene.jpg` and `depth.u16`, the first picture and its distances, which the game no longer reads),
  `maps/<col>_<row>/` with `map_<row>_<col>.jpg`, `map_small.jpg`, `map.json` (a block of the map, by
  `tools/map_render.py`),
  `lidar.json`, `lidar_trees.bin.gz`, `lidar_houses.bin.gz`, `lidar_canopy.bin.gz`, `lidar_road_cells.bin.gz`,
  `lidar_road_parts.bin.gz` (by `tools/export_lidar.py`),
  `far.json`, `far_near.u16`, `far_far.u16`, `far_near.jpg`, `far_far.jpg` (the land beyond, by `tools/export_far.py`);
  `fog.json` (the sea of fog's top, varying: `tools/fog_field.py`, from the scene's ground and the land beyond's);
  all read as plain files, `.gdignore` keeps Godot from importing them.
- A screen with scaled text (a laptop at 125 or 150%): everything is drawn that much larger (`-- --ui 1.5`: by hand).
- Not moved yet: the two colour maps (the wind on the slopes, the heights) and the ground's height under the
  pointer.

  **The LiDAR's look (P**, Adrian, 20 Dec 2026, after Crimson Desert's moving lines; kept, off for now**)**: the people and
  the animals the sensors know are drawn not as stick figures but as living webs over their bones (points sliding
  along each bone and breathing out from it, each joined to its neighbours by lines fainter the longer they are,
  some flickering; red for a person, orange for an animal), and the whole LiDAR frame has its red and blue drawn
  apart a little everywhere, trembling slightly, now and then a thin band thrown sideways (camera_feed.gdshader's
  `glitch`: no extra pass, the same three reads). **P**: the webs and the split frame, to compare; off for now (Adrian: "we keep the effect but don't use it yet").
  **The wind in the trees** (BOT-1's view only, from 21 Dec; Adrian, 20 Dec 2026: "the points and lines that make the vegetation move a little, a
  gentle movement"): every tree's points, lines and crowns sway from its foot, more the higher up, as gusts pass over
  the land in long waves, each tree a little its own; the crowns' points flutter a few centimetres besides
  (lidar_common's `wind`, in the shaders: nothing more for the processor). Only seen: the trees the drone may hit
  stand still where they are.
  **BOT-1's trees' lines pale mint green** (Adrian, 20 Dec 2026: "I don't like that the lines are white and the fill
  green... another shade than the fill"), over the crowns' muted green-grey; what is about to be hit turns amber,
  then red, on the lines and the crowns. (Tried on the quadcopter too, 20 Dec, then taken out, 21 Dec: "we take the
  wind out on the quad, and the filled trees too... as it was before the wind: much smoother, and for what we need it
  is fine as it is". The quadcopter: the points, and white lines on the trees it is about to hit, as they always
  were; the trees still.)
  **BOT-1's LiDAR as the shapes' echo** (a probe, on by default, O: on and off; Adrian, 21 Dec 2026, a picture of
  a game's "eye" view, dark stones and figures, their edges glowing ice blue: "would the LiDAR cost much if we made
  it look like this?", then "do the probe on BOT-1"): `shaders/lidar_edges.gdshader`, one pass over the whole view
  after it is drawn (a quad on the camera, the LiDAR's layer). From the depth alone (Compatibility gives no normals)
  each pixel's place is made again: where the depth breaks (an outline) it glows ice blue, where its slope breaks
  (a fold, a few pixels wide) softer, the faces turned away a little (a rim); a frost of fine sparks fixed to the
  world, thick on the edges; the rest near black; what the LiDAR drew brightly (its lines, its points) shows through,
  tinted; past some 90 m it fades, by 260 m gone. Nine reads of the depth and one of the view a pixel: about a
  millisecond or two on integrated graphics at 1080 lines (estimated, not measured on the laptop).

**Trials** (`tools/trials/`; the game takes a script with `-- --trial <its full path>`):

```
godot --headless --path godot -- --trial "$PWD/tools/trials/flight.gd"
godot --path godot --rendering-driver opengl3 -- --trial "$PWD/tools/trials/look.gd" --out <folder>
```

`flight.gd` flies the model without a window and checks its numbers (take-off, climb, glides, the turn, the
airbrakes, the tank, a thermal, the wind on the wall, a landing, meeting the ground unbroken; started at 5000 m, flown
free (no height held: gliding down circling, climbing by the mouse with its speed traded, climbing with the engine),
PgUp and PgDn as a debug hand (taken there in seconds, level, then flown free again, never under 200 m over the
ground); two kinds only: the start (5000 m up, south of the ridge's top, on the map's line of sight, flying north,
flown free), no point of her own and no P, the map the map from before following her, her window the live view, two
minutes flown on by herself (gliding down), a quadcopter out and gone; the mother never into the fog (four minutes dived with the engine full: never nearer its
top than 150 m, said so, climbing off it, PgDn not under it either, R in the game back to the start in the air), R;
the ground
at 2 m: all round the ridge's top, its summit, how far off the 20 m ground it is, the
game's own on the strip, the glider standing on it, the cockpit drawing it round the eye in the painted 3D (2 m
nearest, 4 m beyond) and the LiDAR, its tiles read ahead, coming along 800 m on); it ends with exit code 1 when one is
off. `quad.gd` checks the quadcopter: the glider flown at first, two aboard; D in the
air (one dropped under the glider, falling at 32 m/s at most, its rotors started by themselves, hovering 30 m over
the ground, not broken; flown; the glider circling round it at its height, and seen in its view); Space while it
falls (stopped where it was, then back aboard); up and
down by the keys (its height held when neither asks), half ahead (some 16 km/h), full ahead (65 km/h), Space to a
stop, a turn where it stands; by the mouse; D far from the glider (not taken back) and near it (aboard, charging);
set down beside the strip and up again; flown into the ridge with the mouse flight on (unbroken, stopped, up
again), its battery run out (lost; the mouse flight as it was), none left; R; its battery (25 minutes hovering);
among the trees (the trees near a place found by their grid as all 2.6 million records say; flown into a conifer and
a broadleaf at 29 km/h, each by a way clear of the others: bounced off at 0.3 of its speed, never into it, still
flying, told so; sunk onto their tops: never into them, on the broadleaf's; its sensors: each tree 6 m ahead as far
as it is, a crown 1.5 m over it, the ground rising uphill 2 m over a slope and not downhill, the cockpit's bars read
for it and none for the glider). `mouse.gd` checks the flight by the mouse: V, the eye in the seat, the mouse's moves (the aim kept within 35
degrees of the heading and 25 of the path, pulled round as the glider turns), its right button and wheel through the game's own input, then the glider flown at an aim (the take-off and climb-out, a turn, a pull straight up with the engine
off and a dive, never a stall nor past the never-exceed, a turn about, a landing aimed at the strip, G to the
target), V again and Esc; and that the air is left out. `look.gd` saves pictures of nine moments on the map, and of the cockpit view alone at each. `window.gd` handles
the cockpit view's window with a mouse that is not there (where the standard layout puts it, moved, resized,
filled, put away; dragged by its view it
stays and the eye turns; the wheel over it zooms its camera, to 8 times) and checks where it ends up. `seen.gd` checks the camera's view on the map (its edge
on the ground, its middle the way it looks and as far as its height and tilt say, straight down, to the horizon,
turned right, put away, the quadcopter's). `recovery.gd` flies a recovery (the Mother coming down, how fast, taken
aboard, her floor, called off, the ground's 300 m). `timeline.gd` reads the timeline's lanes (on the strip,
near sunset, a quadcopter out and its BINGO, 4 km under the Mother past it, the Mother under power, an AI product
computing, a click on a lane). `alerts.gd` raises, clears and acknowledges the
alerts (a battery low then critical, its numbers kept, charged again, the link lost 30 km off, ACK ALL, a quadcopter
lost, the Mother's fuel, the newest first, R). `fleet.gd` clicks the fleet's cards (its place on
the desk, the seven cards, LAUNCH and RECOVER, the map on a drone, a battery low amber then red, a quadcopter lost
and the spare next). `console.gd` goes through the station's start, the login, the
console and back and forth to the flight. `radar.gd` (with `--harta <the map tool's data folder>`) checks the radar on the map: its tiles laid, all of one
size and touching, nothing scanned on the strip, a stretch painted in under 25 ms, a long way flown leaving the ground
under it dark (the nadir gap), 3 km to her right scanned, 3 km to her left and 8 km to her right not, black where not scanned, the AI's menu (the roads and railways read, ordered, computing, computed,
its confidence, its cover), H, and the full tiles read when near. `map.gd` handles the flight's view, the map, the same way (following the
glider on the strip and in the air, the wheel, M, dragging, its edges, the window's edges, the map's window in the desk's middle, the small map, the glider
behind a crest, beyond the detailed map, the whole land). `feeds.gd` (with `--harta`) checks the SAR's own window:
the SAR's over the map's lower left and in front of it, the Mother flown east
10 km, the SAR's source (her side, her swath), her track near its left edge, its picture the radar's 3.5 km to her
right behind her and dark under her track and ahead, its scale, O (her left, her track on its right), the
quadcopter on the strip where it is, the SAR's window put away. `screens.gd` (with `--harta`) checks one view at a
time: the Mother's camera filling the screen, the desk hidden; L her SAR (no sky, no haze) and back; M the map filling the screen, the
camera not drawn, the map alone with the SAR's strip (no bars, no fleet, alerts, timeline, flight),
the layers' panel (SAR, FINAL RENDER, the strip off and on, the AI's products), its eye still on the map; M back; the drones' buttons (the Mother's flown, QUAD-1 to launch; its button launches it), L its LiDAR in its
camera's view (the LiDAR's layer alone), Shift+L vivid, L back; the Mother's button from the map's screen (her camera,
no LiDAR, the quadcopter on the map, hovering where it was left); QUAD-1's button, flown again. `lidar.gd` turns the LiDAR on and off and
looks round in it (dragged, all the way round, down to its limit, a double click ahead), on the strip, in the air,
over a forest and over Zarnesti, finds the roads where they are (a main road, the railway, a gravel street, a track,
a path, none in a field), the shaders told where the drone is (its obstacles), the sweep by itself in vivid and on
B in calm, the radio link cut by the ridge (static) and clear over it, the quadcopter beside a forest (the trees it
would hit drawn as lines, the tree before it among them; none set down, none for the glider), and finds the map's painting laid back on the ground after (and the one from the
north, when `maps_north` is there); and the 20 m ground
round the eye (its square round the eye, the whole surface leaving it out, the eye's height over it); the LiDAR's
picture the camera's (its layer alone, under its own sky, no fog), its own ground on its own layer, then the land's
picture back. `target.gd` flies on the map (the probe where `map.json`'s formula puts it,
its way flown, F letting it go and following it), picks a target by a click (back on the map it is the pixel clicked, and nothing
nearer the eye hides it), locks the cockpit view on it with G (within a degree, still as the glider turns), frees
it, clears it. `autopilot.gd` flies by a click: the quadcopter dropped, a place picked 800 m up the slope (500 m higher):
it goes there by itself, never under 38 m over the ground nor 12 m over the trees round it, meets no tree, hovers
over the place 38-80 m up; the mouse moved 20 px leaves it by itself, 70 px takes it by hand, as W does; by hand it
goes lower; sent again, then the Mother flown: it goes on by itself while she, sent 3 km off, circles there at her
height; a right click: by hand. `modes.gd` flies the quadcopter's two modes: SURVEY by hand 65 km/h, the LiDAR on;
Z: SPRINT, the LiDAR's view left on, B's scan refused, 144 km/h, the battery as at SURVEY's full ahead; Z: SURVEY again; sent 2 km
by a click, it sprints (as planned, 0.7 of SURVEY's time) and is put to SURVEY there. `people.gd` checks the people near the strip: none before the LiDAR is first on, then six on its
tracks and paths, two together; five minutes of their walk (on the roads they walk all along, a foot set down
never moving and its toe kept as it rolls onto it, the legs always reaching the feet, the knees bent forward, the
hips rising and falling 1.5 to 6 cm, a step 0.35 to 0.46 of the height, stops and turns, the two still together,
under half a millisecond a frame); the drone set down 30 m off (not heard), flying there (heard: stopped, turned to
it, watching, waving or pointing, the head back), gone (walking on); the sensors (a return from 450 m not yet known,
known after a second from 250 m, none behind a hill, covered under a crown), and the two drawn red on the view 9 m
off. `fog.gd` checks the sea of fog in the painted view: its swells (20 to 70 m from lowest to highest, a place's
top rising or falling in 10 s, the game's own reckoning of them within 5 cm of the graphics card's), high over it
(its top drawn, white below, the sky blue above, the peaks out of it, the land under it not drawn), just over its
top (seeing far), at its top (closing in, the sky fogged, all the land drawn), a swell passing over the eye held
3 m over it, halfway down to the ground by the strip (a cold grey, 0.3 to 0.6 bright, bluish), deep in it by the strip
65 m over the ground (half a metre seen, a heavy gloom under 0.1 bright, no land, nothing drawn), the LiDAR on there
(its dark view, all the land) and off again (the gloom). `--out <folder>` for pictures (`map.gd`, `console.gd`, `lidar.gd`, `target.gd`, `quad.gd`, `people.gd`,
`fog.gd`, `autopilot.gd`). `fauna.gd` checks the deer: eight herds at the forest's edges once the LiDAR is on, on the ground, grazing and kept
together; BOT-1 set down 70 m off (they look up, the sensors know them), then 30 m (they run, fast, together, 100 to 220 m
off in 10 s); its shots heard at 200 m (they look up) and at 110 m (they run); two packs of wolves in the forest, on the move in a
file; a herd 150 m off: they hunt it, the deer bolt, the wolves gallop, then give up (nothing caught); BOT-1 100 m off (they
watch), 40 m (they slink off); a shot at 200 m (they run); three bears in the forest, one a sow with cubs; she forages slowly, the
cubs at her side; a lone bear, BOT-1 90 m off: up on its hind legs, then down, watching; 30 m: off; the sow, BOT-1 32 m off:
a bluff charge (stopped 6 to 20 m short), a stare, then off with the cubs; three flocks feeding on the ground, two raptors;
BOT-1 40 m off a flock: up, over the land 6 s on, together, down again 200 to 600 m off; a shot at 280 m flushes another; a raptor
soaring 60 to 150 m up, round its circle; the Mother 300 m over a herd (it grazes on). A trial starts in
the flight, not on the console. The last eight need a screen (on a machine without one: under `xvfb-run`, as the
second line with `xvfb-run -a` before it).

## The flight test (what is being built now)

A small 2.5D glider simulator over Piatra Craiului: a pre-rendered scene in which the heights read correctly, a
glider with an engine whose fuel runs down, thermals to stay up on, take-off and landing. Built in the browser first
(`flight/index.html`, steps 1 to 3 below), then moved to Godot.

- **Step 1 (done):** the scene and the glider in it. The glider flies in real metres and is drawn by the camera that
  rendered the scene: it goes faint behind a crest, its shadow lies on the slope where the sun's ray from it lands, a
  plumb line shows the ground under it and its height above it. Wheel: zoom; drag: pan; F: follow the glider; H: the
  heights' map (colours, a line every 100 m); the ground's height under the pointer. The scene was the relief alone at
  first (seconds to make); since 7 Dec it is the final render ("The scene", below).
- **Step 2 (done):** the flight model, the engine and its fuel, take-off and landing. It starts on a grass strip on
  Zărnești's plain. W, S: the throttle (X: the engine off); it lifts off by itself at 77 km/h. Up, down: the nose
  (up: slower, down: faster; the glider trades height for speed and back); left, right: the bank (it stays banked
  and circles, a turn costs height; the other arrow levels it); Space: the airbrakes (on the ground: the wheel
  brake). The glider: best glide 1:38 at 105 km/h, least
  sink 0.67 m/s at 80 km/h; the engine climbs about 2.7 m/s and its 20 litres last 14 minutes at full throttle (one
  climb to the ridge, not two). A landing holds when it is gentle, level, slow and on ground flat enough, on the
  strip or on any field (and it can take off again from there); otherwise it is a crash. R: back to the strip; A: a
  start in the air; 1x, 2x, 4x, 8x: the clock.
- **9 Dec 2026:** the drones unbroken for now; the quadcopter by the mouse at first, its speed eased in; the LiDAR's
  houses solid, their windows and doors; the game starts at 6000 m, its height set by PgUp and PgDn (above); the
  land beyond the scene out to the horizon; the roads in the LiDAR view; the mother on her point, the map her
  camera's picture (P; dropped 10 Dec); her window on her point the Blender render itself (dropped 10 Dec); the ground at 2 m nearest the eye, the
  relief Blender draws, in the painted 3D and the LiDAR and under the wheels; the LiDAR's sweep, depth, round points,
  obstacles, ladder and the radio's static; the trees solid to the quadcopter, which bounces off them gently, and
  drawn as white lines in the LiDAR where they turn red (their own points joined, not their simple shapes); its
  obstacle bars (a drone's own, with the distance: taken out on 20 Dec, the LiDAR's red trees and ground enough).
- **10 Dec 2026:** **people** on the tracks and paths near the strip (a probe), walking as bodies walk, stopping to
  watch the drone (some wave, some point), drawn by the LiDAR's sensors as red stick figures (`people.gd`, above);
  the trees' trunks as four lines in the LiDAR; **a sea of fog** over the area up to 2000 m (then 2050 m), only the peaks out of
  it: over it the painted view, in it all white, only the LiDAR seeing (above). The Blender map, in the story, is
  the area as it was before the event (DESIGN.md). Two kinds only: the main drone flies, the quadcopters hold
  their place; the mother's point (P) and her window as the render dropped; the game starts south of the ridge.
  Then the fog **a little 3D**: its top soft swells that drift and change, lit by the sun, its shore lapping the
  slopes; and **two worlds**: over it the land under it not drawn, in it nothing (above). The drone **flown free**,
  as an airplane: no height held at the start nor by H; PgUp, PgDn only a debug hand (500 m, then free). Its
  engine **stronger**, a powered drone's (Adrian: "make the engine stronger"; `ENG_CLIMB` 15 m/s, was 5): it climbs
  about 14 m/s at full throttle (850 m a minute; by the mouse, up to some 30 degrees and holding its speed), and
  leaves the strip after 6 s and 60 m (`ENG_ACC` 4.5). Gliding with the engine off is as before. Aimed down by the
  mouse, near its never-exceed the engine eases off and the airbrakes come out by themselves, so it goes down
  however strong the engine (Adrian: "it won't let me descend except with PgDn"): 30 degrees down, some 16 m/s.
- **Step 5 (8 Dec 2026):** **the glider and its quadcopter** (`quad.gd`, above). Adrian wanted the probe as in the
  documentary (a balloon and propellers); a mother airship with fast drones was tried, then left (Adrian: "it was
  better with a kind of airplane, and if I want to investigate something I send a quadcopter"). The glider flies
  far and fast; the quadcopter, let out from it, looks close and slow, and comes back to it (the journal: "The
  probe: a balloon, propellers, a glider's wings").
- **Step 4 (8 Dec 2026):** flown by the mouse (V, above), and a freer machine: the engine climbs about 4.3 m/s and
  its 20 litres last an hour at full throttle (they were 2.7 m/s and 14 minutes), the roll to take-off is shorter
  (about 100 m, 9.5 s). The air of step 3 is left out for now (Adrian: a freer flight first, the thermals perhaps
  later): no thermals, no wind; the code and the scene's air stay. Then, as War Thunder flies (Adrian: "I can still
  move the camera 360 degrees"): the aim kept near the glider's way. The glider seen from behind was tried and
  left (Adrian: the seat's view); its model stays behind a switch.
- **Step 3 (done):** the air moves, and its map. The exporter works the scene's air out of what makes it move: the
  sun in the picture on each slope, what covers the ground (rock, scree, houses and fields warm the air; woods
  little; water not at all) and the wind. **Thermals** stand over the warmest ground (38 in this scene, 1.3 to
  4.2 m/s in the core, up to 3000 m); **the wind** (from 300 degrees, 25 km/h) rises on the slopes it meets (up to
  3 m/s 150 m over the north-western wall) and falls behind them; the air between the thermals comes down a little.
  **The air map** (T) draws them into the picture (in Godot: on the map): a yellow column up each thermal with the rise in its core on
  top, a white ring where a thermal is at the glider's own height (inside it, it rises), orange where the wind
  rises on a slope, blue where it falls. The panel says what the air does where the glider is. From the strip: two
  minutes of engine to the thermal beside it (3.6 m/s), the engine off, and the circle climbs 2.2 m/s on no fuel.

### The scene (7 Dec 2026: painted-map's final render)

The picture the glider flies in is the studio's diorama of the place at its most realistic: **Realistic, Fields:
parcels from the satellite, Quality: Best** (Blender Cycles, 16 samples, 3840 x 2160), from painted-map's latest
(`orbit`), the world as it is today. The sun stands where it really does on 15 July at 09:30 (from 96 degrees, 37
high: the hour the engine picks for the clearest relief). 3 million trees, 33 885 houses; made in 32 minutes on four
processor cores (the scene 14.5, the render 17, the finish 0.6). The exporter takes from it the picture, each
pixel's distance (the render's mist pass), the ground (the render's own mesh, every 20 m) and the sun; the air is
worked out again from them. The game flew in this picture at first; since 7 Dec it is flown on the map as a whole
(below), and the picture is kept only for the browser version.

How it is made (in painted-map; the studio's settings are these environment variables, `studio/picker.py`):

```
export DIORAMA_ROCK=1 DIORAMA_CREST=soft DIORAMA_BIG=auto DIORAMA_CLOUDS=sky DIORAMA_ROADS=1 DIORAMA_WATER=1 \
       DIORAMA_MEADOW=natural DIORAMA_FIELDS=parcels DIORAMA_REALISM=1 DIORAMA_NO_OPEN=1
python engine/panorama.py render <project> --style painted --width 3840 --depth-only --season summer
python map3d/diorama/diorama.py <project> 3840 16
```

Then the scene for the game (a project with the classic camera and the real heights):

```
python tools/export_flight.py ../painted-map <project> <name> 3840 --strip 7000,2300,60,800 --wind 300,7
```

`--relief`: the relief alone, drawn by the engine in seconds; without it, the project's diorama (its picture, its
mist pass's distances, its mesh, its sun). `--strip x,y,heading,length`: the grass strip (metres from the area's
centre, degrees, metres). `--wind from,speed`: the wind (degrees it blows from, m/s). `--land <project>`: the land
seen from above (below); without it the land is painted from the relief and the project's `vegetation.npz`, 10 m
per pixel. It writes the scene twice:
`godot/data/<name>/` for the game and `flight/data/<name>/` (`scene.jpg`, `scene.js`) for the browser version.

### The land from above (7 Dec 2026: the same render, looking straight down)

What the cockpit view lays on the ground. painted-map's diorama renders a prepared scene straight down when
`DIORAMA_ORTHO` is set; nothing in the engine was changed. Three things make it work for a whole scene:

- **A second project** (`tools/land_project.py`): the diorama leaves out what its camera does not see (the trees
  and houses behind a crest), and from the seat everything is seen. So the land is rendered from the same area's
  data under a camera 60 km south and 154 km up, looking 64 to 74 degrees down, the whole ground in its picture.
- **In squares** (`tools/land_render.py`): the whole scene from above (2.9 million trees, 58 319 houses) does not
  fit in 13 GB of memory. Each square is rendered by a Blender of its own, from a copy of the scene with only the
  trees in and near it. Here: 3 x 3 squares of 2688 px, 16 samples, about 10 minutes each (96 minutes in all on
  four cores), 9.5 GB at the most.
- **Joined and finished** (`tools/export_flight.py --land`): the squares fade into each other where they overlap,
  take the scene's own finish (the air and the grade the diorama adds to a render, measured on the scene's raw
  render against its finished picture: within 4 of 255), and are cut to the game's ground, in pieces of 4096 px
  at most (7159 x 6960 px here, four pieces, 16 MB).

```
python tools/land_project.py ../painted-map <project>            # makes <project>_top
# in painted-map, the studio's settings as above and the scene's own hour:
export DIORAMA_SUN=09:30
python engine/panorama.py render <project>_top --style painted --width 3840 --depth-only --season summer
python map3d/diorama/prep.py <project>_top 7680
python ../project-odyssey/tools/land_render.py . <project>_top 4.2 2688 16
# and the scene with it:
python tools/export_flight.py ../painted-map <project> <name> 3840 --strip 7000,2300,60,800 --land <project>_top
```

### The map as a whole (7 Dec 2026: an RTS view, the flight's view)

The land seen obliquely by a parallel camera, 35 degrees down from the south: every pixel the same ground
everywhere, the same detail all over, scrolled and zoomed as a real-time strategy game's map. painted-map's map
camera (`DIORAMA_TILE`, on its branch `claude/magical-davinci-5b946l`, not `orbit`) renders it with the studio's
look (Realistic, the fields as parcels from the satellite, no clouds: seen from above they lie on the land; the sun
of 09:30). `tools/map_render.py` does the whole of it:

- **One preparation** for the whole map (one Sentinel-2 gain, every tree kept as large as it is on the map), the
  telephoto camera the engine culls by standing 40 km off (nearly parallel, the whole window in its view).
- **In squares:** each a Blender of its own from a copy of the scene with only the trees in and near it; the
  finish without anything that depends on the whole picture, so the squares join (their overlaps differ by less
  than 0.2 of 255 on average). A square already rendered is kept if the run stops.
- **Exported** for the game: pieces of 4096 px at most, a small picture for the minimap, `map.json` (the window on
  the land, so a point's place on the map is known: `px = (x - u0) / mpp`, `(v0 + size sin(pitch) - (y sin(pitch) +
  z cos(pitch))) / mpp`).

Here, three blocks of 7 x 7 km, 7000 x 4015 px each at 1 m a pixel:
- `0_0`: between Zarnesti and the ridge's north-eastern end, the airstrip in it; 790 488 trees, 6 735 houses; 57
  minutes on four cores (the preparation 5.5, four squares of 3584 px at 12 to 13); 7 MB in two pieces.
- `-1_0`, west of it, 128 px over it: the main ridge from its north-eastern end to past La Om (2238 m), the
  strongest thermal on its crest; 1.16 million trees; 45 minutes (the preparation 5, four squares at 9 to 11); 8 MB.
  Rendered as a preparation of its own with the first block's satellite gain (`--gain 8.23`; its own would have
  been 7.02): over their overlap the colours' means are the same (71.5, 80.0, 41.6 against 71.1, 80.0, 41.8) and the
  trees are the same, tree for tree; the rock is not (the engine places its small forms from each preparation's own
  middle and measures its hue on each preparation's ground: the first block's paler and yellower), which the fade
  over 128 px hides at every zoom.

```
# in painted-map, on its branch claude/magical-davinci-5b946l:
python ../project-odyssey/tools/map_render.py . glider_craiului rts_map 3900,2000 7000 35 --square 3584 \
    --out ../project-odyssey/godot/data/sector01/maps/0_0
# the block west of it: its window 6872 px west of the first's (7000 less the 128 over it), the first's gain
python ../project-odyssey/tools/map_render.py --square 3584 --window=-6472,-243.6670579238912 --gain 8.23 \
    --out ../project-odyssey/godot/data/sector01/maps/-1_0 -- . glider_craiului rts_map_m1_0 -2972,1400 7000 35
```

- `-1_-1`, south of `-1_0`, 128 px over it: the ridge's southern half, its south-eastern face (the first blocks
  reached only to the ridge's middle); its window on the same picture plane, the same gain; 894 000 trees; 50
  minutes (the preparation 3, four squares at 10.5 to 13); 7.5 MB in two pieces.

**Seen from the north** (`maps_north/0_0`, for the cockpit view's 3D land only): `--heading 180` turns the map's
camera to look south (painted-map's `DIORAMA_TILE` takes the heading as a 5th number; the picture plane `u = -x`,
`v = -y sin(pitch) + z cos(pitch)`, the picture's right the west; `map.json` says `"heading": 180`). One block of
7.4 x 7.4 km at 1 m a pixel round the ridge (its crest over 1800 m from the north-eastern end to within half a
kilometre of the southern), the same sun and gain as the others: the north faces the map's
camera never sees. 7400 x 4244 px, 1.07 million trees; 68 minutes (the preparation 4, four squares of 3780 px at
15 to 18); 8.2 MB in four pieces.

```
# the ridge's southern half, south of -1_0 (its v0 the block's less 4015 px, plus the 128 over it)
python ../project-odyssey/tools/map_render.py --square 3584 --window=-6472,-4130.69873904 --gain 8.23 \
    --out ../project-odyssey/godot/data/sector01/maps/-1_-1 -- . glider_craiului rts_map_m1_m1 -2972,-5500 7000 35
# the ridge seen from the north
python ../project-odyssey/tools/map_render.py --square 3780 --gain 8.23 --heading 180 \
    --out ../project-odyssey/godot/data/sector01/maps_north/0_0 -- . glider_craiului rts_map_north -2150,-1850 7400 35
```

**The coarser level under them** (`4m_0_0`): 24 x 24 km at 4 m a pixel, 6000 x 3441 px, holding both blocks with
room round them (the ridge whole, Zarnesti, the Barsa's villages, the Rucar-Bran pass's northern side, the
Magura's hills). 77 minutes on four cores (the preparation 25, twelve squares of 2048 px at 2 to 5.5; 3.0 million
trees, 29 877 buildings); 6.5 MB in two pieces: about 450 km2 an hour, twelve times the ground of a 1 m block in
one and a half times its time. Rendered with the blocks' gain, it came out a little bluer and paler than them (the
engine sizes and shades the trees and the rock on what it sees of the whole window), so `tools/map_match.py` fits
it to them over the ground they share (each channel a line, fitted on both pictures blurred to the same scale) and
exports it graded (the grade in its `map.json`).

```
# the coarse level (the window's corner on the same picture plane as the first block's)
python ../project-odyssey/tools/map_render.py --mpp 4 --square 2048 --window=-9800,-8259.5 --gain 8.23 \
    --out projects/rts_map_4m/game -- . glider_craiului rts_map_4m 2200,-2000 24000 35
# its colours matched to the 1 m blocks over their ground, exported for the game
python ../project-odyssey/tools/map_match.py . rts_map_4m rts_map rts_map_m1_0 \
    --out ../project-odyssey/godot/data/sector01/maps/4m_0_0
```

(`<x,y>`: the map's middle in the source project's local metres; then its side in metres and the angle; `--mpp 1`
the ground in a pixel, `MAP_SUN=HH:MM` another hour.)

### The relief as Blender draws it (9 Dec 2026, a probe)

`tools/blender_heights.py` gives the heights of what the map's render shows: a square of a map project seen from
straight above by scene.py's orthographic camera, the ground alone (`DIORAMA_HEIGHTS=1`: no trees, houses or
anything standing on it), each pixel's world position written by Cycles (the position pass), so the rock as Blender
carves and displaces it, the sharpened crest and the cut roadbeds are in it; the game's 20 m grid has none of them.
2 x 2 km at 1 m in 79 s here. Out: a float32 `.npy` (rows from the north) and its `.json` (the north-west corner, m a
pixel). The probe and its numbers are in the journal ("A DEM from the Blender render"); the game has it since, at 2 m
round the eye (below).

```
python ../project-odyssey/tools/blender_heights.py --out <folder> -- . rts_map_m1_0 -3047,-1517 2000
```

### The ground at 2 m (9 Dec 2026)

The relief Blender draws, for the game round the eye: `tools/blender_heights.py --rect` covers each map project's
fine area with squares of 2 km at 1 m (the last of each row and column moved back to end on the edge; a square
already made is kept), and `tools/export_fine.py` joins them on a grid ten times finer than the game's ground and
lying on it (every 10th point one of its corners, 2.004 m apart): each point the mean of the 1 m pixels round it,
one project fading into the next over 300 m where they lie over each other, the game's own ground (its squares cut
as the game cuts them) taken over towards the edge (150 m) and round the airstrip. Out: `fine/` in the scene, tiles
of 250 x 250 points (some 500 m), each a lossless WebP (R the low byte, G the high byte of the height in 0.1 m
units, the same two bytes as `ground.u16`; 0: none there), which Godot reads as it is, and `fine.json`. The
whole: 56 squares (some 55 s each, about an hour; a few pixels with no ground under them, under water left out,
filled from round them), 788 tiles, 11.4 MB, two minutes to join. Over the game's ground: 0.9 m RMS, 66 m at most
(the rock). The south-east of the scene and its far south have none: the game's ground there.

What it costs the game (a frame of the cockpit low by the ridge, timed on the processor, llvmpipe, which draws as a
graphics card would, slowly; some 20 ms either way from run to run): before the 2 m ground some 600 ms painted, 300
ms LiDAR; with it at 2 m all the way out and the coarse surfaces cutting its square out (`discard`) 20% and 46%
more, and its tiles read when the eye crossed into them (some 14 ms at once: a jolt every 500 m); now 12% and 35%
more (660 against 590, 396 against 294, the same hour): the coarse surfaces sink their corners under it
instead, it is at 2 m only within 250 m of the eye and at 4 m beyond (half the vertices; far off its triangles had
been smaller than a pixel, each worked out several times over), the LiDAR's light on it from the fine heights
round each point rather than four times the mesh's own, and its tiles are read on other threads a tile ahead of
the eye.

```
# in painted-map: each fine block's rectangle (west, north, east, south), squares of 2 km
python ../project-odyssey/tools/blender_heights.py --out projects/fine_heights --rect=-6720,6100,780,-3700 -- . rts_map_m1_0 2000
python ../project-odyssey/tools/blender_heights.py --out projects/fine_heights --rect=-6720,-3300,780,-9900 -- . rts_map_m1_m1 2000
python ../project-odyssey/tools/blender_heights.py --out projects/fine_heights --rect=150,6200,7650,-3200 -- . rts_map 2000
# in project-odyssey
python tools/export_fine.py ../painted-map/projects/fine_heights godot/data/sector01
```

### The LiDAR view's data (7 Dec 2026; the roads 9 Dec)

The trees and buildings of the diorama the scene was made from, for the cockpit view's LiDAR view (L), in the
flight scene's own frame: each tree's place (to 0.5 m), height, crown and kind; each building's footprint, walls and
roof; how much of the ground the crowns cover (for the forests seen from afar). 2 648 329 trees and 55 447
buildings in 61 x 59 chunks of 500 m; and the roads (painted-map's `lines.npz`, OpenStreetMap's: 2 600 km of
roads, tracks, paths and railway in the scene), cut into 430 000 pieces listed per 40 m square (every piece within
its half-width and 12 m of the square), which the ground's shader measures its distance to, so a road's edges are
sharp however near. 22 MB in gzip files that the game makes textures of. Five seconds:

```
python tools/export_lidar.py ../painted-map glider_craiului_top sector01
```

### The land beyond the scene (9 Dec 2026)

The land round the scene out to the horizon, for the cockpit view seen from high up (from 6000 m the horizon is
some 300 km off; the scene is 30 km across). Two squares round the scene's middle: 120 km across (heights every
100 m, the picture at 50 m) and 500 km (500 m, 250 m). The heights from Terrain Tiles (AWS), what covers the ground
from ESA WorldCover (read from its overviews by byte ranges), both through painted-map's engine and its cache; each
kind of ground coloured as the scene's render colours it (its picture read class by class, in bands of 150 m of
height, with how much brighter its sunlit slopes are; above 1650 m the colours of 1650 m, the scene's crest being
white limestone and the Fagaras not), lit by the scene's sun; the fields laid out as fields (rectangles in blocks
turned each its own way), each one of the scene's own fields' colours; near the scene's edges brought to the render's
own colour there. 8 MB; about two minutes the first time (the downloads), seconds after:

```
python tools/export_far.py ../painted-map godot/data/sector01
```

Then the sea of fog's top over it, varying (`fog.json`: over all of the land, 80 m at least, in broad swells
following it; or with `--out-share 0.01` and no `--cover`, 1% of the ground within 5 km out of it at each place;
seconds; numpy and scipy):

```
python tools/fog_field.py godot/data/sector01 --cover 80 --radius 1500 --heap 1.0 --flat 1.0 --fill 1.0 --raise 80
python tools/fog_sky_bake.py godot/data/sector01 --px 2048 --samples 64 --lift 12
python tools/fog_volume_bake.py godot/data/sector01 --px 2048 --samples 64 --density 0.004 --blur 150
```

A tile of a cumulus deck drawn by Blender as a volume (seamless, 1024 m; lit picture and height; bpy 5.2.3;
some 15 to 30 minutes at 512 px on this machine's CPU). Tried for the fog's top and set aside (JOURNAL: the
simplex swells kept); kept for reference pictures:

```
python tools/fog_tile.py /tmp/deck0 --px 512 --samples 32 --seed 0
```

# The first prototype (1 Dec 2026, set aside)

Everything below describes the first prototype (`game/v1.html`, reached from the start page): the coordinator of a
field team on a grid of tiles round Arad, thirty years after the people left. Nothing more is built on it.

## Play

Open `game/v1.html` in a browser (nothing to install, no server needed); `game/index.html` links to it and to the
browser version of the flight test.

**Chapter 1** (the map "Arad to the east"): the team of four has landed at the edge of Arad, thirty years after the
people left. Stop LIND's bleeding (a medkit), stock up on food and water, then march east to the drop zone, where a
supply pod with a vehicle comes down. The chapter is lost when the last beacon goes silent: nobody else is sent down.

- **Orders** (the team walks on its own, in real time, by the best way it finds): click the map (move there), a
  place of the old map (search it), a cache (take it); **shift+click queues** an order after the current one.
  Hold, Rest, Leave cache (half the food and water, for whoever comes after), Photograph, Find team.
- **The station's tools:** the **orbital photos**, sector by sector: the landing sector at once, the next ones as the
  team comes within 600 m of them or its route enters them (one at a time, about 3 minutes each, as long as a render
  takes); the **old map** from before the fall (roads, water, buildings, woods, names) on every sector without a photo,
  or over the photos; its **places** (medical, food, water, tools and industry, fuel) and a finder of the nearest ones;
  the **terrain's difficulty**; **field photographs** (click Photograph, then the direction: a view from the ground's
  level after ~1.5 min; in this version at the camera spots only).
- **What is left of a place** is only known when the team gets there, or by reading the photo: is the roof still on?
  An intact building is searched in 15 minutes and mostly has something; a fallen-in one takes 40, rarely gives
  anything, and its ruins can hurt someone.
- **The team looks after itself:** it rests when spent, camps at night (the rule can be turned off; never with a
  wounded member to save), the medic treats a wound when there is a medkit. Food: a ration a day each; water: 2 litres.
- **Traces:** the team's trail, the signs it leaves at the places it searched, its caches; and those of expedition
  KEPLER, which came this way before (pre-placed in this version; with a server they will be other players').
- **The game goes on while you are away:** it is saved in the browser; when you open it again the team has kept to
  its orders, and a report says what happened. "New expedition" starts over.
- The clock: real time (the team walks as people walk, ~1.3 m/s on a road), or 2x, 5x, 100x, 300x; space pauses.
- Other maps in the menu: two single photos (Arad by the Mureș, Cluj's western edge).
- For testing: `v1.html?speed=300&render=20&photo=5` (the game 300 times faster, renders of 20 s, photographs of 5 s).

## Make a block of tiles from painted-map

Render the tiles with painted-map's `map3d/diorama/tile.py <i> <j> [width] [years]` (one origin for the country, one
orthographic camera looking north: the tiles join without seams), then:

```
python tools/export_tiles.py ../painted-map <name> <i0> <j0> <i1> <j1> <start i> <start j> 960
```

It writes `game/data/<name>/` (`tileset.js`; per tile `t_<i>_<j>.js`, its ground's data, and `p_<i>_<j>.jpg`, its
photo when rendered); add it to `game/data/areas.js` with `type: 'tiles'`.

## Field photographs from painted-map

Render them with painted-map's `map3d/diorama/ground_photo.py <x> <y> <bearing,bearing,...> 960 30` (the country's
metres), then `python tools/export_photos.py ../painted-map <name>`: `game/data/<name>/photos/` and `photos.js`.

## Make an area from painted-map

Render the project's diorama with the decay option first (`DIORAMA_DECAY_YEARS`, e.g. 30), at the width the game
should use, then:

```
python tools/export_area.py ../painted-map <project> <area name> 1920 30
```

It writes `game/data/<area name>/` (the photo and `area.js`); add the area to `game/data/areas.js` (the first one opens
by default; `v1.html?area=<name>` opens another).

## The game's map tool (the studio's tab Game map; 13 Dec 2026)

It is in painted-map: start `studio.bat`, second tab, **Game map** (`gamemap/`, its page `studio/web/game/`). It was the game's own
tool here (`harta.bat`, `tools/harta/`) until 2 Jan 2027, when Adrian had the copy taken away: painted-map makes the maps, this repository
is the game. Its maps stay where they were, in the folder `harta` beside the clone, found by the tab by itself (or chosen on its page),
and the game reads them as before. What follows tells how it works and what it writes.

Step 1 (now): the area and its tiles. Two white corners dragged over the relief (base: relief, topographic,
satellite); the tool shows the tiles the area needs. **The grid is fixed for good** (Adrian, 13 Dec 2026): one
origin (45.5 N, 25.4 E, `geo.ORIGIN`) and one view (the StarCraft one: from the south, 35 degrees down, a parallel
camera) for ever, so each tile has an id, "row-column" (rows counting north, columns east, from 400 km south and
west of the origin), and is always the same box of the picture: as the camera is parallel, its picture does not
depend on the area it was rendered for, and an area made larger or smaller only adds or leaves tiles, never
renders one again. A tile is 4 km of x by 2294 m of the picture's height (round(4000 sin 35), whole pixels), 4000 x
2294 px at 1 m a pixel; 1 km, 2 km and 8 km tiles nest exactly (a 4 km tile is four 2 km ones, pixel for pixel;
a 1 km row, 573.5 m, is whole pixels at 0.5 m, at 1 m it rounds to 574 px, half a pixel off at the seams), so
those are the only sizes. **What is made stays made, whatever the size** (Adrian, 19 Dec 2026: "can't the data,
once made, stay made in the project whatever the squares' size?"; `nest.py`): a tile made at one size counts as
made at all of them, a finer one cut out of a coarser one made, a coarser one joined from its finer ones when all
are made; its file in that size's folder is written the first time it is wanted (shown, or a render's turn), so
switching the squares from 4 km to 2 km or 1 km renders nothing again. **Delete data** (the page's last section; Adrian, 19 Dec 2026: "if I want to delete data... a button? I want to run an updated version and don't know how to delete them"): this map's tiles of a layer (radar, final light or full, or all three) at every size and metres a pixel, the coarser tiles that hold them too (else they would be cut back out); the old versions' tiles (a layer whose look the code changed renders into a new `v<n>` folder by itself, the old one left unused); every tile and the AI's data; the downloads (`cache`, fetched again when needed). A new map is another name and "Save the plan" (a map rendered is saved by itself). **Delete this project** (28 Dec 2026, Adrian: "make also the option to delete projects... and the tiles and the project to be deleted from the computer"; `projects.py`): a whole map, its plan, its tiles and its painted-map projects (`projects/grid_<map>...`; those rendered and never saved are in the list too), after saying what it holds; kept: the tiles another map uses, coarser tiles that hold more than this map, the downloads. The other buttons never delete the plans or the settings. "Again" on a layer now deletes its map's tiles at every size as well. On the ground a row's edges are where the slanting view meets the relief, so they bend
where the mountains rise; the area takes the tiles whose ground meets it. The default (45.36-45.70 N, 25.10-25.72
E: Piatra Craiului, Bucegi, Brasov) needs 130 tiles (rows 96-106, columns 94-106), 1.19 billion pixels a layer,
about 420 MB as JPEG. "Save the plan" writes `harta/<name>/plan.json` (with the list of its tiles' ids); "Open..."
brings one back. The sun's hour (09:30 by default: 37 degrees up, from 96 degrees, in July) and the season are kept
for the renders: like the grid, they should not change once tiles are rendered.

The geometry (`gamemap/geo.py`) is painted-map's `map3d/diorama/ortho.py`'s (the local metres, `Local`; the
picture plane u = x, v = y sin 35 + z cos 35), with the grid fixed instead of made round each area's middle: the
engine will be given a tile's box of u and v. The relief here is AWS Terrain Tiles (zoom 11, cached in
`harta/cache/dem`); a ray is followed through 0-2700 m whatever the area, so a tile's outline is the same in every
plan. The API: `GET /api/maps`, `GET /api/map/<slug>`, `POST /api/plan` (the tiles for some settings),
`POST /api/save`. The page is `studio/web/game/` (MapLibre GL 5.24.1, in `vendor/`, BSD-3).

Step 2: **the radar layer** (`gamemap/radar.py`, `sources.py`): the Mother's SAR map, drawn here with no
Blender, about 2.5 s a tile (the first area, 130 tiles: 5.5 min, 280 MB). "Render the radar" renders, in the
background, the map's tiles not rendered yet (green on the map); "Stop" stops after the tile it is on, and "Render"
again goes on with the rest; "Again" deletes this map's radar tiles and renders them anew. When `radar.py` draws
differently its `VERSION` is raised: the tiles go into a new folder (`harta/tiles/radar/v<n>/`), so every tile is
due again by itself (the old folder can be deleted). "View it" (`web/view.html`) shows the rendered tiles joined, as the game's map: drag,
wheel to zoom (the 1/8 copies seen whole, the tiles themselves close up); **the places' names over it** (Adrian, 24
Dec 2026: "put the places' names too, so I can find my way better"; N or the box: on, off): the towns always, the
villages closer, the hamlets closer still, each where it lies in the oblique picture (OpenStreetMap's, via Overture's
divisions, `/api/names`; the relief from Terrain Tiles), dimmer and in italics when a ridge hides it from the view.
The planning map (the tool's first page) shows them too, over the relief and the grid (24 Dec 2026, Adrian: "the
places' names on this map I wanted, not in the render"; the "names" box at the top right): the towns from zoom 8.6,
the villages from 10.2, the hamlets from 11.6 (`/api/places`, read for the view in cells of half a degree). Only the
tool shows them: the game's maps stay unnamed. **0.1 m a pixel, a test** (25 Dec 2026, Adrian: "I want to test a
resolution of 0.1 m a pixel too"): the Pixel list has it beside 0.5, 1 and 2 m; at 0.1 m the tiles are 100 m or 1 km.
**100 m tiles** (25 Dec 2026, Adrian: "I want to do a super high resolution... can you make the 100 metre square?"):
1000 x 574 px each, a hundred of them exactly a 1 km tile, ids of four digits ("5207-2633"), only at 0.1 m, at most
900 in a map. "Test here" makes a small map of its own (named by its place) with one such tile in the middle of
the view: drag its corners for more. **0.05 m a pixel** too (28 Dec 2026, Adrian: "give me the option to render with this", the
car game's own pixel): 100 m tiles only, 2000 x 1147 px each. Measured in Neudorf on 4 cores: the ground prepared in 9 min, then 7.6 min
a tile, 9.2 GB of memory in use at most. **The clean houses** (28 Dec, Adrian: "put
the clean houses"): the full quality takes painted-map's look `homes`, the car game's (tiles and plaster by rule, windows and doors as
built). A painted-map project with tiles made before keeps its drawn houses, one map in one look: delete the project and render again. The final layer is a painted-map project of its own (`grid_<map>_0p1m_100m`; 1 km
tiles: `grid_<map>_0p1m`, each in 25 Blender pieces of 200 m, 16 GB of memory holding no whole one). Measured on 4
cores: the ground prepared in 6 min, then under 3 min a tile. The trees, houses, fences and roads are sharp at 0.1 m;
the ground's maps stay at 2 m a pixel, so the fields' edges show their steps. The tiles: `harta/tiles/radar/v2/4km_1m/
<id>.jpg` (and `<id>_s.jpg`, the 1/8 copy). What it draws, all of it fixed to the ground's own coordinates (the tiles join without seams, and a tile is the
same whichever map rendered it), real data wherever there is some (13 Dec 2026, Adrian: "maximum reality in the
results"):
- **the radar itself**: Sentinel-1's backscatter, the median of 2021 (gamma0, VV and VH, 10 m; ESA WorldCover's
  composite, CC BY 4.0), so the fields, the towns' blocks, the industrial halls, the forests and the water are
  as a real radar saw them, its artefacts too (bright points with their cross, stripes on steep slopes); shown in
  grey-blue (VV and VH together, `VV_LO` ... in `radar.py`), gently shaded by the slope against a look from the
  west (`RELIEF`, 35%: the year's median mixes both orbits' looks and flattens the relief);
- **one pass's speckle** on it (Adrian, 13 Dec 2026, look version 4: "I liked the film grain more"): the year's
  median has none, but the Mother sees the land once, and a single radar pass is grainy: multiplicative, 4 looks,
  on 5 m cells fixed to the ground;
- **the relief**: Copernicus DEM GLO-30 (30 m, a surface model), for where each pixel's ray meets the ground and for
  the slope's shading; Terrain Tiles only where it has nothing;
- **no contours drawn in** (Adrian, 13 Dec 2026; `DRAW_CONTOURS`, look version 5): the radar gives only its raw
  picture; the contours, the roads and the railways are products the Corporation's AI computes afterwards, drawn
  by the game as layers of their own;
- **no roads or railways drawn in** (Adrian, 13 Dec 2026; `DRAW_LINES`, look version 3): the radar's own picture
  shows the big roads by itself, as the thin dark lines smooth asphalt gives; the lines of Overture Maps'
  transportation (OpenStreetMap's; `sources.lines`) are kept for a vector layer the game may draw over the map;
- where Sentinel-1 has no data (never on land here), a simulated radar from ESA WorldCover's land cover, the slope
  and speckle.
Not drawn: tracks and paths, single houses or trees (finer than 10 m). Each picture pixel is the first ground its
ray meets coming from the south (the relief raster of 5 m under the tile, a running maximum along each column).
The data is read only where a map needs it and kept in `harta/cache`, by HTTP byte ranges from the cloud-optimised
GeoTIFFs (`sources.Cog`): for the first area Sentinel-1 113 MB, the DEM 23 MB, Overture's road files ~65 MB,
once. Credits: ESA WorldCover 2021 and its Sentinel-1 composite (CC BY 4.0, Copernicus Sentinel data), Copernicus
DEM GLO-30 (DLR, Airbus; EU and ESA), OpenStreetMap contributors via Overture Maps (ODbL).

**In the game** (13 Dec 2026): the game reads these tiles from `harta\tiles\radar\` (the newest look) and shows
them where the Mother has scanned (`godot/scripts/radar_layer.gd`, above). Render the radar, then start the game.

**The AI's products' data** (`products.py`; "Prepare the data" under "AI: roads, railways, contours, water, forest, buildings, settlements"): the main
roads and the railways over the map's area, from Overture Maps (cached), into `<data>/products/roads_rails.json`
(classes and lon/lat points); the contours every 50 m from Copernicus GLO-30, smoothed over ~40 m (a surface model:
the forests' tops would fray them), traced by marching squares (numpy, no other library), into
`contours.bin` (float32 segments in the grid's local metres) and `contours.json` (its levels): for the first area
39 levels, 634,000 segments, 10 MB, in 8 s; the water from Overture Maps' water theme (its 32 files indexed once,
the row groups over the area read by byte ranges and cached: 4 for the first area), the lakes, reservoirs and wide
rivers' water of 2000 m2 or more (what 10 m pixels resolve), the rivers, canals and streams (no ditches, drains or
pools), into `water.json`: for the first area 39 waters, 49 rivers, 1979 streams, 1 MB; the forest's tiles (above);
the buildings from Overture Maps' buildings theme (OpenStreetMap's, and Microsoft's and others' found by machine
learning: its ~500 files indexed once, only the geometry of the row groups over the area read, the outer rings
cached as .npz: 9 row groups, 20 MB for the first area), each one's ground from the radar's heights and whether a
ridge south of it hides it from the Mother's look (followed up the ray in 20 m steps), into `buildings.bin` (counts,
areas, grounds, hidden, then the points in the grid's local metres) and `buildings.json`: for the first area
117,293 buildings (197 behind ridges), 7 MB, in 3 s; the settlements: the share of the ground under buildings
round every place (a 20 m raster, blurred over ~150 m; from 3.5% to 7% it turns built up, so a farm alone is not a
settlement), laid by the radar's camera as tiles like the forest's (`tiles\settlements\v1\4km_8m`, 130 tiles in
50 s, made again when the area changes), and the places from Overture Maps' divisions (their names left out since 20 Dec 2026) (OpenStreetMap's
localities: city, town, village, hamlet; with their ground and whether a ridge hides them) into `settlements.json`:
41 for the first area. The game's AI menu draws them (above).

Step 3 (16 Dec 2026): **the final layer** (`gamemap/final.py`; Adrian: "add the final render to the tool with
the grid, to see what the final map looks like"): the realistic map, painted-map's look (its Blender, through
`tools/map_render.py`: the land tree by tree, fields, roads, water, rock; the sun at 09:30, Sentinel-2's gain 8.23
for one colour everywhere), seen exactly as the radar, on the same tiles. "Render the final map" does it in two
ways:
- **cut out** (seconds a tile): the final renders made already (any painted-map project with a `map_<W>px.json`,
  35 degrees down, looking north: the blocks of the RTS map) cover tiles of the grid; as both cameras are parallel
  and the same, a tile is a piece of a block, mapped across (the grid's local metres to the block's project's: an
  affine map, 0.9993 across, a shift of 4.4 km south), the finest block over the coarser ones. A tile only a
  coarser render covers (the 24 km block at 4 m) is a **draft**: shown, amber and dashed on the map, but rendered
  still; a whole one is gold. `<id>.json` beside each says which blocks it came from;
- **rendered**, by painted-map's own engine as its version has it. On its main branch (`studio.bat`'s, Adrian's):
  its **Map tiles** (`map3d/diorama/ortho.py`, the game's 35-degree view among its views): the tool makes a
  painted-map project of its own for the map (`grid_<map>`: `ortho.py new` over the ground of all the map's tiles,
  its relief, land cover, trees and houses; many minutes the first time), then each tile is rendered as a window
  of its own (`ortho.tile_window` replaced: the grid's tile, a few metres larger, as the project's metres across
  are 0.9993 of the grid's), its chunk prepared first when it is new (one Sentinel-2 gain, one sun, one levels for
  all the tiles), and cut out (`final.py ortho`, a process of its own: "Stop" ends it and its Blender, through
  ortho's `child.pid`). On the older branch here: `tools/map_render.py` (21 min a 4 km tile at 1 m on 4 cores,
  101-097), from a painted-map project whose area holds the tile's ground (`final.source_for`).
painted-map's folder (the one `studio.bat` made) is found by itself where it usually is (beside project-odyssey,
or one folder down in the home folder, the desktop, the documents, the downloads), else the page asks for it once;
it is kept in `harta/settings.json` (`--painted-map <folder>`: another). Blender: as painted-map's `diorama.py`, a
Blender of its own (on Windows the portable one painted-map downloads once), else `bpy` in this Python. The tiles:
`harta/tiles/final/v1/4km_1m/<id>.jpg` (and `_s.jpg`). By hand: `python gamemap/final.py <data> <painted-map>
where|cut|render <id>...`. Here, now: the four RTS blocks round Piatra Craiului and Zarnesti give 25 tiles (2 whole
at 1 m, 23 drafts), and 101-097 was rendered whole as a test of the second way: 21 min (3.5 the preparation,
17.5 Blender's square), joining its neighbour cut out of a block with no seam.

Fixed in painted-map's main (16 Dec 2026, 2057933, asked by Adrian): its `fixstats.py` stopped a map's second
chunk ("cannot reshape array of size 3 into shape ()": two medians on one line of `fields.py` sharing one key); the
first chunk's value is now used only when its size is the one asked.

**Two qualities** (Adrian, 17 Dec 2026: "as light as can be, so it takes less... the first light, Cycles still but
strictly OSM's data and the 30 m DEM, no other data worked over, only the rocks' colours differing; the other the one
of now"), chosen above "Render" (`final.QUALITIES`; layers `final_light` and `final`, each its own painted-map project,
`grid_<map>_light` and `grid_<map>`, and its own tiles): **light**: painted-map's look with Meta's trees, Sentinel-2's
colours (the rock's too), the relief's sharpening and landslides, the villages, yards, fences, details, grass, the
meadows' bushes and the parcels all off (`LIGHT_LOOK`, `LIGHT_ENV`): OSM's land cover and the relief (GEDTM30, the
30 m model of the ground) as they are, the trees by the land cover's rules, OSM's houses as boxes, the rocks by their
kind's colour, painted-map's greener "fresh" palette at the ground's full colour (`DIORAMA_LOOK=fresh`,
`DIORAMA_GROUND_SAT=1.0`: Adrian, 17 Dec 2026, "a greener palette"; the poster's ochre meadows read pale cream
without the satellite's tint); Cycles with the fewest bounces, adaptive sampling, 8 samples. Here: the chunk prepared in 54 s
(7 min full), a 2 km piece in 2 min (6.5), the 4 km tile 101-097 in 10 min all told (33 full). **full**: as before.

Each 4 km tile is rendered in **four pieces of 2 km** (`final.PIECE_M`; the grid's own 2 km tiles, exactly a quarter
each, pixel for pixel), a Blender each, then joined: a whole 4 km tile took 13 GB of memory here (Blender crashed
on Adrian's 16 GB laptop, 16 Dec 2026, exit 0xC0000409), a 2 km piece 6-9 GB (its chunk's ground whole in it), about 6.5 min a piece here: 26 min the tile, 101-097, with no
seam to see where its pieces meet. A tile's pieces share one chunk (the
chunks a whole number of tiles). A project made before for whole tiles is turned to pieces when none of its tiles is
done. Before each render painted-map is brought to the latest main, as `studio.bat` does (Adrian, 16 Dec 2026: "make it
update itself"; `harta.pm_update`): fetched, then `checkout -B main origin/main`; a version of another branch (a
test, `studio.bat <its name>`) is left as it is, and so is the code when GitHub does not answer; the page shows the
version used. Tried on a clone of painted-map's main (16 Dec 2026): the project 3.5 min (a tile's ground), its chunk 9 min,
tile 101-097 20 min, on the same pixels as the older render. `final.py <data> <painted-map> ortho <ids> --map
<slug> --rect s,w,n,e`: the same by hand.

Next: the next AI product (forest and open ground); the final layer over the whole first area on Adrian's computer.

## The glider probe (`glide.bat`, `glide/`; 29 Dec 2026)

Adrian: "I would rather make a journey with a plane, or a motor glider, through the country". A probe apart from the
game (a Godot project of its own): a motor glider over Măgura, Zărnești and Peștera (6 x 7.4 km of ground) in 2.5D: one
picture from painted-map, seen at 35 degrees, and in front of it the glider, its shadow, the clouds, in their true
places. Five parcels to bring, from meadow to meadow. `glide.bat` appears beside `odyssey.bat` after the game's next start.

- The mouse: fly towards it (or A, D); W, S: faster, slower; E: the motor; Space: the airbrakes; the wheel: nearer,
  farther; R: back to the last meadow; H: help; F3: frames a second; Esc: out.
- **Flying** (`scripts/flight.gd`): gliding it sinks; under the clouds the air rises (2.4 m/s), and along slopes the wind faces.
  The motor climbs 8 m/s and drains the battery, which fills again on the ground. Treetops only slow it down;
  what ends a flight is hitting the ground hard or on a slope. Rounding out before the landing is done by itself.
- **The meadows** (`tools/land.py`): looked for by the relief, free of roads, fences, houses and trees; with the heights
  every 8 m and what stands on them. The glider is drawn larger than it is, to be seen.
- **The picture** (`tools/map.py`): one of 1.5 m a pixel for the whole, always there, and squares of 0.4 m a pixel over
  it, loaded as one flies. A missing square only leaves the softer picture.
- Trials: `godot --headless --path glide res://trials/route.tscn` flies the five deliveries by itself (it exits with how many failed);
  `OUT=<folder> godot --path glide res://trials/shots.tscn` takes six pictures.

## The drive probe (`drive.bat`, `drive/`; 25 Dec 2026)

Adrian, of a tile at 0.1 m a pixel: "I think this would suit a game with a car in which you drive on the road". A
probe apart from the game (a Godot project of its own): a car on painted-map's picture of 400 x 400 m of Petreștii de
Jos (4000 x 2294 px). `drive.bat` appears beside `odyssey.bat` after the game's next start; it uses the same Godot.

**The place was Neudorf** (com. Zăbrani, Arad) from 27 to 30 Dec, now all of Magura (below) (Adrian: "make the village Neudorf... 5 cm a pixel... let's see what
it does"): 540 x 540 m at **0.05 m a pixel** (10800 x 6195 px; some 70 MB of data), from painted-map as of that day, its look
"Photo, clean houses". The old village: `-- --place res://data/petresti`; `trials/car.tscn` and `village.tscn` are driven there.
At 0.05 m only what has edges is drawn so fine (the colours and the directions of surfaces); the sky's light stays at 0.1 m
and `relit.py` joins them. From the seat the houses keep the game's own simple doors and windows.

**The shadows from Blender, a trial** (28 Dec, Adrian: "take the dynamic shadows out... put the shadows rendered in Blender, they are
much more realistic", then "only one day render for now"): on the first 200 m of the village the sun at 15:00 is Cycles' own (each leaf's
shade, soft edges, light off the walls), the rest of the village still in the game's shade of the same hour. **N**: Blender's or the
game's. With Blender's, time stands and the picture is painted once. `DRIVE_PARTS=sun DRIVE_SUNS=15 render.py ...` renders the sun
alone, 0.1 m a pixel; `suns.py` packs it over the 0.05 m colours (`sun15.webp`, `suns.json`). 200 m took 9 min on 4 cores; the whole
village, by its area, about an hour an hour of the day. With more hours in `suns.json`, T goes to the next.

**Trial looks, pictures only** (28 Dec; not in the game): `DRIVE_PARTS=scene render.py ...` saves a window's scene; `looks/strokes.py` lays
thick brush strokes on the ground, roofs and walls as things of the scene, lit and shading (110 m at 0.05 m: 3 min); `looks/dunwall.py`
is a try at Dishonored's look (muted worn materials, wet cobbles, dry grass, taller houses, lit windows, dabs that keep the edges).
`looks/oil.py` is **the look decided on** (28 Dec, Adrian: "look at the site too and then take a final decision"), after the paintings of
Dishonored's world: dunwall.py's render (`RAW=1 DARK=2 CLUMPS=3000`) painted over with five brushes, wide to narrow, the narrow ones
only where there is something to tell; the land in the colours of a painting of a moor, the shadows plum, the tiles burnt orange, the
street plain and light. 110 m at 0.05 m: some 5 min to render, 36 s to paint. The painting is given to it, not kept in the repository.
In the game (28 Dec, "Put it in the game"): `looks/put.py` -> `data/<place>/oil.jpg`, `oil_under.jpg` (the ground under the houses and trees,
for the car behind them), `oil.json` (window, hour, the start). The probe starts in it; **N**: in oils, Blender's shadows, the game's.
**Two streets** since 29 Dec (Adrian, of painted-map's better renders: "do you want to make 2 streets of the village?"): 270 x 540 m from
painted-map at e39ca39, `oil.jpg` 5400 x 6194, 14 MB. Two windows (`render.py ... -456 -62.5 270` and `-456 92.4 270`, DRIVE_PARTS=scene), each by
`dunwall.py` (now any number of streets; the gardens keep their colours) in 25 min with UNDER=1 on 4 cores, joined, then `SOFT=.75 oil.py`: finer
brushes, the render's own colours (7.5 min, 9 GB; the same again for the ground under). Only the picture is new: the LiDAR, what stops the car and the
rest of the village are still of the older render; a new fence or shed may be on the map and not in the way.
**The archive's map, uncovered** (a trial, 29 Dec; STORY.md, section 9): at first the place is a drawn map (`tools/paper.py` -> `paper_ink.png`,
`paper_tint.jpg`, `scan.png`; from painted-map's `scene.npz`, after `pack.py` and `tops.py`), lying on the ground of the same picture. The car's LiDAR turns as
it goes (`scripts/archive.gd`: 62 m, farther up a slope that lies thin in the picture; rays over cells of 0.5 m; only houses and full fences stop
them, and a tree is there when the ground behind it is scanned: `shaders/scanned.gdshaderinc`), the drone's too (45 m): first points on the paper, then what is there (`uncover` in
`shaders/place.gdshader`; `place_scan.gdshader` keeps the same small on the picture, redrawn only where it changes, so that a pixel asks one thing). A house stops the rays and comes whole once its wall is met; a board fence hides the yard behind it: that is the drone's. P: the map
away and back. Not kept from one start to the next. `trials/archive.tscn`.

**Electric** since 29 Dec (Adrian: "can we make the car electric and be done with it?", "go electric"): `motor.gd` with `electric`: 24 kWh, 15 per
100 km (a metre driven counts for 25), no gears, no water; the pedal let go or the brake gives back. The needles: the battery, the power (green: into it);
under them per cent and km left. `charger.gd`: the old station's yard by the main road, panels, two bays with a plate in the ground: stand on one and it
charges, some 25 s from low to full; under 30 per cent an arrow shows the way. Empty it still goes, 18 km/h. The drone lives on the same battery. Sound
(M, off at first): `hum`, `whine`, `wind` from `tools/sounds.py`, through a small microphone's narrow band. The older petrol car, its cans and its
station stay asleep in the code (`-- --all`).

**Now the pure render** (29 Dec, Adrian: "without any filter... without the painting's effect"): the same piece by `looks/pure.py` (nothing of
dunwall.py or oil.py; painted-map's own light, sun at 106 degrees, 45 high, and its `ortho.finish`), 60 min for both windows with the ground under, 12
samples. `oil.json`: `"sun"` turns the car's shade the same way, `"paint": false` takes the brush off the car. The painted one: commit 964f84f.
A street from pieces, a trial, pictures only (29 Dec; `docs/evacuation/STORY.md`, section 12): `looks/pieces/`, in this order: `choose.py` (which houses serve),
`sheet.py full 0.05` (the pieces and their shades), `soil.py`, `lev.py`, `street.py`; run in `$PIECES/kit`, with `$PIECES/n2` holding the scene and the render.
The car is painted by its shader (`oil` in `place.gdshaderinc`), its shade plum, thrown as the render's: `HOUR=16.3 TALL=1 UNDER=1 RAW=1`
to dunwall.py. One hour, 110 m of the street; beyond it the old picture.
**No driver: the car is driven from a distance** (28 Dec), a drone on its roof (`scripts/drone.gd`; yards in `data/<place>/parcels.json`). Stopped,
**F** sends it, **F** again: back to the car. **From above** W A S D fly it (north up), its height kept by itself over roofs and crowns
(`tools/tops.py` -> `tops.png`), **Space** lets the parcel down at the ring (over a parcel, empty: takes it up). **Through its camera (C)** the
mouse turns it, freely; **W S A D** ahead, back, sideways while held (43 km/h at most), let go it stops; **Space Ctrl** up, down; the **left button**
the parcel; the wheel zoom. Its weight: it leans first and its speed comes after, it leans back to stop (from 32 km/h in 1.9 s, 8 m), and its
camera lets a fifth of the lean through (`FELT`). Its radio reaches 130 m. **C**: over the whole screen, LiDAR only: from behind
the car (the same model as from above, `shaders/car_lidar.gdshader`; the mouse looks round it), then its front camera (backing: the back one); the drone out,
its own. The trees' points are in squares of 30 m, the far ones thinner (`lidar.gd`, `_crowns`). On foot stays in the code (`--all`). Trial: `trials/drone.tscn`.
**What the map does not know** (`scripts/now.gd`, `data/<place>/now.json`): a tree across the street, behind it a queue of five
left cars and an open van, somebody in the yard of No. 12 (the story: `docs/evacuation/STORY.md`).
Nothing of them is on the painting. The car scans as it goes: from 32 m on they come onto the map as LiDAR points (`shaders/dots.gdshader`), and
are painted there in 3D, with their shade, the nearer it gets (all of it at 11 m); no key. If nobody brakes, the car does (stands 1.6 m before).
Yards are the drone's to scan (18 m to 9 m). **C** is only for who wants to look: ahead, backing the camera behind; the drone out, its own. The
parcel of No. 12 is fetched once the drone is gone; a person stays on the map where last seen. `trials/now.tscn`.

**It starts as the driving and getting out** (Adrian, 25 Dec: "go back to just the driving... it's too much for now"; 27 Dec: "the
buildings' interiors need no longer be there... it is a pandemic and we do not go inside"): the engine runs, nothing is used up
or breaks, no goal, nothing to carry; **F** gets out and in; the houses are closed. The rest that was built (the houses' rooms,
fuel, breakdowns, things by the roads, the petrol station, the goal) stays in the code, asleep: `-- --all` starts it whole,
`-- --free` whole without the goal. What is said of those below holds only then. The check of the start as it is:
`res://trials/plain.tscn`.

**From above only** (27 Dec, Adrian: "honestly I would see us giving up the fpv"): the view from the driver's seat is asleep too, with its
LiDAR; at the start it is not even loaded, only the day, its shade and the lit windows are (`painted.gd`, `above()`). The clock is on the
dashboard from above. `-- --seat` (or `--echo`, `--all`) brings the seat back, with V, L and C as told below.

**The car is the courier's off-road one** (27 Dec, Adrian: "make the off-road car"; `scripts/jeep_mesh.gd`, `off_road()` in `hold.gd`): square,
short and tall, blue with a light roof, the spare wheel on its back door, the day's parcels on its rack; no name yet. On the grass it reaches 40 km/h in some
3 s and goes up to 69 (the old saloon: 13 s, 44) and climbs 40 % (10); on a road it is a little slower and leans more. On the grass all four wheels pull; on
a road mostly the back ones (with the front ones pulling as hard it went straight on in the curves). Each wheel goes over the
ground by itself and the body after them on its springs (`_ride()`; the grass' tufts are a noise of a few cm). `-- --saloon`: the old car, which
also comes with all that sleeps (`--all`, `--free`, `--seat`): the cabin and the troubles are its own.

**Its window** (30 Dec) opens maximized, with its title bar and its X, drawn 1920 across (1080p), so that the laptop stays cooler (all of the frame, the letters too, stretched once at the end). **F3**: 4K, the screen's own dots; again: 1080p. **F7** (1 Jan 2027, a trial): the map at 20 cm a dot from near too, again: at 10; at 1080p the nearest zoom is itself 20 cm a dot, so the two look nearly the same there. The frame meter is now on **F6**. F4 lowers the detail of each by a sixth, by a third. `trials/window.tscn` checks it, where there is a screen. The machine's shadow is drawn anew only when it moved, every second frame at most.

**How fast it runs** (28 Dec; on Adrian's laptop, Intel UHD 620 and a 4K screen: 58 FPS at full detail, 8.5 ms on the card; it was 45, and no more with fewer dots; at night 50 to 52, 45 before the headlights were worked out only where they reach): **F5** measures by itself where
a frame's time goes on that machine, some 25 s, parts switched off one at a time, then shows the list (`scripts/fps_test.gd`). Done meanwhile: the picture at
0.05 m is read with one look, not five, and what stands where is asked only near the car (a frame at 4K some 30 % cheaper here, on a computer without a graphics
card; the same picture); the light picture being repainted is no longer held for reading at the same time; the tracks on the grass are kept
in pieces of 15 m (all of them were made anew each half metre, 12 ms at a time); the small map is asleep (`--all` has it).

- **The painted view** (Adrian, of the first of three pictures: "not bad like this in the day", then "put it in the game";
  `scripts/painted.gd`, `shaders/painted*`): what the seat's view shows first. painted-map's own roofs, walls, ground and trees'
  colours under a low evening sun. **L**: painted, LiDAR calm, LiDAR echo. Made light on purpose: some 0.4 to 0.5 million triangles
  (the picture had 4), the trees in three degrees of detail, grass only round the eye, shadows
  looked up, not drawn (below). It runs smoothly on Adrian's laptop (Intel UHD; 27 Dec). The mirrors show no true image yet. Its
  data: `drive/tools/painted.py`, after `lidar.py` (no Blender, under two minutes).
- **Time passes** in the painted view (Adrian: "how do we make time pass? the shadows are rather pre-rendered"; `scripts/day.gd`): an
  early October day, sunrise 7:21, sunset 18:39, half an hour a minute, so 24 minutes of daylight; the probe starts at 16:30. **T**, held: some
  36 minutes a second. The clock is on the dashboard. The shade (up to what height each place lies in it) is worked out anew on the
  graphics card from the height of all that stands there (`top.bin`): five small passes, each in eight strips, one a frame, begun
  every 5 s, the last two results blended. At dusk the headlights come on and the windows light up house by house, fewer after eleven; then stars
  and a full moon that casts shade too. Beyond the 400 m nothing casts shade, the headlights shine through fences. `--hour <0..24>`: the time it starts at.
- **The picture from above follows the hour too** (Adrian: "the problem is the map in Blender"). Its light was painted in. So the same
  Blender scene is drawn three more times (`tools/render.py`; alone with `DRIVE_PARTS=relit`): the colours of things without light, where
  each surface looks, and the picture under the sky alone. `tools/relit.py` packs them and fits how light becomes the
  picture's colours, so that at the hour it was drawn for the game's picture is painted-map's own (off by 2 to 3 of 255, the median); the game
  (`shaders/place.gdshader`) puts the sun or the moon of the hour on them, with the same shade as the seat's view, the headlights
  and the lit windows (`shaders/window.gdshader`). A place without these files keeps its painted daylight.
- **An even pace** (Adrian, once the map followed the hour: "it's super nice but it runs jerkily", then "maybe we can make it update
  more rarely"): the picture from above is not lit at every frame. The game paints it anew every six seconds or so, in 96 strips, one a frame
  (`scripts/bake.gd`, `shaders/place_bake.gdshader`), and blends the last two; between them it is a plain picture, and the edges
  of the shade stand still on it. Only the car's shade and the headlights are worked out at every frame. The detail starts
  at its most and never goes down by itself (Adrian: "that is the benchmark"). **F3**: the frame
  meter (`scripts/meter.gd`, there from the start): frames a second, the slowest one of the last second, the last frames as bars
  (the line is 60 a second), the detail, the graphics card. **F4**: the detail, by hand alone.
- **The seat's view, lighter** (Adrian's meter: "between 20 and 28 at most"). It was most of the work, and half of that the
  forest on the far hills. Now (`scripts/painted.gd`): a fourth, coarser degree of the trees beyond 260 m; a leaf's light worked out by corner, not
  by pixel; a crown's far side not drawn; the ground and the houses in squares, those out of sight left out; the car drawn first, so
  that what it hides costs nothing. A 4K screen gets no MSAA from above. A 4K frame
  on the software renderer: 686 -> 397 ms with the window, 573 -> 411 all of the screen, 266 -> 162 the map alone. The meter also tells
  what the view costs the graphics card.
- **One view at a time** (Adrian: "if I stop the FPS camera it gets to 40... so let's not do both at once... be able to go to
  first person with a key... but third person the rest of the time"): one drives seen from above; **V** (or Tab) goes to the seat, over the whole
  screen, and back. Only the one that is seen is drawn; each keeps its own detail. `-- --seat` starts in the seat.
- **The nearest view** is 90 m across where the picture has 0.1 m a dot, 60 m at 0.05 m (`nearest`; on foot 0.7 of it): nearer than that it shows on a 4K
  screen. Tried and taken out (27 Dec, commit 9a9ca54): blades of grass, gravel and grit laid over it from near; it looked well, but cost
  too many frames on Adrian's laptop.
- With `--all`: **E**, held: the key (once more, standing: off); **F**, standing: get out; on foot **W A S D**
  walk where one looks (Shift: run), **F** gets in, goes through a door, **1-5** do what is listed.
- W A S D or the arrows (or a gamepad): drive; Shift, held: sprint; Space: handbrake; the wheel: nearer, farther; R: back on the road; H:
  hide the help and the small map; Esc: quit.
- The picture stays a picture. The car is a small 3D model in front of it, drawn by the same parallel view; the
  shaders (`drive/shaders/`) hide it behind trees, houses and fences (`hide.png`), open those round it so it is never
  lost (`under.jpg`: the same place without them), darken it in their shade (`light.png`) and lay its shadow on the
  ground. It follows the ground's height; asphalt, village streets and grass hold and brake it differently; houses,
  fences and trunks stop it.
- **How it holds the road** (`scripts/hold.gd`): a front and a back pair of tyres, each with its own weight, ground
  (asphalt, street, grass, wheel by wheel) and grip; the weight goes forward under the brakes; a tyre that brakes or
  pushes has less left for the curve; past its best angle it slides. The engine drives the back wheels. Since a key is all
  or nothing, three helps: the wheel turns only as far as the front tyres can use, it points by itself where the car is
  sliding, and the gas and the brake ease as the tail goes. The handbrake has no help. Its check, on a flat ground:
  `godot --headless --path drive -s res://trials/hold.gd` (0.8 g on asphalt; the tail out at most some 30 deg on grass).
- **The car itself** (Adrian: "the car super realistic, with fuel, with various parts that break"; `scripts/motor.gd`):
  four gears that change by themselves, fuel, a radiator, heat, four tyres. Nothing is told in figures: the needles,
  three lamps, the sound, steam, a car that pulls to one side. It starts with some 4 l of petrol; one metre driven
  counts as 25 (`WAY`: a village stands for a country), so that fills a few minutes, and after 12 to 26 km on the
  counter the radiator starts to leak. Nails lie mostly in the grass; a hard bump can burst a tyre. In the boot: a
  spare, a can, 3 l of water; by the roads, elsewhere at each start: three cans, a wheel, a well (`scripts/things.gd`;
  amber in the LiDAR).
- **The village's goal** (`scripts/goal.gd`; Adrian: "Make the village's goal"): the last car left there has a flat tyre,
  a leaking hose, 1.2 l of petrol and no spare. The next petrol is 200 km away: 16 l, four good tyres, the hose bound,
  the radiator full, something for a puncture. **J** folds the list. On the main road in the east (blue on the small map)
  it asks: leave, or not yet. One may leave unready; the end says how far the car went and what stopped it. **R**: again.
  Those 200 km are worked out, not driven. `--free`: the sound car and no goal.
  Its check: `godot --headless --path drive --fixed-fps 60 res://trials/village.tscn` (a whole game among the rest).
- **Three looks for the seat's view** (`drive/looks/`, pictures only): `looks/data.py <painted-map> <chunk> <render.py's
  folder> data/petresti <out> <x,y of the seat>`, then `godot --path drive res://looks/looks.tscn -- --data <out> --out
  <folder> --only 0|1|2`.
- **On foot** (`scripts/person.gd`, `crew.gd`): one thing is carried at a time, in the hands: a can, a wheel, the water
  bottle; the boot keeps them. Small finds (tape, a patch kit, jars, notes) go in the pockets.
- **The houses** (Adrian: "to be able to enter houses, to find things"; `scripts/house.gd`): 65 of this village's, each
  with its real walls and its real door (`tools/stops.py` -> `stops.json`: one floor, a door on its long side, a way to it
  from the road). Its roof goes and its rooms are seen from above, the walls toward the viewer cut low; in the LiDAR one
  stands in them. Rooms and furniture are made from the house's size, the same at every visit; what is in the chests,
  sideboards, cupboards, wardrobes and drawers changes with each game. Amber in the LiDAR: not searched yet.
- **The petrol station** (`scripts/station.gd`): a model of ours by the main road, there is none in the real place. No
  power: a hand crank, 5 l at a time, into the car or an empty can; each pump has 5 to 15 l. A shelf to search.
- **Ready for two, played by one**: a person is told what to do (`ask`) and all changes to the world pass through
  `crew.act(who, what, arg)`, words and numbers alone, so a partner's could come over a network. There is no network yet.
- `scripts/shape.gd`: things built once for both views (coloured from above; with their edges for the LiDAR).
- **The sounds** are made, not recorded (`tools/sounds.py` -> `sounds/`; `scripts/sound.gd` blends them). Off at the start;
  **M** turns them on and off (Adrian: "take the sound out for now, so I can concentrate").
- **From the seat** (Adrian, of a picture from *Jalopy*: "could we make the LiDAR look like the inside of the car, show
  the speed etc.? extend the LiDAR view?"; `scripts/cabin.gd`): the LiDAR's window looks out of the car: pillars,
  mirrors, a wheel that turns, the needles on its dashboard. From above, the needles are in the corner.
  **Look round** (Adrian: "I want to be able to look 360 degrees in it"): the mouse (or the right stick) turns the head
  all the way, through the side windows and the rear one, over the seats; **C** or the right button: ahead. Driving on,
  the eyes come back to the road by themselves after 2.5 s; standing, they stay.
- **The LiDAR's window** (Adrian: "could we add the game's LiDAR view in a window... as a first person view, to
  complete what one sees?"; `scripts/lidar.gd`, `shaders/lidar_*`): the same place from the driver's seat, in the
  game's two looks. No longer a window (below). The houses are painted-map's own (`houses3d.py`: the
  walls, roofs, windows and doors of the picture), with the fences, the trees as points and the relief out to 1.5 km;
  what the car is about to hit turns amber, then red.
  Its data: `drive/tools/lidar.py`, after `pack.py` (no Blender, seconds).
- The data: `drive/tools/render.py` (painted-map's own `scene.py`, unchanged, drawn several ways from one scene; needs
  a Python with `bpy`), then `drive/tools/pack.py` -> `drive/data/<place>/`, then `lidar.py`, `painted.py`, `relit.py`, `stops.py`
  (two minutes in all). The loop the car drives by itself: `DRIVE_LOOP="x,y x,y ..."` for `pack.py`. Neudorf's render took two hours on 4
  cores and some 8 GB of memory: it is drawn in pieces, kept in `parts/`, so a render that was stopped goes on where it was.
  `DRIVE_PARTS=top`: only the two heights from straight above (a minute and a half). The streets' cables are left out of those: they stop no
  car, and too thin for 0.25 m a step they threw their shadow as a row of stripes.
- **One place** since 30 Dec (Adrian: "take Neudorf out, and the hairpins, we no longer work on them"): the game opens in all of Magura. The data of the other
  two are in git's history (commit d723205: `drive/data/neudorf`, `drive/data/magura`; `-- --place res://data/<it>` opens them again). What only they had, the
  LiDAR, the drone and the archive's map, is in the code, asleep until the large place has it. The hairpins' fine picture was made by `looks/strip.py`,
  then `STRIP_WHOLE=1 looks/strip_join.py`.
- **All of Magura** (29 Dec 2026, Adrian: "make the game load the squares while driving"): 6 x 7 km, too large to be held at once
  (`scripts/wide.gd`). The picture is in squares of 76.8 m: those round the screen, and those it will show in 2.6 s, are read on other threads and laid one
  a frame, those left behind let go (some 12 to 16 at a time). Each has its own ground and what hides the car (`shaders/square.gdshader`). Heights,
  surfaces and what stops a car are in blocks along the roads. A square not yet rendered (the first 152 at 0.05 or 0.07 m, since 30 Dec at 0.1) is seen soft (0.4 or 1.5 m a dot), the car always
  over it. From above alone: no LiDAR, drone or archive there yet.
  Its data: `looks/road_plan.py` (which squares), `looks/road.py` (Blender; some days for all 1178, of use at any stop), then `tools/squares.py` ->
  `drive/data/magura_sat/`, run again whenever more are rendered: only the new ones are packed.
  The demo's zone is rendered anew (from 31 Dec) with painted-map's `decay-houses`, whose tall grass is the same as the ruins': 408 squares, some 1.6 km across the picture, the village in the middle; the 198 squares round them were left out (1 Jan). The houses' other stages: `tools/stages.py` writes which houses, how ruined, which squares; `looks/road.py` draws them with `DIORAMA_DECAY_FILE=<stage>.json ROAD_ONLY=squares.json ROAD_UNDER=0`, a folder a stage.
  Grass less than 1 m tall hides nothing of the machine (`TALL` in `tools/squares.py`).
  The nearest zoom there is 384 m across the screen, dot for dot on a 4K screen; the farthest 1200 m (F6 tells the metres; WIDE_NEAR, WIDE_FAR). From some 800 m on the squares are
  read at half their size (`most` in `scripts/wide.gd`), so that five times as many take little more memory. `trials/zoom.tscn` checks it.
- **The river** (1 Jan 2027, a trial in the gorge below the village): `O` makes it rise to a flood in 24 s, or fall; `F8` sets the machine by it, and back.
  Its physics is reckoned once, outside the game (`tools/flood.py`: the shallow water equations on the render's own ground, at 2, 20, 70 and 160 m3/s; 90 KB);
  the game passes between the four (`scripts/water.gd`) and the squares draw it where it stands over the ground in the picture, behind the trees too
  (`watered` in `shaders/square.gdshader`). Over 1.2 m deep it slows the machine and pushes it along; a change goes down the valley at 28 m/s. `trials/water.tscn` checks it; `--flow 0..3`, `--rise <s>` for films.
- **A place of one's own** (2 Jan 2027, Adrian: "make the ruins and the button"): the studio's tab Game map (painted-map, `studio.bat`) has **Render for the game**: the tiles of 1 km
  chosen on the map (the next point), their houses as they stand, in ruin, or under forty years of wood, at 0.2 or 0.1 m a dot. It runs `tools/game_tiles.py`: the land prepared by
  painted-map, the squares rendered window by window (`looks/road.py`; on Windows inside painted-map's portable Blender), all packed into `harta\game\<name>` beside the clone. Stopped, it goes on where it was;
  after the first window the place can be opened already. In the game `F9` goes round: the village, the dam, then these. They have no bunker, river, finds, nor houses to build.
  The same tab lists all the game's maps: entered (`--place`), shown, deleted; the village and the dam hidden (`harta\game\hidden.json`, read by `places()` in `drive.gd`). Made anew after deleting, a place begins a new game (`born` in `made.json`).
  `data/<place>/where.json` (`tools/where.py`): the name and the corners of the two that come with the game.
  Measured on 4 cores: 340 x 340 m (13 squares) at 0.2 m in 19 min: the land in 2, then some 4 min a window of up to 6 squares; some 6 GB of memory (the land of 6 x 7.5 km took 15 min). `trials/made.tscn -- --harta <folder>`. (`trials/lean.tscn`: the hull leans with the hill, no steeper.)
- **A map made tile by tile** (2 Jan 2027, Adrian: "I want to be able to do it by tiles... an unlimited number... each tile rendered separately";
  the studio's tab Game map, "For the game": tiles chosen on the map, more added while it works): `tools/game_tiles.py <painted-map> <harta> <name> --tiles <row>-<column>,...` renders tiles of 1 km, each by itself, and `tools/join.py` joins all there are
  into one place after each, in `harta\game\<name>`, so the map grows for as long as tiles are added. All share one origin, sun, colours and measures (`<name>/common`); painted-map throws its chance by
  the place on the map for them (`DIORAMA_FIT`). Two tiles of 250 m made so: the same houses on both sides of the join, the ground within 0.3 m, a few bushes different. A game kept goes on when tiles are
  added (`trials/grown.tscn`). Not tried yet: a tile of a whole kilometre, Windows.
- **Such a map is a place to play in** (2 Jan 2027, Adrian: "make the maps playable"): `tools/streams.py` takes each tile's streams and lakes from painted-map's data (`water.json`), and `tools/life.py <the map's folder>`,
  run by `join.py`, lays out the water at four flows (`f/`, in blocks; O makes it rise, F8 leads to it), the bunker with the parts near the beginning, and some five things to find a tile (`tools/tales.py`).
  A game begins where the studio's "Start here" says (`begin.json`), else on the road in the middle of the first tile. `trials/life.tscn` checks it.
- **The dam** (1 Jan 2027, where the demo is to begin): `F9` goes there from the village. Pecineagu, 96 squares at 20 cm a dot, from the dam to the ford
  1.3 km below it, with the real forest in the render (`data/pecineagu`, 31 MB). The gates answer once the machine has been by the house at the dam's end;
  then `O` opens or closes them from anywhere, and some 45 s later the ford, 0.1 m deep, is 3.1 (`gates`, `ford` in its `place.json`). What lies round the
  squares is drawn without Blender (`tools/faraway.py`). `trials/two.tscn` tries F9; `water.tscn` takes `-- --place res://data/pecineagu`.
- **The truck** (30 Dec; the game's vehicle for a few hours: "we stay with the truck"; now `--truck`. Adrian: "if we made the car larger... a utility truck that can carry materials and provisions?"; `scripts/truck_mesh.gd`,
  `truck()` in `hold.gd`): 6.9 x 2.3 m, 4x4, electric, no driver, an open bed. **B**: its bed empty, with provisions, with
  building materials: the heavier, the slower and the longer to stop. `--car` (the old off-road car, asleep), `--load 0..2` for the trials; `trials/truck.tscn` checks the keys.
- **The walking machine** (30 Dec; it is the game's vehicle since: "we go on with the spider". Adrian: "a machine with eight spider's legs, much larger...
  that walks over the ground like a spider", then "I want it larger... to pass over the houses"; `scripts/spider.gd`, `spider_mesh.gd`): some 40 m across its
  feet, the hull 13 m up and lifting itself over what is taller (23 m at most), four containers on its back (B); on its wheels wider than the village's lanes (4.1 m): it rolls on the grass beside them too. W S: on, back; A D: it turns on the spot;
  54 km/h empty, 47 with provisions, 36 with materials. No road is needed: two sets of four legs step in turn, each foot finds its own place, never on a house or a trunk, and a leg
  goes over a roof, not through it. A roof met with its belly stops it and is counted ("Houses damaged"), with rubble. Houses and trees come from `stand.bin`
  (`tools/squares.py`); its shadow is a small picture of its own (`shaders/walk_shade.gdshader`), on the ground only, not on roofs. `K` in `spider.gd` is its size.
  **Its load** (1 Jan 2027: "you take more, but you slip and sink more easily"; `--tons`): the heavier, the deeper its feet go in (a meadow 0.4 to
  2.6 m; the mud a river leaves, `mud_at` in `soil.gd`, up to 5.5, and on as it stands), the lower it hangs, the slower it starts, turns, climbs and draws its feet out, the sooner and
  farther it slips; the river pushes it less. Mud stays on its legs, dries, is washed off. The line at the top left tells it. `trials/load.tscn`.
  **Its containers** (1 Jan 2027: "the materials in containers... we leave one at a time and it empties bit by bit"; `scripts/crates.gd`, modelled by `tools/machine.py`
  as `cover`): four of 3.5 t (3 of materials). `B`: the hindmost is let down behind it, in the nearest free place; `V`: a full one within 30 m is taken up again
  (one that is begun stays, and emptied it folds up and is gone); `Y`: four full
  ones, for trying things. `I` by a ruin with a container within 70 m: the round drones carry from it until the house stands, a container a house (`NEEDS` in
  `houses.gd`); roads take from the nearest within 120 m or from those on board. Kept with the game, marked on the map. `trials/crates.tscn`; `--felled` for films.
  **The bunker and the parts** (1 Jan 2027: "the parts that change the machine will be at the bunker"; `scripts/bunker.gd`, `scripts/parts.gd`; where it stands: `data/<place>/bunker.json`).
  `F11`: before its doors, to try it at once; on foot, within 62 m of it, `E` opens it, `1` to `6` choose, `E` fits them (3.6 s, the machine crouches). Six parts, two worn at a time: tip fins
  (they open underground: it sinks half as deep), rock hooks (far fewer slips), sealed knees (fords 2.6 m, not 1.2), a larger skin (1,900 m from the hilltop, not 1,300, and with one
  container as far as without the part empty), a long aerial (hears from 1,500 m, not 900), strong motors (the load slows it half as much). Each is seen on the machine. What it wears goes with it from place to
  place (`user://machine.save`); a new game takes it off. The parts are upgrades
  made there as the game goes on (one more at progress 1, 2, 4, 6, 9, 12: a thing found 1, a house built 2, 8 parcels cleared 1, both places together); for testing all are free now: `FREE` in `bunker.gd`. `trials/bunker.tscn`, also with `-- --place res://data/pecineagu`.
  **Things to find** (1 Jan 2027: "it would be nice to find things on the road to collect"; `scripts/finds.gd`; what lies where, and its words: `data/<place>/finds.json`, six at
  the dam, four round the village). Each calls by its own letter in Morse. `L`: the machine stands still 2.2 s and learns from which side each call comes (3 to 11 degrees to
  each side, the nearer the surer; 900 m at most, a mast 1,600); listened to from a second place, the lines cross on the map (`Tab`). Within 45 m `E` opens it: a lost container is one more to
  build out of (`V` takes it up), the truck gives timber, a relay mast raised again shows every other thing on the map, the rest tell what happened. The scout sees them too. A click on one
  found, on the map: its words again. Kept with the game, which has now a file for each place. `trials/finds.tscn`, also with `-- --place res://data/pecineagu`.
  **Gliding** (1 Jan 2027: "only without cargo... to have wings like the flying squirrels"; `scripts/glide.gd`, `shaders/sail.gdshader`). `F`: with no container on
  board, on its legs, out of the woods and with a drop ahead, it crouches, leaps, spreads its legs, and a skin opens between them. `W` faster and steeper (to some 100 km/h),
  `S` slower, `A` `D` round, `F` again folds it. It cruises at 72 km/h, loses about a metre for six forwards, never climbs; near the ground it slows, lets its feet down each
  to its own place and walks on. At the map's edge it turns back by itself. Its shadow lies where the sun lays it. `F10`: to a hilltop, empty, for trying it. `trials/glide.tscn`.
  Q: on wheels, on legs (a trial; `scripts/rolls.gd`): standing still, the hull comes down on six wheels in 1.7 s, its legs lift off one by one, slide into themselves
  as a crane's do (33 m to 18) and lie along its sides, 4.2 s in all (`folds`: low; fins, steeper, is the other; `--rolling <fold> --yaw <deg>` for a picture); Q again: up. On wheels 90 km/h empty, 79 with provisions, 65 with materials, on grass half of it (slower than on its legs), and a third of the battery's use; houses
  and tall trees stop it, hedges and fences pass under it. It comes down only where there is room and no more than 45% of slope. `trials/rolls.tscn` checks it.
- **Its feet**: sharp points, as at first (four kinds of soles tried and taken out, 30 Dec, commit 59442ae). Why they do not sink is in the story (`docs/evacuation/STORY.md`).
  Its pointed feet go up to 0.8 m into soft ground, without a mark, and not into rock, scree or roads (`scripts/soil.gd`; `tools/firm.py <painted-map> <project> <place>` writes `firm.bin` from painted-map's rock map).
- **How it walks** (31 Dec): the hind foot first, one after the other when slow, nearly together when fast; its weight goes over the feet that stand before the others lift. On steep rock (`firm.bin` and the slope: `soil.gd`, `loose_at`)
  it goes slower and nearer the ground, feels for a hold before it stands on a foot, and now and then one slips: it slides a metre or two with some stones, the hull dips there, and it tries another place near, at most
  twice. Standing still it breathes, and shifts a foot every five to eleven seconds.
- **Birds** (31 Dec, a trial): walking among trees, now and then (14 to 34 s apart at the least, a grove once in 150 s) seven to fourteen pigeons or crows burst out of a crown, beat off to the side and come down in other
  trees 60 to 130 m on, their shadows on the ground under them; also when the round drones begin on a wood over a ruin. Two to four times their real size, by how high the view is, else they are not seen. `scripts/birds.gd`, `shaders/bird.gdshader`
  (the wings beat there): two draw calls while they fly, none otherwise; tried by `trials/birds.tscn`.
- **The forest** (`scripts/wood.gd`, trial `trials/wood.tscn`): 3,767 trees over the ground round the six houses, laid into the squares' pictures as they are read, over the untouched map; the game starts at its edge. The machine wades through it slowly (its battery stays infinite for now); no sprint and no wheels among the trees. X: the round drones open the old road; I: a house's yard; G twice: all as at the start. `--bare`: without it. Made by `tools/wood/`: `sprites.py` (60 trees rendered once in Blender, each with its shadow), `fit.py` (their colours after the old trees on the map), `forest.py <out.png> game` (where each stands; writes `data/magura_sat/w/`).
- **The scout, the census, the clearing plan** (`scripts/scout.gd`, `scripts/plan.gd`, trial `trials/plan.tscn`): the game begins at the forest's edge, by the first parcels (`--gate`: on the old road from Zarnesti, 1 km away). Z: the fast drone flies along the old roads and finds the houses; Tab: the map of what is known (a click on a house: this one first); P: the round drones carry out the clearing plan, parcel by parcel, those within 130 m of the machine; I: a house built one stage on, now only with materials on board (B); smoke rises from finished houses. All is kept in `user://magura.save`; a new game: Tab, then N twice. Trials and films neither read nor write it. For films: `--gate`, `--keys "1:Z 12:P"`. Over tall old woods the machine draws its feet in under itself (`spider.gd`: `tuck`), else its legs, stretched, held it back.
- **Sprint** (`scripts/sprint.gd`, trial `trials/sprint.tscn`, `--sprint <from>,<to>` with `--walk`): Shift, held, on open ground. The eight feet draw together in four pairs and it gallops, to 97 km/h (83 with provisions; with
  materials it trots, 65), for nearly three times the battery its walk takes. Among houses, in a wood, on steep ground or rock it goes on eight and says why.
- **Under the squares** lies the whole place at 0.4 m a dot (`mid.webp`, 3.4 MB, made by `drive/tools/mid.py <place>`; run it again when squares are rendered anew): what is seen while they are read, so that zooming shows
  no blurred squares; and a square just laid knows from its first frame what the others are told (`ALL` in `scripts/wide.gd`).
- **Shadows of clouds** (31 Dec, a trial): soft patches over some 30 % of the land, going with the wind at 7.5 m/s; what the sun lit grows darker and cooler, what lay in the shade hardly, the machine's own shadow
  pales in them. **K**: with, without; F5 measures them. `scripts/clouds.gd`, `cloud_at` and `clouded` in `shaders/place.gdshaderinc`: one look at a small picture a dot; tried by `trials/clouds.tscn`.
- **The houses, built again** (30 and 31 Dec, a trial with six by the crossroads): under young woods at first; **I** sends the two round drones round the nearest within 32 m, which fell the wood over it (some 30 s; `scripts/fell.gd`, `drive/tools/fell.py`: the trees that fall and where each stood), then builds its ruin a stage on (its foundation, walls and rafters, finished), **G** shows all as
  today or lost. Finished, the picture is today's map, dot for dot. `drive/tools/houses.py <painted-map> <project> <renders> <place>` cuts each house's patch from five renders of the same squares and renews the map's own squares there (then `lost.py` for them) by painted-map's
  `decay-houses` branch (`DIORAMA_DECAY_FILE`): its walls, 8 m round them, its shadow, its fences; between two houses a patch of both, so that their fence stands with the first finished. `scripts/houses.gd` lays them into a
  square's picture as it is read: nothing more is drawn. 143 KB a house for the three stages. `trials/houses.tscn` checks it. (`--houses 0..3`, `--build <s,s,...>` for pictures and films)
- **The roads, lost** (30 Dec, a trial. Adrian: "the roads... they no longer exist, they will appear bit by bit"): the map's roads lie under grass, bushes and a few ruts until they are mended.
  Nothing is rendered: `tools/lost.py <painted-map> <project> <place>` makes from a square's own pictures what lies there instead (`s/i_j_lost.webp`, 3 MB for the 174 squares with a road): the
  meadow's colour from beside the road, the grass from a few metres off, the shadows the road has, bushes copied from elsewhere on the map. X lets two round drones fall from under the
  machine (`scripts/balls.gd`, trial `trials/balls.tscn`): they follow the roads' lines in `place.json` and clear them to bare earth; with materials on the machine the second one lays the road behind the first.
  A charge is good for some 300 m, then they come back, are lifted in, charged, and go out again while there is an old road within 120 m; X calls them back. On bare earth the machine's wheels go at three
  quarters of their speed (`mark` in `scripts/wide.gd`, a picture of 64 dots a square: red mended, green cleared; not saved yet). A lost road drives as grass. G: lost, whole; `--roads whole`.
  Its look is made in Blender (`tools/machine.py`: the hull, the closed cargo module on its bed, the legs' pieces, the wheels, the round drones; their paint, rust, dust, mud and dark corners baked on
  pictures; out: `machine/`, 4 MB, read by `scripts/skin.gd`, lit by `shaders/machine.gdshader` with the map's sun and sky); the shapes of `spider_mesh.gd`, built in code, stay as the
  first look (key U, `--plain`) and as the hull's shadow. What it carries (B) is under the cover: told in words, not drawn. After a change: `python tools/machine.py machine 10 cover` (Python with bpy, numpy, scipy, pillow; which of
  hull, cover, leg, ball; under a minute each).
  `--walk "x,y x,y" --at x,y --shift s,s` for pictures; `trials/spider.tscn` checks it. The truck and the old car: `--truck`, `--car`.
- **All of Magura is rendered for it**, not only the strips along the roads: `PLAN_ALL=1 road_plan.py ...`, from the middle of the village outwards: 4020 squares.
- `trials/plain`, `drone`, `archive` and `now` were driven in Neudorf: they need its data back (above) until the large place has what they try.
- The check: `godot --headless --path drive --fixed-fps 60 -- --auto 100 -` drives itself round the loop and prints
  its top speed, bumps, time off the road and stuck; with a folder for `-` and a screen, a picture a second (`--echo`,
  `--seat`, `--look <degrees>`: from the seat, the head so; `--ram`: into whatever stands ahead). The car's troubles, one by one:
  `godot --headless --path drive --fixed-fps 60 res://trials/car.tscn` (each line ok or BAD; exit code 1 if any is).

## Notes

See [JOURNAL.md](JOURNAL.md): decisions, what was done, what is open. Read it first in every session.

Map data © OpenStreetMap contributors (ODbL); relief and colours contain modified Copernicus data; canopy height
© Meta and World Resources Institute (CC BY 4.0).
