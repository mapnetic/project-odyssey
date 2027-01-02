# Project Odyssey — journal

The running notes of the game: what was decided, what was done, what is open. Read this first in every new session,
then add to the log at the end of each one (newest last). Everything in this repository is in English; the
conversation may be in Romanian.

## Where we are (6 Dec 2026): a line drawn, starting again

Adrian, 6 Dec: the first prototype (the field team on the tiles round Arad, everything below dated 1 Dec) "does not
quite fit what I actually want to make": a line is drawn under it and we start again from zero. It stays in the
repository, set aside (`game/v1.html`), and nothing more is built on it. What holds from now on:

- **No tiles.** The map as a grid of renders is dropped.
- **The world is not decayed.** The scenes are painted-map's own renders of the land as it is today, with the realism
  at its most (the studio's diorama: Realistic, Fields: parcels from the satellite, Quality Best). The engine's decay
  option stays where it is (painted-map, branch `decay`), unused.
- **Always the latest painted-map**, which is the branch where its realism is being worked on (on 6 Dec `orbit`,
  86 commits ahead of `main`), not `main`: check which branch moved last before every render.
- **Flying will be part of the game.** The first thing built after the line is a test of that: a small 2.5D glider
  simulator (section "The flight test").
- **The game runs in Godot** (6 Dec, section "The game in Godot"): the flight test was built in the browser first
  (its three steps), then moved; the browser version stays as the reference and is not developed further.

## The flight test (6 Dec 2026)

Adrian: "part of the game will be that you can fly. So we make a test: a glider simulator. A pre-rendered scene of
Piatra Craiului in which the heights read correctly, a map of the thermals, and a glider with an engine; but the fuel
runs down, so it has to rely on the thermals to fly. It takes off and lands. A mini 2.5D flight simulator."

How (`flight/`, `tools/export_flight.py`):

- **One pre-rendered scene** of painted-map (project `glider_craiului`: 14 x 15 km round 45.54 N, 25.25 E,
  the camera from the north-west, 33 degrees down, 30 degrees wide, the real heights; the north-western wall across
  the picture, the Bârsa valley before it, Zărnești's plain on the left). The classic camera (a vertical picture
  plane), set by hand: `panorama.py lock` framed the area into the picture's top corner.
  **For now the relief alone** (Adrian, 6 Dec: "only the DEM for now, do not render everything: we only want to see
  the concept"): the engine's own quick relief render, 3840 px in 14 s (`export_flight.py --relief`). The full
  diorama (Realistic, parcels from the satellite) was started and stopped; the exporter takes it when it is made.
- **2.5D:** beside the picture the scene keeps, for every pixel, how far what it shows is, the ground's heights as
  drawn, the camera and the sun (checked at export: the heights read back from the picture's distances agree with the
  ground's within about a metre). The glider flies in real metres and is drawn
  by the same camera: faint where the picture's ground is nearer than it (behind a crest), its shadow laid on the
  ground where the sun's ray from it lands, a plumb line down to the ground under it (upright in the picture, as the
  picture plane is), its height above the ground beside it. The ground's height under the pointer; a heights' map
  (colours, a line every 100 m) over the picture.
- **The glider is drawn larger than life** (18 m of wing would be 2-4 pixels): at least 52 px of wing on the screen.
- **Trade-offs:** the camera is fixed (the scene is a picture): no chase camera; flying across the picture reads
  better than towards the camera or away from it; the zoom ends at the render's pixels.
- **Steps:** 1. the scene and the glider in it, steered freely (done); 2. the flight model (speed against sink,
  the turn's cost), the engine and its fuel, take-off and landing on a grass strip (done, below); 3. the thermals
  (from the relief, the sun and the land cover: sunlit slopes, rock and fields warm the air, woods and water do not;
  the wind rising on the wall) and their map as a tool (done, below).
- **The flight model (step 2):** the player sets a speed with the nose (up: slower, down: faster) and the glider goes
  to it trading height for speed and back (its energy is kept: a pull-up climbs, a dive sinks); the sink in still air
  is the polar's, `A v^3 + n^2 B / v` (A = 1.543e-5, B = 11.22, n the turn's load): best glide 1:38 at 105 km/h,
  least sink 0.67 m/s at 80 km/h, 1.3 m/s in a 50 degree turn (a circle of 49 m radius in 13 s); the airbrakes
  multiply the form drag by 6.5 (1:12 at 95 km/h). It flies no slower than 4% over the stall (65 km/h, more in a
  turn): no stall or spin is modelled. The air's own rise and fall is one function (`airAt`, zero for now): step 3
  fills it.
- **The engine and the fuel:** full throttle is worth 3.4 m/s of climb (2.7 net at 80 km/h); 20 litres, 14 minutes at
  full throttle: about 2300 m of climb in all, when the strip is at 693 m and the ridge at 2238 m. One climb to the
  ridge takes two thirds of the tank: after it the height must come from the air (step 3).
- **The strip, take-off, landing:** a grass strip 800 x 30 m on Zărnești's plain (x 7000, y 2300 from the area's
  centre, heading 60/240, 693 m; found as the flattest 800 m of meadow or farmland away from houses, inside the
  picture; it is not a real airfield). The glider starts on its north-east end; it lifts off by itself at 77 km/h
  with the throttle over 30% (13 s and 140 m at full throttle; 22 s and 240 m from a field's rougher ground). A
  touchdown holds when it meets the ground at 3.5 m/s or less, banked under 15 degrees, under 144 km/h, on a slope
  under 9 degrees: on the strip or on any ground (a landing out; it can take off again from there). Otherwise it is
  a crash, and R puts it back on the strip. Landing up a slope with the airbrakes out needs the nose pulled up at
  the end. When it stops the flight is summed up (time in the air, the highest, the distance, the fuel).
- **The air (step 3)** is part of the scene: the exporter (`air_of` in `tools/export_flight.py`) works it out of what
  makes it move, and the game only reads it (`air` in `scene.js`; `airParts` in `flight.js`).
  - *The thermals:* the sun in the picture (245 degrees, 28 high) on each piece of ground (its slope against the
    sun, nothing in a cast shadow) times what that ground gives to the air (the project's `vegetation.npz`: rock
    wall 1, scree 0.95, settlement 0.9, farmland 0.8, meadow 0.6, dwarf pine 0.45, conifers 0.3, beech and oak
    0.22, wetland 0.1, water 0), gathered over 250 m. A thermal stands at each place warmer than all within 900 m,
    moved up the slope to the spur's top (where warm air breaks off), only where the picture shows the ground. Its
    core rises 1.2 to 4.2 m/s by its warmth; its radius is 160 m and 50 m more per m/s; it gathers over its first
    150 m and ends 900 m and 450 m per m/s over its foot, 3000 m above the sea at most. Here: 42 thermals; about
    3 m/s over Zărnești's plain (two within 1.2 km of the strip), 3.8 and 4.2 m/s on the wall's sunlit rock. The
    air between them comes down 0.3 m/s.
  - *The wind on the slopes:* 7 m/s from 300 degrees (square on the north-western wall), weaker on the valley's
    floor (30%; all of it from 60% of the relief up); its rise is 0.7 of its speed times the slope it meets (the
    ground smoothed over 150 m), fading with the height above the ground (to 1/e in 350 m): up to 2.9 m/s 150 m
    over the wall, down to -2.3 m/s in its lee.
  - *Kept simple on purpose:* the thermals stand still and do not change (no birth and death, no lean in the
    wind), and the wind lifts and sinks but does not carry the glider sideways (no drift, no crosswind on landing).
- **The air's map (T, on at the start)** is drawn into the picture, as the heights' map is: a yellow column up each
  thermal (its foot laid on the ground, its two sides, its top with the core's rise in m/s), a white ring where a
  thermal near the glider is at the glider's own height (the glider inside the ring: it rises), orange on the
  slopes where the wind rises (as it is 150 m over them), blue where it falls, an arrow for the wind as it lies on
  the picture's ground. The panel's "Air" says what the air does where the glider is (thermal, slope wind, lee,
  sink) and how much.
- **The bank stays where it is left** (changed with step 3: a thermal is ten minutes of circling, not ten minutes of
  holding a key): an arrow rolls it, the other arrow rolls it back and stops it level; pressed again it rolls on.
- **The instruments stand beside the picture** (a panel on the left, not over it: over it they hid the strip): speed
  and the speed set, climb, altitude, height above the ground, glide, heading, throttle, fuel and the minutes it
  lasts, the glider's state.

## The game in Godot (6 Dec 2026)

Adrian, after the flight test's three steps: "yes, let's move to it... so far so good". The game is now a Godot
project (`godot/`); its first content is the flight test, moved as it is.

- **Godot 4.7.2** (the latest stable on 6 Dec), the **GL Compatibility** renderer (an old laptop's graphics run
  it), GDScript.
- **It starts with a double click and no editor.** `odyssey.bat` updates the repository as before and then calls the
  game's own `start.bat`, which downloads Godot once (the Windows build from Godot's GitHub releases, about 85 MB,
  into `godot-engine` beside the repository's folder; the version is pinned in `start.bat`) and runs
  `godot --path godot`. For that the project needs nothing made by the editor: no `class_name` (the scripts are
  preloaded), no imported files (the scene's picture and grids are read as plain files; `.gdignore` in
  `godot/data/`), everything on the screen made in code from one scene with one script. Tried here: it runs from a
  fresh copy and writes nothing into the project's folder.
- **The scene's format** for Godot (`godot/data/<name>/`): `scene.jpg`; `scene.json` (the camera, the sun, the
  strip, the thermals, the wind, the grids' sizes); `depth.u16`, `ground.u16`, `ridge.u16` (raw 16 bit grids: the
  distance along each picture ray, the ground's heights, the wind's rise on the slopes). `tools/export_flight.py`
  writes both this and the browser's `scene.js` from the same numbers.
- **What moved:** the camera's sums, the flight model, the air, the strip, take-off, landing, crashes, the
  instruments' panel, the thermals' columns, the wind's arrow, the follow view, the clock. The same numbers as in
  the browser (checked by a trial, below).
- **The first shader:** the glider behind a crest goes faint pixel by pixel on the graphics card (a shader that
  reads the picture's distances: `shaders/behind.gdshader`); the browser read the drawn pixels back and rewrote
  them, every frame.
- **Not moved yet:** the two colour maps (the wind on the slopes in orange and blue, the heights) and the ground's
  height under the pointer: they come back as shaders.
- **Screens:** the window opens maximized; on a screen with scaled text (125%, 150%) everything is drawn that much
  larger (from the screen's dots per inch; `-- --ui <factor>` sets it by hand); the panel scrolls when the window
  is short. Tried here at 1600 x 900, 1920 x 1080 at 150% and 1366 x 720 at 125%.
- **Trials** (`tools/trials/`, run by the game itself with `-- --trial <file>`): `flight.gd` flies the model with
  no window and checks 29 numbers against their ranges (lift-off after 13.1 s and 139 m, climb 2.68 m/s, glide
  1:38, the turn's sink 1.33 m/s, the airbrakes 1:11.8, the tank 14.0 min, a thermal's core 2.96 m/s, circling in
  it +1.5 m/s, the wind on the wall +2.9 and -2.3 m/s, a landing on the strip, two crashes): all as in the browser.
  `look.gd` saves pictures of six moments (the strip, the whole scene, the climb, circling in a thermal, the glider
  behind the mountain, half over the crest).
- **Not tried here (it cannot be):** `start.bat` on Windows and the screen scaling on a real laptop: Adrian's first
  start is that trial. (6 Dec, after it: "it is fine like this".)
- **The cockpit view** (6 Dec; Adrian, with a screenshot of a 1988 DOS flight simulator: "could we make a first
  person window like this, basic, that looks like a DOS game, but showing in real time what the glider sees?";
  then: "so the big real picture stays the 2.5D map, and there is also a first person window"). So: the picture
  is the map, and a small window in its lower right corner is the eye (`scripts/cockpit.gd`; C or the panel's
  box turns it off).
  - *First made in the manner of those games* (flat-coloured facets of 120 m, 240 x 150 pixels shown large, a
    green head-up display; nothing of that game copied). Adrian liked having it ("this is really nice that we can
    have this"), then: "can we make the first person view less pixelated... maybe a 90s game is not what it should
    be". So the manner was dropped the same day; what follows is what stands.
  - *One land in both views:* the exporter paints the land seen from straight above (`land_of` in
    `tools/export_flight.py` -> `land.jpg`, 10 m per pixel over the whole ground grid, 3232 x 3151): every place in
    the colour of what covers it (the project's `vegetation.npz` in the engine's own class colours, the classes'
    edges wavy as the engine reads them; the relief's colours by height where it says nothing), lit as the engine
    lights the relief (the sun in the picture on the slope, the cast shadows). The cockpit view lays it on the
    ground: nothing is lit in Godot, the light is in the paint, the same as in the big picture.
  - *The ground* is one smooth surface, every 2nd of the ground's heights (60 m; 565 000 triangles, built in
    0.2 s at the start), each square cut along the diagonal that climbs less (crests stay whole). Beyond the
    scene's edge: flat land to the horizon. Drawn at the screen's own pixels, edges smoothed (MSAA 4x).
  - *The air:* a sky paling to the horizon; the land paling into the horizon's colour from 5 to 70 km.
  - *In it:* the airstrip (pale, mown in bands: the roll reads by them), the thermals within 6 km as columns of
    yellow hoops 300 m apart (shown with T, as on the map), and over the view in white: a heading tape, the
    speed, the height above the sea, the climb, the nose's mark.
  - *The eye* is the glider's place and its heading, pitch and bank; at least 2 m over the surface (it is
    coarser than the ground the glider stands on).
  - Tried here in eight moments (on the strip, the climb, circling at 50 degrees of bank, behind the mountain, on
    final 1.5 km before the strip, along the wall), at 1600 x 900 and at 1366 x 720 scaled 125%.
  - *A window as a desktop's windows are* (Adrian: "make the first person window so that I can resize it and move
    it around, like Windows windows"): a title bar ("Cockpit view", a square button, a cross); dragged by the
    title or anywhere in it; resized by its edges and corners (the pointer shows which), no smaller than
    220 x 160; a double click on the title or the square fills the picture and back; the cross closes it (C or
    the panel's box opens it again); it stays inside the picture; the wheel over it does not zoom the map under
    it. The view is drawn at whatever size the window has (the eye's angle top to bottom stays 60 degrees). Where
    it was left is remembered between starts (`user://cockpit_window.cfg`; not under a trial). The banner moves to
    the picture's foot when the window covers its place. Tried by `tools/trials/window.gd` with a mouse that is
    not there, at 100%, 125% and 150%.
  - *Open:* close to the ground the land is soft (10 m per pixel: no grass, no trees, no houses standing); the
    settlements are flat red; the display over a large view stays small; no sound.
- **Next in Godot** (when it runs on his laptop): the two maps as shaders and the pointer's height; then what Godot
  was chosen for: sound (wind, the vario's beep, the engine), haze and cloud shadows, more scenes joined along the
  way, saves, a gamepad.

## The final render in the game (7 Dec 2026)

Adrian, with one of painted-map's realistic dioramas (fields as parcels, woods, houses): "now, I am just asking,
don't do anything: how possible is it to make the first person view look like this, but in first person?
basically to look like the final 2.5D render". The answer given, in three levels: (1) from altitude, very
possible: the same final scene rendered once more looking straight down and laid on the relief, the same trick as
the painted land, with the real render in place of flat colours; (2) low down it needs trees and houses standing in
the cockpit's world, a large step of its own; (3) identical to Blender in free flight: no. The recommendation: do
level 1 when the full scene is rendered, treat the standing trees and houses as a separate later step. Adrian: "do
your recommendation".

- **The scene is now the final render.** `glider_craiului` rendered by the studio's diorama at its most realistic
  (Realistic, Fields: parcels from the satellite, Quality: Best; Cycles, 16 samples, 3840 x 2160; painted-map's
  `orbit` at 0862bb5, not decayed; the settings as the studio sets them, environment variables: README, "The
  scene"). The sun: 15 July, 09:30, from 96 degrees, 37 high (the engine's own choice: the clearest relief, from 35
  degrees up). 3 003 338 trees, 33 885 houses. 32 minutes on this machine's four cores, no graphics card (the
  scene 14.5 min, the render 17, the finish 0.6); it used nearly all of its 13.3 GB.
- **In the game:** `tools/export_flight.py` without `--relief` takes the diorama's picture, its mist pass's
  distances, its mesh (now every 20 m: 1501 x 1459 heights) and its sun. The picture's distance against the
  ground's heights: 4 m apart at the median (the trees' tops). The air worked out again: 38 thermals (15 of 3 m/s
  or more: the sun is higher and the plain's fields warm), the wind's rise on the slopes as before. The strip
  stayed where it was (7000, 2300, heading 60): it lies on the fields north-east of Zarnesti.
- **Trials:** `flight.gd`: all 29 numbers as they should be (the circling's climb is now measured against the
  thermal's own strength: the thermal by the strip is 3.6 m/s here, the climb 2.2). `look.gd`: the nine moments
  looked at (the glider on the strip, behind the mountain, before the wall).
- **The land from above (for the cockpit view), what was found:**
  - painted-map already renders a prepared scene straight down: `DIORAMA_ORTHO=<metres>` in `scene.py` (its
    orthophoto probe of 15 Nov: "the Blender render made a photograph and laid on the DEM"). Nothing in the engine
    had to change; nothing was pushed to it.
  - The diorama's preparation leaves out what its camera does not see (trees and houses behind a crest or out of
    the picture: 47% of the scene's ground box is seen). From the seat the glider looks everywhere, so the land is
    rendered from **a second project** (`glider_craiului_top`): the same area's data under a camera 60 km south
    and 154 km up, looking down at 64 to 74 degrees, the whole detail ground (31.3 x 30.4 km) in its picture,
    prepared at 7680 px (the trees kept as in the scene: a pixel is 4.5 to 7.5 m on the ground in both), with
    `DIORAMA_SUN=09:30` (the scene's own sun). 2 940 237 trees, 58 319 houses (all of them); 23 minutes.
  - That whole scene does not fit in this machine's memory (killed at 13.3 GB). `tools/land_render.py` renders
    the land in squares, each by a Blender of its own from a copy of the scene holding only the trees in and near
    the square (the ground, the houses and the rest stay whole; a tree's look comes from its place, so it is the
    same tree in every square). A trial at 33 m a pixel (six squares of 512 px, 10 minutes): 8.9 to 9.6 GB at the
    most, the squares joined with no seam.
  - `export_flight.py --land <project>` joins the squares (one fades into the next where they lie over each
    other), gives them the scene's own finish (the air and the grade `post.py` adds to a render, measured on the
    scene's raw render against its finished picture as one linear change of colour: it follows the picture within
    4 of 255), cuts the land to the game's ground and into pieces of 4096 px at most; the cockpit view lays each
    piece on its part of the surface. Checked: the land lies on the relief where it should (its light against
    the relief's own shading: best at no shift).
- **The land rendered in full, and in the game:**
  - 4.2 m a pixel (a scene pixel's own ground near the middle of the picture), 3 x 3 squares of 2688 px, 16
    samples: 543 to 726 s a square, 96 minutes in all on four cores, 9.5 GB at the most (240 000 to 537 000 trees
    in a square; 2 x 2 squares of 3840 px would have held a million and come too near the 13.3 GB).
  - Exported: 7159 x 6960 px in four pieces (16 MB of JPEG in the repository; about 200 MB as textures, read in
    0.6 s at the start). The far flat land beyond the scene takes the land's mean colour.
  - Looked at from the seat (pictures, a software renderer under a virtual screen): over the valley at 2300 m
    facing the eastern side of the ridge, before the north-western wall, climbing from the strip, on final to
    the strip, 60 m over the fields. From a few hundred metres up it reads as the map does: the woods' grain,
    the limestone, the meadows, the villages' roofs, the parcels, the roads, the cast shadows. No seam between
    squares or pieces. At 60 m the ground is soft (a pixel is 4 m, stretched), and the houses and trees are flat:
    in the picture, not in the world. On the strip the seat sees the strip's own flat green and the mountains.
  - Trials: `flight.gd` all 29 as they should be, `window.gd` all 14, `look.gd` its nine moments.
  - `tools/land_project.py` makes the second project (the data copied, the camera written): tried, it writes the
    very camera used.
- **Open:** not run on Adrian's laptop (a real graphics card, Windows: four textures of 3612 x 3512, about 200 MB
  of its memory); low flight wants trees and houses standing (the separate step, not asked); the land's file size
  if more scenes come (16 MB each at this sharpness).

## The map as a whole: an RTS view (7 Dec 2026, the flight's view)

Adrian, before the first chapter: "let's work on the map as a whole... a beautiful scene, people can zoom... I'd
like a map as in the RTS games... like StarCraft 1 to start with, or Age of Empires... the detail not only in front
but kept over the whole surface of the map... the detail the same. What do you think?" (Read as: not a panorama in
perspective, whose detail is near the camera and thins towards the horizon, but the land seen obliquely with a
parallel camera: every pixel the same ground everywhere, scrolled and zoomed as an RTS map is.)

What was found:

- painted-map already had this camera, made for the first prototype's tiles (Adrian, 1 Dec: "all from the south
  looking north, a little oblique, not straight from above"): `map3d/diorama/tile.py`, an orthographic camera
  looking north 60 degrees down (`DIORAMA_TILE` in `scene.py`, `prep.py` and `post.py`, about 20 lines), on the
  branch `decay` only. The latest realism is on `orbit`, 6 commits past where `decay` left it (rounds 20b to 20d
  on 7 Dec, now 73e78f1): the camera would have to be brought onto it, on a branch of its own.
- The squares are only how it is rendered (as the land from above was: rendered in squares, joined without
  seams); the player sees one map. Not the first prototype's grid revealed sector by sector.
- The cost, here (four cores, 16 samples, about 10 minutes for 7 million pixels): the whole Piatra Craiului scene
  (30 x 29 km) at 2 m a pixel about 15 000 x 13 000 px, 5 hours; at 1 m a pixel four times that. A map of 10 x 10
  km at 1 m a pixel about 2 hours. At 1 m a pixel a house is about 10 px, a tree 5 to 8: Google Earth from a few
  hundred metres, not Age of Empires' close view.
- In the game: the map read in pieces at several sizes as it is scrolled and zoomed, the glider drawn by the
  parallel projection (simpler than the perspective one), a minimap in a corner.

**The trial** (Adrian: "yes, start the trial"): painted-map's map camera brought onto the latest `orbit` (73e78f1)
on its branch `claude/magical-davinci-5b946l` (23d4788: the decay branch's camera lines without the decay, and the
roads given the map's own pixel width); `tools/map_trial.py`. One window of 2 x 2 km at Zarnesti's eastern edge
(the town, the railway, the halls, the fields of the strip; middle 6600, 2300 in glider_craiului's metres), 60
degrees down from the south, the sun of 09:30, Realistic with the parcels from the satellite: 19 493 trees, 1 374
houses.

- 1 m a pixel: 2000 x 1732 px, 11 minutes (the scene 4.5, Blender 6); 2 m a pixel: 1000 x 866 px, 4.5 minutes.
- **The same detail everywhere**: it reads as an RTS map. At 1 m the houses have their roofs' shapes and a side
  seen, the trees one by one, the streets, the railway, the halls. At 2 m, enlarged to the same scale, it holds
  from afar but goes soft and grainy close up: the difference is in the deepest zoom.
- Close up the large fields are flat blocks of colour (painted-map's side, its realism rounds).
- Not tried yet: mountains (this window is flat), another angle, the squares joined, the game's map viewer.

**The angles** (Adrian, with a StarCraft II picture: "I'd like the map a bit more oblique... the 2.5D standing out
more... in StarCraft it seems more oblique"): one window of 2 x 2 km at Zarnesti's south-western edge (the town's
edge, the meadows, the wooded slope towards Piatra Mica; middle 3600, 1800, the ground 700 to 1770 m), rendered at
60, 45 and 35 degrees down, 1 m a pixel, 8 to 9 minutes each.

- Lower, the land stands up: at 35 the houses show their walls, the wooded slope and the knoll have a volume; at
  60 it reads as a map. 45 is between. Lower also squeezes the land from front to back (the 2 km window 1732 px
  high at 60, 1414 at 45, 1147 at 35) and hides more behind high ground (a 1000 m rise hides 0.6, 1, 1.4 km).
- Much of StarCraft's look is its nearness (a building hundreds of pixels), which a map of kilometres cannot have:
  at 1 m a pixel a house stays about 10 px whatever the angle.
- Small white patches over the meadows: the clouds in the sky (DIORAMA_CLOUDS=sky, a plane 700 m over the highest
  ground) crossed by the camera's rays from above. For the map: DIORAMA_CLOUDS=0.
- The large meadows are plain at 1 m a pixel (painted-map's side).

**35 degrees chosen** (Adrian: "35... let's see"). A window of 2 x 2 km round La Om (2223 m, the ridge's highest,
-3000, -1450), 35 degrees down from the south, no clouds: 9 minutes.

- It reads strongly in relief: the crest across the picture from south-west to north-east, the south-eastern
  slope in the sun (alpine meadows, dwarf pine, limestone), the north-western side in shade (the 09:30 sun from
  the east), its woods and valleys seen.
- Claude had said the north-western wall would hide behind the crest seen from the south. It does not: the ridge
  runs south-west to north-east, so the view meets it slantwise. Worked out on the relief (the ground of 3 x 3 km
  round La Om, a ray from each 20 m towards the camera): hidden from the south 0% at 60 degrees, 1% at 45, 8% at
  35; from the south-east 1, 15, 36%; from the north-west 0, 1, 19%; from the west 0, 2, 16%. From the south the
  wall is seen sideways (a band of grey along the crest), not face on.
- Close up the alpine meadows are smooth and the limestone patches soft (painted-map's look, made for posters seen
  from far).

**The map in the game** (Adrian: "yes, start" to Claude's proposal: a map of about 6 x 6 km between Zarnesti and
the ridge's north-eastern end, 35 degrees, 1 m a pixel, rendered in squares from one preparation; in Godot shown as
in an RTS: the edges, dragging, the wheel, a minimap; the glider on it the step after).

- `tools/map_render.py` and `godot/scripts/rts_map.gd` (M); `tools/trials/map.gd`, 21 checks, all pass.
- The map: 7 x 7 km of ground (middle 3900, 2000 in glider_craiului's metres), 7000 x 4015 px, 790 488 trees,
  6 735 houses; 57 minutes (the preparation 5.5, four squares of 3584 px at 12-13 each); 7 MB in two pieces. The
  squares join: their overlaps differ by less than 0.2 of 255 on average (2-3 of 255 per pixel: the render's
  grain).
- Two faults found on the way, both in how the engine is told what to prepare, both fixed: (1) painted-map's
  `prep.py` took its ground from all the telephoto camera sees (31 x 15 km for this map, so the ground maps at 4 m
  a pixel instead of 2): now only the ground under the window and 400 m round it (painted-map 70c1878, on its
  branch). (2) The first full render came out with its two near corners without detail: from 10 km the telephoto
  camera, fitted to the window's width at its middle, did not see the near side (nearer, so wider): the engine
  prepared none of it. Now the camera stands 40 km off (13 degrees wide, nearly parallel) and its view is widened
  till all the ground prepared is in it; rendered again (an hour more).
- What it shows: the ridge's north-eastern end with its limestone and the gorge, Zarnesti whole (its streets,
  roofs, the river, the railway and its halls), the fields east of it, the hills to the north. Close up (2 screen
  pixels for one of the map's) the houses read one by one; the river is a grey band.

**Using the map** (Adrian: "you made that StarCraft-like map but we never got to use it"). So far it is only a
picture: nothing is on it, not even the probe, and the flight waits while it is open. The map and the flight share
one frame (both projects' origin 45.54 N, 25.25 E), so a place in the flight is a pixel of the map by map.json's
formula, exactly. Claude's proposal (not built):
- **The probe on the map** (the first step): its mark with its heading, the line it has flown, the strip, the
  thermals (with T); a key to centre on it; the flight going on while the map is open (real time, as an RTS), the
  cockpit view a small window over the map.
- **A click on the map: a target.** The place picked stands in the cockpit view as a mark, with its distance and
  bearing on the instruments, and the eye can lock on it (the target lock: following a point from above). Later the
  same click: the autopilot's waypoints, the capsules' drop zone, the places to scan.
- **Later:** the console's tactical screen (the places scanned, the wrecks of earlier probes, the signal's shadows
  in the valleys).
- Its limit: 7 x 7 km of the 30 x 29 km flown; out of it the probe is off the map (an arrow at its edge). A larger
  map: about an hour of rendering per 7 x 7 km at 1 m a pixel, or four times the ground in the same hour at 2 m.

**The probe and the target on the map, built** (Adrian: "yes, start with 1 and 2"). `rts_map.gd`, `main.gd`,
`cockpit.gd`:
- The flight goes on while the map is open; the cockpit view's window stays over the map (the picture and the
  panel under it are not drawn). The map's own scrolling by the arrows and W A S D is gone (those keys fly the
  probe); it moves by the window's edges and by dragging. The map takes only its own keys (M, Esc, Home, 0, + -, F).
- On the map: the probe (a mark pointing its way at its height, a dashed line down to its place on the ground, its
  height above the ground), the way it has flown (a point every 25 m, at its height and faintly on the ground), the
  strip, the thermals' feet with their rise (T), an arrow at the edge when the probe is out of the view, the probe
  and the target on the small map, the probe's state in the upper right corner. F follows the probe (zoomed in to
  1 screen pixel a metre if the whole map is shown); dragging or the edges stop it.
- A click on the land: the target (a right click: none). The place is the ground under the pointer: the eye's ray
  through that pixel, followed down from 3500 m in 4 m steps to where it first meets the ground, then halved to it.
  It shows as a pin in the picture and on the map (with the distance), as a pillar of light 400 m tall and a ring on
  its place in the cockpit view, with a diamond and the distance on the view (an arrow at the view's edge when it is
  out of it) and a mark on the heading's tape; on the panel: how far and which way, and the glide it needs (green to
  1:25, amber to 1:38, the glider's best, red beyond or below it).
- G: the cockpit view's eye kept on the target, as the glider flies and turns (it comes round at 8/s); a drag of the
  view frees it, a double click frees it and looks ahead. Without a target G says how to pick one.
- `tools/trials/target.gd`, 24 checks (the map's formula for the probe, the click's round trip and that nothing
  nearer the eye hides the target, the lock within a degree, within three while turning); the map's trial now
  checks that the flight goes on. All the trials pass.

**The map as the flight's view** (Adrian: "can we drop the original map and go to this new one by default? with the
glider and everything showing"). The first picture (the oblique render the glider flew in since 6 Dec) is gone from
the game; the map as a whole is what the flight is flown on, from the start. `rts_map.gd`, `main.gd`,
`scene_data.gd`, `map_piece.gdshader`; `behind.gdshader` removed.
- Everything the picture showed is on the map now: the glider as a model larger than life (its wing at least 52
  px), banked and pitched; faint behind a crest (the land between it and the map's eye followed along the eye's
  ray, at seven points of the model: the panel says "behind the mountain"); its shadow where the sun's ray from it
  meets the ground; the plumb line and its height; the way flown; the strip; the thermals as columns from foot to
  top with their rise, and the white ring at the glider's height; the wind. The map follows the glider (F; a drag
  or the window's edge frees it); M: the whole detailed map, again: back to the glider.
- **Beyond the 7 x 7 km map**: the scene is 30 x 29 km and the glider flies all of it. Round the map, the cockpit
  view's land from above (4.2 m a pixel) laid on the ground's heights in the map's own projection (cells of 120 m,
  drawn far to near), so the view goes on to the scene's edges and the wheel zooms out to the whole land. The two
  did not match at first (the map darker and more saturated: means 75, 84, 41 against 86, 95, 73): the land round
  it is tinted to the map's colours and the map's outer edges fade into it over 150 px; the seam no longer shows.
  It is coarser close up (4 m a pixel against 1 m), and its trees and houses are flat. A larger detailed map would
  cost about an hour of rendering per 7 x 7 km at 1 m (or four times the ground at 2 m), if wanted.
- The start in the air (A) moved onto the map: over the ridge's north-eastern end at 900 m above the ground,
  heading 200 towards a spur where the wind rises (about 1.4 m/s).
- The game no longer reads `scene.jpg` nor `depth.u16` (written still, for the browser version); the map's pieces
  are read at the start instead (about 150 MB on the graphics card: to be seen on Adrian's laptop, with the cockpit
  view and the land round the map drawn at the same time).
- Trials: `map.gd` rewritten (30 checks: following, the wheel, M, the edges, the small map, behind a crest, beyond
  the map, the whole land), `target.gd`, `console.gd`, `window.gd`, `look.gd` moved to the map. All pass.

**The whole country at this detail?** (Adrian: "so doing the whole country at such a high resolution would be
impossible..."). Claude's estimate, from this machine's times (four cores): Romania is about 238 000 km².
- At 1 m a pixel (the map's 49 km² an hour): about 4 900 hours, some 200 days without a stop; about 35 GB.
- At 2 m: about 1 200 hours (50 days); about 9 GB. At 4.2 m, as the land from above (870 km² in 96 minutes):
  about 440 hours (18 days); about 4.5 GB.
- Not impossible: the squares are independent, so rented machines in parallel would cut the time to days (some
  hundreds of euros, a rough guess). The game would then load the pieces round the glider as it flies (one
  continuous land to the player, not a grid of tiles to look at).
- Claude's advice: not the same detail everywhere, as flight simulators do. The whole country coarse (cheap), a
  corridor along the game's way at 2 to 4 m (700 km x 20 km at 2 m: about 3 days here), 1 m only where something
  happens (airfields, towns, the chapters' places), region by region as the game grows. Not decided.

Adrian: "do you want us to go back to the grids? and render the squares one by one?". Claude: yes in how it is
made, no in what the player sees. The map is already rendered in squares (four of 3584 px; the land from above in
nine), and their joins do not show. What was dropped on 6 Dec was the map as a grid of renders the game stood on.
Here the squares would be only how it is made: more of them, one by one, the game loading those round the glider,
one continuous land on screen. The risk is where two separate preparations meet (each its own satellite gain, its
own trees); painted-map already takes one gain for all (`DIORAMA_S2_GAIN`, made for the first prototype's tiles).
Claude's proposal (not started: a render of about an hour): one more 7 x 7 km block beside the map, south-west
along the ridge (the main crest and the north-western wall, where the glider soars on the wind), made as a separate
preparation with the same gain, to see whether the join holds; then the game loading the pieces as it flies.

**The second block, west along the ridge** (Adrian: "yes, start the south-west block"). On the map's grid it is
the block west of the first (`maps/-1_0`; its window 6872 px west, 128 over the first, on the same picture plane):
the main ridge from its north-eastern end to past La Om (2238 m), the strongest thermal on the crest (4.2 m/s);
the ridge's south-western tail would be the block under it. 45 minutes (the preparation 5, four squares at 9 to
11), 1.16 million trees, 8 MB. Rendered with the first block's satellite gain (8.23; its own 7.02).
- The game reads the map as blocks now (`maps/<col>_<row>/`, the first one's window the frame), lays each where its
  window is and fades it into the block drawn before it over their overlap; the small map shows all of them; M
  shows them all. `map_render.py` takes `--window` and `--gain`.
- **The join:** over the 128 px they share, the colours' means are the same (71.5, 80.0, 41.6 against 71.1, 80.0,
  41.8) and the trees are the same, tree for tree. The rock is not: painted-map places the rock's small forms (the
  needles, the blocks, the gullies) from each preparation's own middle, and measures the rock's hue on each
  preparation's ground (the first block's paler and yellower). A pixel differs by 10 of 255 on average (2 to 3
  between the squares of one preparation). In the game, faded over the 128 px, no line shows at 0.5, 1 or 2 screen
  pixels a metre; at 2 the rock there is a little soft.
- Open: for many blocks, painted-map could place the rock's forms in the project's own metres and take one rock hue
  for all (as it takes one gain), so the blocks match as the squares do. The game holds both blocks on the graphics
  card (about 300 MB): for more, it would load the blocks round the glider as it flies.
- Map trial: 32 checks (the block beside the first, a flight on it, beyond both); all the trials pass.

**Higher up, a wider view?** (Adrian: "but if we are much higher, can we see a panorama like that over a larger
area, without stutter?"). Claude: yes, and it is what makes the whole country possible. The screen has the same
pixels whatever it shows, so the higher the eye, the coarser the land it needs: 1 m a pixel near the ground, 2, 4,
8 ... m further up (a pyramid of levels, as map and flight programs do; every level a quarter of the one under it,
all the coarser ones together a third more than the finest). The whole country at 64 m a pixel is about 58 million
pixels, as much as two of the 7 x 7 km blocks. Drawn this way a frame costs the same for 7 km or 300 km of land;
what can stutter is reading the pictures while flying, so they are read in the background, coarse first, then
sharpened. The game already does it inside the scene (the graphics card's mipmaps: zoomed out to the whole 30 x
29 km, it draws small copies). Claude's proposal (not started): (1) the map zooming out by itself as the glider
climbs; (2) a test of a coarse level over a much larger region round Piatra Craiului (Bucegi, Fagaras, Brasov),
for the map from high up and for the cockpit view's horizon (beyond 30 km it now fades to nothing).

**Everything as seen from 5000 m?** (Adrian: "what if we make the map at 5000 m? everything at 5000? the same
quality? can we do all of Romania?"). Claude: from 5000 m, with an ordinary field of view (about 60 degrees), the
eye takes in about 6 km across; on the laptop's screen that is 3 to 4 m a pixel. So the map at about 4 m a pixel
looks from there as the 1 m map does (shown on a picture of Zarnesti: the 1 m render shrunk by four, standing in
for a 4 m render, against the 1 m one; the same from afar, soft close up: the houses run together). All of Romania
at 4 m: about 440 hours here (the rate of the land from above: 870 km2 in 96 minutes at 4.2 m), some 18 days, or
about a day with twenty machines; about 4.5 GB. Not the same quality close to the ground: there, 1 m blocks only
where the game flies low (airfields, landing places, the chapters' places). What it would also take: the data for
every area fetched and prepared (some 275 areas of 30 x 29 km, a pipeline to build), the colours made one across
them (the gain, the rock), and the game loading the pieces round the glider as it flies. Not decided.

**The 4 m level round Piatra Craiului** (Adrian: "yes, do the 4 m test round Piatra Craiului"). A window of 24 x
24 km on the same picture plane as the blocks, holding both with room round them: the ridge whole, Zarnesti, the
Barsa's villages, the Rucar-Bran pass's northern side, the Magura's hills. 6000 x 3441 px at 4 m a pixel.
- **The time:** 77 minutes on four cores (the preparation 25, twelve squares of 2048 px at 2 to 5.5); 3.0 million
  trees, 29 877 buildings; 6.5 MB. About 450 km2 an hour: twelve times the ground of a 1 m block in one and a half
  times its time. All of Romania at this rate: about 530 hours, some 22 days here, about a day with 20 to 25
  machines; about 2.8 GB (more than the earlier guess of 440 hours: the preparation weighs more on a large window).
- **The colours:** with the blocks' gain it came out a little bluer and paler than them (by 3 to 5 of 255; the
  engine sizes and shades the trees and the rock on what it sees of the whole window). `tools/map_match.py` fits it
  to the 1 m blocks over the ground they share (each channel a line, on both pictures blurred to the same scale):
  the means over the blocks the same afterwards (66.7, 76.1, 36.6), a blurred pixel's difference from 7.1 to 6.0.
- **In the game:** a level under the blocks; the game draws coarser under finer, the blocks' outer edges fade into
  it, and beyond it the land from above as before. The note says which map is under the pointer ("a coarser map
  here: 4 m a pixel"). From high up (the whole map, the view from 5000 m) it looks as the 1 m map does; at a screen
  pixel for 2 m of ground it is soft (the houses specks, the trees a texture), where the 1 m blocks are sharp. No
  line where the blocks end, at any zoom. The graphics card holds all three now (about 400 MB): to be seen on
  Adrian's laptop.
- Map trial: the coarse level holding the blocks, a place on it off the blocks, beyond every map. All the trials pass.
  Pictures sent.

**From what height would the cockpit view look as the map does?** (Adrian: "the FPV: from what altitude would it
look the way the map looks now?"). Claude, for the cockpit view full screen on a 1080 px tall screen (60 degrees
top to bottom: a screen pixel 0.97 milliradians), looking down 35 degrees as the map does (an FPV drone's wide lens
on HD video gives about the same): the map at 2 m a screen pixel (the zoom the game starts with) is the view from
about 1000 to 1200 m above the ground; at 1 m (the most detail) from 500 to 600 m; at 4 m (the 4 m level, seen
wide) from 2000 to 2400 m. But the cockpit view does not look so at those heights today:
- Its ground is the land from above at 4.2 m a pixel: as sharp as the map only from 2000 to 2400 m up; at 1000 m
  twice as soft, at 500 m four times.
- The map's picture cannot be laid on the cockpit view's ground: it is rendered obliquely from the south, the trees
  and houses seen from their side, wrong from any other way. The cockpit view needs a render straight down (the
  trees from above, their shadows) at 1 to 2 m a pixel.
- Perspective: the view sharp at its foot and softer towards the horizon, where the map is the same everywhere; the
  trees and houses painted flat on the ground (the map's have their volume), little seen from 1000 m.
- A glider here flies mostly 300 to 1500 m above the ground (100 to 300 m along the crest): for the cockpit view to
  look as the map does there, 1 to 2 m a pixel. A render straight down at 2 m of about 15 x 15 km round the ridge and
  the strip: some 2 hours here, about 56 MB on the graphics card compressed, laid over the 4.2 m ground as the map's
  levels are. Under about 300 m (and for a drone at tens of metres) pictures are not enough: the trees drawn in 3D
  from the data already exported for the LiDAR view (2.6 million, each with its height and crown), as flight
  simulators do. Offered: a comparison picture (the cockpit view from 1000 and 2000 m beside the map).
- **The comparison** (Adrian: "yes, make the comparison picture"): the cockpit view full screen (1620 x 1058 px)
  looking north 35 degrees down at Zarnesti's western edge, from the height at which a screen pixel in its middle
  is 1, 2 or 4 m of ground, beside the map at that zoom, the same place in the middle. At 2 m (the game's zoom):
  1000 m above the ground; the town, the roads, the houses as specks all read, softer (the ground's picture
  enlarged twice), the houses and trees flat where the map's have volume and shadows; the cockpit view paler and
  yellower in the fields, greyer in the forests. At 4 m: 1780 m above the ground; nearly the same detail, the
  difference mostly the colour and the trees' volume. At 1 m: 560 m above the ground; the cockpit view plainly
  blurred (four times), the map sharp. As reckoned: today's ground holds from about 1800 m up; lower down it wants
  the render straight down at 1 to 2 m. A cheap step seen: the cockpit view's colours matched to the map's (as
  the land round the map already is). Pictures sent.

## Flown by the mouse, the thermals left out (8 Dec 2026)

Adrian: "let's make the glider's control a simpler one with the mouse... exactly like in War Thunder... and I'd like
it to be somewhat more versatile... we drop the thermals (at least for now)... is that ok?". Claude: yes; for a game
of exploring, going where one wants matters more than a glider's soaring, and the thermals can come back as a
challenge or a sensor's layer later.
- **V: flown by the mouse**, as War Thunder's mouse aim. The cockpit view fills the picture, the game holds the
  mouse; the eye looks where the aim points (a ring in the middle, the horizon level) and an instructor flies the
  glider after it (`glider.gd`, `step_aim`): it banks towards the aim, up to 70 degrees but only as steeply as its
  speed allows without a stall, level once the aim is ahead; it climbs or dives towards the aim's angle, up to 60
  degrees, but never so steeply up that the speed falls to 3 m/s over the stall, nor so steeply down that it passes
  the never-exceed; just off the ground it climbs out to 30 m whatever the aim. The right button looks round, the
  wheel zooms (to 4 times), the arrows move the aim too, G sends it to the target (the aim turned to it, the height
  the player's). V again or Esc: the mouse back, the map. The keys' flight stays as it was.
- **More versatile:** the engine climbs about 4.3 m/s (it was 2.7), the tank lasts an hour at full throttle (it was
  14 minutes), the take-off roll about 100 m.
- **The air left out:** `main.gd`'s `AIR := false`: no thermals, no wind on the slopes, nothing of them drawn, no
  box for them; the scene's air and its code stay (true brings them back; `flight.gd` still checks them).
- `tools/trials/mouse.gd` (29 checks) and all the trials pass. Pictures sent.
- Not done: the map view has no mouse flight (its mouse moves the map and picks the target); a "fly there" order on
  the map (a click, and the glider goes) would be the map's own way. To see on Adrian's laptop: the feel (how fast
  the aim moves, how quickly the glider follows).

## The aim kept near the glider's way; the view from behind tried and left (8 Dec 2026)

Adrian, having tried V (at first he flew on with the arrows: V, or its box in the panel, starts it): "it is ok... but
it is not like War Thunder... the flight... I mean I can still move the camera 360 degrees... you know what I
mean?". The eye was the seat's, looking where the aim pointed, and the aim went anywhere: the mouse turned a camera
all round while the glider came after it slowly out of sight (a glider turns about 20 degrees a second). It read as
looking round, not as flying.
- **The glider seen from behind**, as in War Thunder: a model of it (a 15 m motor glider, white, its nose, wing
  tips and fin top red, a dark canopy, its wheel; built of rings in `cockpit.gd`, lit by a sun of its own from the
  north-west that lights nothing else), banked and turned as it flies. The eye 30 m behind it on the aim's line and
  5.5 m over: the glider in the middle, a little low, the aim's ring over it.
- **The aim kept near the glider's way**: 45 degrees round from its heading at most and 30 up or down from its path;
  as the glider turns, the aim is pulled round with it. Pushed to the side the mouse holds the glider in its
  steepest turn and the eye turns with it; it no longer wanders round on its own. The right button still looks all
  round (round the glider now).
- The seat's view stays for the keys' flight (V off). `mouse.gd` checks the glider seen, the eye behind it, the
  aim's limits and its pull round (36 checks); pictures sent.
- **Back to the seat's view** (Adrian, the same day: "let's go back to first person view... I don't like 3rd
  person"). The eye in the seat again, looking where the aim points; the aim's limits kept, made 35 degrees round
  and 25 up or down so the nose's mark stays in the view (the view is about 80 degrees across beside the panel).
  The model and the view from behind stay behind `BEHIND := false` in `cockpit.gd` (for a replay, or the map, one
  day). `mouse.gd` checks the eye in the seat and the new limits.
- **The horizon tilts in the turns** (Adrian: "yes, make the horizon tilt in the turn"). The head is turned in the
  seat towards the aim, the seat banked and pitched as the glider is (as the keys' seat view already was): the aim
  stays in the middle and the horizon leans as the glider banks (its right side up in a right turn). The nose's
  mark is drawn as the wings lie in the view. Looking into a steep turn at the aim's limit, the nose goes out of
  the view's foot, as it would from a real seat. `mouse.gd` checks the tilt (40 degrees banked: 40 tilted).
- **Smoother** (Adrian: "fly with the mouse, I don't like it... it's too choppy, the plane moves too abruptly").
  Measured: the bank went at once to 3 times the aim's offset (an aim 30 degrees aside: banked 65), at 110 degrees
  a second, starting and stopping in one step (thousands of degrees a second, a second); the hand's tremble of 3
  degrees rocked it 9 degrees each way, and the horizon with it. Now the roll and the path each ease towards what
  is asked (closed in 0.5 and 0.6 s), no faster than 45 and 20 degrees a second, and those rates gather and fall
  away at most 120 and 60 degrees a second, a second: no jolt. The bank is twice the aim's offset (60 at most): an
  aim 30 degrees aside, banked 40, on it in 3.5 s, no overshoot; a 90 degree turn in 6.6 s; the tremble of 3
  degrees: 1.6. At the lift-off the nose is pulled up at once, and the wheel brushing the ground in the first two
  seconds is not a landing (it took off and touched down again each step).

## The probe: a balloon, propellers, a glider's wings (8 Dec 2026, under discussion)

Adrian, offered a first mission (find probe 44): "wait, not quite like that... I'd go for my probe being like the
probe in the documentary with the alien world... to have a hydrogen/helium balloon and propellers... and to be able
to both glide and fly at a fixed point [hover]... what do you think? now, if it moves too slowly it's boring... I
think it's hard to find a comfortable zone". (Probably Alien Planet, 2005: its probes Ike and Leo.)

Claude's view: yes; it suits a game of exploring better than the glider alone, and the speed is solved by giving
the probe two speeds rather than one middle one.
- **Hovering** is what exploring wants: stop over a place, look round, scan it, come down anywhere (no strip
  needed), go up again. The balloon holds it up for nothing (no fuel), so it can stay out a long time.
- **Two ways of flying, one probe:** the balloon full, it floats (0 to about 35 km/h on its propellers, climbs or
  sinks on its gas, stops dead where it is: for looking, scanning, landing); the balloon drawn in (pumped into its
  tanks, or the envelope folded along the body), it is a glider (80 to 220 km/h, as the glider flies today: down to
  gain speed, the long glide across the valleys). The change takes a few seconds. The rhythm is the fun: up slowly
  and quietly on the gas, looking; then the gas in and the long fast glide to the next place; then the balloon out
  and the hover there. Slow when looking, fast when travelling, the player choosing.
- **It is real:** underwater gliders (Slocum) fly so, changing their buoyancy to sink and rise and their wings
  turning it into forward way; hybrid airships (Airlander 10) lift by gas and by their hull's shape; aerobots of
  that kind are proposed for Venus and Titan. A probe built so is believable.
- **Against boredom besides:** the time already speeds up (1x to 8x, the panel); a "fly there" from the map can come
  later.
- First step proposed: the hover in the flight as it is (a key: the balloon out, the probe slows to a stop and
  floats; the mouse steers, W S its propellers, up and down by the aim; the key again: the gas in, it noses down and
  glides), its speeds in constants easy to change, to find on the laptop what feels right. The probe's look (the
  balloon over a body, the propellers, the wings) after. Waiting for Adrian's word.
- **Is it viable? (Adrian: "would it be scientifically viable? such an aircraft does not exist yet").** Not as
  one machine; its parts each exist. Phoenix (UK, Andrew Rae, 2019: 15 m long, 120 m3 of helium, wings) flew
  indoors by changing its buoyancy alone (an air bag inside, filled by a pump to sink, emptied to rise, gliding
  forward between); JPL's Venus aerobot (a balloon within a balloon, helium pumped between them) flew to 1 km over
  Nevada in 2022; Aeroscraft's Dragon Dream (2013) compressed helium into tanks to grow heavy; underwater gliders
  do it every day. What is hard on Earth: the air is thin, helium lifts about 1 kg a cubic metre (a 30 kg probe
  needs some 30 m3, a balloon of 4 m across), and going fast means drawing the balloon in, so compressing its gas:
  30 m3 to 200 bar is some 4.5 kWh, about 18 kg of today's batteries, too much for a small probe. Claude's
  proposal: real physics everywhere but one assumption (light tanks and a store of energy from a future agency, as
  science fiction allows one), and its cost kept as the game's resource: drawing the gas in spends energy, the sun
  gives it back while floating, so the fast glides are rationed (a few per charge). The alternative, all of today:
  the balloon always out (a hybrid like Phoenix), 0 to 60 or 80 km/h, the distances crossed by the time sped up.
- **The mother probe and its drones** (Adrian: "or variant 2 [all of today, the balloon always out] and the
  mother probe has high-speed drones that it launches?"). Claude: better than the one assumption; all of it is
  today's, and it gives the two speeds by two machines. Precedents: Ingenuity scouting ahead for Perseverance on
  Mars (the slow one and its fast scout, 72 flights); the US Navy's airships Akron and Macon (1930s) launching and
  taking back their small Sparrowhawk planes on a trapeze; DARPA's Gremlins drones caught back by an aircraft in
  flight (2021). The play:
  - **The mother** (the balloon, the propellers, a few wings): slow (0 to about 60 km/h), hovers, lands anywhere,
    stays out for days on the sun; the big sensors (the LiDAR); the home, and what the player grows attached to
    (probe 45, repaired rather than replaced). Flown as today's mouse flight, slowly.
  - **The drones** (two or three carried, a few kilograms each): fast (150 to 250 km/h), short (20 to 30 minutes
    of battery, charged again aboard), launched for a quick look ahead: they find, the mother follows (on its own,
    to the place marked, while the player flies the drone). A drone can be lost (a crash, its battery out far
    away): fetched by the mother, or gone (few of them): the stakes.
  - Today's glider flight and mouse flight become the drone's (an electric motor, a battery): nothing built is
    lost; the mother's flight is the new part.
  - First steps offered: the mother's slow flight and hover; then a drone launched from it and flown back to it.
- **Step 1 done** (Adrian: "yes, start with step 1"): `probe.gd`, the mother probe, what flies at first. Up to
  60 km/h on its propellers (full ahead in about 25 s, Space to a stop in under 6, the propellers off to floating
  still in about 15); it turns where it stands (25 degrees a second); up and down on its air bag up to 3 m/s, and
  its height held when nothing asks; a ceiling of 3000 to 3600 m (the envelope full); it sets down anywhere flat
  enough (its autopilot eases the last 40 m to 1.2 m/s) and rises again; it breaks on a slope flown into. The
  battery: about 3 hours at full ahead, the sun filling it while it floats (and at half ahead it gains). By the
  mouse: it turns to the aim; the aim up or down 20 degrees, the quickest rise or sink; level, its height held. On
  the map an airship (a white envelope, red fins); the panel says Propellers, Battery, Mother probe, "Full ahead
  to it" (the time to the target). D: the glider instead, D again: the mother (the drone's launch is step 2).
  `mother.gd` (29 checks); the old trials fly the glider.
- **Back to the plane; a quadcopter from it** (Adrian: "meh... I don't know if I like it... honestly it was better
  with a kind of airplane, and if I want to investigate something I send a quadcopter... I somehow see it better
  that way"). Claude: agreed; it keeps the two speeds (the glider far and fast, the quadcopter close and slow) and
  both machines are plain today's: a light plane carrying small drones is done (the Gremlins above; small drones
  launched from aircraft in flight, the Altius-600 from a Black Hawk helicopter in 2021). What is assumed: that it
  is caught back in flight (Gremlins did it with a C-130; here near enough is enough, D). The airship left aside (it
  stays in git, d22f341). Done: `quad.gd` (in place of `probe.gd`), the glider flown at first again, two quadcopters
  aboard:
  - D in the air: one out, 12 m under the glider (on the ground: beside it), and it is flown; the glider circles
    over it on its own, 300 m round it, at the height it had (its throttle as the height asks). The cockpit view is
    the quadcopter's camera (held level on its gimbal), and the glider is seen in it, circling.
  - The quadcopter: up to 65 km/h (still again in about 4 s, with Space in 2), turning where it stands (90 degrees
    a second), up 5 m/s, down 4, its height held; by the mouse it turns to the aim and rises or sinks by it. It
    sets down anywhere not too steep (the last 15 m eased to about 1 m/s) and rises again.
  - Its battery: 25 minutes hovering, less flying fast (a third more at full ahead); empty, it comes down where it
    is and is lost; flown into a slope, broken and lost: the glider flown again, one fewer aboard. R: two again.
  - D again within 500 m of the glider and 150 m under it: back aboard, charged there (6% a minute). Too far: the
    panel and a message say how far.
  - On the map the quadcopter is drawn (four arms, the rotors, the front two red) and the glider beside it.
  - `quad.gd` (31 checks); the other trials fly the glider as before.

## War or exploration? (8 Dec 2026, under discussion)

Adrian: "I keep thinking, and it is hard for me not to make a game about war... the terrain looks good... but
something about exploration would be more to my liking... but I think it [war] would catch on more... no idea".

Claude's view: exploration at the core, with the stakes that make war games catch on.
- The genre's appeal is not the game's. War games are many and made by large studios (Total War, Company of Heroes,
  Arma, WARNO); a small one is measured against them on units, AI and balance. An exploration game with this land
  has far fewer rivals.
- The land is what is unique here. In exploration it is the content, looked at all the time; in war it becomes the
  ground under the units, and the hard work (units, combat, AI) is all outside what is built.
- Adrian's ideas keep coming back to exploration (the field team at Arad, the probes on a silent Earth, the world
  beautiful as it is, not ruined, the waters going down). A game worked on for months or years has to please its
  maker; one made only for the market is the one most often dropped.
- The moment: a war game in the Carpathians, with the war in Ukraine so near, is hard to strike the right tone in.
- What war games give that can be borrowed: stakes (a danger, a mission, time running, choices with consequences).
  Exploration without stakes is a walk; with them, tension (This War of Mine: war without combat; Subnautica,
  Outer Wilds, The Long Dark: exploration with danger).
- Ways in between: (1) **reconnaissance**: fly and observe, never fight; find, report, choose what to tell (the
  map, the target, the LiDAR view, the planned thermal, sound and radio layers are reconnaissance tools); (2)
  **mountain rescue**: a walker missing on Piatra Craiului, a few clues (where last seen, a phone's signal, a
  thermal trace), the weather turning, time running (Salvamont: very Romanian, and the ridge is one of its busiest
  places); (3) **the empty world with a danger in it**: the probes, the waters going down, with what can stop the
  player (the weather, the fuel, the probe failing, a place one does not come back from).
- What comes next technically (a larger map, zooming out with height, loading the pieces round the glider, the
  lines of sight, the target) serves either; the choice blocks nothing now. Offered: a short mountain-rescue mission
  on today's map in about a day (someone missing, clues, the glider searching, the find marked), to feel
  exploration with stakes rather than think it through. Not decided.

## A settlement game, or terraforming? (8 Dec 2026, under discussion)

Adrian, brainstorming the game's purpose: "a terraforming game would work too... or building settlements? we make it
without houses and a house appears one at a time?"

Claude's view: both fit what is built. The map as a whole is the view settlement and strategy games use, and the
flight stays as the way to explore, scout and carry. What the pre-rendered map allows:
- **The real houses, one at a time.** The map rendered twice, with and without its houses (painted-map has no switch
  for that, but the houses can be left out of a scene the way `map_render.py` already leaves trees out of each
  square). In the game each house is a patch of the picture with houses (its roof, walls and shadow) laid over the
  one without: it looks exactly as the map does now. Without the houses the streets, yards and plots stay: the
  village laid out, waiting to be built. Its limit: only the houses that really stand, where they stand (a
  settlement that grows into today's Zarnesti, Romania rebuilt house by house). painted-map's decay option (its
  branch `decay`: roofs damaged, fallen in) could give a third state: the ruin before the house.
- **The player's own houses, anywhere.** painted-map renders a set of houses (kinds, sizes, several turns) in the
  map's own camera and sun, with their shadows, as pictures with transparency; the game places them where the
  player wants, hidden behind a crest the way the glider is. Free, nearly as good: the shadow on a slope only
  approximate, and the trees where a house goes would need a clearing.
- **Terraforming** (the ground, the water, the forests changed) is the hardest with pre-rendered pictures: each
  change means that patch rendered again. The squares join without a seam, so a small patch can be; minutes on a
  server (it could show at the probe's next pass over it), heavy on a laptop alone (Blender and the data shipped
  with the game). Or real-time 3D, without painted-map's look.
- Claude's advice: settlements, the houses appearing one at a time, fit the map best; terraforming later or in
  part (planting forests, fields: things that can be laid over the picture). A small test: 2 x 2 km of Zarnesti
  without its houses, a click making one appear. Not decided.

**A world under water, the waters going down? Or a desert growing green?** (Adrian, working on the story, very high
level: "a world under water and the waters going down? or a desert world and vegetation appearing? how do you see
it?"). Claude's view:
- **The waters going down** is the easiest and the finest with the pre-rendered map. One render, today's land; the
  water drawn by the game over it from the heights alone: the ground's height under each pixel of the map is known
  (the eye's ray, followed down, as for a click), so a pixel whose ground lies under the water's level is water
  (deeper, darker; the land faint under the shallows; a wet band along the shore, drying as days pass). Any level,
  smoothly, in real time; basins closed by a ridge keep their lakes when the sea falls past their rim. For the
  flight: no thermals over cold water, the wind rising on the islands' coasts, the islands the only places to land.
  And it is Romania's own past: some 14 million years ago a sea (the Paratethys) filled the Transylvanian basin and
  the plains round the Carpathians, which stood out of it as islands; the salt of Turda and Praid is what it left
  when it dried. At Piatra Craiului: water at 1500 m leaves the ridge as a chain of islands; going down, the
  valleys, then Zarnesti's plain. The land that comes out could be bare of houses (rendered without them, the
  roads and fields too: painted-map has switches for those), settled as it dries.
- **A desert growing green** takes at least two renders of every area (the desert and the green), and some between
  them for growth to look real; painted-map has no desert look (that would be work in the engine). Growth itself
  can be a mask spreading over the picture (from the rivers outward), so it is possible, but dearer, and a fade
  rather than trees growing.
- Claude's advice: the waters going down (then the land settled); a test needs no render: the water's layer over
  the map with keys to raise and lower the sea. Not decided.
- Adrian: "even with water it would be hard to model the relief... or if the water is a sea, not flowing, it does
  not deform it so fast?". Claude: right, the relief needs no modelling. A sea going down does not reshape the
  mountains and valleys on any time a game covers: its waves work on the coast over centuries (beaches, mud, low
  cliffs), and flowing water carves faster but only locally (banks, small channels; a valley takes thousands to
  millions of years). So the relief stays the real one, and the water is only a level; the coast's details are
  colour laid over the picture, not shape. What does change, really: the land comes out bare (silt and mud, the
  trees dead: weeks to months under water kill them, salt water sooner), then grass in a year or two, shrubs in a
  few, forest in decades. Both of Adrian's ideas in one: the waters go down, then the land greens. A first version
  needs no new render: a tint over the same picture (grey-brown silt, the forests grey: dead), fading back to the
  real colours as the years pass; later, a render without vegetation for the bare stage. The rivers flow in
  today's beds once the sea is gone (they are in the relief and in the render already).

## The veiled air: why the LiDAR (8 Dec 2026, set aside)

Adrian, for the lore: "I thought that in reality the real visibility [is very poor] (fog, a volcanic eruption or
whatever) and that is why the LiDAR is used."

Claude's view: yes, it gives the LiDAR a reason and the quadcopter a job; but the veil has to be the right kind,
or the LiDAR is as blind as the eye.
- **Fog and ash blind the LiDAR too:** a LiDAR's light is near infrared (905 or 1550 nm). Fog's droplets (1 to
  20 micrometres) and volcanic ash (micrometres to millimetres) are larger than that and scatter it about as much
  as daylight: in thick fog a LiDAR sees a few tens of metres, as the eye does. What sees through fog, cloud and
  ash is radar (SAR, millimetre waves), coarse and colourless. Ash would also wear out propellers and engines (it
  grounds aircraft).
- **A fine haze does not:** particles smaller than a micrometre (smoke, or the sulphuric droplets of a far
  eruption) scatter the visible light strongly and the infrared far less; cameras in the short-wave infrared see
  through haze, and a LiDAR also times its own pulse and keeps only the return from the ground. Under such a haze
  the eye sees some hundreds of metres, the LiDAR several times that.
- **A real precedent, and it fits the story:** Laki, Iceland, 1783: a fissure eruption of eight months, and over
  Europe a "dry fog" for the whole summer (the sun dim and red at noon, written about by Benjamin Franklin). An
  eruption far away (Iceland, or the Campi Flegrei), the haze over Romania, and nothing broken here: the world
  whole, as the premise wants ("no ruins, no catastrophe"). Why the sky is veiled can be part of the mystery
  (before the people left, or after?).
- **Thick fog as a place, not the weather:** fog lying in the valleys at dawn, where even the LiDAR is blind: a
  hazard, and a reason to wait or go round.
- **In the game:** the colour picture (the cockpit view, the probe's camera) fades in the haze beyond some hundreds
  of metres, yellow-grey; the LiDAR view stays clear to its range, so it becomes the main sense in flight. The
  quadcopter's job follows: down close, under the haze, to see in colour what the LiDAR shows only as shapes. The
  big map: the ship's picture from before the haze (taken while it approached), so what has changed since is
  not known: another reason to go and look.
- First step offered: the haze in the cockpit view (fog in Godot's environment: cheap, it runs on the laptop), its
  thickness in a constant to try; the LiDAR view left clear.
- **Set aside** (Adrian: "we drop the idea, because we would lose the main character: the beautiful rendering"). The
  render stays the game's main character, seen clear and far. The LiDAR keeps the reasons it has in reality, which
  hide nothing: it sees the ground under the trees, through the gaps in the leaves (as it found the Maya cities and
  Angkor's under the forest), it measures the heights exactly, and it works by night.

## The render as the main character (8 Dec 2026, under discussion)

Adrian: "ok... what I want, the main character... the 2.5D render... how on earth do we make it look good and be
usable?"

Claude's view. The render is beautiful at its own scale (the 1 m blocks: every tree, the houses, the paths), but
today it is the background behind the flight, and the eye goes to the cockpit view, where the land is the picture
from straight above laid on the heights: the weakest look the game has. The main character is behind the scenes.
- **The render as the high drone's camera, the main screen.** A parallel camera 35 degrees down from the south is
  what a high drone's oblique camera sees, and real aerial reconnaissance and mapping work so (oblique photographs
  taken at fixed bearings and joined into a mosaic: Pictometry; the 45-degree view of Bing and Google Maps). In
  the lore the station joins the drone's oblique pictures into this map; the player spends most of the time on it.
- **Looking good:**
  - Never enlarged past its pixel (2 screen pixels for each at most, as now), never shrunk to mush; closer than
    that is the probe's job (the LiDAR): zooming past the limit means sending a probe there. The bible's split
    (colour above, LiDAR below) is the same as the render's limit.
  - Alive, at little cost, over the still picture: cloud shadows drifting with the wind (the most effect for the
    least work), the day's light (the render's 09:30 graded towards evening and night; at night the LiDAR layer
    takes over, as Act II wants), water glinting, a single chimney smoking (a clue), birds.
  - A picture of heights under it: each pixel's place on the land (east, north, height), computed once from the
    ground's heights along the camera's parallel rays (what a click already does, for every pixel). With it: mist
    lying in the valleys at dawn, a slight parallax as the drone banks (the painting moves as if 3D, as 3D photos
    do; only small moves), what flies hidden behind a crest exactly, marks and scans laid on the ground in its
    perspective.
  - What flies drawn in its style, near its true size, with its shadow on the land (the strongest sign of height in
    a 2.5D picture), and the probe's LiDAR sweep projected onto the painting (the orange and red figures appearing
    on it).
- **Usable:**
  - The oblique view hides the ground behind the ridges (the north faces, the deep valleys): what is there drawn as
    an outline through the mountain, as strategy games do. Later, four renders at four bearings (north, east,
    south, west) and the view turned in steps of 90 degrees, as the old 45-degree maps: four times the rendering
    in painted-map, once the game proves itself.
  - The high drone flown on the map itself (where to go, a circle round a point, its height), as the bible's drone
    flies (smoothly, wide circles, no hovering); the probe's LiDAR as a window over the map, or the whole screen
    while a probe is flown.
  - The colour cockpit view becomes secondary (the take-off and the landing, a look round) or goes: the game's
    colour is the render.
- First steps offered: the cloud shadows drifting over the map; then the day's light; then the picture of heights
  (the mist in the valleys, the parallax). Waiting for Adrian's word on the main screen (the map, the drone flown on
  it; the cockpit view secondary).
- **Adrian's answer:** "I would do it so: we have the mother drone, which is a larger plane... for now it does not
  land... it flies at a considerable height... with the 360-degree camera it can see by LiDAR but also the 3D
  render from above (you said we can make it look better, I think?). The drone has probes that can be launched and
  they have LiDAR vision only, as they will come right down near the ground." Decided (in `DESIGN.md`): the mother
  sees both ways, colour and LiDAR, through its camera (the 3D view kept, as its colour camera, from high up); the
  probes LiDAR only.
- **The 3D view from 3000 m as it is** (pictures looking north 35 degrees down, and near the level): good already
  from that height (the render from above reads well at a distance). What is weak: the world ends some 15 km away in
  a flat grey band under a plain sky (the scene's land is 30 km across); the near forest soft (the picture from
  above is 4.2 m a pixel), the trees painted flat on the ground; the ridges soft (the surface every 40 m). Claude's
  proposals, the most effect first:
  1. The world's edge melted into the sky (only beyond the land the scene has: the play area stays clear, as far
     mountains look in any photograph), and a sky with a sun; later the real far mountains on the horizon
     (Fagaras, Bucegi) from a coarse relief out to 100 km or more.
  2. The 1 m renders (the map's oblique blocks) laid on the 3D ground where they reach, from the direction they were
     taken: the painting itself in the drone's camera, four times sharper, the trees with their sides; where the
     render could not see (behind the crests) the picture from above as now. Which ground the oblique camera saw
     is a running maximum along each column of the ground's heights: cheap, computed once.
  3. Cumulus clouds over the thermals at their base (3000 m: the mother among them), their shadows drifting on the
     land.
  4. The relief finer near the drone (30 m), the ridges sharp.
- **1 done** (Adrian: "yes, start with 1 and then 2"): beyond the scene, a ring of land carried on from its edge
  (its heights, then smoothed; its colours read from the picture there, then smoothed) melting into the horizon's
  colour within some 15 km (most of it in the first 5); the scene's sun in the sky, with its glow. On the way: the
  scene's "colour" (its land's mean) is in linear light, which made the old far plain dark grey; the edge's own
  colours are used now. The trials pass.
- **2 done:** where the map's 1 m blocks reach, the ground in the 3D view shows the painting itself: each point of
  the ground finds its pixel by the map's formula (the parallel camera 35 degrees down from the south), so from the
  mother's height the view reads as the map does, with relief under it (the trees with their sides, the paths, the
  village's roofs). Where that camera did not see the ground (behind the crests) or saw it at a graze (steep north
  faces, where one pixel smears down the slope), the picture from above, faded between the two by how far each row
  of the picture climbs over the ground in front of it (per 40 m, worked out once when the map is ready). The
  picture from above takes the painting's tint, so the two meet without a change of colour. On the way: a light
  band where two pieces of the map overlap (the "seen well" weight was applied once for each piece, so twice
  there); now the pieces are joined first and weighed once.
  What it does not do well yet: the painting was taken from the south, so from the east or the west the houses lean
  (their roofs and south walls laid on the ground a little south of them), and looking south the steep north faces
  are a patchwork where the two pictures meet (the picture from above lighter than the painting).
- **2b** (Adrian: "yes, do 2b and then the clouds"):
  - The painting weighed by the way the eye looks: wholly within some 40 degrees of the way its camera looked (north,
    35 degrees down), none at right angles to it. From the mother looking north the painting; looking east or west
    half of each (the houses lean half as much); looking south the picture from above. Each point of the ground by
    its own ray, so it changes smoothly across the view and as the mother turns.
  - The picture from above brought to the painting's colours place by place, not by one tint: every 80 m, the
    painting's colour over the picture's own (both their smaller copies, made already as their mipmaps: some 35 m
    round) where the painting saw the ground well; the 4 m map gives it beyond the 1 m blocks; behind the crests
    filled in from round about (averaged down to coarser grids and back up: pull-push); beyond the map, the map's
    tint. So the two pictures meet without a patchwork, and turning changes only the detail, not the colours. The
    land beyond the scene takes the same colours at its edge. It costs some 0.7 s once, when the map is ready.
  - The ring beyond the scene now reads the land's colours from those smaller copies too (it read the four pictures
    back from the graphics card, some 200 MB, at every start).
- **3 done: the clouds.** A cumulus over each of the 38 thermals, where a glider pilot looks for lift: its flat base
  150 m over the thermal's top (3150 m: the glider, and the mother for now, fly just under it, as gliders must
  keep clear of cloud), some 2.5 times the thermal's width across (about 2 km), nearly as tall, the stronger
  thermals the taller; a body, a ring of smaller puffs, a cauliflower top. Drawn as puffs of one lumpy sphere
  (subdivided three times, its lumps noise), each turned and stretched its own way and flattened onto its base by
  the shader, all in one draw (a MultiMesh: some 500,000 triangles, the land's own count); lit by hand in the
  shader: white on the sun's side, blue-grey in its shade, darker low down, grey under its base, bright at its edge
  against the sun (the silver lining), white from inside. Their shadows on the land worked out once, along the
  sun's rays through each puff, at every corner of the surface, and laid by the land's shader (the land keeps half
  its light there). Gone in the LiDAR view. Still: they do not move (the thermals stand still too); their edges
  are hard, not wispy; the map does not show them yet.

## A sharper 3D view (8 Dec 2026)

Adrian (a picture from 5926 m, looking north-east along Piatra Craiului to Zarnesti, the ridge's wall soft and
streaked, the land beyond soft): "can we get a better resolution?"

Claude's view. Four things make that picture soft; two can be helped now, two need more from painted-map:
- **The view drawn at fewer pixels.** On a weak graphics card the view steps itself down to keep 45 frames a second
  (no smoothing, then 0.8, 0.65, 0.5 of its pixels, stretched over the window), and a step found too slow at a
  window that large is not tried again. The laptop likely draws it at 0.65 or 0.5; nothing said so.
- **The land's shader read every piece of the map at every pixel** (six large textures, read with anisotropic
  filtering even where the piece is not), and the picture from above even where the painting covers it.
- **The pictures themselves:** from above 4.2 m a pixel; the painting 1 m, but only on what its camera (from the
  south) saw: the ridge's north-west wall, steep and facing away, is seen well by neither (one picture's pixels
  stretched down it: the streaks).
- **The relief:** the surface every 40 m (every 2nd of the ground's 20 m heights): the crest rounded.

Done now:
- The land's shader reads only the pieces under each pixel (their detail level from derivatives taken before the
  branch, so no line along their edges), none where the painting is not laid (looking south: none), and the
  picture from above only where the painting leaves some of it. The same picture, pixel for pixel; far fewer
  texture reads, so the laptop can keep more of its pixels.
- Anisotropic filtering at 16x (it was Godot's default, 4x): the ground seen at a slant (from high up, the whole
  view) sharper. (The software renderer the trials run on ignores it: to be seen on the laptop.)
- The view steps down below 36 frames a second, not 45 (a camera's view is fluid at 36; its sharpness counts more).
- When it is drawn at fewer pixels it says so, under the height: "drawn at 65%". Adrian can tell what his laptop
  does.
- Corrected on the way: the surface is every 40 m, not 60 (the scene's heights are 20 m apart now), and the colour
  field every 80 m.

For more: the relief at 20 m near the eye (step 4: the crests sharp; the whole at 20 m would be four times the
triangles, too many for the laptop, so finer only near); and from painted-map, renders: the oblique painting
also from the north (the north faces, the wall in Adrian's picture, and looking south), and the picture from above
at 2 m a pixel (four times the memory: the laptop's graphics share its RAM). Long renders: waiting for Adrian.

## The relief at 20 m, the clouds dropped; the probe dropped, the camera zoomed (8 Dec 2026)

Adrian: "yes, do the relief at 20 m round the drone; drop the clouds, they are too artificial....." Then, going
out: "do all the steps we discussed and make the map look as good as possible seen from above..... I also want to
add zoom to the mother drone's 360 camera; when you launch the probe from the mother I want it to fall towards the
ground and stop in a hover by itself when it is near ground level, or you can start it yourself whenever you want
on the way".

Done:
- **The clouds gone** (the cumuli, their shadows, their shader). Claude's view: he is right that they read as
  props; clouds that look real are volumes lit through (or impostors painted from real renders), and on the laptop's
  graphics neither is near. The sky stays clear, as the render's own day is.
- **The relief at 20 m round the eye.** The whole surface stays every 40 m (1.1 million triangles: four times that
  would be too many for the laptop); round the eye, 4 km each way, a second grid at every one of the ground's
  heights (401 x 401 corners), moved with the eye in steps of 40 m. Its mesh never changes: its shader reads the
  heights (the ground's own bytes, as a texture, nothing worked out at the start) and cuts each square along the
  diagonal that climbs less, as the whole surface's are (each square has two vertices of its own that go to one
  corner or the other). From 2.4 to 3.8 km it turns into the 40 m surface (the heights that surface has there, its
  cuts), so its edge is that surface's; the whole surface leaves out the square but for its outer 40 m, where the
  two lie as one (a finer edge meeting a coarser one leaves pixels uncovered: a dotted line of sky, seen and
  fixed). The crests are sharper and more broken, as they are; seen from 300 m over the ridge, the difference is
  plain, from 3000 m small. The eye, the strip and the target kept over both surfaces. Its cost on the laptop is
  to be seen (half a million vertices more, each reading a few heights); 0.1 s more at the start.
- **The probe dropped:** D in the air drops the quadcopter; it falls with its rotors folded (the glider's speed
  carried, then lost to the air; 32 m/s at most), and starts its rotors by itself when the ground comes near enough
  that it can stop 30 m over it (braking at 1.4 g at most), or wherever Space (or ↑) starts them; then it hovers.
  Falling into the ground, it breaks. Claude's view: it is how drones are let out of aircraft today (dropped,
  stabilised, then flown), and the fall is a moment to look at.
- **The zoom:** the wheel over the cockpit view zooms its camera (8 times at most), in every mode, not only flown
  by the mouse; dragged, the eye turns the finer.
- **The painting from the north** (the step discussed on 7 Dec). The map's blocks are rendered by a camera looking
  north, 35 degrees down. It sees the ridge's north faces and its north-western wall, the steepest, only edge-on
  or not at all, and there the 3D view showed the picture from above (4.2 m a pixel), soft and lit from straight
  over. painted-map's map camera now takes a heading (a 5th number in its `DIORAMA_TILE`, 0 or 180, committed on its
  branch `claude/magical-davinci-5b946l`, nothing else in the engine changed). One block of 7.4 x 7.4 km round the
  ridge (its crest over 1800 m all but the last half kilometre south) is rendered looking south, at the same sun
  and colours. The 3D view lays both paintings on the
  relief, each by how well its camera saw that ground and by how far the eye looks the way that camera looked:
  looking south over the ridge, the north one; looking north, the south one; looking down, shared out by how well
  each saw. Where neither saw, the picture from above, as before. A painting is lit as its camera saw it, so the
  shadows stay where the sun put them (the same sun in both).
- **The ridge's southern half at 1 m** (`maps/-1_-1`, south of `-1_0`): the blocks reached only to the ridge's
  middle. It is on the map (M) and in the 3D view.
- **Not done: the land from above at 2 m a pixel** (the third step discussed). Claude's view: for the whole scene
  it is 15 000 x 14 600 px, about 7 hours of rendering here (96 minutes at 4.2 m, four and a half times the
  pixels), and about 1.2 GB of textures on the laptop's graphics against 0.27 GB today, more than it can be asked
  to hold. The 1 m paintings from both sides now cover the ridge, where the eye goes, which counts for more. If it
  is wanted later: at 2 m only round the ridge, a level between the two.


## Operator 14: the game's design bible (8 Dec 2026)

Adrian brought the whole concept in one document ("this would be roughly the concept of the game as a whole... we
keep working on the story"): now `DESIGN.md`, the bible, translated; the decisions go there, the discussion stays
here. It gathers what was already agreed (Operator 14 on the station, the console, probe 45 and the wrecks of 1 to
44, the mown hay meadows by Zarnesti, operators 1 to 13, the shapes view low down) and adds, or changes:
- **People, hiding.** The premise "no people" (7 Dec) gives way to *Oblivion*'s: they were not evacuated, they hide
  from the station's drones; the station is the one lying. A world whole, no catastrophe, stays.
- **Beauty above, tension below.** The high drone sees in colour, the render as the main actor; the low probes see
  by LiDAR only. It answers what Adrian wanted kept when the haze was dropped: the render seen clear, from where it
  looks best (2000 to 4000 m), and the close ground, where the render is weakest (4 m a pixel), never seen in
  colour.
- **Life as vectors** in the LiDAR layer: animals orange, people red.
- **The radio link** over the crests: the high drone as the relay, its place tactical.
- **Three acts** after *Oblivion*: the routine, paranoia on the LiDAR, the truth and the choice.

Claude's view: it holds together, and it is built on what exists (the glider circling, the quadcopter from it, the
LiDAR view, the console); most of it is near. Notes:
- **The radio relay is real practice:** in mountains a drone low in a valley loses its link behind the ridges, and
  a second one high up relays it. The line of sight over the crests is computable on the ground's heights, as the
  map already does for its eye (`seen_part`). Lost: the picture frozen and noisy, the probe holding where it is
  until the link comes back (and its battery running).
- **Where the station is:** a station cannot stay over Romania unless it is geostationary (36,000 km, over the
  equator: Romania seen low in the south, a quarter of a second each way, always in reach); in a low orbit it
  passes in minutes (windows of contact, the drones on their own between them). Geostationary fits the game (the
  delay felt, never cut off).
- **"HALE"** names the drones at 15 to 20 km (Zephyr); at 2000 to 4000 m it is simply the high drone.
- **What finds life:** a LiDAR gives shapes; what finds animals and people in a forest at night is heat
  (thermal infrared) and movement between two sweeps. The overlay can be the probe's classifier (heat, movement,
  shape) drawn on the LiDAR view.
- **A story thread from it, offered:** the overlay is the station's software. In Act I it files the warm moving
  shapes as "sensor echoes" and filters them out of the operator's view; in Act II the operator finds the filter
  (a setting in the console, a note left by an earlier operator) and turns it off: the red figures were always
  there. And a darker turn possible: what the operator marks, something else comes for later (why the people
  hide from the drones).
- **The attachment** (Adrian, 7 Dec: repaired rather than replaced): with the low probes numbered and spent, it
  can move to the high drone (the one that stays, repaired), or to probe 45 if it is the one fetched back each
  time. Open.
- **Near steps, offered:** the quadcopter's view LiDAR only (and named a probe); the glider higher, its circle at
  2000 to 4000 m; then the radio link over the crests. Later: the silhouettes, the wrecks and the points of
  interest, the dense ping.

## Unbreakable drones, the quadcopter by the mouse, solid houses (9 Dec 2026)

Adrian, first: "remove the clouds completely". Then, with a picture from the laptop (cumulus clouds over the
land, the banner "the quadcopter is lost ... met the ground at 63 km/h"): "these unrealistic clouds are the ones I
meant to get rid of". Those clouds had been gone since the day before (`feaa884`): the picture was an old version.
Adrian: "I didn't click odyssey.bat ... that's why it was the old version". `start.bat` opens the game as the
folder holds it; only `odyssey.bat` brings it up to date. Done:
- **The game says its build:** the start's lines and the console's foot ("build d2af650, 8 Dec 22:53", the commit
  and when it was taken, read from the folder's git files), so an old copy shows itself at once.
- **`start.bat` goes through `odyssey.bat`** when it is double-clicked by itself in the folder `odyssey.bat` set up
  (the folder named project-odyssey, `odyssey.bat` beside it): it updates the game, then opens it. A copy cloned by
  hand elsewhere opens as before. `odyssey.bat` itself: where GitHub does not answer or the version cannot be set up,
  it says so and waits (15 s, or a key) instead of closing at once, and its update forces the folder to the latest
  version even where a file was changed by hand.

Then: "before the terrain, make the drones indestructible for now..... also I like how the quadcopter moves with
the mouse..... make that its default..... and the same, the quadcopter's problem is that its speed grows too fast
and it is hard to control in small places..... the houses look striped at the moment.... let's make them out of
polygons.... what do you think.... the way the radar reflects off them.... and you can't see into them..... and make
the doors and windows visible..... in the future we may need to go into a house to inspect things". Done:
- **The drones unbroken, for now** (`UNBREAKABLE := true` in `glider.gd`, which the quadcopter extends). The glider
  dived into the ground or with a wing down stops where it hit (A takes it up again, R to the strip); the
  quadcopter falling into the ground or flown into a slope stops there (↑ up again). Its battery still runs out
  (lost): that is a plan's mistake, not a pilot's. Claude's view: right while the world is being looked at; the
  losses come back with the story (probes numbered and spent), behind one switch.
- **The quadcopter by the mouse at first:** D turns the mouse flight on as it lets the quadcopter out (as V does),
  and the way the glider was flown comes back when it is aboard again (or lost, or R).
- **Its speed eased in:** the throttle takes 2.5 s from naught to full (it was 1 s), the speed asked goes with its
  square (half the throttle: a quarter of 65 km/h, some 16 km/h), and it gathers speed at 2 m/s² (it was 4). Full
  ahead still 65 km/h. Low throttles are fine for a street; the last half for crossing a valley.
- **The houses solid.** Their edges were lines (the stripes: a wireframe seen through); now each building is its
  walls and its roof as painted-map builds them (gable, hip, half-hip, pyramid, flat, shed; the same records, 4
  pixels each, read by the shader; 14 triangles a building, the mesh still only a count). In the calm style a warm
  white with grey roofs, lit from the north-west as the ground; in the vivid one the sensor's amber return on its
  faces, with a grain of points, its edges bright. Nothing is seen through them: what the LiDAR sees of a house is
  its outside. **Windows and doors** as painted-map places them: a floor every 2.8 m, a window every 3.2 m along a
  wall (tall on a church's long walls, high and small on large buildings, small on huts), the door in the middle of
  the long wall facing south (a gate on large buildings), a church's in its west end, none on ruins; dark glass, a door darker, a frame.
  (Parts of one building that lie on the same plane drew in stripes: each building is grown by 1 to 5 cm of its
  own, so no two faces meet exactly.)
- Claude's view on **going into a house:** possible, and the doors now mark the way in. The data holds only the
  outside (a box, a roof, its kind); the inside would be made up from it (rooms by the size and the kind: a house
  of two rooms and a hall, a barn one space, a church a nave), a LiDAR scan of an interior is a lovely thing (the
  points on walls and furniture, a room revealed as the probe turns). The quadcopter is 30 cm or so: it can go in at
  a door or a broken window. A later step: one kind of building first (the ruin, or a house by the strip), its
  inside made by hand, then by rule.

## The mother at 6000 m, its height in the player's hand (9 Dec 2026)

Adrian: "also make the mother drone spawn at 6000 m, and let me set the height from the game to see different
altitudes". Done:
- **The game starts in the air at 6000 m** (over the valley before the wall, as A did at 900 m over the ground),
  and A starts there again; R is still the strip. The station's first message says so. (The trials still start
  from the old places: their numbers are the flight's.)
- **Its height held:** at 6000 m it holds it by itself, level; flown by the mouse, the aim only turns it (the eye
  looks round freely and the height stays). **PgUp, PgDn (or E, Q): 500 m higher or lower**, from 200 m over the
  ground under it to 10 000 m; it goes there on its own, up to 150 m/s, eased in and out, in seconds (500 m in
  about 9 s, 2000 m in about 19), level all the way. **H** holds the height it has, or lets it go (flown free, a
  glider again). The panel: "6000 m, held", or "5240 m → 4500" on the way. With the quadcopter out, the keys move the
  mother (to bring it down to the quadcopter for D).
- Claude's view: as a climb it is not real (a motor glider climbs 4 m/s; 6000 m would take 25 minutes); it is the
  operator's hand on the camera, which is what Adrian asked for, to compare the land at heights. Seen from 6000 m
  the scene's edge is plain (30 km of land, then a wall of haze): the land carried on to the horizon is the next
  step, and now the main one.

## The land beyond the scene, out to the horizon (9 Dec 2026)

Adrian: "ok, do the terrain now" (the step put off for the drones and the houses: the land carried on past the
scene's edge, so the 3D view from high up does not end in a wall of haze). From 6000 m it was plain: 30 km of land,
then a white band and the sky; looking north, streaks (the edge's colours drawn out).

What was planned first (set aside): the scene mirrored in its own edges, out to the horizon. Claude's view: from
6000 m a mirrored Piatra Craiului would be seen at once, twice, as artificial as the clouds were. The real land
round it is public and close at hand:
- **The heights:** Terrain Tiles (the same AWS tiles painted-map uses for its quick relief): 100 m within 60 km of
  the scene's middle, 500 m out to 250 km.
- **The colours:** ESA WorldCover (what covers the ground, 10 m, 2021; painted-map reads it already, by byte
  ranges from its overviews), each kind of ground painted as the scene's own render paints it: the render's picture
  read inside the scene, class by class (woods, meadows, fields, villages, rock, water) and by height in bands of
  150 m, with how much brighter its slopes are in its sun; the far land lit by the same sun. Two things corrected on
  the way: the Fagaras peaks came out white (the scene's crest is limestone; above 1650 m the colours of 1650 m now),
  and the plains a sandy grain (now fields: rectangles in blocks of some 3 km, each block turned its own way, each
  field one of the scene's own fields' colours). Near the scene's edges the colours are brought to the render's own
  there, fading over 6 km. Sentinel-2's own pictures (painted-map has them) were left: their light and season
  would have to be matched to the render's, and the classes take the render's palette as it is.
- **In the game:** a mesh round the scene out to 260 km past its edges (140 000 triangles; its lines along the
  scene's edges every 6th corner of its surface, its corners there on the surface's edge at its heights, a skirt
  under it; its squares growing 6% a ring outwards), its heights brought to the scene's over the first 1.5 km;
  the earth's curve in its shader (the land dropping away as the distance squared over the earth's diameter,
  refraction in, counted from where the scene's flat land ends that way, so the two meet: at 260 km it drops 4.6 km,
  and the horizon is curved). The haze thickens with the distance and thins with the height. The eye sees 330 km;
  when it is high nothing nearer than 40 m is drawn (the depth buffer's precision far off).

Seen now: from 6000 m the Fagaras to the west, the Bucegi to the east, the Barsa plain and Brasov to the north-east,
the Danube's plain to the south; from 1200 m by the strip, real mountains on the horizon where the haze was. Close
to the scene's edge the land beyond is coarser (100 m against the scene's 20 m, its picture 50 m against 4.2 m): the
edge is seen as a change of detail, not of colour. Claude's view: for the mother at 2000 to 6000 m it is the right
amount; finer beyond the edge would need painted-map's render there (a ring of blocks round the scene), a long render
for later if the edge shows.

## The roads on the LiDAR view (9 Dec 2026)

Adrian: "add the roads to the LiDAR view too". The roads are OpenStreetMap's, as painted-map already keeps them for
its posters (`lines.npz`: 2 600 km in the scene of main roads, streets, tracks, paths and railway, with their
surface, paved or not), in the scene's own metres.

How they are drawn: not as lines laid over the ground (a 40 m surface: they would cut into it or float, and flicker
far off), but in the ground's own shader. Each road is cut into its straight pieces, and each piece is listed in
every 40 m square it comes within its half-width and 12 m of (430 000 pieces in all, 61 at most in a square); a
point of the ground looks up its square and measures its distance to that square's pieces. So a road's edge is
sharp however near the eye, and a road narrower than a pixel far off is drawn a pixel wide and fainter by as much:
no flicker. A first try with a grid of distances (10 m) was set aside on paper: between its points a 5 m road
would have thinned or vanished.

The look, in the two styles:
- **Vivid** (the LiDAR's own colours): as a LiDAR's intensity shows a road. Asphalt returns little, so its points
  are dark; the paint returns much, so its edge lines and the main roads' dashes (3 m of every 12) are bright;
  gravel and earth paler; a path a thin pale line; the railway its ballast and two bright rails. Under the trees
  the road shows all the same (a LiDAR sees the ground through the crowns: its forest roads are what it is known
  for). Far off, where a road is two pixels wide or less, a pale line.
- **Calm** (the map): paved roads pale with a darker edge round them, the main ones a little warm, the gravel streets
  and tracks greyer, paths dashed, the railway dark; shaded a little by the slopes.

The widths are the asphalt's, not the poster's (main roads 8 m, streets 4.8 m, tracks 3 m, paths 1.2 m). The trial
finds them where they are: the main road to Rasnov, the railway, a gravel street, a track, a path, nothing in a
field. Claude's view: the rivers and streams would read well the same way (water returns nothing to a LiDAR: a
black ribbon), and the marked trails (`trails.npz`) could be shown with their colours: both next, if wanted.

## The 2.5D map and the 360 camera's 3D: is more worth doing? (9 Dec 2026)

Adrian: "the best quality of the map we get is still the 2.5D one... everything with the 360 camera doesn't have
that quality... is there still any point doing something in that direction?"

Claude's view: no, not to chase the 2.5D's quality in the coloured 3D view; it cannot be reached there, and every
step costs more for less. The 2.5D map is a painting made once, for hours a block, from one angle (35 degrees down,
1 m a pixel): every tree, roof, wall and shadow drawn for that angle. The 3D view has to draw the land again 30 to 60
times a second, on the laptop's Intel graphics, from any angle: all it can do is lay a picture on the relief (the
2.5D painting near the ridge, 4.2 m a pixel elsewhere), and seen from another angle than the painter's, the painted
sides of trees and houses smear, the trees are flat, the houses have no walls. Closer would mean the whole scene
rendered from above at 1 to 2 m (seven hours here for 2 m, more textures than the laptop holds) and it would still be
a photograph laid on hills.

So the two kept each for what it does best:
- **The 2.5D map: the colour, the beauty, the overview** (the mother's eye: from 2000 to 6000 m a camera looking down
  sees nearly a map anyway). Worth more work: more blocks at 1 m, and the game's things on it (the probes, their
  scans, the targets, the finds).
- **The 3D: the LiDAR.** There the third dimension is needed (close up, under the forest, the houses, their doors,
  one day inside them), it does not have to look like a photograph (it is a style, and the story's: the probes see
  by LiDAR alone), and it runs well on the laptop.
- **The coloured 3D view stays as it is** (the horizon, the feel of flying, landing): fixes only, no more work for
  its looks.

Adrian's answer, and the decision: "ok... let's do it this way... the mother drone flies to a fixed point and sees,
in effect, the rendered 2.5D image... in the future we can put four mother drones, one at each cardinal point, and
change the angle the land is seen from... what do you think?"

Claude's view: yes; it fits the world as well as the pictures.
- **Where the mother stands:** the render looks 35 degrees down. From 6000 m (where the game starts) over land at
  about 1200 m, that line of sight starts some 7 km south of what it looks at (8.4 km away). The render has no
  perspective, as a long lens from far off, so the place needs not be exact. The mother is a plane, so it circles
  the point, and its camera on a gimbal stays on the land, the picture steady (as a reconnaissance drone does).
- **Four mothers, four sides:** as the old isometric games turned their land in quarter turns. Each side hides
  something: from the south the north faces behind the crest are not seen, the second mother sees them. That can be
  the game itself, for Operator 14: only one mother's picture at a time (the link), and what hides from you moves
  to the side you are not watching; a probe sent there, or a switch of mother, to catch it.
- **What it costs:** each side its own renders: the land round the ridge at 1 m (three blocks of 7 km, about 50
  minutes each here) and a coarser one at 4 m round it (about 80 minutes), so some four hours a side. From the north
  one block at 1 m exists already (made for the 3D view); east and west need the map's renderer to turn to 90 and
  270 degrees (now 0 and 180 only), a small change. About 35 MB of pictures a side: the laptop holds them well.
- **What changes in the game:** the mother no longer flies for its views; the flight to its point is the start (or it
  is simply there), the probes are flown from it, seen on its picture and by LiDAR. The coloured 3D view stays as it
  is, for looking round.

Proposed first steps: the mother at its point in the south, the map shown as its camera's picture; then the north
mother on the render that exists, a key to change mother, the map turned (south at the top); then the north's 4 m
render round it, then east and west.

## The mother on her point, the map her camera's picture (9 Dec 2026)

Adrian: "ok, start with step 1" (the mother at her point in the south, the map shown as her camera's picture).

What was made:
- **Her point**, worked out from the map itself: the middle of its finest blocks (the three at 1 m round the ridge),
  the ground there (1495 m), and the line the map's camera looks along (north, 35 degrees down) followed up to 6000
  m: 6.4 km south of the picture's middle, over the hills south of the ridge.
- **She circles it by herself**, 900 m round, her height held; the 3D view's eye (the 360 camera) kept on the
  picture's middle, so the cockpit window shows the ridge from where she is (dragged, it is free; a double click
  brings it back).
- **The map as her camera:** its corners framed, a caption ("MOTHER S · CAMERA · north, 35° down", then how she is),
  a small cross in the middle. On her point she is not drawn in her own picture (in a parallel view she would sit
  over the very place she looks at, the picture's middle), but her circle on the ground is, with where she is on it.
- **Flown by hand** with a flight key (W S, the arrows, Space, V): the map follows her again, as before; **P** sends
  her back to her point from anywhere (from 4 km off she is back in under three minutes).
- **The quadcopter as before:** while it is out she circles over it (its relay, and to take it back aboard), then
  goes back to her point by herself. Claude's view: the picture does not change while she is away from her point
  (the render is a direction, not a place), so nothing is lost; whether she should stay on her point even with a
  quadcopter out (then it needs another way home) is Adrian's call, for later, with the four mothers.

The trials pass (the flight's new section: her point on the map's line of sight, three minutes circling it within
30 m of her circle and her height to the metre, a flight key, P, a quadcopter out and gone).

## Her viewpoint is the Blender render (9 Dec 2026)

Adrian, after step 1: "you didn't understand me... I want that 2.5D Blender render to be the mother drone's
viewpoint... what do you think?"

Claude had made the map her camera's picture in name only: the caption and the frame were new, but her own window
(the 360 camera, the cockpit view) still drew the land live, the 3D Adrian had said does not have the render's
quality. What he meant: what she sees, in her own window, is the render.

What was made:
- **On her point her window shows the Blender render itself:** the map's pieces again (the same textures, nothing
  loaded twice), moved and scaled in the window. The live 3D is not drawn meanwhile (lighter on the laptop's
  graphics). Off her point (flown by hand, P on the way, over a quadcopter) the window is the live 3D again,
  because then she is not where the render was taken from.
- **Her camera on the ridge's top:** the highest ground the 1 m blocks show (2215 m, the crest by La Om). Her point
  moved with it: 5.4 km south of the summit on the render's line of sight, still at 6000 m. The picture's middle,
  used before, sat where the three 1 m blocks meet; the fourth quarter there is only at 4 m, and zoomed in that
  quarter showed blurred.
- **Looked round in:** dragged, the render moves under the hand; the wheel zooms from the whole map down to the
  render's own pixels and twice past them; a double click goes back to the summit; G keeps it on a target picked on
  the map. The title bar's square fills the screen with it. The map draws a frame round what her window shows.
- **L** still gives the LiDAR, drawn live: it is a sensor, not a picture.

Claude's view: this is the render from where she is as far as a telephoto camera goes. From 7 km off with a narrow
view a real camera sees almost exactly the parallel render; but a wide view from her point (the horizon, the sky,
the land under her) would need new renders from her very place (perspective, or a panorama round her): an hour or
more each on painted-map, and fixed points make that possible. That and the other three mothers are the next
steps, if Adrian wants them.

## A DEM from the Blender render: the probe on the ridge (9 Dec 2026)

Adrian: "one more thing... the Blender render makes the slopes steeper, maybe more irregular... can we get a DEM
from the Blender render? just asking". Claude: not by reading the picture (heights guessed from light and shade),
but by asking Blender for the relief it drew; a probe on a square of the ridge first. Adrian: "ok, do the probe on a
square of the ridge".

What was made:
- **painted-map's scene.py, `DIORAMA_HEIGHTS=1`** (with its orthographic camera from above, `DIORAMA_ORTHO`): the
  ground alone (trees, houses, fences, walls, wires hidden), one sample, no pixel filter, and Cycles' position pass
  written as 32-bit floats: each pixel's world point, so its height, the rock's carving and displacement included.
- **`tools/blender_heights.py`**: the map project's square (the trees cut out), scene.py run on it, the heights
  read back and checked (each pixel exactly on its place), saved for the game's frame.
- **The probe:** 2 x 2 km round La Om (the highest the 1 m blocks show), from `rts_map_m1_0`, 1 m a pixel: 79 s.
  Compared with the game's ground over the same square as shaded relief from above, as clay in Blender from the
  south and the west, and in the game's LiDAR view (both as meshes at 2 m, their own normals).

What it shows:
- **The large shape is the same.** Blender's relief minus the game's: +0.3 m on average, 2.5 m RMS; the summit
  2228 m against 2227. The mean slope is the same (36.9 degrees in both). The game's ground already comes from the same
  DEM, the crest raised to the summits' heights.
- **What Blender adds is the detail:** its mesh at 7.5 m instead of 20 m (no staircase along the crest), and, where
  rock is mapped, the rock sculpted: blocks and steps of 5 to 20 m, up to 60 m over and 35 m under the game's ground
  in places (1.4% of the square differs by more than 10 m); the couloirs and the paths cut as grooves. Slopes over
  60 degrees: 5.2% of the square against 1.0%; over 70: 2.5% against 0.01%; the steepest 88.5 against 71.
- So the steepness seen in the render is the rock's sculpting and the light on it, not steeper slopes overall.

Claude's view: the heights can be had, fast and exact, and they are what the painting shows, so the 3D, the LiDAR
and the painting laid on the relief would agree. The cost is their size: at 1 m the three fine blocks (some 145 km2:
each 7 x 7 km of ground) are 290 MB as 16-bit heights, too much for the laptop at once; at 5 m 12 MB, but much of
the rock's forms (5 to 20 m) is lost; 2 m near the eye, read in squares as the eye moves, keeps them. The whole fine
area would take about an hour to render (some 40 squares of 2 km). Adrian's call.

## The ground at 2 m round the eye (9 Dec 2026)

Adrian: "yes, do it at 2 m round the eye" (Claude's offer after the probe: the whole fine area rendered, in the game
at 2 m round the eye, for the 3D and the LiDAR).

What was made:
- **The whole fine area rendered** by `tools/blender_heights.py --rect`: each of the three fine blocks' rectangles
  covered by squares of 2 km at 1 m, the ground alone, as in the probe: 56 squares, some 55 s each (an hour). One
  of them had 15 pixels with no ground under them (a pond's water left out): a few such are now filled from round
  them, more refuse the square.
- **`tools/export_fine.py`**: the squares joined on a grid ten times finer than the game's ground and lying on it
  (2.004 m; every 10th point one of its corners, so the two meet along its lines), each point the mean of the 1 m
  pixels round it; where two projects lie over each other one fades into the other over 300 m; towards the edge of
  them all, and round the airstrip, the game's own ground taken over (150 m), so no step where the fine ends and the
  strip lies on the ground it always did. Tiles of 250 x 250 points (some 500 m), each a lossless WebP: the two bytes
  of the height (0.1 m units) as R and G, as `ground.u16` has them. WebP's own prediction does what a delta coding
  would (0.39 bytes a point on the probe's square, against 0.46 for gzip of 2D deltas and 1.46 for gzip as it is),
  and Godot reads it natively: no decoding loop in GDScript. The whole: 788 tiles, 11.4 MB (the game's data was
  89 MB), two minutes to join; over the game's ground 0.9 m RMS, 66 m at most (the rock). The south-east of the
  scene and its far south (no fine block there) keep the 20 m ground.
- **The game:** `scene_data.gd` reads the tiles as they are needed (64 kept); `surface_at`, the 2 m ground where it
  is, is what the glider's wheels and the quadcopter's feet touch. The cockpit draws a grid of 501 x 501 points
  (1 km) round the eye, moved in steps of 40 m (the whole surface's squares), its heights from the nine tiles round
  it (one texture, refilled when the eye crosses into another tile: 14 ms cold here, 0.4 ms warm); over its last
  110 m it turns into the coarse surface round it (the 20 m ground in the painted 3D, the 40 m surface in the
  LiDAR), whose own shaders leave its square out but for that ring (the two lying as one there, no crack). The
  shaders share it by global uniforms (`fine.gdshaderinc`): the painted 3D (`land_fine`), the LiDAR's ground
  (`lidar_fine`, its light from the 2 m neighbours, the coarse surface's where it turns into it), and the LiDAR's
  trees and buildings, which stand on it. The shaders' common parts moved into includes (`land_pictures`,
  `lidar_ground.gdshaderinc`) so the 2 m ground is coloured exactly as the rest.

What it shows (pictures sent): in the LiDAR the rock's blocks and steps on the ridge's faces, where the 20 m grid
had a smooth slope; in the painted 3D the outlines near the eye (the crest, the rock), the painting now on the relief
it was rendered from. The difference is near the eye: past 400 m it is the 20 m ground again.

Claude's view: what the 3D and the LiDAR show near the eye is now the relief the painting shows, and the wheels
touch it. Two limits: it reaches 1 km across (a 4 m ring out to 2 km would be the next step if it is missed from
higher up), and on a software renderer the frame took 28% longer with it (on a graphics card the grid's 250 000
points should cost a millisecond or two; to be seen on the laptop). The south-east of the scene (beyond the fine
blocks) has none: the game's ground there as before.

## The 2 m ground made smooth (9 Dec 2026)

Adrian: "it's great but unfortunately it stutters".

What was measured (a frame of the cockpit low by the ridge, on the processor's renderer, llvmpipe, before the 2 m
ground and after; each part hidden in turn to see what it costs; some 20 ms either way from run to run): before it
about 600 ms painted, 300 ms LiDAR; with it 20% and 46% more. Three things:
- **The coarse surfaces cut the fine square out with `discard`.** A shader that can throw a pixel away loses the
  graphics card's early depth test, and Godot's depth pre-pass treats it apart: the 20 m ground's costly painting was
  worked out for hills hidden behind others. Now the coarse surfaces (the 20 m ground, the whole surface, the
  LiDAR's) sink their corners under the finer one by 600 m instead, out of sight; none of the ground's shaders
  discards any more (the whole surface's old cut round the 20 m ground included).
- **The 2 m grid all the way out** (251 000 points, its triangles 500 m off smaller than a pixel, each pixel
  worked out several times over): now in two, 2 m within 250 m of the eye (251 x 251 points) and 4 m out to 500 m
  (251 x 251 at every 2nd point; its corners under the core sunk the same way, the core turning into it over its
  last 40 m): half the vertices, a quarter far off. The LiDAR's light on it from the fine heights round each point,
  not four times the mesh's own height function. Its cost in the frame: 144 ms down to 38.
- **Its tiles were read when the eye crossed into them**, nine at once in the worst case (14 ms: a jolt every
  500 m, the likeliest "stutter" on the laptop). Now `scene_data.fine_ask` reads them on Godot's worker threads,
  the 5 x 5 tiles round the eye, a tile ahead of it; the mesh moves into new tiles only once they are read (it waits
  in those it has meanwhile); a jump (the quadcopter, R) still reads them at once.

Now 660 ms painted against 590 without the 2 m ground (12% more), 396 LiDAR against 294 (35%: its two meshes,
the trees and buildings standing on it; on a graphics card vertices cost far less than on the processor). The pictures from the same places show no crack and
no difference near the eye. Render priorities (the fine first) were tried and change nothing: Godot draws the
depth first anyway.

Claude's view: the jolts should be gone (the tiles); the frames lighter on the laptop's graphics (no discard, half
the vertices). If it still stutters, it would help to know whether it is a jolt now and then or slow all the time,
and in which view.

On the laptop, Adrian: "yes, it's much better now, thanks".

## The sensor's look: sweep, depth, round points, obstacles, ladder, static (9 Dec 2026)

Adrian brought a list of ideas for the LiDAR view, "to take it to the next level without loading the Intel graphics
card": (1) a sweep or ping running out from the drone, lighting the points as it passes, by itself every few seconds
or on a Scan key; (2) brackets round targets among the trees (a red stick man, an orange animal, a wreck); (3) depth:
far points smaller and fainter; (4) round, soft points instead of squares near the camera; (5) a minimal sensor HUD,
a pitch ladder and the height over the ground by the middle, and static at the edges when the link to the mother is
cut by a crest. Then: perhaps join the nearest trees' points with lines, to see where one could hit; and the same
list's answer to that: not lines everywhere (a cluttered net), but the trees near the drone and at its height turning
amber, red, as an aircraft's terrain warning does. His question: "what do you think of these ideas? can you implement
them? would you agree with them?"

Claude's view: yes to nearly all, and cheap; some were half there. The sweep ran on the ground already (vivid, every
5 s, 3 km/s: too fast to feel); the depth fade too, but faint (7% dimmer at 1 km). The brackets wait for what they
would mark: animals, people and wrecks are in DESIGN.md, not yet in the game. Lines between trees: no, as the list
itself says; the warning instead.

What was made:
- **The sweep** from the drone (not the eye: the same when it is seen from behind), at 1.2 km/s, every 4 s in vivid,
  on the ground, the trees and the buildings alike (a global uniform, `lidar_pulse`); **B** a scan, one sweep, in
  either style (calm has none by itself: it was asked to be easy on the eyes).
- **Depth** (vivid): brighter near, as before at 1 km, a third as bright far off, for the ground, the trees and the
  buildings (`depth_fade`).
- **Round points**: the trees' points cut round, brighter in their middle (a `discard` there costs next to nothing:
  their shader is a colour; the ground's was the costly one).
- **Obstacles**: whatever is within some 90 m of the drone and at its height or over it (the trees and buildings
  from 12 m under it, the ground from 3 m) turns amber, red within 25 m, the trees' points larger; hovering, all round
  it; the faster it goes, only what is ahead and farther ahead (5 s of its way); none while it stands on the ground.
  One distance in each shader (`obstacle`, from the global `drone_at` and `drone_way`).
- **The HUD**: a faint ladder in the middle of the LiDAR view (the horizon and every 10 degrees to 30, tilted as the
  eye banks, a gap for the nose and the aim), and "AGL 12 m" under it in either view, red under 15 m.
- **The radio link**: while a quadcopter is out, the line from it to the mother looked at over the ground (64
  points); a crest cutting it by 40 m, or 25 km apart: lost. Static creeps in from the picture's edges as it goes,
  grains and torn lines, the middle clear till it is nearly lost; no words. The mother circles over the quadcopter,
  so high up it is rare: it shows when she is brought low and a crest comes between.

The trials pass (the LiDAR's checks the drone's place in the shaders, the sweep, B, and the link cut by the ridge and
clear over it); pictures sent.

On the laptop, Adrian: "it works well". And for later: "in the future I'll want to make the vegetation collidable...
where the red obstacles appear, can we join the points with white vectors, from which the collidable surface
results?" Claude's view: yes, and the two are one shape: each tree's points already lie on a cone (a conifer), a dome
(a broadleaf) or a ball (a bush) round a trunk, from its record (height, crown); that shape drawn as white lines
(a few from the top down its sides, a few rings round it) for the trees in the red zone only (a few dozen: nothing
for the graphics card), and the same shape tested against the drone on the processor for the trees within some
50 m (their records read per chunk, as the LiDAR's are): what is seen is what is hit. The buildings likewise (their
walls and roofs are already solid). His to choose: what a hit does (the drones are unbreakable for now: a stop, a
bounce; damage later, with the wrecks and the repairs). Then: "but only where they start to turn red": the white
lines only on the trees the warning reaches, coming in as it turns amber and full where it is red, as the colour
does; nowhere else.

## The trees solid: white lines where they turn red, and a gentle bounce (9 Dec 2026)

Adrian: "let's do the white lines first, and let it bounce lightly".

**One shape for both.** Each tree's points already lie on one shape round its trunk, from its record: a cone for a
conifer (from its top down to a quarter of its height), a dome for a broadleaf (cut a little under its middle), a
ball for a bush; the points inside it or on it. That shape, and the trunk under the crown, is now what the
quadcopter meets (`scripts/trees.gd`) and what the white lines draw (`shaders/lidar_hulls.gdshader`), so what is
seen is what is hit.

**The trees on the processor.** The LiDAR's 2.6 million records (21 MB) are read on another thread as the scene
opens (the quadcopter meets the trees in the painted 3D too, not only in the LiDAR), and the LiDAR view makes its
texture from the same bytes (they were read twice before: its first opening is a little quicker now). The trees
near a place are found by a grid of 25 m squares, made for a 500 m chunk the first time a place in it is asked
about (0.2 ms); then a look takes some 25 microseconds. Checked against all the records: 37 trees within 40 m of a
place in the forest west of the valley, both ways.

**The white lines.** Six lines from a tree's top down its sides, three rings round it, a line up its trunk: 61
lines, 128 vertices a tree. The trees listed are those within some 75 m of the quadcopter whose crowns rise to 12 m
under it or higher, the 256 nearest at most, found again each 4 m it flies; the graphics card draws each from the
records already on it, standing on the same ground as its points, and fades each line by the same warning as the
points: it comes in where they turn from amber to red (0.4) and is full by the time they are red (0.8). So
hovering they are all round, and flying fast only ahead, as the colour is. Lines added together with what is under
them: on the dark they glow, on the calm style's grey they show pale. None for the glider, which flies over the
trees (nothing to meet). At most 32 768 vertices: nothing to the Intel card.

**The bounce.** A ball of 0.5 m round the quadcopter (its rotors' reach and a little) is pushed out of any tree it
has flown into; its way into the tree turned back at 0.3 of it (half a metre a second at least, a nudge it can
feel), its way along the tree kept, so it slides off a crown it meets aslant; the knock fades in about half a
second (its rotors holding it). The speed it is flown at is taken down to what is left of it ahead, so with W
still held it meets the tree again, slower, and bounces off again: it nudges at it, as a small drone against a
bush. Sunk onto a broadleaf's top it stays on it; a conifer's top is a point, so it slides off down between the
trees. Over 7 km/h the panel's banner says so ("The quadcopter bounced off a tree at 29 km/h. Unbroken"). In the
trial, flown into a 28 m conifer and a 20 m broadleaf at 29 km/h (each by a way clear of the others): into it at
7.8 and 8.0 m/s, off it at 2.3 and 2.4, never nearer its crown than the ball's half metre, still flying. A bug found
on the way: the banner's clock was not set back when a quadcopter was let out again, so after one bounce nothing
was said for a while.

**Claude's view.** In a dense forest at canopy height the drone now bumps its way along from crown to crown, slowly;
that seems right for a small drone (the gaps are real), and the lines show which way is open. The buildings could
be met the same way later (their walls and roofs are already solid in the view), and damage once the drones can
break.

**On the laptop, Adrian (with a picture: domes and cones drawn whole round the trees by the drone): "I don't know if
the trees' outline is a good idea... such simple shapes come out that the game doesn't look real any more... any
suggestions?"** He is right: drawn whole, the shape gives away how simple the model under the points is (a dome is
a dome), and nothing in a sensor's picture looks like that. Done now: what he first asked, the points joined. Each
tree's own points are joined with white lines, each to its nearest round the spiral they are laid on (3 and 5 on,
and 2 more on a cone or 8 on a dome), a web as uneven as the points (they are scattered in and out), and only on
the side of the tree towards the drone, which is all a sensor sees of it. The shape the quadcopter meets stays as
it was, not drawn: the web lies on it (the points are on it or a little inside), so what is seen is still what is
hit. Claude's other suggestions, for him to choose: the trees nearest the drone with more points (a denser cloud,
no lines at all: the local "high-density ping" in the design); the way a real drone shows it, amber and red bars at
the view's edge towards what is near, with how far (2.4 m); a flash over the tree's points where it is touched.

**The bars with the distance.** Adrian: "yes, do the bars with the distance too". The quadcopter has obstacle
sensors now (`quad.gd`'s `obstacles`, read ten times a second): how far, from its rotors' reach, to the nearest tree
(the shape it meets) or the ground rising to within half a metre under it, each of 12 ways round it (the ground looked
at along each way's middle, out to 56 m), and to the nearest tree over it and under it (the ground under it is its
height over it, AGL, already shown). The cockpit view shows them as a drone's own screen does: a ring round the
middle, as the view looks (ahead at its top, behind at its foot, right and left at its sides; it turns as the eye
looks round), a bar on it towards each way something is near, amber within 15 m (faster: within 3 s of its way), red
within 5 m (or 1 s), blinking within 2 m; how far written inside the ring by the nearest bar of each quarter round
("2.7 m"); a chevron over or under the middle for a crown over it or under it. In both views: in the painted 3D the
trees are only painted on the ground, so there the bars are the only sign that one is in the way. The trees' feet
are kept once found (they do not move), so a reading takes little. Checked: each tree 6 m ahead read as far as it is
(5.50 m for a broadleaf's side, 6.22 for a cone's slanting side), a crown 1.5 m over it read 1.50, 2 m over a 10
degree slope the ground in its way 9.2 m uphill (a plane slope: 8.5) and nothing downhill; none for the glider.

## People as red stick figures? (10 Dec 2026, a question)

Adrian, on the laptop: "it's great for now". Then: "if we implement people as stick figures... how realistic would
the movement be? I'd like to include this too... but I don't know if it would come out cinematic... the idea is
that the sensor would identify the people and draw them on the screen as red stick figures".

**Claude's view.** It can come out very real, and the stick figure is the strong form of it, not the weak one: a
person is known by how they move far more than by their shape. The point-light walkers of the 1970s (Johansson: a
dozen lights on the joints of someone walking in the dark) are seen at once as a person, and even as heavy or
light, tired or in a hurry; a red stick figure on the LiDAR is the same thing. What makes it real or not is a few
things: the feet planted on the ground while they bear the weight, never sliding (the steps fitted to the 2 m
ground, shorter and leaning uphill); the body rising and falling a little twice a stride, the arms swinging against
the legs, the head steadier than the body; each person a little different (height, pace, gait) and never at a
constant speed (stopping, looking round, turning back). Done by hand from the walk's phase (a procedural walk: some
15 joints, nothing to the graphics card), with motion capture later for what is harder (kneeling, lying hurt,
climbing, waving at the drone). What breaks it: sliding feet, all alike, walking through trees and walls or up
cliffs. The cinematic part is the sensor's: far off a red flicker among the points, then a bracket and "HUMAN" as
it is recognised, then the figure itself drawn as the drone comes near; under the trees glimpsed through the gaps
in the canopy; turning its head to the drone, waving, or running for the trees. Where they go: along the paths and
tracks the LiDAR already has, round the trees (trees.gd), in small groups, the houses as places to come out of.
A first step offered: a few people on the paths near the strip, walking, in the LiDAR, recognised as the drone
nears, and a short animation of it sent, to judge the movement on it before going further.

## People on the paths near the strip (10 Dec 2026, a probe)

Adrian: "yes" (to the probe: a few people on the paths near the strip, walking, appearing in the LiDAR as the drone
comes near, and an animation to judge the movement before going further).

**What was made** (`people.gd`; the cockpit draws them):
- **Six people**, set walking when the LiDAR view is first on, on the tracks and paths within 750 m of the strip:
  two together, side by side, the same pace and the same ways (one tall, one short, so their steps differ), and four
  alone, each their own height (1.58 to 1.9 m), pace (1.2 to 1.5 m/s) and side of the track.
- **Where they walk**: the LiDAR's roads as they are (`lidar_road_*`, cut into 40 m squares, so a road's pieces
  overlap from square to square: the way on from a point is found among the pieces through it, the farthest kept
  in each direction). Tracks, paths and the village's lanes, never a main road or the railway. At a junction a way
  picked, straight on mostly; at a dead end, or 1.2 km from where one began, a stop, a moment, round and back. Now
  and then a stop of a few seconds, often a look round (a turn, a wait, back to the way). The corners cut, as people
  cut them.
- **The walk** (as Claude said it had to be, for it to look real): a step some 0.4 of the height; each foot set down
  where the walk will need it (planned on the way ahead, so it lands right on a bend too), on the 2 m ground, and
  never moved while it bears the body: it rolls onto its toe as the body passes over (the heel rising, the ankle
  going forward and up round the toe), then is lifted, swung and set down heel first. The hips are as high as the
  legs that bear them reach: so they drop a little as the feet part and rise as one passes under them, by itself
  (the first try, with the foot flat until it lifted, rose and fell 9 to 12 cm, a march; with the foot rolling onto
  its toe and the knee a little bent, some 3 cm, as people do). They sway over the foot that bears them and turn
  with the legs, the shoulders against them; the knees bend forward to meet the feet (two bones, by the height);
  the arms swing against the legs, the elbow bending more forward. Stopping: one more step, then the back foot
  beside the front one, the body easing over them. Turning where they stand: a foot at a time.
- **The drone**: flying within 70 m, heard (set down, not): they stop, turn to it and watch, the head going back as
  it is higher. Some wave, some point at it (of the two together, one waves, the other points), for a few seconds,
  then again. Gone past 110 m (or after 40 s), they walk on.
- **What the sensors make of them**: from 600 m a red return flickering where one is (nothing behind the ground);
  seen a second within 350 m, brackets round it and "HUMAN 87% · 143 m" (surer nearer, less under trees); within
  180 m the figure itself, red, as it moves; under a tree's crown broken, its lines dropping in and out as the leaves
  let it through. The figures are drawn over the view, from where the joints are, not by the graphics card: six
  people cost some 0.2 ms a frame.
- The trial (`tools/trials/people.gd`, 25 checks) measures the walk: a foot never moved while down (0 mm), the legs
  always reaching the feet, the knees never backwards, the hips' rise and fall some 3 cm, a step 0.41 of the height,
  on the roads all along in five minutes of six walking.

**Claude's view.** On the animation the walk reads as people at once, the two together most of all (their steps out
of time with each other, as two people's are). What would make it better next: the figure at 300 m is a few pixels,
so the drone's zoom (the wheel) is what makes the sensor's moment; people in the village and coming out of the
houses; children (smaller, quicker, running); a run (for the trees, from the drone); people near the drone wherever
it is, not only by the strip; and their voices (a shout, a dog) later, with sound.

## The trunks as four lines (10 Dec 2026)

Adrian, on the laptop, with a picture of the trees' white web: "it's ok for now with the stick figures ... for the
trees, I'd like the trunk joined by white lines too ... but I'd like it to be four lines, you know ... so it is
spatial, not just one line joining the points".

**What was made.** Each tree's trunk (a conifer's, a broadleaf's; a bush has none) drawn as four lines up from the
ground to where its crown begins (a quarter of a conifer's height; the cut under a broadleaf's dome), round its axis
as wide as the trunk the quadcopter meets (`trees.gd`'s 0.25 m: what is seen is what is hit), the four turned as the
tree is (so a forest's are not all square to the eye), all four drawn, the far ones through the near: a column, not
a line. Its two LiDAR points lie on its axis, inside it. Shown whole where the trunk at the drone's height turns
red (the crown's lines each where their own points do). Four lines more a tree (`lidar_hulls.gdshader`, 54 lines a
tree at most, 256 trees).

## The sea of fog, and the map from before (10 Dec 2026)

Adrian, on the laptop: "one more thing ... I found how to render the land with normal vision too ... or rather not
to render it ... the whole plot centres on there being a sea of fog in the area ... and the fog reaches about to the
mountains' tops, only a little of the tops showing. Over the fog the normal camera will work; in the fog visibility
will be 0, so it will be all white, and in the fog only the LiDAR will work ... the Blender render will exist ... as
lore there will be 4 renders of the area, from the 4 cardinal points, but it will only be a virtually rendered map
(as it is), part of the story: the map rendered from spatial data from before the game's event".

**Decided.**
- A sea of fog over the whole area, its top just under the peaks: only a little of the highest tops out of it.
- Over it, the normal (painted) camera; in it, nothing seen, all white; in it, only the LiDAR.
- The Blender render stays, as part of the story: a virtual map rendered from the spatial data gathered before the
  event; four of them, from the four cardinal points (the south and the north rendered so far).
- The whole plot centres on the fog.

**What was made.** In the cockpit's painted view (`FOG` in `cockpit.gd`):
- Its top at 2000 m above the sea (`FOG_TOP`). Of the scene's ground, 4.3% stands over it: the crest of Piatra
  Craiului (its top 2227 m), the Bucegi's high plateau (2507 m); beyond the scene, the Fagaras' ridge.
  Everything under it (the strip, Zarnesti, the valleys, the forests) lies in the white.
- Its top is a disc round the eye, out to the horizon, in five layers: an opaque one 60 m down
  (`fog_sea.gdshader`), four translucent veils over it (`fog_veil.gdshader`). Each is billowed by a seamless noise at
  three sizes (3 km, 800 m, 200 m) and embossed on the scene's sun side, so it reads as cloud tops in the
  morning light, not as a white floor.
- The veils thin out within 18 m of the ground under them (read from the 20 m heights), so a slope goes into the
  fog softly. A first try cut the slopes with hard level lines; this took them away.
- Going down into it, the view closes in: 400 m seen at its top, 3 m once 60 m down (the depth fog, white, the
  sky whitened too). Deep in it, the painted view is a white page with the instruments on it.
- The LiDAR view has none of it: L in the white and the land is there, as before.
- The map (the main view) is unchanged: in the story it is now the map from before.
- A trial, `fog.gd` (22 checks: over it, at its top, deep in it, the LiDAR on and off there).

**Claude's view.** It is a strong idea, and it solves more than the story.
- The painted 3D close to the ground was always the weak part (the picture stretched on the slopes, the trees
  painted flat). Under the fog it is never seen, and the LiDAR, the part the work goes to, is the only way to see
  down there. The fog gives the reason.
- Over it, the view is at its best: the peaks as islands in a sea of cloud, a well-known sight in the Carpathians
  on winter mornings (an inversion).
- The map as the area before the event is a good twist: the player navigates by a picture of a world that may no
  longer be like that, and the LiDAR shows what is there now (a mown meadow that the old map shows as overgrown, a
  house that is gone). A probe of such differences could come later.

Open:
- The mother's window on her point. On 9 Dec it was "her camera" showing the Blender render. In the new lore the
  render is the old map, so her live camera should see the fog sea with the peaks out of it, and the render could
  be shown as the map called up. (Settled the same day: no point of her own at all, "Two kinds only", below.)
- 2000 m is a first guess at "a little of the tops showing". Lower (1800 m) shows more of the crest; higher (2100
  m) only the very tops.

## Two kinds only: the main drone flies, the quadcopters hold a place (10 Dec 2026)

Adrian, asked whether the mother's window on her point should now show the fog (her live camera) and the old map
apart: "we'll do it like this ... there will be 2 types: the main drone that flies and quadcopter probes with
fixed-point flight ... otherwise nothing else will exist".

**Decided.**
- Two kinds of drone, nothing else: the main drone (the glider, "the mother"), which flies, and the quadcopter
  probes, which hold a fixed point.
- The main drone has no point of its own. Gone: P (back to her point), her circling it by herself, her window
  showing the Blender render as her camera (9 Dec), the map as her camera's picture. The idea of four mothers, one
  at each cardinal point, goes too; the four sides stay only as the four maps of the story.

**What was made.**
- `main.gd`: no station, no P. The game starts as before at 6000 m, at the same place: 5.4 km south of the ridge's
  top, where the map's camera would be. She no longer circles there; she flies north towards the ridge, her height
  held, over the sea of fog. A quadcopter out: she circles over it, as before, and stays with it.
- `cockpit.gd`: the window always the live view (the render in it, its zoom, drag and frame removed).
- `rts_map.gd`: the map's caption "THE MAP FROM BEFORE · from the south, 35° down" and "the area as it was, rendered
  from the data gathered before the event"; her circle on the map gone; the map follows her.
- The console's first message says it: over the fog, the old map, the LiDAR under it.
- `flight.gd`'s step for her point is now the two kinds (the start, no P, the map from before, the live window,
  flown on by herself); `lidar.gd` takes the ridge's top from the start's reckoning.

**Claude's view.** It is cleaner, and it fits the fog. A plane circling a point was a stand-in for a camera that is
now a map from before. The game is now one loop: fly high over the fog, choose where to look, send a probe down.
The quadcopters already hold their place by themselves: dropped, one stops 30 m over the ground; left alone, it
holds its height.

Open: "fixed-point flight" could also mean more than this: a probe sent to a place picked on the map (a click) that
flies there by itself and holds it, instead of being flown by hand. Asked; Adrian: "at some point I'll want an
autopilot feature too ... but we'll see later". For now: holding its place, flown by hand ("Ideas under
discussion").

## The fog as in the Blender render (10 Dec 2026)

Adrian, with a picture of painted-map's morning valley fog over Piatra Craiului: "for the fog I'd choose something
like the first one ... like in the Blender render ... dense and white; in what you made there are textures that
repeat ... it doesn't look very natural ... or another idea ... can we make the fog layer with Blender? the idea is
that only the upper layer must be rendered ... the lower layer will have no special texture, visibility at 1 metre
or none would be super".

**What was made.** The fog's top made the way painted-map's live weather makes its morning valley fog (its ROADMAP:
"a surface, not a cloud ... opaque (0.03/m), its opacity the path through it to the ground, so its edge follows the
contour on the slopes and the ground shows through where it is thin ... grey-blue where the ridges keep the sun off
it"):
- One level surface round the eye (`fog_sea.gdshader`) in place of the five billowed layers. Its opacity is the
  path through it along the eye's ray down to whatever was drawn under it, read from the depth texture (it works
  in the GL Compatibility renderer: tried first in a small project).
- White; grey-blue where the mountains keep the sun off it (`fog_shade.gdshader`, baked once at the start into a
  texture over the scene's surface: from each place, a ray toward the sun over the 40 m heights). With this scene's
  sun 37 degrees up, that is only a fringe on the ridges' far sides; a low morning sun would give long shadows.
- Its swells barely shade it, from a noise made from a hash at three sizes (1.6 km, 530 m, 180 m): nothing
  repeats, and the finer ones fade where they would shimmer.
- Beyond the scene it drops with the earth's curve, as the land beyond does. Its depth is written, or its far part
  was drawn over its near (a pale band under the horizon, found by colouring it by distance). From 15 to 40 km on it
  is opaque, the depth being too coarse there for its edge.
- Just over it, the camera's near plane is kept under it (12 m over it, looking down, the plane had cut a hole in
  it).
- In it: half a metre seen 20 m down, 300 m at its top (`FOG_SEEN`, `FOG_DEEP`).

**Blender for its top?** Claude's view: the look Adrian liked is painted-map's own fog, which is not baked in
Blender but drawn live in its web viewer, from the ray and the depth. That is what the game now does, the same way,
and it works from any height and angle out to the horizon. A layer rendered in Blender would be a picture from
straight above, laid on the plane: right only inside the scene, its edge fixed for one view, and every change of its
height a new render. Kept as a fallback if this one still looks wrong on the laptop.

## The fog ultra-realistic at almost no cost to the graphics card? (10 Dec 2026, a question)

Adrian, on the laptop, with a picture of the fog from 6000 m (the cockpit view "drawn at 50%", its lowest step: the
card too slow even so; the fog's edges in steps): "not bad with the fog ... but what can we do to make it look
ultra-realistic with minimal to no GPU use? photographs? or how would you think?"

Claude's view:
- **What costs now.** Under the fog the whole land is still drawn (the 20 m surface, the 2 m and 4 m ground near the
  eye, the painting laid on it, the land beyond), then covered: at 2000 m some 96% of it is never seen. On top of
  that the fog reads the depth (a copy of it each frame, in this renderer) and is drawn over half the picture as a
  transparent layer with its noise. Its stepped edges are that depth at half the pixels.
- **Step 1, the cost.** The fog opaque where it is thick and drawn before the land, so the card skips all the land
  under it; its edge no longer from the depth but from a picture of its thickness over the ground, baked once at
  the start from the heights (smooth at any resolution); no noise worked out each frame. It should cost less than
  the view did before the fog, and the laptop should come back to its full pixels.
- **Step 2, the look: "photographs" of our own fog.** Its top rendered once in Blender (painted-map), from straight
  above, as a real volume of fog lit by the scene's sun: the light through its thin edges, the peaks' shadows on it,
  its soft swells; about 10 m a pixel over the scene (some 3000 x 3000 pixels), as the land's own pictures are. In the
  game a single picture on a single plane: as cheap as the sky. The fog's top is level, so a picture from above
  holds from any angle (as the land's picture from above does). Beyond the scene, its white carries on.
- **Real photographs: no, for the fog.** A photograph is one place seen from one point: it fits neither these
  mountains nor a drone that moves, and the licences. The one place a real photograph would help for nothing is the
  sky: a sky panorama free to use (CC0) as its dome, costing nothing.

Offered: step 1 first (the laptop back to its pixels), then step 2.

## Two worlds drawn apart, one over the fog and one under it? (10 Dec 2026, a question)

Adrian: "what I thought would be practical is to split everything into 2 worlds rendered separately, one above the
fog and one below ... maybe the rendering would cost less? for now I'm only asking, what do you think?"

Claude's view: yes, and it is the cleanest form of step 1 above (the land under the fog not drawn), taken further:
what is under the fog is not even sent to the card.
- **Over the fog:** the sky, the fog's top (one picture on one plane: step 2), and only the land that stands out of
  it (cut some 60 m under its top, so the slopes still show through its thin edge): some 4-5% of the scene, Piatra
  Craiului's crest, the Bucegi, the far ridges (the Fagaras). The fine 2 m ground only where it is out of the fog.
- **Under the fog:** in the painted view nothing at all (white: Adrian's "visibility 0"), so it costs nothing; the
  only thing seen there is the LiDAR, which is already a world of its own (its ground, trees, houses, roads, people).
- **The change from one to the other** happens inside the fog, where all is white anyway: it is never seen.
- **What stays whole:** the ground's heights for the flight (the glider and quadcopters meeting it, the hover over
  it, the radio's line of sight) and the 2D map from before: data, not drawing.
- **Gains:** far fewer triangles and textures for the painted view (the painting of the land under the fog no
  longer needed in it at all), no depth read, and the two never drawn together, so the laptop should keep its
  full pixels; the LiDAR's cost stays what it is.

## The fog a little 3D, its waves moving? (10 Dec 2026, a question)

Adrian: "I'd still like the fog to be a bit 3D ... or how do you think it would be more natural? what does a fog
look like? you know how clouds are, with waves that move a bit ... I don't know if it's possible but I'd like it".

Claude's view, of what a sea of fog under an inversion looks like from above (the Carpathians on an autumn
morning):
- **Its top is not flat:** a field of soft rounded swells, some tens of metres high and a few hundred across,
  rougher near its edges and over the ridges. Most of its 3D look is the light on them: the tops bright in the sun,
  the hollows and the sides away from it a soft grey-blue. Far off it looks smooth, the swells foreshortened, their
  outlines just showing against the sky.
- **It moves, slowly:** it drifts like a slow river; its edge laps the slopes like a sea on a shore, rising and
  falling tens of metres; over saddles it pours down the far side (a cloud waterfall) and wisps tear off it. Seen
  in real time, gently; in a time-lapse, flowing.
- **How, on the laptop, cheaply:** its top a surface shaped by a few sizes of swell that drift slowly, each its own
  way (a wind), the mesh finer near the eye, lit by the scene's sun from its own slopes (bright tops, blue-grey
  hollows), its edge rising and falling on the slopes, the peaks' shadows on it baked once. No volume of fog worked
  out in each pixel (that is real 3D but too heavy for an integrated card). It is the floor of the world over the
  fog ("Two worlds drawn apart"); the land under it still not drawn.
- **Blender for its top** (step 2 of "The fog ultra-realistic") matters less then: a picture is still; a moving top
  has to be the game's own. Later, if wanted: the fog pouring over one or two saddles, a flow laid by hand.

Offered: a probe of the moving swells.

## The fog a little 3D, and two worlds: the probe (10 Dec 2026)

Adrian: "yes, do the probe" (the two worlds first, then the fog's moving swells).

What was made:
- **Its top a surface of soft swells that move** (`fog_top.gdshaderinc`, `FOG_SWELLS` in `cockpit.gd`): five
  sizes, from 1.9 km across and 7 m high down to 32 m and 0.4 m; the middle one (230 m) billowed, rounded puffs with
  soft creases between; each turned its own way (the noise's lattice not seen) and drifting its own way at 2 to
  9 m/s, the three largest also slowly changing shape. The surface (rings round the eye, finer near it) is lifted
  by them where its mesh is fine enough; it is lit by the scene's sun from their slopes, each size where a pixel is
  fine enough for it: white crests and sides facing the sun, soft grey-blue hollows.
- **Its shore** is the land's own: the land's shaders fade the ground into the fog where its top meets the slopes
  (a thin haze over its top, thicker the slanter it is seen), so the edge is soft, and it rises and falls on the
  slopes as the swells pass.
- **The game knows where its top is** (`fog_top_at`: the same numbers and an integer hash, so the graphics card
  and the game reckon the same swells; the trial finds them within a millimetre). So a swell can close over a
  quadcopter hovering just over the fog: the view goes white as it does inside.
- **Two worlds:** the fog's top is now opaque, so the graphics card skips what lies under it. Over the fog, the
  surface's squares wholly under its lowest (35 m under its top) are not drawn at all (split into their own meshes
  at the start), nor the ground round the eye when all of it is under it. Deep in it nothing of the painted world
  is drawn. Between the two (the first 20 m going down), and in the LiDAR, all of it. The depth read the old fog
  needed is gone.

What it costs, on this machine's software renderer (no graphics card here, so only the proportions count), a frame
before and after: high over the fog looking at Piatra Craiului 660 to 190 ms; just over its top 670 to 189 ms;
over the ridge looking down at it 675 to 431 ms and along its shore 616 to 453 ms (the land out of the fog is still
drawn whole there); deep in the fog by the strip 717 to 59 ms. Not yet tried on the laptop.

Claude's view: it reads now as a sea of clouds, not a flat sheet; the first try of the swells looked like snow
dunes (creases too sharp, small puffs too crisp), softened. Real fog moves more slowly; this one moves as in a
gentle time-lapse, so the movement is seen within seconds (Adrian: "waves that move a bit"). All of it can be tuned
in one table (sizes, heights, speeds). Still to see on the laptop: whether "drawn at 50%" goes up a step or two.
Pictures: four views; the ridge's shore over 12 s.

## The drone flown free; PgUp and PgDn only for debugging (10 Dec 2026)

Adrian (on the fog probe: "not bad"): "let's give the drone more freedom ... if I press PgDn and it reaches a height,
it keeps that height until I press PgUp, it can't climb any more ... I want PgUp and PgDn only for debug, to set it
at the height I want ... in future the drone will behave like an ordinary airplane".

What changed:
- **No height held any more.** The game starts at 6000 m with the drone flown free, its engine off, gliding (about
  0.8 m/s down, 1:38); it climbs as the motor glider it is: with the engine (W, some 4 m/s for an hour of fuel), or
  for a moment by pulling up and trading speed (the mouse aimed up). H (hold the height, or let go) is gone.
- **PgUp, PgDn (E, Q): a debug hand.** The drone is taken 500 m higher or lower, level, in seconds (up to 150 m/s,
  eased in and out; at most 10 000 m, never under 200 m over the ground), and there it is let go: it flies free
  again, its speed kept. The panel shows "5240 m → 4500" on the way. While a quadcopter is flown, the drone still
  circles over it by itself, at the height it had (or where PgUp, PgDn took it).

Claude's view: the drone's performance is still the motor glider's (a climb of about 4 m/s with the engine). An
"ordinary airplane" can climb harder; if wanted, its engine can be made stronger, as a powered drone's, in one
number (`ENG_CLIMB`). The height hold may come back later as part of the autopilot (an idea under discussion), done
the way an airplane's is (pitch and throttle within what it can do), not as a hand from outside.

## A stronger engine (10 Dec 2026)

Adrian: "yes, make the engine stronger" (Claude had offered it: the drone climbed as a motor glider, about 4 m/s).

Its engine is now a powered drone's: `ENG_CLIMB` 15 m/s (was 5), so at full throttle it climbs about 14 m/s, some
850 m a minute; flown by the mouse it can hold a climb of some 30 degrees without losing speed. On the strip it
pushes harder (`ENG_ACC` 4.5, was 3): off the ground after 6 s and 60 m (was 9.5 s and 100 m). The fuel lasts an
hour of full throttle as before; with the engine off it glides as before (1:38). Claude's view: strong enough to
feel free; if it is too much, or still too little, it is one number.

## It would not go down except with PgDn (10 Dec 2026)

Adrian: "it won't let me descend except with page down...?"

Why: flown by the mouse, the drone never dives past its never-exceed speed (220 km/h); aimed down with the new strong
engine at full throttle, it reached that speed at once, and the angle that holds it there was a climb (the engine's
14 m/s), so it went up. Now, aimed down, near its never-exceed the engine eases off and the airbrakes come out by
themselves (a speed limiter, as a drone's): aimed 30 degrees down with the engine full it goes down some 16 m/s,
never past 220 km/h. By the keys, as before, S takes the throttle down (X: the engine off) to go down.

## Lines across the view that never went away (10 Dec 2026)

Adrian, with a screenshot from the laptop: "these lines still show up now; I went into the clouds with the drone and
they don't go away." Thin grey lines across the whole view, the sky too, two by two at even spacing.

They did not show on the trial machine's software renderer, and the fog was not it: the lines were over the sky, which
the fog never covers. What draws over everything, sky included, is the radio link's static (`link_static.gdshader`),
shown as soon as the link to the mother is a little weak (under 0.98, the mother flown far off while the quadcopter
was in the clouds). Its torn lines came from the old `fract(sin(...))` hash, fed the screen row and a frame count
that grows all game (30 a second). On Intel graphics `sin` of such large numbers loses its precision: the hash froze,
so the same rows were torn every frame, still lines, instead of a flicker now and then.

Done: an integer hash (the same kind as the fog's), the frame count wrapped. The static now flickers as meant; at a
link barely weak, a line torn now and then, never fixed ones. Claude's view: if lines still show with the quadcopter
aboard (no static then), it is something else, and a screenshot with the HUD would tell.

## The cloud up to 4000 m, thinning (10 Dec 2026)

Adrian: "okay... with the fog... let's make it reach 4000 metres... but thin out gradually... under 2300 let
nothing at all be seen... what do you think?"

Done: the sea of fog's top at 2300 m (was 2000), all white under it as before; over it a cloud that goes on up to
4000 m, thinning: its thickness the 4th power of how far under 4000 m, so most of it lies low. Just over the top
about 500 m seen; at 3200 m several kilometres; at 4000 m none. The land, and the fog's top, are seen through it
(`fog_cloud`, worked out exactly along each line of sight, in the same shader code that fades the land into the
fog), and the sky goes white the lower the eye is in it.

A first try was a square law, 250 m seen at the top: from above it was a white deck, the peaks gone. Claude's view:
1700 m of cloud is a lot; any real one that thick hides everything from above. So most of its thickness is kept
near the top of the fog, and straight down through all of it 86% of the ground is hidden (more on a slant): from
6000 m the peaks show as pale shapes in the white, clearer as one comes down towards 3000 m, then whiter again
near 2300. With the top at 2300 only the highest peaks come out (the scene's highest is 2493 m): little land shows
over the fog now. If it is too white or too clear, it is one number (`FOG_CLOUD`).

## The fog's top down to 2100 m (10 Dec 2026)

Adrian: "lower the threshold to 2100 so more peaks come out." Done: its top at 2100 m, the cloud over it as before
up to 4000 m. Out of it again Piatra Craiului's crest (2238 m) and the higher peaks. Claude's view: the cloud is
thickest just over the top, so the lower peaks (100 to 200 m out of it) are seen only from near, about 700 m round
them; from high and far, as from 4200 m at Piatra Craiului, they are white. The higher ones show from far off.

## Back to the abrupt fog, 2% of Piatra Craiului out of it (10 Dec 2026)

Adrian: "okay... let's do it this way... because I don't much like it... round Piatra Craiului 2% of the height
should be out of the fog; go back to the earlier version where the fog ends more abruptly, without the buffer zone
for now."

Done: the cloud over the top taken out (the code as it was before it), the top at 2050 m: of the ground within 5 km
of Piatra Craiului's top, the highest 2% out of it (2118 m would be 2% within 3 km, 1921 m within 8 km; of the whole
scene 3%). The cloud's code stays in the history (commits 68f05f2, 9aa7263) if it is wanted again.

## The fog's top varying: 1% out at every mountain group (10 Dec 2026)

Adrian: "good... now make 1% of Piatra Craiului show, not 2%... and the fog's height will vary... only 1% will be
seen at every mountain group... is it possible?"

Yes. Done: `tools/fog_field.py` works out a field of the fog's top (500 m apart) over the scene and the land beyond
out to 60 km: at each place, the height over which 1% of the ground within 5 km stands, as it is drawn (between its
points, smoothed: worked out place by place, then nudged till the share out round each is 1%). The game reads it
(`fog.json`); the graphics card has it as a small texture; the game's own reckoning of the top (for the eye, the two
worlds) is the same to the millimetre (the trial checks it). Over Piatra Craiului's top it is 2100 m: 0.97% of the
ground within 5 km out, its crest. Over the basins it is low (750 m in the scene, 300 m on the plains beyond); over the Bucegi and the Fagaras high (up to
2700 m).

Claude's view, and two things done beyond the ask: with 1% everywhere, the plains and hills round the mountains were
dotted with little islands, every hill's top out (a picture showed it: it looked like a disease, not a sea of fog).
So off the mountains (where the ground round a place stands less than 400 m over its middle) the top is raised by
up to 150 m: the hills under it, only the mountain groups out. And past the field's edge, 60 km out, the land
beyond was not worked out and stood out at the horizon in long dark bands: there the top rises gently (5 m in 100,
at most 1200 m) and hides it.

## All of the land under the fog; only the fog drawn over it (10 Dec 2026)

Adrian, liking the varying top ("the fog has waves, so it is not boring, the same everywhere"): "I think it is safe
to cover the crests completely then, nothing seen... but the waves stay... what do you think? is such a phenomenon
naturally plausible? and could it be more apocalyptic? (I am still thinking about the lore)". Then, why: "our
rendering capacity is very limited... with the LiDAR view we can play, that is how the sensors see the relief and
the objects... they need not be rendered in the finest detail... is it a compromise worth it, that the land is not
seen? we do not give up the StarCraft-like strategic map... when the drone lands in the area, the operator's
computer renders the terrain from archived data, so there are landmarks to guide by." Then "yes".

Claude's view, given before: worth it. Over the fog the painted land was the dearest thing drawn (on the software
renderer, a frame with it about 190 ms, with none of it about 60); the LiDAR may be rough by its nature; the Blender
map becomes the archive in the story (DESIGN already had it as the area before the event). Natural? A sea of fog's
top under an inversion is nearly level; cloud decks do rise over ranges (cap clouds, waves over ridges), so a
blanket swelling over the mountains is believable; one that never lifts, never flows down the valleys and keeps
the relief's shape like a cast is not weather, and that is the lore's hook. Real echoes: Laki's dry fog over
Europe (1783), Lake Nyos's gas filling the valleys (1986), London's smog (1952). The risk: nothing to fly by over
the fog; keep the swells, the hidden ridges' shade on it, the sky, and now and then something out of it (a mast,
the summit cross).

Done: `tools/fog_field.py --cover 80 --radius 1500`: at each place the highest ground within 1.5 km, smoothed, then
raised wherever, between its points, the ground would come within 80 m of it (so its swells, 35 m at most, never
let a crest through). 314 to 2586 m; 80 m over the ground at the least. `fog.json` says it covers, and over it the
game draws none of the painted land (the pieces, the land beyond, the strip, the ground round the eye); in it and
under it, as before (white, then the LiDAR). Its broad swells lit by the sun from their slopes as the small ones
are (at first only the small ones were, and from high up the mountains under it hardly showed). Frame times on the
software renderer, over it: 190 ms high over it, 450 over a ridge, 430 looking down, now 90 to 115.

## The fog's squares gone; a texture from Blender? (10 Dec 2026)

Adrian, with a screenshot from 5449 m: "now the sea of clouds, or the fog, and the 2.5D Blender render have become
the main actors of the atmosphere ... we will have to take care of them ... let's work on the fog. Do you see those
grooves in straight lines that form almost open squares? it does not seem very natural ... could we find a texture
that works?" And questions: an abrupt edge to the sky or a softer few metres; darker lower down (less sunlight); can
it move, realistically and cheaply; an animation coming out of it (the rotors' vortices).

Two causes, both fixed: the swells' noise was a value noise on a square lattice, whose slope goes flat along every
lattice line, so its light drew a grid of straight bands (the "bricks"); and the broad swells over the relief were
drawn between the field's points (500 m) by straight lines, their light breaking along them. Now the swells are a
simplex noise (on triangles: no square lattice, no preferred direction), the billowed ones softer, the finer sizes
fading out sooner with distance; and the field is a cubic B-spline (its slope smooth; `tools/fog_field.py` covers
the land by the same curve). The game's own reckoning still matches the graphics card's to the millimetre.

Then Adrian: "it looks more natural, but ... can we make a mask with Blender? a static one, and then maybe add some
cheaper effects so that it moves?" (below, next).

## The fog as a cumulus deck, drawn by Blender (10 Dec 2026, under way)

Adrian: "can we make a mask with Blender? a static one, and then maybe add some cheaper effects so that it moves?"
Then, with a picture of a cumulus deck seen from an airliner (big rounded heads, grey in their shadows, blue in the
gaps): "I don't want to be optimistic, but if we get something dramatic I wouldn't mind ... something like this".

`tools/fog_tile.py` (Blender, as a Python module): a tile of 1024 m of cloud deck, seen from straight above, drawn
as a real volume (light scattered inside it many times over, which is what makes a cloud white and its shadowed
sides grey), lit by the scene's sun brought low (22°, so the heads throw shadows). Its top is heads over heads: big
ones (some 340 m across, up to 150 m high), smaller ones on their flanks, small ones on those (cauliflower), on a
broad swell. Out come the lit picture and its top's height; both repeat without seams.

The plan from here, Claude's view: in the game, the fog's surface samples the tile (two copies of it, at different
sizes and slightly turned, so its repeat does not show), takes its light from the picture and its shape from the
height (the heads standing up out of the surface near the eye); its motion cheap: the copies drifting slowly at
different speeds, so heads seem to grow and melt as they pass over each other. To the questions left open: its
edge to the sky stays sharp from above (a cumulus' top is sharp; the softness is in its shadows), darker lower down
yes (the troughs between heads grey: in the tile already), and the rotors' vortices later, as a trough the drone
leaves behind it in the surface.

## The cumulus deck in the game (10 Dec 2026)

Adrian: "and the same texture repeats forever?" Claude: no: several tiles from Blender, laid on the hexagons of a
lattice, each hexagon from one of them, shifted at random, blended into its neighbours over its edges (hex tiling:
the eye finds no pattern), with the broad swells over them and, far off, the detail fading. Adrian: "ok".

Done: three tiles (`tools/fog_tile.py --seed 0, 1, 2`), packed into `godot/data/fog_deck` (`tools/fog_deck.py`:
each tile's brightness in one colour of a picture, their tops in half floats), laid twice as large as Blender drew
them (heads some 700 m across, up to 150 m high: from kilometres over them a cumulus deck's). In the fog's shader:
each place's triangle of the lattice (1300 m), its three corners' tiles (shift and tile from a hash), blended by
their nearness and, where two meet, the higher head the more (so heads overlap as clouds do, not cross-fade into
mush). The clouds drift with the wind (5 m/s); the lattice drifts slower under them, so as its hexagons pass,
heads grow and melt: motion for the price of nothing. The smaller swells (230, 85, 32 m) are gone: the heads are
those now; the two broad ones stay. The mesh is lifted by the heads near the eye, coarser with distance; the game
reckons the heads itself (`fog_deck_top`: the same hash and texels), within a millimetre of the graphics card's,
so a drone can fly into a head.

On the way: the heads' light at first saturated to white near the eye (its range spread out now: shadows a
grey-blue 0.5); with the texture's own slanted filtering the lattice's edges showed as dotted lines (now one
mip level for the coarser way); and the fog field's own slope over the relief, lit as before, showed through the
clouds as long straight streaks (no longer lit). The top is higher on the whole by the heads (some 90 m), so the
land is deeper under it.

## The clouds' heads in 3D, worked out in the shader (10 Dec 2026)

Adrian, with a screenshot from 6000 m: "it's not ok, the whole thing is 2D". And suggestions from another assistant
(Antigravity): from above, no fine "flour" grain (it reads as snow, sand or a carpet), but big, soft, rounded
cloud shapes, the surface of each silky; soft Voronoi domes and two or three soft octaves, no fine noise; a warm
cream white on the tops (#fffdf8), a cool blue-grey in the hollows (#b8c7dc), the passage between them very soft.
In the fog: a plain milky white, a few huge barely visible bands; brighter toward its top in the last hundred
metres, until it breaks through.

Claude's view: right on both counts. The Blender texture had its light painted on: from afar its heads shrank
to a grain, and its mesh, lifted only a little and only near, gave no silhouette; nothing in it changed with the
view. So the Blender deck is out of the game (the tool stays, for pictures) and the heads are worked out in the
shader: domes over a jittered grid's cells, merged by a smooth maximum, at three sizes (1700, 560 and 190 m cells,
420, 140 and 10 m high), each breathing over some ten minutes, drifting with the wind; their slope comes with
their height, so they are lit from their own shape (wrapped light: a warm white to the sun, a cool blue-grey away
and in the creases), with the largest heads' shadows on the others (three steps toward the sun) and the low places
dimmer; the mesh finer (384 a ring, rings 4% apart), so their silhouettes stand on the horizon. The game reckons
the same heads (a millimetre off the graphics card's), so a drone can fly into one. Inside, the fog's colour is
a milky white just under the top, greyer 300 m down. The first domes were flat-topped (they read as dents, as
hammered metal); then too soft (mush); now a sphere's cap with a soft foot. Cheaper on the graphics card than it
could have been: one hash a dome for its middle, width and pace (a byte each), the shadows from the largest size
only.

## Back to the fine swells (10 Dec 2026)

Adrian, of the 3D heads: "it's bad ... even the fine texture from the start was better :(". So the fog is back as
it was before Blender (the simplex swells of "The fog's squares gone"): the cockpit, the fog's shaders and its
trial as they were then. Kept from the detour: `tools/fog_tile.py` (Blender's cloud deck, for pictures) and what
was learned: a texture with its light painted on reads flat; domes worked out in the shader read as 3D but, as
done, as hammered metal or bubbles, not as cloud. Whatever comes next for the fog starts from the fine swells,
in small steps, each shown to Adrian before the next.

## Four touches on the fine swells (10 Dec 2026)

Adrian passed on four suggestions (to look real, not a uniform blanket of snow, at no cost to the Intel card): a
light's contrast (warm cream tops toward the sun, cold blue-grey shadows in the hollows, from a stronger
`dot(normal, sun)`); two or three sizes of billows; the horizon's edge melted into the sky's colour; a second thin,
half-transparent layer 40 to 60 m higher, sparser patches moving very slowly ("can you do that?").

Done, on the fine swells he liked: the light stronger (3.6 against 2.3) between a cool blue-grey and a warm cream
white, softer far off; the billowed 230 m swells a little higher (the swells already had five sizes; the Worley
"bubbles" tried before read as bubble wrap, so not those); far off its top melts into the horizon's colour; and a
thin layer of patches 55 m over it (two sizes of a slow noise, the larger changing shape), half seen through,
their shadows on the top beneath, drawn only when the eye is over it. On the way: the stronger light made the far
fog grainy. Its cause, found by drawing each part in false colours: the estimate of a pixel's size on the fog
(from the distance and the slant) came out far too small toward the horizon, so the fine swells were never faded
there; now taken from the screen's own derivatives (a pixel's longer way on the fog), and the grain is gone. The
fog field's slope is lit at 60% and only near (its 500 m points read as grain far off).

## Milky fog, with no texture (11 Dec 2026)

Adrian, with a picture from about 6000 m: "I see that whatever we do, the textures repeat... let's try making the
fog milky, with no texture. What do you think?" Claude agreed: what read as repeating was the thin layer's patches
and the small swells lit strongly; a sea of fog seen from high up is mostly an even milk white anyway.

- The thin layer of patches is gone (`fog_wisps.gdshader`, its shadows on the top).
- Only the broadest swells (1.9 km) light the top, and gently: a soft milk white, a touch warmer facing the sun,
  a touch cooler in their hollows; the finer swells still shape it (the shore, the CPU's `fog_top_at`) but unlit.
- The mountains' shade and the melt into the sky at the horizon stay.

Then Adrian, discouraged ("whatever I do it looks artificial... I don't think I'll manage to make it look natural
with my rendering power"), passed on three more suggestions: a real texture rendered in Blender or a real aerial
photograph; a lower sun; the look of a drone's video feed (a fine vignette, a camera's contrast). Claude's view:
it is not the graphics card; the small hard ripples were the main artificial thing, and they are gone now. A
single texture repeats (that is what he saw, and the Blender tile read 2D); the scene's sun is baked into the
painted land, so lowering it for the fog only would not match; the camera feed is cheap and right for the story
(the player watches a drone's video). Next, one step at a time, each shown to him.

## The time of day, and the drone's camera (11 Dec 2026)

Adrian, on Claude's view that a lower sun would not match the land's painted light: "don't forget the mountains
have no shadows any more... we only have the LiDAR view under the fog... so we can play with the sun... even better,
we can make a light day-night cycle. And yes, add the camera effect." He is right: from over the fog almost nothing
of the painted land shows, and under it only the LiDAR sees.

- `Cockpit.set_hour`: the sun's path on a mid-October day at the scene's latitude (45.5°), from 7:00 to 17:00;
  8:00 to begin with (14° up, east-south-east); N an hour later, Shift+N earlier. It moves the sky's sun, the
  glider's light, the fog's light (`fog_sun`), bakes the mountains' shade on the fog again, warms the sky's
  horizon and the light (`day_light`), and warms and darkens the land's painted colours a little (`day_land`).
- On the fog, a low sun grazes: its flat top less lit and cooler, its broad swells facing the sun brighter, a sheen
  on it towards the sun. The first try warmed all of it to beige: the warm light now only on the lit side.
- `camera_feed.gdshader` on the cockpit view: a fine vignette, a camera's contrast, colours a hair less full, a
  lens's fringe at the edges, a faint grain changing every frame (three reads of the view a pixel: cheap).
- The fog trial now also looks towards the sun at 8, 12 and 16 o'clock (pictures `fog_7_hour_*`).

Not yet: the night (a dark sky, the fog under the moon, the land's painting dark; the LiDAR the same).

## The sky by the sun (11 Dec 2026)

Adrian: "can we add a skybox? would it look more realistic?" Claude's view: a photographed sky (an HDRI) has its sun
painted in, which the time of day would contradict, and its horizon seen from the ground; better a sky worked out
from where the sun is. Adrian: "sounds like a good idea". Godot's PhysicalSkyMaterial came out black, then grey (no
blue at all) in the Compatibility renderer, so a small sky shader of our own (`sky.gdshader`): deep blue overhead,
paling to the horizon's colour (`set_hour`'s, the same the fog melts into, so they meet), a halo round the sun and
its disc, the horizon warm on the sun's side when it is low, the sky a little dimmer then.

He also asked about storms: "lightning, more layers of cloud... would it look realistic, or not worth it on our
graphics card?" (answered in chat; see the log).

## The fog's real shape lit (11 Dec 2026)

Adrian: "before that, let's improve what we have: everything is very milky, there are no shadows, the crests of
cloud matching the peaks don't show... come with ideas, then we decide." Claude's six ideas: (1) light its real
shape (its field, following the land, rising over the ridges); (2) its mounds' shade on it; (3) its hollows darker;
(4) taller mounds over the peaks, some peaks out of it; (5) a silver rim against the light; (6) depth by distance.
Adrian: "ok, start with 1 and 2".

- (1) Its field's slope, worked out over 700 m (its narrow valleys, seen slantwise, read as cracks at first), lights
  it; its steepest flanks held not much darker than the rest (seen edge on they are thin lines).
- (2) `fog_shade.gdshader` now has its own mounds (lighter, softer than the land's shade), and no longer lets land
  under its top shade it. But its field covers every crest (Adrian's wish), so no land stands out of it to shade it,
  and its slopes are gentle (median 0.04, few over 0.2): its mounds shade it only when the sun is very low (a check
  over the field alone: 0.05% of it in shade at 8:00). Shadows need taller mounds: idea (4).
- Found on the way: the shade had been empty since the fog covered every crest; the trial now prints how much of
  it is dark. Its colour classifier counts the warm white of the lit sides as the fog's, not as land.

Adrian also asked: "we now have the fog's DEM, so to speak... if we make it in Blender, wouldn't it look more
realistic?" (answered in chat).

## Its mounds heaped higher (11 Dec 2026)

Claude proposed idea (4): taller mounds over the peaks, and some peaks out of the fog. Adrian: "no peaks out of the
fog, we can't render them realistically." So only the mounds: `tools/fog_field.py --heap K` raises its top by K
times how much it stands over its mean 4 km round (a gaussian), and only raises it, so every crest is still under
it (at least 80 m). Tried on the field alone (the share of it in its own mounds' shade, sun from the east-south-east):

| K | highest | slopes p50 / p90 / p99 | shade at 8:00 | at 7:00 |
|---|---|---|---|---|
| 0 | 2593 m | 0.08 / 0.17 / 0.29 | 0% | 19% |
| 1 | 3164 m | 0.10 / 0.26 / 0.50 | 4.7% | 32% |
| 2 | 3748 m | 0.11 / 0.37 / 0.72 | 8.9% | 41% |

K = 1 taken (some 650 m over Piatra Craiului's top). The fog trial's bounds for its highest and for its height over
Piatra Craiului widened to match.

## Its hollows baked in Blender (11 Dec 2026)

Adrian had asked: "we now have the fog's DEM, so to speak... if we make it in Blender, wouldn't it look more
realistic?" Claude's view: yes, as long as only what does not depend on the sun is baked (the time of day moves
it), and as one picture over the whole field (nothing repeating, unlike the tile). Adrian: "ok, try the bake in
Blender".

- `tools/fog_sky_bake.py`: its field (the B-spline as drawn, at 200 m) as a white surface in Cycles, under an even
  white sky, one bounce, seen from straight above: 2048 px over its 120 km (59 m a pixel), 64 samples, denoised;
  about a minute on 4 cores. At its true heights the sky's light on it was 0.94 to 1 (its mounds too gentle to
  hide much sky); with its heights lifted 12 times for the bake, 0.58 to 1 (half of it over 0.96): the Carpathians'
  arc reads in it.
- In the game (`fog_sky`, mipmapped): where it sees less of the sky, towards a cool grey-blue. Its mounds now read
  as shapes, their hollows shaded, at any hour.

## Its valleys filled, and it should move (11 Dec 2026)

Adrian, on the Blender bake: "it looks much better! can we raise the fog a little... I want the valleys to have more
of it, even if the peaks aren't as prominent... I think it would be more natural, what do you think? and I'd like
the fog to move too." Claude agreed: a sea of fog in an inversion fills its valleys and lies flatter.

- `fog_field.py --fill F`: raised by F times how much its top lies under its mean 6 km round (a gaussian), then
  `--raise M` all of it. With F = 1, M = 80 (over the scene): its lowest 5% from 795 to 1051 m, its middle from
  1516 to 1703 m, its highest from 3164 to 3244 m; at least 162 m over the ground everywhere. The bake of its hollows
  done again over it. The trial's bound for its least height over the ground widened.

- Moving: its swells did move, but unlit, and the one lit (1.9 km) drifted at 4 m/s, a few minutes to move its own
  size: none of it seen. Now the 640 m ones are lit too (gently: their slopes' light at 0.6, a pixel's floor of 50 m,
  so the 230 m ones stay unlit), and both broad ones faster: 14 and 18 m/s, changing shape over 25 and 10 s (the
  CPU's `FOG_SWELLS` the same: the trial's check, 0.002 m). Shown to Adrian as a GIF (24 frames, 4 s apart).

## Not as thick everywhere (11 Dec 2026)

Adrian: "should we make the fog not as thick everywhere? and a bake with Blender Cycles? would it look like
something?" Claude's view: its thickness is already known (its top over the ground): thin over the ridges (80 to
200 m), a kilometre and more in the deep valleys; a real one looks greyer and a little see-through where thin,
white where thick. Two ways: (1) a map of its depth, the shader greying it where thin (cheap); (2) a volume baked in
Cycles over the painted land, the land showing through where it is thin (more realistic from above; slantwise the
see-through would not be quite right; tens of minutes to render, once). Adrian: "ok, start with 1".

- `fog_field.py` writes `fog_depth.png` (1201 px over its 120 km, 100 m a pixel; the square root of its depth over
  1600 m): 162 to 1512 m, half of it under 384 m; the valleys' and ridges' branching reads in it.
- `fog_colour`: where it is under some 120 to 500 m deep, towards a grey a little darker (at most 55% of the way);
  over 500 to 1200 m, a touch brighter. Mipmapped. The branching of the ridges under it now shows as soft greyer
  bands, at any hour.

## The fog as a volume, baked in Cycles (11 Dec 2026)

Adrian: "ok, do option 2 too".

- `tools/fog_volume_bake.py`: the land round the scene (far.json's near level: its heights and its painted
  picture, on the same 120 km square as the fog's field) under a closed body of fog (its top the field at 200 m,
  its bottom under the land, its sides), an even fog inside it (Cycles works an even volume out without stepping
  through it), white, its light scattered up to 16 times; lit by an even sky alone; seen from straight above.
- Its density: at 0.012 a metre (some 250 m of sight, a real thick fog), all of it white: even 167 m over the
  ridges hid the land (as a real one would). At 0.004 (some 750 m of sight) the land shows through over the ridges,
  greyed, and the valleys stay white, branching as the land does; at 0.0025 more of it. 0.004 taken. 2048 px, 64
  samples: about 5 minutes on 4 cores.
- In the game (`fog_volume`, sRGB undone in the shader): its light multiplied by it, 70% of the way. Far off, seen
  slantwise, the southern slopes' north-south valleys squeezed into vertical stripes at the horizon: the bake
  faded where a pixel spans 120 to 500 m. With it, the depth map's greying is not used (the volume has it).

## "We're on the right track" (11 Dec 2026)

Adrian, with a picture from some 10 km over the ground (the volume bake, its mounds lit, the land showing through
it where thin, the sun low on the right): "we're on the right track, you know". What Claude sees in it to do next,
when he wants: at the horizon, a band paler than both the fog and the sky, its top edge a straight line (the fog's
melt into the horizon colour ends where the sky's own haze begins); where the land shows through, its painted
picture blotchy, as camouflage, seen from so high. Then the night, or the storm.

## The two finishing touches (11 Dec 2026)

Adrian: "ok, do the two finishing touches". **The horizon**: from high up the true horizon lies under level (some
3° from 10 km: the earth's curve), and the sky's gradient began at level, so between the two lay a band of the
horizon's colour with a straight top edge. Now the sky begins at the true horizon (`sky.gdshader`'s `dip`, set by
`Cockpit._fog_at` from the eye's height over the fog) and pales into it smoothly (an exponential, not the square
root that bent sharply at its foot): the fog's haze runs into the sky's with no line. **The land through it**: the
volume bake now blurs the land under it over 150 m (`--blur`), and the shader takes a coarser level of it, only its
light, not its colours (a cool grey), at 45% rather than 70%: the ridges under thin fog a soft shadow, not fields
and forests in patches. Claude's view: from so high a real sea of fog shows the land under it only as a shading,
so this is nearer the truth too.

## Four more touches suggested (11 Dec 2026, under discussion)

Adrian passed on Antigravity's advice on the view from 10 km: (1) the round mounds flatter on top, as fog under an
inversion is, with wind-made bands; (2) the pale band at the horizon narrower, the fog's texture carried further
out; (3) the sky much darker overhead from so high; (4) thin cirrus streaks for scale. Claude's view: (3) and (2)
are right and cheap (the zenith darkened by the eye's height; the fog's melt into the horizon begun later); (1) is
right too (a sea of fog is flat-topped; the mounds over the ridges softened into plateaus, the swells drawn out
along the wind); (4) the riskiest, a drawn sky texture can look painted, so last. Not yet decided.

Adrian: "ok, start with 3 and 2". **Done**: the sky darkens overhead with the eye's height (`sky.gdshader`'s `thin`:
nothing by 2.5 km, all of it at 12 km, a deep cobalt overhead), its pale band at the horizon narrower then; the
fog's melt into the horizon begins at 55% of the way to it (was 30%), and the land's shading through it fades out
only past a 2.5 km footprint (was 500 m), so its texture runs much nearer the horizon. No stripes came back.

Adrian: "ok, do 1 too, the flattened tops". **Done**: `fog_field.py --flat 1.0` eases off what its mounds rise over
their surroundings (4 km round) with a tanh, to at most 350 m, never lower than the cover that keeps every crest
under it. Over Piatra Craiului the dome that stood 700 m over the top is now a plateau some 4 km across, 150 m over
it (first tried: raising the shoulders round each top to it; too little change, the mounds' flanks too steep). Its
two broadest swells stretched along the wind, 2.5 and 2 times (the game's own reckoning of them too): long soft
bands. Its hollows and its volume baked again on the new field.

## The forests in the LiDAR view (12 Dec 2026)

Adrian, with a picture of the calm LiDAR view near a village: "the green patches? are they realistic for a LiDAR
view? if they're clusters of vegetation I don't really think so... no?". Claude's view: half right. Green for
vegetation is what LiDAR software shows (a classified point cloud: ground grey, vegetation green), so the colour
itself is a fair convention; but we painted it on the ground (under a forest the LiDAR sees the ground all the
same, grey), and soft, as watercolour stains (the crowns' cover per cell, smoothed), where a real one is grainy,
crown by crown, its edge sharp. Also: the patches are painted-map's trees, not a map of the real forests; the
slopes round Piatra Craiului are wooded nearly all over up to some 1700 m (not checked against the data).
Adrian: "ok, do it that way". **Done** (calm style): the ground grey everywhere; the forests as a LiDAR relief of
their crowns (`crowns()` in `lidar_ground.gdshaderinc`: one crown a cell of 5 to 9 m, by the trees' height, each a
dome lit from the north-west as the relief is), their edge broken crown by crown, a little darker, the gaps between
the crowns darker still; where a crown is under a pixel, their mean. The trees near the eye still drawn as points.
The vivid style unchanged (its points green where crowns are: those are the crowns' returns).

Adrian, seeing it: "it looks odd... take it out... and take out the green patches too... let's say the scanner
renders the trees in 3D by the points the trees are drawn as... what do you think?". Claude agreed: it is the more
honest picture (a scanner shows what it hit, where it hit it), and simpler. **Done**: the crowns' relief and the
green on the ground both gone from the calm style; the ground grey everywhere, the trees only their own 3D points
(out to some 1.1 km, as before; beyond, the slopes bare grey).
Adrian: "ok, take them out of the vivid style too". **Done**: its ground's points no longer green where crowns are;
coloured by their height alone, as everywhere else (the crowns' cover no longer read by the ground's shader).

## How much land for a Steam game? (12 Dec 2026, a question)

Adrian: "one more thing... for a game on Steam... how much land do you think would be ok to use? neither too big nor
too small?". Claude's view: about what we have, some 20 by 20 km of detailed land (400 km2: the Piatra Craiului
massif, Zarnesti, the valleys round it), the 120 km round it as a backdrop. The game's own measure: the quadcopter
crosses 20 km in some 18 minutes at 65 km/h, about one battery (25 min), the glider in some 12; from the mother at
6000 m it is all in sight. Other games for scale: GTA V some 80 km2, Arma 3's Altis 270, Ghost Recon Wildlands some
440; flight simulators far larger, but sparse up close. What matters more than its size is how much there is to do
and see per square km; the data now some 100 MB a region. Bigger: more regions of this size (Bucegi, Fagaras, ...),
each its own map, rather than one huge one. Not decided.

Adrian: "yes... I'd do some mountain regions and then an urban region like Brasov". Claude's view: a good order.
Brasov sits in the Barsa depression, famous for its winter inversions (a sea of fog over the city, the mountains
round it out of it): the game's fog at its most real. A 20 km square round it holds the city and Tampa, Postavarul,
Poiana Brasov: urban and mountain both. What a city asks for: far more buildings (blocks, their heights from OSM),
the LiDAR's houses drawn by the tens of thousands (to be measured on the laptop's graphics), streets and people.
Before more regions: one region whole, as a game (its missions), first.

## A more dramatic sea of fog? (12 Dec 2026, under discussion)

Adrian: "what else can we do with the sea of clouds to look more dramatic? can we raise it by another 500 m? and come
up with more ideas". Tried: `--raise 580` (its top 979 to 3308 m, at least 660 m over the ground), its hollows and
its volume baked again (also at a thinner density, 0.0015). Claude's view: less dramatic, not more. Thick
everywhere, the land under it no longer shades it anywhere, so it goes milkier and more even (the volume's light
from 0.64 to 0.79 where darkest); what reads as drama is contrast, light and something for scale. Kept as it was
(not committed); pictures sent. Ideas put to Adrian: a glory (the drone's shadow on the fog in a rainbow ring, the
sun behind the eye); a higher cloud layer whose shadows drift over the sea; sunrise and sunset (the fog pink and
gold, long shadows); the moon over it at night; descending through its top (the light going, droplets on the lens).

## Forward+ and a photographed sky (12 Dec 2026)

After the glory and the lens drops were set aside ("I saw the pictures and they don't look ok... you should take an
upgrade on the artistic side using outside things"), Claude's advice was to stay in Godot and take what can be
taken from outside: Forward+ (Vulkan) for the look, Poly Haven's HDRI skies, and concept art and image-to-3D
models made by Adrian; Unreal Engine 5 ruled out (it does not run on Intel UHD, there is no GPU here, and it would
mean writing the game again). Adrian: "ok, try Forward+ with an HDRI sky from Poly Haven".

- **Forward+ runs here** on a software Vulkan (lavapipe), slowly but enough for the trials.
- **The first pictures came out washed out**: Forward+ takes a shader's colours as linear and converts them for the
  screen; GL Compatibility, as we use it, shows them as they are, and all our colours were tuned on it. The fix:
  `SHOWN()` (`shaders/shown.gdshaderinc`), sRGB to linear first on Forward+, nothing on GL; the fog's white now
  the same on both (mean 195-200 on both).
- **The sky**: Poly Haven's *Rustig Koppie Pure Sky* (CC0, 4k; *Syferfontein* first, but it has a plume of smoke
  on its horizon). Its sun is 28° up: the hour is set to when ours stands as high and the picture is turned so its
  sun stands where ours is. Its band of low clouds along the horizon (photographed from the ground) looked odd
  over a sea of fog: below 10° each row fades to its own mean colour (the haze kept, the clouds gone).
- **How it looks** (Claude): a real sky, with small cumulus overhead and a true sun glare, is richer than ours;
  but a 28° sun flattens the fog (that is how the fog is lit: the high sun takes away its relief), so the
  morning scene, at 14°, is more dramatic on GL. A low-sun HDRI (Poly Haven has dawn ones) would suit the fog
  better. One Vulkan error remains (a texture both drawn into and read: likely the fog shade's bake); harmless so far.
- **Only on Forward+**: the game stays on GL Compatibility (Adrian's laptop); Forward+ is started by hand
  (README, "Start it"). All 11 trials pass on GL.

## A low sunrise sun in the photographed sky (12 Dec 2026)

Adrian: "ok, try an HDRI sky with a low sunrise sun". Twelve of Poly Haven's "pure skies" with a sunrise or sunset
sun were looked at side by side; two tried in the game:

- **Rocky Ridge** (sun 5.8° up, cirrus fanning out from it): the view towards the sun is the most dramatic so far,
  a warm orange glow over the fog; **chosen**.
- **Mpumalanga Veld** (sun 8.6° up, clear, deep blue, a star of a sun): clean and natural, quieter
  (`ODYSSEY_SKY=mpumalanga_veld`).

What went wrong on the way: such a sun is up to half a million times as bright as its sky, and the game draws the sky
without tone mapping: the first try had a quarter of the sky burnt white, and the calming of the low band (a mean
of each row) spread the sun into a white stripe right round the horizon. Now `tools/photo_sky.py` makes each sky
ready once: the brightest light rolled off softly under white, the low band of grey haze replaced by the sky just
above it (the sun and its glow kept), written as an 8-bit PNG (3-4 MB instead of 15-18). Rustig Koppie (28° sun)
was dropped.

Claude: the sunrise photo suits the sea of fog much better than the high sun; on the side away from the sun the
photo's sky is paler and greyer than our own deep blue, and at 10 km it does not darken overhead as ours does
(a photograph from the ground); the band carried down shows faint vertical streaks there. Only on Forward+;
all 11 trials pass on GL.

## The photographed sky on the laptop too (12 Dec 2026)

Adrian sent a picture from his laptop (the drawn sky, 08:00): "I don't see the clouds above". The photographed sky
was only on Forward+, and the laptop runs GL Compatibility. Now that the skies are made ready as plain 8-bit
pictures (nothing brighter than white), GL Compatibility draws them exactly as Forward+ does, so the photo is the
sky by default on both. **K** switches to the drawn sky and back; N (the hour) goes to the drawn one, since the
photo's sun cannot move. The fog trial checks the drawn sky's colours, so it switches the photo off first.

## The day cycle and the fog's edge (12 Dec 2026)

Adrian, on the laptop, with the photographed sky: "doesn't look bad at all from my point of view... but how do we do
day/night cycles?". A photograph's sun cannot move; Claude proposed a series of photographs of one sky through a
day, faded one into the next, and found Poly Haven's *Qwantani* series (dawn, sunrise, morning, mid-morning, noon,
afternoon, late afternoon, sunset, two dusks, moonrise, night: one place, CC0). Adrian: "ok, start with the day
cycle and smooth the fog's edge".

- **Ten skies**: the nine of Qwantani from dawn to the first dusk, and Rocky Ridge's cirrus at sunrise (7:06,
  where a flight starts). Each one stands at the hour our sun is as high as its; the photos' noon sun is 50° up,
  ours in October 36°, so their heights are lowered towards midday. Between two, one fades into the other, each
  turned so its sun stands where ours is; the sun jumps a little up or down as they fade, which at this pace does
  not show.
- **Each photo's exposure**: Poly Haven evens them out, so their dawn came as bright as noon, a pale lavender
  white. `tools/photo_sky.py --gain` brings them to each other (dawn 0.2, sunrise 0.25, sunset 0.47, dusk 0.12).
- **The hours** now run from dawn (6:09, the sun 4° under the horizon) to dusk (17:51), by themselves: 2 minutes a
  game hour, the day in 23 minutes, then dawn again (night: later). With the sun under the horizon the fog is lit
  as from a sun a degree up (from below it would light it upside down), dim and cool, and greyer (`fog_sun.w`).
- **Memory**: only the two pictures either side of the hour are kept, the next one read ahead on another thread
  (a first try crashed on quitting: the threads now wait for each other).
- **The fog's edge** (his picture: small steps along the horizon): two causes. Godot's own haze (one colour all
  round) lay over the far fog, a grey line under a sky of many colours: the fog's top no longer takes it (it melts
  by itself). And its melt into the sky started too late: its far crests, often at 60% of the horizon's distance,
  are its edge; now it melts from 35% to 60%, into the photographed sky's own colour just above it (the photos'
  low band made one even colour under 2°, so the two meet). The edge is now a soft band, no steps. (A sun just
  over 2°, at sunrise, was first carried down as an orange pillar, then as an orange block: now the row is held
  under twice the haze's light and blurred across before it is carried down, eased in over 1.5°: a soft glow.)

Claude: the cycle works and reads as a day; dawn and dusk are the most beautiful. What still shows: Qwantani's
midday skies are a grey-blue (a photograph from the ground, at 1,500 m in South Africa) and dark down to the
horizon, so at noon, away from the sun, the white fog meets a dark sky, softly now but with a strong contrast; and
the sky does not darken overhead with height as ours did. All 11 trials pass (the fog trial checks the drawn sky).

## One sun (12 Dec 2026)

Adrian, a picture of two suns one above the other: "it's not really ok that 2 suns are seen". Between two
photographs each still had its own sun, at its own height (the morning's at 18°, the mid-morning's at 31°), and
halfway through the fade both showed. Now `tools/photo_sky.py --unsun` takes each photo's sun out: within a few
degrees of it the sky is filled in from a ring round it (its colour round the ring, eased to the ring's mean in
the middle: no seam, no hole), and the sky shader draws one sun where ours is (a broad halo, a brighter one close
round it, its disc; `photo_sky.gdshaderinc`). For the high suns the ring is wide (14° to 24°: the camera's
starburst reaches that far); for the low ones at sunrise and sunset narrow (2° to 6°), so the photos' orange glow
along the horizon stays. Two first tries at filling (a blur of the sky round it) left a darker hole and an oval
edge. All 11 trials pass.

## The night, with the moon (12 Dec 2026)

Adrian: "ok, now do the night with the moon". The time now goes round the clock (a day and a night in 48 minutes;
N an hour on, round). Four more of Poly Haven's *Qwantani* photos (the same place, after dusk): *dusk_2* (the sun
some 10° under the horizon), *moonrise* (a low moon in a blue moonlit sky, faint stars), *night* (a long exposure,
the Milky Way) and *moon_noon* (the moon high). Poly Haven evens out each photo's exposure, so all four came as
bright as a day; they are brought down 20 to 50 times (`--gain`), the grey night photo made a moonlit blue
(`--tint`). The cycle after dusk: dusk_2 18:24, moonrise 19:24, night 22:00, moon_noon 00:36, night 03:12,
moonrise again 05:00 (the moon setting), then dawn.

The moon is full, opposite the sun: mid October at 45.5° N it rises as the sun sets, stands 52° up at midnight in
the south and sets at dawn. The photos' own moons are taken out (a new `--deglow` in `tools/photo_sky.py`: how much
brighter the sky is than its row's median, by the angle from the moon, the median over each ring round it, divided
out; then the disc with `--unsun`); the night photo also had a broad glow along the horizon (a town's or a moon
just under it), taken out the same way. A first try with a plain blur left a dark crater round the glow; the ring
median does not. The sky shader draws our moon where it is, with its seas (a few darker grey patches) and a faint
halo; the night photos are turned by the moon, as the day's by the sun.

At night the light is the moon's: the fog, the land and the glider are lit from it (the direction passes from the
sun's to the moon's as the sun goes 9° to 12° under the horizon), the mountains' shade on the fog from it too, the
sheen on the fog's top towards it; the fog a dim blue-grey, a fifth of its daylight (`fog_sun.w` now 0 to 1 for
dusk, 1 to 2 for the night; a first try, a saturated navy, read as dark blue cloth), the land and the ambient light
dimmed. The photos' horizons at night had a town's orange and brown in them; under 30° their colour (not their
light) is now the sky's at 30° (`--hue`). The drawn sky (K) goes dark too and
its sun is drawn where the moon is.

Claude's view: at moonrise and moonset (the moon low, its sheen on the fog) it looks best; at midnight, looking
up at the moon, the view is mostly a dark sky with stars, the fog a dark navy strip. The night photo's Milky Way
is faint after bringing it down. A whole night at 2 minutes an hour is 24 minutes of dark: maybe the night should
pass faster, Adrian's call.

## The jagged line at the horizon (12 Dec 2026)

Adrian, a picture of a low sun over the fog: "jagged zones can be seen... can we remove every case where the line
shows jagged like that?" Under the sun's halo, where the fog's far edge meets the sky, a darker line in steps of
pixels. The cause: the sky draws the sun's halo over the photograph (`photo_sky.gdshaderinc`), but the fog's far
edge, which melts into the photograph's own colour, did not have the halo, so near the sun the melted fog was
darker than the sky just over it; with the edges not smoothed (MSAA off on the laptop) the line went in steps.
Now the halos (the sun's and the moon's: `photo_glow`) are added on the fog's melted edge too, so the fog meets
the sky at the same colour and no line shows. The drawn sky (K) had the same: the fog melted into one colour,
the sky drew a warm side and the halo; now the fog's edge has them too (`drawn_sky` in `fog_sea.gdshader`). Two
first tries were wrong: melting the fog's far crests where they
are seen edge on (the pixel's size came out negative on GL Compatibility, whose projection is flipped, and melted
all of the fog); and melting it all earlier (hazier, and the line stayed, being the halo's). The fog's own mounds
near the eye still show their outline against the sky (they are real shapes); smoothed when MSAA is on. All 11
trials pass.

## The real hour (12 Dec 2026)

Adrian: "how do we do real time... I propose we make the local time live... even if it is pitch dark when the
player plays... not that relevant, as he mostly stays on the maps and the LiDAR. What do you say?" Then, while it
was being done: "and on remote desktop... it should be the local time of the PC of the one who plays... makes
sense, no?"

Claude's view: agreed; it costs nothing and the world goes on without you (a player at night flies by the moon and
the LiDAR, as a real crew would). A first version took the sun's real hour at Piatra Craiului (from UTC, the same
for everyone); on Adrian's second message it became the player's own: the clock of the computer the game runs on,
in its time zone, the summer time's hour taken off (so noon by it is about the sun's noon). It moves every 10 s
(the sun moves 0.04° in that time; the mountains' shade on the fog is baked again each time). N moves it an hour
on (Shift+N back), as a shift from the real hour; Ctrl+N back to it. The accelerated day (DAY_FLOW, 48 minutes)
is gone. Trials keep their fixed hours.

Over remote desktop the game can only read the clock of the computer it runs on. Windows' Remote Desktop can pass
the player's time zone on to it ("time zone redirection", a setting on the host); otherwise the host's hour is
shown. When the game runs on the player's own computer (odyssey.bat), it is theirs.

Adrian, then: "do the sun by the real date too". The sun's declination now comes from the computer's date (from
-23.4° at the winter solstice to +23.4° at the summer one: noon 21° to 68° up at 45.5° N). The photographs are
placed by mid October's sun (PHOTO_DAY's hours), so they now follow the sun's height: the hour October's sun stands
as high as today's, on the same side of noon (`_october_hour`). Near the horizon, from 18° under it (the night's
darkest twilight) to 10° over it, the same height, so the dawn's and dusk's photos come at the right light; above,
the day's noon is October's noon, stretched or squeezed between; below, its midnight is October's. Checked through
the year: continuous, noon at noon and midnight at midnight; at midsummer the night's photos pass in a few hours,
as the night is short. Pictures of a mid December day: sunrise about 7:40, the noon sun low, sunset about 16:20.
Trials keep October's sun.

Adrian: "do the 20 minutes' correction for Romania too". When the computer's standard time is UTC+2 (Romania's;
its summer time taken off), the hour is the sun's own at the scene's longitude (25.2° E): the zone's clock is the
30th meridian's, so the sun's noon comes 19 minutes after the clock's. In other zones the clock's hour stays (the
game cannot know where the player is). The message now says "by the sun" (in Romania at 18:19 by the clock:
"18:01 by the sun").

## The bible of 12 Dec 2026

Adrian: "I'm sending you the updated game bible... update it too with what you have... this is the latest version,
ok?" DESIGN.md is now his new version, whole, translated (Operator 3742; the corporate Remote Desktop; the fleet of
2 aeroplanes, 2 quadcopters, 2 rovers; the map that develops from a 2D/DEM into the Blender render as it is
scanned; the thermal camera; 4 sectors with no real names; cloud brightening as the cause; the ending on the
crest). Nothing of the old one kept over it. At its end, an appendix of Claude's: what the game already has that
agrees with it.

Where the game differs from it now (for Adrian to decide; nothing changed in the game or the bible):

1. **The Mother Drone flies anywhere**: the bible's is a solar glider that never goes under the fog, cruising in
   wide orbits; the game's is flown free with a strong engine (14 m/s of climb), can go down into the fog, and
   PgUp/PgDn move it for debugging. It starts at 6000 m; the bible's view from above is at about 10 km.
2. **Deep in the fog it is white**: the bible wants the light to fall going down (bright white above, cold grey,
   very dark grey at the ground, black in caves); in the game the view goes white within metres and stays white.
3. **The sky**: the bible's sky over the sea of clouds is a deep, clear blue; the game's is photographed, with its
   clouds (cirrus), through the day and a night (dark, the moon). The day and night follow the real time, which
   the bible asks for; the clouds over it are the difference.
4. **The map from the start**: the bible's starts as a 2D/DEM schematic and develops into the Blender render
   where it is scanned; the game's map is the whole Blender render from the start.
5. **Real names**: the game shows "Piatra Craiului" (the window's title "FLIGHT TEST · Piatra Craiului", Mission
   Control's message); the bible wants only codes (SECTOR 01, GRID-XX).
6. **The operator**: the game's console still says Operator 14 (`console.gd`).
7. **The console's clock is UTC**; the bible's Remote Desktop clock is the player's local time (the sky already
   follows the local time).
8. **The ground on the LiDAR**: the bible's low flight is over 4 m-a-pixel ground; the game has 2 m round the
   probe (from the Blender render's heights) and 20 m beyond. Finer than asked, so not a conflict of look, but a
   cost the bible may not want for every sector.
9. Not built yet (no conflict): the thermal camera, the aeroplane drones, the rovers, orange animals, the chat,
   the corporate UI (EFFICIENCY, ROTATION HOME, AUDIT_RECORDER), the archive slider, caves, wrecks, sound (the game
   has none, as the bible wants).

## The bible is the rule (12 Dec 2026)

Adrian: "what I sent you earlier is the new rule and the new lore... overwrite everything". So DESIGN.md is his text
alone (the appendix of what the game had, Claude's, taken out of it: kept below), and it is over everything decided
before it, here and in the game. Done at once in the game: the operator is 3742; no real names on screen (the
scene's code, `SECTOR 01`, in the window's title, the map's caption and Mission Control's message; scene.json may
carry a `code`); the console's clock in the player's local time, not UTC. The larger differences (the Mother Drone
over the fog only, the light going dark down in the fog, the sky over it, the map developing as it is scanned) are
the next steps, one by one.

What the game had of the bible that day (the appendix, as written):

- **The sea of fog (sections 2, 8):** over all of Sector 01's land (Piatra Craiului, Zarnesti, the valleys round
  it), nothing of the ground out of it; its top follows the land in broad swells that drift and change, lit by the
  sun, the mountains' shade on it; it melts into the sky at the horizon. In it the optical view closes in to white
  within metres; only the LiDAR sees.
- **The sky and the light (sections 2, 5):** the sky is photographed (Poly Haven, CC0), faded through the day and
  the night: dawn, sunset, the night's stars and a full moon; at night the fog, the land and the drones are lit by
  the moon. **The time is the player's real local time** (the computer's clock; in Romania's time zone the sun's own
  hour at the scene), and **the sun follows the real date** (its path that day: low in winter, high in summer).
- **The LiDAR camera (section 2):** the relief at 2 m round the probe (from the Blender render's own heights), the
  trees as their points and hulls (white lines turning red when near: an obstacle warning), the houses solid with
  their doors and windows, the roads; a sweep from the drone (B) and a fade with depth; a calm and a vivid style.
- **Red stick figures (sections 2, 6):** people walking on the paths near the strip, seen as red vector stick
  figures on the LiDAR (a first probe of it).
- **The map (sections 2, 6):** the photorealistic Blender render of the area (1 m a pixel round the ridge, 4 m
  round it, 24 by 24 km), laid on the 3D ground too.
- **The fleet (section 3):** the Mother Drone over the fog, the land seen from it through its camera (360 degrees,
  zoom); a quadcopter dropped from it, holding a fixed point by itself (hover) 30 m over the ground, flown by the
  mouse. A HUD of the drone's: pitch ladder, height over the ground, radio static as the link weakens. For now the
  drones do not break (the losses come with the story).
- **The windows (section 5):** the probe's feed is a window, movable and resizable; a console signs the operator
  in.
- **The scale (section 7):** about 20 by 20 km of detailed land for Sector 01, the real land round it to the
  horizon as a backdrop.

## The mother over the fog (12 Dec 2026)

The first of the bible's big differences. Adrian: "yes, do that... but the drone is controllable, for now it will
fly at 5000 m, not 10 km... but it will not go down under the fog, that's right".

- The game starts at 5000 m (was 6000), about 4 km south of Piatra Craiului's top, on the map's line of sight.
- She is still flown free, by the keys or the mouse; but the fog's top is her floor: never nearer it than 150 m
  (`FLOOR_OVER`). Diving onto it she is held level there, riding the swells as they rise and fall, free to climb off
  again; once each time the panel says "the mother stays over the sea of clouds... only the quadcopters go in".
- PgDn (debug) never takes her under it either; R in the game takes her back to the start in the air, since the
  strip is under the fog and she never goes there. The trials keep the old flight (the strip, the wall) and test the
  floor on their own.
- My view: a floor, not an autopilot that fights the stick, keeps her "controllable" as Adrian wants, and keeps the
  bible's rule that the mother lives above the clouds and the quadcopters are the only eyes inside. The peaks that
  stand out of the fog are still ground she can touch. The 10 km and the solar glider's wide orbits wait.

## The light dies out in the fog (12 Dec 2026)

The bible's second difference. Adrian: "yes, do the light that dies out in the fog". The bible: "the light falls
realistically with height: bright white above, cold grey in the middle, very dark grey / heavy gloom at the ground,
black in caves (visibility about 0, forcing the switch to LiDAR/thermal)".

- Inside the fog the painted view was all white down to the ground. Now its colour goes from white at its top
  (0.9) to a cold grey halfway down to the ground (0.5, bluish) to a heavy gloom at the ground (0.06). It is
  measured from the fog's top down to the ground under the eye, so it is "halfway down" whether the fog is 200 m or
  1000 m deep there.
- All of it as lit as the hour has it: a little warmer with a low sun, dimmer at dusk, at night only the moon's
  faint light through it (almost black).
- Visibility stays as it was (half a metre deep in it): the gloom is a colour, not a picture. That is what the bible
  wants: near the ground the operator switches to the LiDAR.
- Caves (black) wait for the caves.
- My view: tying it to the share of the way down, not to metres, keeps the three bands the bible names everywhere;
  a thin fog over a ridge still ends dark at its ground. If it reads oddly there, a mix with the metres of fog
  overhead is a one-line change.

## The bible updated (12 Dec 2026, later)

Adrian sent the bible again: "the updated bible is here". DESIGN.md is its translation, whole; it stays the rule.
What changed from the morning's version:

- **The map's 3 layers, by the 3 classes of drones, from only 2 Blender renders a sector:** the aeroplane develops
  `blender_terrain_only` (the buildings hidden: relief, valleys, forests), the quadcopter `blender_full` (the houses,
  the villages, the caves, the wrecks), the rover a live vector layer (roads, barricades, under the canopy, the
  evidence). The DEM schematic is now contour lines and a grid (no OSM look).
- **Each drone's limits:** the aeroplane cannot resolve structures (`[UNRESOLVED STRUCTURE]`); the quadcopter is
  slow, short of battery, sensitive to wind, and cannot get under dense crowns; the rover is very slow and stopped by
  steep slopes, and needs the other two to find its route.
- **The Mother Drone "locked above the fog as a rule"** (`SAFETY LOCK · ALTITUDE FLOOR`), with a climax exception:
  `MANUAL OVERRIDE`, the lock turned off near the end, the whole Mother taken down under the clouds by hand
  (`SOLAR INPUT: 0%`, `ALTITUDE VIOLATION`), as a last relay or a sacrifice.
- **A new section 10: seven types of scientific mission** (`LIDAR DEM SURVEY`, `CANOPY & FLORA INDEXING`,
  `FAUNA BIO-CENSUS`, `STRUCTURAL INTEGRITY SCAN`, `ATMOSPHERIC / AEROSOL SAMPLING`, `THERMAL / GEOTHERMAL SURVEY`,
  `SIGNAL & BLACK-BOX RECOVERY`), each with its drones and what appears along the way.

In the game now: the floor the mother was given this afternoon is the bible's `SAFETY LOCK · ALTITUDE FLOOR`, and
says so. My view: the 2-render plan suits what we have. The Blender render today is a single one with the houses
in; rendering a second without the buildings' collection is a known, cheap step (the same scene, one collection
hidden), and then the developing map has its first two layers. The `MANUAL OVERRIDE` fits naturally on the floor
already there: it is the one switch that lifts it.

## The golden rule, and one giant map (12 Dec 2026)

Adrian, on the area he wants (Piatra Craiului, Bucegi, Brasov as the city; about 45 x 40 km, 1800 km2): "the
golden rule is that nothing is seen outside the fog... everything without exception is covered by fog". And: "can
we make one giant render of the whole ground, like StarCraft's map? at a really good resolution? it doesn't have to
be done all at once now, but can it be done?"

- **The golden rule** holds in the game already: the fog's top (fog.json) follows the land in broad swells and is
  at least about 150 m over all of it (the fog trial: none of 243 987 places out). Over Bucegi it must clear Omu
  (2505 m): its top there about 2650 m or more, the mother's floor 150 m over that; 5000 m stays well above.
- **One giant map: yes.** Rendered by blocks (as the 7 x 7 km blocks at 1 m a pixel now), laid side by side into
  one picture seen from a single angle, cut into tiles and loaded only where the eye is (a coarse level under it
  for the zoomed-out view), as a strategy game's map. On integrated Intel it is light: a 2D picture, a few tiles at
  a time.
- **What it costs, by this machine's pace** (a 1 m block, 49 km2, about 50 minutes on four cores): 1800 km2 at 1 m a
  pixel about 30 to 35 hours a layer, the bible's two layers (`blender_terrain_only`, `blender_full`) about 65
  hours; about 300 MB a layer as JPEG. At 0.5 m a pixel four times both. Done block by block, any time, sector by
  sector; on a computer with a graphics card for Blender much faster.
- My view: 1 m a pixel is the right "really good" for it: houses, roads, single trees read; finer adds size more than
  what is seen from a map's height. One fixed angle (as now, 35 degrees from the south) keeps the blocks seamless.

## One Blender render, with the houses (12 Dec 2026)

Adrian: "as lore we already know where the houses are... so I don't think we'll need one with houses and one
without... the corporation already has the data on where the buildings are". The bible itself says so in section 6
("the villages stay on the map... everyone knows the settlements exist; the corporation marks them DEPOPULATED").

- So one Blender render (the archive, houses in), not `blender_terrain_only` + `blender_full`: half the render
  time. The map's layers become: the cold schematic (DEM, roads, vegetation patches, buildings: drawn from the
  data, minutes, for the whole area), the Blender archive developed over it where scanned, and the live vector
  layer of what is there now.
- My view: it is the more coherent lore. The archive is exactly what the corporation already has: what was there
  before the fog, houses and all, beautiful. What it does not have, and what the drones add, is the present: which
  houses are lived in, warm, barricaded, ruined; the cut clearings, the moved cars, the caves, the wrecks. The
  quadcopter's part is then to resolve that (vector marks, `[UNRESOLVED STRUCTURE]` turning into evidence), not
  to paint houses in. The aeroplane develops the archive quickly; the rover confirms on the ground.
- DESIGN.md corrected at Adrian's word ("correct it in the documentation"): sections 2, 3 and 10 now have the
  schematic, the one Blender archive with the houses, and the vector layer of the present (the quadcopter resolving
  the structures, the rover the roads and the evidence).

## The bible updated again: extraction from the present (12 Dec 2026, evening)

Adrian sent the whole bible again ("update"); DESIGN.md is its translation, whole, and the rule. It overrides the
"one Blender render" decision of an hour before:

- **Extraction from the present.** The working map starts empty of urban detail: the DEM, contours and basic roads
  only, no houses. The Corporation knows where the houses were but withholds the old data
  (`PRE-EVENT DATA WITHHELD TO PREVENT OPERATOR BIAS — EXTRACT PRESENT-DAY TELEMETRY ONLY`). So two Blender renders
  again: `blender_terrain_only` extracted by the aeroplane, `blender_full` by the quadcopter, the vector layer by the
  rover (now with soil analyses). The reconstruction is `AI SURFACE RECONSTRUCTION · PRESENT LIDAR SYNTHESIS`.
- **The forbidden comparison:** since old data were withheld, finding `ARCHIVE v1.0` and laying it over the present
  with the slider is itself a breach of the rules.
- **3 sectors:** 01 Piatra Craiului and Zarnesti (limestone, caves), 02 Bucegi (conglomerates, the plateau, the
  relays), 03 Brasov (the city). Fagaras is out: this settles my question of the afternoon.
- **An 8th mission type:** `GEOLOGICAL / KARST & SOIL SURVEY` (quadcopter + rover): the karst voids lead to the
  caves, the cave of the hijack among them; the rover's soil analysis finds synthetic aerosol residues, the first
  proof of the geo-engineering.

My view: this is better than my "one render" argument. Withholding the past makes the two renders a story, not
just a mechanic: the houses appear on your map only when your quadcopter has seen them now, and the past becomes
contraband. It costs the second render, softened as said: a tile with no buildings renders once for both layers.
For the studio: the schematic layer must then have **no buildings** (only the DEM, contours, basic roads,
vegetation patches), and the two Blender layers come back.

## The mother maps the ground, from nothing (12 Dec 2026)

Adrian: "and the terrain data too will be made by the mother drone from high up... so when I start the game I have
no data at all (the corporation has it, but it is not relevant to share it with the operator... the mapping starts
from 0 anyway)". Added to DESIGN.md (sections 2 and 3) as his.

- The map's layers, bottom up: nothing; the schematic (the DEM, contours, basic roads), mapped by the mother over
  wide swaths round her path; `blender_terrain_only` by the aeroplane; `blender_full` by the quadcopter; the vector
  layer by the rover.
- My view: it gives the mother a job of her own and the first minutes a clear, quiet loop: fly wide orbits, watch
  the cold map draw itself round you. A real touch for it: an optical LiDAR does not get through a dense cloud, but a
  **synthetic-aperture radar (SAR)** does: it is how the ground under clouds is mapped from orbit and from the air
  (InSAR: heights). A coarse radar map from her (tens of metres) and the fine LiDAR from the small drones under the
  fog fits the bible's rigour, and says why she can map from 5 to 10 km and the others must go down. Adrian's call.
- In the game: the cold schematic is drawn from the data for the whole area (the studio's "schematic" layer), and
  the game shows only the part the mother has swept. Nothing for the studio's prompt changes.

## The map is 1:1 (12 Dec 2026)

I had suggested the Blender render (the corporation's "reconstruction") could show the forest whole where the LiDAR
shows a clearing cut since: the beautiful picture lying, the sensor telling the truth. Adrian: "no no... it would be
too confusing... everything the drones render appears on the Blender render... best, I say, the map will be 1:1".

- So one world: what the drones scan appears on the map exactly as it is. The render and the LiDAR view already
  come from the same data (`export_lidar.py` reads the diorama's own `scene.npz`: each tree's place, height and
  crown, each building), so they agree tree for tree today.
- The vegetation: patches only in the radar's schematic (forest or open ground); every tree, the forests, meadows
  and fields in the Blender layers (`blender_terrain_only` and `blender_full`); in the live LiDAR view the same trees
  as points and hulls.
- Any change of the present (a clearing cut, a barricade) that should be on the map is then in the world itself,
  rendered so, not a discrepancy between two pictures. The lie the bible keeps is elsewhere: the people cleaned out
  of the reconstruction, the `[CLASSIFIED]` patches, `ARCHIVE v1.0`.
- Added to DESIGN.md (section 2) as his.

## The map tiles: the studio makes them, as the StarCraft view, from the south only (12 Dec 2026)

Adrian wants the map tool in painted-map's studio ("all in one place... maybe I'll use the map for something else
too"), to render tile by tile on his laptop, pausing and coming back. Decided along the way:

- 1 m a pixel ("1 stays"); 0.5 m only, perhaps, for the 3 to 5 key story patches.
- The view as the game's map was from the start, the StarCraft one, not a top-down orthophoto: a parallel camera
  looking north, 35 degrees down (painted-map's DIORAMA_TILE, on my branch there; the studio's chat is to bring it
  to main).
- From the south only. Measured on Sector 01's relief (20 m grid): hidden from the south 2.2% of the ground (5.0%
  over 1200 m), squashed north faces 4.5%; a second view from the north would leave 0.1%, all four 0.00%. Each view
  doubles everything; a map that does not turn keeps the north "up". A north view later, only for a few mountain
  tiles, if ever.
- Three layers on one grid: the schematic (the radar's cold map, no buildings, minutes), `terrain_only` and `full`
  (a tile without buildings rendered once for both); and the preparation's trees and buildings exported with them,
  so the game's LiDAR is the same world, 1:1.
- Adrian has given the studio's chat the prompt (my last version, in the conversation). Next here: the game reading
  the tiles and revealing them (the mother's radar, the aeroplane, the quadcopter).

## The game's own map tool: harta.bat and the grid (13 Dec 2026)

Adrian: "I think you'll have to make a tool like studio.bat here, so I run it separately... because we are going
into details that are the game's alone and I don't want to mix them... take the concept and the data from over
there." Then: "yes, start with harta.bat and the grid."

So `harta.bat` beside `odyssey.bat`, the same clone, a small Python server and a page in the browser
(README, "The game's map tool"). Step 1 is the area and the grid: the geometry copied from painted-map's
`ortho.py`, so whatever renders there later fits these tiles exactly. The default area, Piatra Craiului to Brasov,
comes to 13 x 11 = 143 tiles of 4 x 4 km (4000 x 2294 px at 35 degrees), one row more than the area's ten because
the mountains, seen aslant, rise above its northern edge. The rows' edges are not straight on the ground: they bend
south over the ridges, as the view from the south meets them sooner. That is the StarCraft view's price and why
the grid has to be worked out on the relief, not drawn as squares.

My view: one tool apart is right. The studio is for posters and other people's maps; here every layer will carry
the game's rules (what the radar sees, what it does not), and those should not leak into the studio.

## The first mission: the Mother falls from orbit (12 Dec 2026, an idea for later)

Adrian: "I thought the very first mission could be the launch of the mother drone from space... on the camera,
the earth covered by fog, the camera's telemetry, and you see how it nears the ground, unfolds its wings and
begins to fly over the land... am I thinking too far ahead?"

Not too far: it is the best possible opening, and it teaches the game's first rule (nothing is seen under the fog)
before a single key is pressed. A re-entry capsule, the fog's white seen from 100 km, the telemetry counting down,
the wings unfolding at some 25-30 km, then the glide down to 5000 m over the sea of clouds. To be made after the
map's reveal works (the Mother's radar has to have something to map when she arrives). Not yet in the bible:
Adrian's to decide.

## The grid fixed for good (13 Dec 2026)

Adrian: "the tiles should be made fixed for good... you could change the grid's size but the squares would always
be the same... so if we add areas or take some away, we don't have to render an area again. E.g. each tile has an
id number and it will always be on the map at exactly the same coordinates."

Right, and it works because of the view itself: the camera is parallel, so a tile's picture is a fixed box of the
picture plane, the same whatever area it was planned with. So one origin (45.5 N, 25.4 E) and one view (35 degrees,
from the south) for ever; ids "row-column" counted from 400 km south-west, all positive in Romania (the first
area's: rows 96-106, columns 94-106, 130 tiles). Checked: the same tile planned with two different areas has the
same outline to the metre. The "any size" part could only be half kept: a size has to nest into the others or the
tiles stop matching, so 2, 4 and 8 km (a 4 km tile is exactly four 2 km ones, pixel for pixel; the row's height
is 2294 m of the picture, whole pixels, so that they do). My advice: stay with 4 km. The sun's hour and the season
are the same kind of decision: once tiles are rendered they should not change, or the shadows jump at the seams.

## The radar layer: the Mother's SAR map, drawn in the map tool (13 Dec 2026)

Adrian: "yes, start the radar layer." It is drawn by the tool itself, no Blender: 130 tiles in 5.5 minutes here.
What it shows is what a wide-swath radar at 10-30 m would really give (DESIGN.md): the relief at 30 m as a radar
sees it (she looks from the west, side-on: slopes towards her bright, the far side of ridges in radar shadow), the
land cover, speckle, contours, and only the main roads and the railways. The villages and Brasov come out as bright
noisy patches, no houses, no streets: the `[UNRESOLVED STRUCTURE]` of the bible.

The land cover is ESA WorldCover (10 m, 2021), not OpenStreetMap's polygons, and that is not only convenience: it
is itself made from Sentinel-1's radar (with Sentinel-2), so the forest and the built-up land are what a real radar
does separate. The roads come from Overture Maps (OpenStreetMap's roads, on Amazon's public bucket), as Overpass did
not answer from here at all and Geofabrik's file could not be downloaded; both sources are read by byte ranges, only
what the area needs, and kept.

Every value is a function of the ground's own coordinates (the speckle too, hashed on 5 m cells of the grid's
metres): two neighbouring tiles rendered apart join without a seam (checked: the step across a seam is the same as
inside a tile), and a tile rendered for one map is the tile any other map needs.

The look is a first proposal (blue-grey, contours cyan, roads amber, railways pink); Adrian decides.

## The radar layer made real: Sentinel-1's own picture (13 Dec 2026)

Adrian: "analyse everything we can do to make the output as realistic as possible, to match reality... if we can't
have good graphics, at least it should look as real as possible with what we have: maximum reality in the results."

The biggest step there is to stop simulating the radar: ESA publishes, with WorldCover, the Sentinel-1 composite it
was made from (the median backscatter of 2021, VV and VH, 10 m, on a public bucket). So the Mother's map is now what
a real C-band radar saw of this land: every field's parcel, the towns' blocks, the halls, a bright target with its
cross, the radar's stripes on steep slopes. The relief under it is Copernicus GLO-30 instead of Terrain Tiles. What
stays ours: the slanting view (each pixel the first ground its ray meets), a light shading of the slope (the year's
median mixes both orbits and flattens the mountains; 35% of it), the contours, and the roads and railways drawn on
as the corporation's annotation. A radar at 10 m cannot give more: closer up the map is soft, and that is the truth
of the sensor; the finer layers are the aeroplane's and the quadcopter's.

## The scan, then the AI's products (13 Dec 2026, a decision)

Adrian, after asking whether the contours make sense on the radar picture: "yes, take them out of the picture and
let's do it like this... the radar does a scan and we get a coarse picture; from the menu we can compute (with the
help of the corporation's AI) different outputs that then stay in the game. For example we have the complete SAR
picture... and the options the AI can compute: roads, contours, railways etc... what do you think?"

Decided, and added to DESIGN.md. Claude's view: it is how a real SAR chain works (the raw picture first, then the
products: an interferometric DEM and its contours, the extracted roads and railways, the water mask, the
classification, change detection), so it is both true and a game mechanic: the operator orders the products, they
cost time, they come with a confidence, and the AI can be wrong, which the small drones check down in the fog, and
which the story can use. The products are vector layers the game draws (cheap on the GPU, sharp at every zoom,
switchable), not burnt into the radar tiles. The radar tiles lose their contours (look version 5).

## The radar tiles in the game (13 Dec 2026)

Adrian: "yes, put the radar tiles in the game". Done (`godot/scripts/radar_layer.gd`): the game reads the tiles the
map tool rendered from its folder beside the clone (`harta\tiles\radar\`, the newest look) and lays them over
the map, where the ground truly is: the grid's frame (origin 45.5 N, 25.4 E) and the scene's (45.54 N, 25.25 E) are
both painted-map's local metres, linear in latitude and longitude, so one goes to the other by a scale in x (1.0007)
and a shift; checked against a direct computation to 0.1 m. They show only **where the Mother has scanned**: 6 km
round the ground under her, painted as she flies on a mask of the land, which stays (between games too). The view
from far uses the tiles' 1/8 copies; near, the full 1 m tiles in view are read in the background (at most 12).
H hides the radar (the map from before alone). The map from before stays under it for now.

Open, for Adrian: the bible says the game starts with no data at all; the map from before is still there under the
radar. Should the unscanned land be dark (no data) instead? And the swath: 6 km round her is a guess (a real
airborne SAR in a wide mode covers some 10 to 30 km to one side of its track, not under itself).

Adrian: "yes, the unscanned zone black... a plane like this... does 6 km seem decent to you?" Done: black where she
has not scanned (the small map too; the caption says it is the Mother's radar). 6 km kept: Claude's view below,
in the log.

## No airstrip (13 Dec 2026, a decision)

Adrian: "take the landing strip out of the landscape entirely". Done: the game drops the scene's strip when it
starts, so it is drawn nowhere (the map's outline and label, the cockpit view's mesh, the LiDAR's outline), the
panel has no "Strip" button, R puts the Mother back in the air as A does, and the messages say "the start" instead.
It was never painted into the map's pictures (checked), only drawn by the game. The people probe still walks round
the same place. The trials keep the strip: the flight model's take-off, climb and landing checks start from it.

## The AI's first product: roads and railways (13 Dec 2026)

Adrian: "yes, make the roads and railways as an AI layer". Done. The map tool prepares the data ("Prepare the data":
Overture Maps' main roads and railways over the map's area, `harta/products/roads_rails.json`); the game has a menu
on the map, CORPORATE AI · ANALYSIS, where the product is ordered (Compute). It takes time, more the more is
scanned (6 to 46 s), then the lines are drawn over the radar, only where the Mother had scanned when it was
computed: a product is a snapshot, and "Compute again" brings it up to the ground scanned since. It stays between
games. The AI misses some lines on purpose (a tenth of the secondary roads, fewer of the bigger ones and of the
railways; always the same ones) and shows its confidence (roads ~93%, railways ~98% over this scene): the small
drones can find what it missed, and the story can use what it chooses not to see. Drawn on the screen's pixels,
amber for the roads (wider the bigger), white for the railways.

## The AI's second product: contours (13 Dec 2026)

Adrian: "make the contours as an AI product". Done: the map tool traces them from Copernicus GLO-30 (every 50 m,
major every 250 m; smoothed over ~40 m first, since GLO-30 is a surface model and the forests' tops would fray
them; marching squares written in numpy, so nothing more to install on the laptop) and "Prepare the data" now
makes both products. In the game the AI menu has a second row, CONTOURS (50 m): computed the same way (time, then
over the ground scanned then), "HEIGHTS ±4 m (InSAR)" (GLO-30's stated accuracy; a radar measures heights by
interferometry). Drawn as 1 px lines on the map's own frame, each placed by its height (the camera's tilt), the major
ones brighter, the minor ones only when near (far, they would be a mesh). 634,000 segments for the area: if the
laptop's graphics struggle, the next step is to cut them to the scene and to the view.

## The AI's third product: water (13 Dec 2026)

Adrian: "make the water as an AI product". Done, from real data rather than worked out from the relief: Overture
Maps' water theme (OpenStreetMap's), read the way the roads are (the theme's 32 files indexed once, only the row
groups over the area read, cached). Kept: lakes, reservoirs and wide rivers' water of 2000 m2 or more (what the
radar's 10 m pixels resolve), rivers and canals, streams; left out: ditches, drains, pools, fountains. In the game
the AI menu has a third row, WATER: the lakes filled blue, the rivers and streams as lines, "LAKES 99% · RIVERS 98%
· STREAMS 80% CONFIDENCE": smooth water is black to a radar, so lakes and rivers are sure, while the streams (in the
bible: "worked out from the relief, where the water must run") are the AI's guesses, and it misses about a fifth of
them, the same ones every time. The streams and the contours agree on the map: the contours bend up the valleys
where the streams run.

## The AI's fourth product: forest (13 Dec 2026)

Adrian: "make the forest as an AI product". Done: ESA WorldCover's tree cover (class 10, 10 m), the data the
radar's own picture already uses, rendered by the map tool as tiles of the radar's grid at 8 m a pixel, through the
same ray march as the radar (from the south, 35° down), so the forest lies exactly on the radar picture's slopes and
what the radar cannot see stays hidden here too. "Prepare the data" makes them (130 tiles, 4 MB, under a minute for
the first area; only the missing ones afterwards). In the game the AI menu has a fourth row, FOREST: the woods
tinted green, the clearings left as the radar's grey, "FOREST 90% CONFIDENCE · 10 m": a radar tells trees from open
ground well by their texture and their volume scattering, less well young plantations and orchards. My view: with
it the map now reads as a map (woods, water, roads, heights); the green is strong enough to read at a glance and
light enough to see the radar through it; if it feels too strong on the laptop, its strength is one number.

## The AI's fifth product: buildings (13 Dec 2026)

Adrian: "make the buildings as an AI product". Done: the outlines from Overture Maps' buildings (OpenStreetMap's,
and where OSM has none the ones Microsoft and others found by machine learning on satellite pictures: the same
data painted-map's villages use), read the way the roads and water are (only the geometry of the 9 row groups over
the area, 20 MB, cached). 117,000 buildings over the map tool's area, 37,000 over the game's scene. The map tool
also works out each one's ground (the radar's own heights, so they sit on the radar picture) and whether a ridge
south of it hides it from the Mother's look (197 do; the game leaves them out, as the forest's tiles hide what the
radar cannot see). In the game the AI menu has a fifth row, BUILDINGS: filled red outlines, all in one mesh (one
draw for all of them, light on the laptop's graphics; read in ~0.1 s), "BUILDINGS 74% FOUND": a radar pixel is
10 m, so the AI misses most sheds and huts (65% of those under 40 m2), a quarter of the small houses, almost none of
the big ones, always the same ones. My view: in the towns it now reads like a real map (the blocks, the streets
between them, the industrial halls); in the hamlets the scattered red houses are exactly what the small drones
would go and check. The bible had the built-up areas as `[UNRESOLVED STRUCTURE]` patches in the radar's picture;
that stays true of the picture itself, the AI is what makes outlines of them (added to DESIGN.md).

Also: the radar layer now waits for its background reads of the full tiles when it is let go (a rare script error
at quitting, `lock` on a null value, seen once in the console trial).

## The AI's sixth product: settlements (13 Dec 2026)

Adrian: "make the villages as an AI product". Done in two parts. The built-up areas: worked out from the buildings
of the fifth product (how much of the ground round every place lies under buildings, over ~150 m; from 3.5 to 7% it
turns built up, so the hamlets' scattered houses along a valley join into a village while a farm alone stays a
farm), laid by the map tool as tiles by the radar's own camera, as the forest's (so what a ridge hides stays
hidden). In the game they are a faint lilac fill with a fine edge (lilac: the roads are amber, the contours
orange, the buildings red). The names: the towns', villages' and hamlets' from OpenStreetMap (Overture Maps'
divisions), written on the map where computed, towns in capitals, the hamlets only nearer, never one over another:
the radar cannot read a name, so the story is that the AI matches what it finds to the old registry (the map from
before the fall), and the panel says so: "BUILT-UP AREAS 95% CONFIDENCE · 26 names (the old registry)". Over the
scene: Zărnești, Râșnov, Bran, Moieciu, Șirnea, Fundata, Peștera, Măgura, Predeluț and the rest.

The AI's menu now has six rows; on a 768 px high screen it would reach the bottom. If it gets crowded, the next
step is to fold each row to one line (the name, a tick, Compute).

## No single buildings from the radar (13 Dec 2026)

Adrian asked whether single buildings are realistic from the SAR, or whether a village should show only as noise,
an area where there must be houses but nothing individual. My answer: the area. The Mother's wide-swath radar has
10 to 30 m pixels; a house is one pixel, with no outline; what a village gives is bright, grainy ground (walls and
ground make corner reflectors) with bright points in it, and the real products from such radars (DLR's World
Settlement Footprint, from Sentinel-1) are masks of built-up areas, not buildings. Outlines take ~1 m spotlight
radars (TerraSAR-X, ICEYE), and even those lay buildings over and shadow them; the world's footprints mostly come
from optical pictures. Adrian: "individual buildings we can map when we get there with the small drones". So the
buildings' product (the red outlines) is out of the AI's menu, and the settlements' areas have a speckle of bright
points inside them instead (a 10 m lattice fixed to the ground, the points jittered, some blocks thicker; far off
their mean, so they do not shimmer). The map tool keeps preparing the buildings' outlines: the settlements are made
from them, and the small drones will map them one by one later. Added to DESIGN.md.

## The Mother sees only what she scanned (13 Dec 2026)

Adrian: "one more thing... the Mother has no other vision than the camera in real light, where the clouds and the sun
are seen, and the SAR... so under her, with the 360 camera, you can see strictly what you have scanned."

Asked how the scanned ground should look in her camera, he chose **the radar picture** (over a grey relief or the
painting). So, while she is flown, the 3D ground is drawn from a mosaic of the radar's small copies (8 m), sampled
where each ground point falls on the map, through the same scan mask as the map: scanned ground shows the SAR picture
on the relief, the rest is black. The sky stays; the fog sea goes (her radar sees through it, like the LiDAR does for
the quadcopter). Done in the land shaders by one switch (`radar_view`), so the quadcopter's camera is untouched.

Claude's view: it ties the map and the 3D view into one story: what you see from the Mother is what you have mapped.
Next steps that would fit: the AI products (roads, water, forest) draped in that view too, and radar shadow on slopes
facing away (now they show stretched pixels).

## Her camera back, the radar shadow, the stutter (13 Dec 2026)

Adrian: "do the radar shadow on the slopes too". Then, having tried the radar view: "the camera with the clouds and
the sun is not seen any more", "and everything stutters... because of the layers maybe... or I don't know", "when I
move the camera it stutters".

I had read "she has no other vision than the camera in real light ... and the SAR" as the SAR *instead* of her camera;
he meant both. So her camera in real light is back as the first sight. First **I** switched to the SAR; then Adrian:
"no, wait... I want the normal camera with the clouds to show, and when I press L the SAR camera... that's all", "as
till now with the other kinds of camera". So **L** goes through the camera's kinds: her camera, her SAR (the title says
"SAR"), the LiDAR calm, vivid, her camera again; flying a quadcopter, as before (no SAR: the radar is hers). (In
between I had begun the clouds seen through over the SAR, on his choice in a question; dropped at his "no, wait".)

Radar shadow: worked out once from the relief (the ground's 20 m grid), in the background, when the radar is laid:
dark where the ridges hide the ground from her (she looks from the west, 40 degrees up, as the map tool draws her),
and where the map's slanting view (from the south, 35 degrees down) does not see the ground, since the radar's picture
there is the ridge in front of it, stretched. About 2% of the Craiului ground is in it: the steep sides facing east and
north.

The stutter: measured here with the camera turning, the game's own work is 2 to 3 ms a frame with no spikes, so it is
the graphics card. Two suspects. The 3D view's mosaic of the radar's small copies could reach 16384 px a side over a
wide area, hundreds of MB on a laptop's shared memory; it is now at most 8 million px. And in the SAR the fog sea is
not drawn, so all the land under it is, much more than in her camera. The camera being the first sight again, the
game should run as it did before; to be checked on his laptop, the SAR on and off.

## The ground station, from zero (14 Dec 2026)

Adrian wanted a flight simulator's HUD with buttons and three switchable displays; then "a squarer design, like
Windows... corporate, colder, calculated"; then "how would the display of a pilot flying one drone, or several, look?
Do an investigation... rooted in reality... everything is on a remote desktop, so the windows can be interactive,
move... do it all from zero... practical and cool". Two mockups (a fighter-style HUD over three MFDs; the same, flat and
grey) gave way to a third, from the research: `docs/ground_station/` (the findings, the sources, `mockup_v1.png`).

What the real stations share: the map in the middle, where everything is drawn (the aircraft, their sensors'
footprints, the routes); the video feeds in windows beside it with their data in the corners; a card per vehicle; with
several vehicles, a timeline of each one's next minutes; grey by default and colour only for what is wrong. The
mockup: a remote session's bar, a taskbar with layouts, square windows (tactical map, fleet, alerts, timeline, the
Mother's EO 360 and SAR, the quadcopter's LiDAR).

Claude's view: this is the station the game's loop needs (scan, decide on the map, send a quadcopter under the fog,
bring it back before its battery runs out), so the interface and the game come together. The cost on Intel graphics:
the 3D feeds in small windows at 10 to 15 frames a second.

## The desk: windows, and the map in the middle (14 Dec 2026)

Adrian: "do the window system and the map in the centre". The first step from the research
(`docs/ground_station/GROUND_STATION.md`): the game's screen becomes the ground station's desk as the pilot sees it
over a remote session.

- **On top, the remote session's bar**: the session's name (MOTHER-GCS-01), the host, the link's round trip (it
  wanders between 30 and 50 ms), the frames a second, the operator (the computer's user name), local time, UTC.
- **Below, the taskbar**: LAYOUT: STANDARD (flight left, map in the middle, camera upper right), MAP ONLY, and a
  button per window. A press shows it and brings it in front; in front already, it is put away.
- **The windows**: square, flat grey, a 24 px title bar, the one in front marked by a thin blue line; moved by
  the title, resized by the edges and corners, snapped to the desk's edges and to each other, filled by a double
  click or the square button, put away by the line button. Where they were is remembered (`user://desk.cfg`).
- The map now lives in its own window; it scrolls at its edges only when that window fills the desk (otherwise the
  pointer passing to another window would push it). The camera's window (the cockpit view) is one of them; filling
  the desk it comes over the others.

My view: this is the frame; it is not yet the game. The next steps that make it a station are the ones the research
points to: one card per vehicle, the alerts in one place, the timeline of the next minutes, the sensors' footprints
and the radar's swath drawn on the map, and the SAR and LiDAR as windows of their own at a low frame rate.

## The fleet's cards (14 Dec 2026)

Adrian: "make the cards for each drone". A FLEET window on the desk, on the right under the camera, a card per
drone as the research found them on the multi-vehicle stations (Vigilant Spirit, FlightHub):

- **The Mother**: SOLAR GLIDER, her mode (ON THE STRIP, MANUAL, AUTO · ORBIT while a quadcopter is out), ALT, AGL,
  ground speed, heading, climb, her fuel and how long it lasts as she flies now, her link (SATCOM).
- **QUAD-1, QUAD-2**: DOCKED · READY or CHARGING (full in so many minutes), DROPPING, LANDED, MANUAL; their battery
  and minutes left, their link to the Mother and how far from her; LAUNCH or RECOVER on the card (D's). A lost one
  stays, red, with why ("BROKEN ON A CREST"); the next one is then the one in use, charged.
- **WING-1, WING-2, ROVER-1, ROVER-2**: the rest of DESIGN's 2 + 2 + 2, dim, NOT ABOARD: the places are there.
- Grey while all is well; amber a caution, red a warning; the one in control marked blue (ISA-101, as decided).
- A click on a card puts the map on that drone.

Two things found on the way: the next quadcopter launched after one was lost kept the lost one's empty battery (one
object stands for both): it is now charged; and the camera's window always said QUAD-1: it says which one is out.
One limit kept: flown by the mouse, the pointer is held by the flight, so the cards need V first (as the map did).

## The alerts' list (14 Dec 2026)

Adrian: "make the list of alerts". An ALERTS window under the fleet's cards, as the research found it (point 7):
one list for the whole fleet, the newest first, a time, the drone, words; red a warning, amber a caution, grey an
advisory; acknowledged with a click.

- What raises one now: the batteries and the fuel (a quarter: a caution; a tenth: a warning, "RECOVER NOW"), the
  quadcopter's link to the Mother (weak; lost, with why: the ground between, or so many km apart), the Mother sinking
  under 150 m over the ground, a drone lost (and why); advisories for a quadcopter launched, recovered, charged.
- A condition raises one alert and keeps its numbers current while it holds; passed, it says CLEARED. It must go a
  little past its threshold to clear (25% raises, 27% clears), so a value wavering on it does not flood the list.
- Not acknowledged: a filled triangle (a warning's blinks) and ACK; a click acknowledges; ACK ALL; a click on an
  acknowledged one puts the map on its drone. The window's title says how many wait to be acknowledged.

My view: the list is only as good as what raises it. Later the AI's products ready, the fog's ceiling, the light
going, a person seen in the LiDAR, a quadcopter near the trees could raise theirs; each should be added only when the
game has something for the player to do about it.

## The timeline, the next 15 minutes (14 Dec 2026)

Adrian: "make the timeline for the next 15 minutes". A TIMELINE window under the map, as the research's point 6:
what is coming, as things go now, a lane each, from NOW to +15 minutes (with their UTC times):

- **MOTHER**: her fuel at a quarter, a tenth, empty; gliding or the engine off, none used (written instead).
- **QUAD-n**: out, its **BINGO** ("turn back now"), 25%, 10%, empty; aboard, when it is charged.
- **AI PRODUCTS**: each one being computed, when it is READY.
- **LIGHT**: the sun's height across the 15 minutes (day, low sun, night) and SUNSET, DUSK, DAWN, SUNRISE.
- Grey while all is well, amber and red as the alerts'; beyond 15 minutes, the next thing written at the lane's end.

The BINGO is new: the battery the quadcopter needs to reach the Mother and be taken aboard (flown full ahead and
climbing at 5 m/s at once, the longer of the two, plus a tenth). It also raises a caution in the alerts.

What it shows at once, and what I think matters for the design: **the climb back is what decides**. The Mother holds
her height while the quadcopter is out; a quadcopter dropped 4 km under her needs some 13 minutes to climb back, so
its BINGO is about 80%: dropped from high, it is nearly a one-way trip. Either that is the game (the Mother must come
down nearer the fog's top before dropping one, and that costs her), or the Mother should come down to meet it. It is
a decision for Adrian; the timeline now makes it visible.

## The Mother comes down for the recovery (14 Dec 2026)

Adrian, after the timeline showed that a quadcopter dropped 4 km under the Mother needs about 80% of its battery
to climb back: "make the mother come down after the quad at the recovery".

- RECOVER on the quadcopter's card (or D) when it is too far to be taken aboard: a **recovery**. The Mother comes
  down to meet it, circling it with her airbrakes out (measured: 11.7 m/s), to 75 m over it, never under her floor
  over the fog (150 m over its top) nor under 300 m over the ground; the quadcopter climbs to her; when they meet
  (DOCK) it is taken aboard by itself. D again or CANCEL: called off, she climbs back to where she circled.
- The card says AUTO · RECOVERY ↓ to the height; the timeline puts a MEETS mark on her lane; the alerts record it.
- The BINGO now counts on her coming down: 2 km under her, it fell from about 57% to about 20%.
- Found while trying it: held level at her floor she had the engine off and lost her speed, then flew straight off;
  the circle now keeps her speed with the engine. And with no fog under her (the trials) she would have come down
  to the ground for a quadcopter low in a valley: the 300 m over the ground is now a floor too.

What it means for the game: the fog is now the real limit. A quadcopter under the fog must climb to its top by
itself (the Mother never goes in); the deeper it goes, the more of its battery the way home takes, and the timeline
shows it.

## The camera's view on the map (14 Dec 2026)

Adrian: "draw on the map the area seen by the cameras". The research's point 3 (the map where the player decides:
each drone's sensor footprint on it).

- What the camera's window shows is laid on the map's ground: rays from the camera through the picture's edge and
  middle, followed to where they meet the relief. Its outline bright and faintly filled; where a ray meets no ground
  (the sky, or beyond 15 km) the edge dashed and faint; the picture's middle a cross, "MOTHER · 2.8 km".
- It follows everything that moves the camera: the drone, looking round, zooming, the quadcopter's camera when it
  is flown. Put the camera's window away and it goes.
- 5 times a second, some 6 ms each (33 rays).
- One camera only for now, the one the window shows: the game draws one camera. When the SAR and LiDAR get windows
  of their own, each can lay its own footprint the same way (the SAR's swath, the LiDAR's circle).

One thing that looks odd at first and is right: the map is seen from the south, 35 degrees down. A camera looking
north 35 degrees down looks exactly along the map's own eye, so on the map its middle lies behind the drone; the
cross is drawn over the drone for that.

## The radar's swath (14 Dec 2026)

Adrian: "draw the radar's swath on the map". Until now the radar scanned a disc 6 km round the point under the
Mother. A synthetic-aperture radar cannot do that: it forms its picture from its own motion and looks to one side.
So the scan itself changed, and the map shows it:

- **The swath**: beside her way, from 20 to 60 degrees off straight down (9 km at most): at 4000 m over the ground,
  1.5 to 6.9 km to her side. Not under her (the nadir gap), not on her other side. Her right at first; **O** turns it
  to her left. Only while she flies; a stretch painted every 100 m (some 3 ms).
- **On the map**: the ground lit now (1.2 km along her way) outlined and faintly filled, its edges ahead dashed for
  5 km, a dashed line across the gap, "SAR · RIGHT · 1.5–6.9 km".

What it changes in play: to map a valley she flies beside it, not over it; a line flown leaves a strip with a dark
gap under it, so the next line is flown about 5 km over to close it (the way survey flights are planned: "mowing the
lawn"). Circling a quadcopter with it to the inside of her turn, it lights a ring round the quadcopter, not the
ground right under it; the quadcopter's LiDAR is what sees there. The 3D view's SAR follows the same mask (black under
her way until another pass covers it).

## The SAR and the LiDAR in windows of their own (14 Dec 2026)

Adrian: "make separate windows for the SAR and the LiDAR". Till now the camera's window was the only 3D view, and L
turned it from one sensor to the next (the land's picture, her SAR, the LiDAR calm, vivid). A station shows its feeds
side by side, so each sensor now has its own window, and the camera stays a camera.

- **SAR** (over the map's lower left): a strip map, the way an operator reads a side-looking radar. The ground from
  straight above, her way up, her place near the top, the strip she has scanned trailing below her. The picture is
  the radar's (the same reading as her 3D SAR camera: the map's frame, the scanned mask, the radar's shadow), so it
  needed no new data: a shader works out each pixel's place on the ground from her place and heading. On it the
  lit ground now, its edges ahead, her track (dark: the nadir gap), the ground range in km, the quadcopter. It is
  there whatever is flown: flying a quadcopter in the fog, the Mother's strip goes on growing in its corner.
- **LiDAR** (L; over the map's lower right): its 3D view in its own window, from the camera's eye, at the same time
  as the camera's picture. One world, two eyes: the LiDAR's ground, trees and buildings were swapped in for the
  land's picture before (the same meshes, their materials changed); now they are copies of the same meshes on a
  layer of their own, which only the LiDAR's eye draws. Nothing is loaded twice. The 2 m ground had one global value
  for which coarse ground it meets at its edge (the 20 m one or the whole surface): with both drawn at once it is now
  each shader's own.
- **Keys**: L the LiDAR's window (calm, vivid, put away); I the Mother's camera to her SAR picture and back (it was in
  L's round). Dragging the LiDAR's window looks round too (the eye is shared).

The cost: when the LiDAR's window is open the graphics card draws the land twice. On Adrian's laptop (Intel UHD) that
may matter. It draws only while open, at its window's size, and at the camera's reduced share when the camera has had
to drop its pixels; if it stutters, the next step is to draw it every other frame.

The picture: the quadcopter 250 m over Zarnesti, in the sea of fog. The camera sees white; the LiDAR beside it sees
the village; the SAR shows the Mother's strip 3 km away with the quadcopter in it.

## The LiDAR every second frame (14 Dec 2026)

Adrian: "make the LiDAR draw every second frame". With its window open the land was drawn twice in each frame (the
camera's picture, the LiDAR's); now the LiDAR's picture is drawn only in every other frame (`lidar_feed.gd` `EVERY`),
its last picture staying between, its marks (the ladder, the people) with it, so they never slip off the picture. At
60 frames a second that is 30 for the LiDAR, enough for a sensor's feed; the camera's picture, the one he flies by,
keeps every frame. Shown again after being put away, it is drawn at once. A check in `feeds.gd`: one picture in two
frames.

## One view at a time (15 Dec 2026)

Adrian asked whether several live cameras on the screen stutter. They can: each live 3D view is a whole render more,
and on a laptop's graphics (Intel UHD) that is felt. His answer was to make it simpler: "let's do it this way: we
start with the Mother drone: she has the ordinary camera and the SAR, on the whole screen; the ordinary camera is
seen, and with a key we just switch to the SAR and back. Then with M the 2.5D map appears with its layers (SAR,
forest, water, etc.) and at the end that beautiful final render; the map is live, but we render absolutely nothing
other than it when we open it... it is full screen; at the top of the screen we have a button for each drone, we
click a drone's button and it switches to it, each drone has its own HUD, and that way only one rendering appears on
the screen at once." And: "before, full screen worked without stuttering, with the LiDAR view and the clouds view,
at 4K, as my monitor is."

I think he is right, and it suits the story too: an operator looks through one drone's eyes at a time, or at the map.
The plan in four steps: (1) the drone's camera filling the screen, L its other sight, M the map; (2) a button per
drone at the top; (3) M the map with its layers, the fleet, the alerts and the timeline as panels on it; (4) a
logger of the slow frames, to see on his laptop what costs.

Step 1, done:
- **The camera fills the screen**, with its HUD; the desk (the map and its windows) is hidden and not drawn. The
  camera's window is fixed there: no edges, no filling, not put away.
- **L**: the drone's other sight in the same view. The Mother: her camera to her SAR and back. A quadcopter: its
  LiDAR (Shift+L calm or vivid) and back. The LiDAR's own window of yesterday is gone; its layer stays (its own
  copies of the ground on the third layer), so the LiDAR is now only a change of what the camera draws (its layer
  alone, its sky, no fog), nothing rebuilt. Flying the Mother again turns the LiDAR off: it is the quadcopters'.
- **M**: the map filling the screen, the camera not drawn; its eye is still laid on the map (what it would see). M
  again: the camera.
- The SAR's strip-map window stays on the map's screen, in its corner (a 2D picture: no 3D render).
- The trials keep the old desk (the camera's window among the others); `screens.gd` turns one view at a time on and
  checks it.

## The SAR: no sky, no sun (15 Dec 2026)

Adrian, on a picture of the Mother's SAR at sunset: "it's ok... but those black mountains I don't think should be
seen; likewise in SAR, is it realistic that the sun and the sky are seen like that?" No, it is not: a SAR is a radar,
it sends its own pulses and draws only what echoes back; it has no sky and sees no sun. The ground she had not
scanned was drawn black, as it should be, but the camera's haze and sky were still on it, so the haze outlined
the black mountains against a sunset sky. Now the SAR view has its own background: no sky, no sun, no haze, the
same black as the unscanned ground, so that ground is not seen at all, only what she has scanned (draped on the
relief). With no horizon left, the horizon's ladder (the LiDAR's) is drawn on it. The window's title also says "SAR"
again (it was not redrawn when the view changed).

## The drones' buttons along the top (15 Dec 2026)

Adrian: "ok, make the drones' buttons at the top, and maybe each drone has a status, battery and whatever else".
Step 2 of the four. A bar along the top of the screen, over the camera and over the map: one button per drone, as
the fleet's cards have them (the same data: one place says what each drone is doing). Each button: the name, the
mode (MANUAL, AUTO · ORBIT, DOCKED, LAUNCH ▸), the battery as a bar with how long it lasts (the Mother's fuel), the
height over the ground, the speed and the link to the Mother. The one flown is blue; amber and red as the alerts.
The places not filled yet (WING-1, WING-2, ROVER-1, ROVER-2), the spare quadcopter and the lost ones are dim.

A click flies it and shows its camera. Till now the Mother could only be flown again by taking the quadcopter
aboard; now either can be flown while the other waits: the quadcopter left to itself hovers where it is (its battery
still going down, as it would), the Mother left to herself circles over it. The quadcopter aboard: its button says
LAUNCH, and a click drops it. The camera's title also says which drone it is again (it was not redrawn on a switch).

## The map's screen, with its layers (15 Dec 2026)

Adrian: "ok, make the map full screen with the layers". Step 3. M now shows the map filling the screen under the
drones' bar: the remote session's bar is gone from it, the taskbar stays (its panels put away and back). The panels
the desk had round the map are laid over it: on the right the fleet's cards, the SAR's strip under them, the
alerts; the timeline along the bottom; the flight's panel put away (the drones' bar says what it said). The camera
is not drawn meanwhile (step 1).

On the map's left, **the layers**: its ground first, SAR (what the Mother has scanned, black elsewhere, with the share
of the land) or FINAL RENDER (the map from before, the beautiful render), H switching them; then the AI's products
(roads and railways, contours, water, forest, settlements), each with its tick (shown or not) and its Compute.
Before, the products were drawn over the SAR only, and the menu hid with it; now they lie over either ground: the
roads the AI found are as useful over the render of before as over the radar.

## The map alone: no panels, no bars (15 Dec 2026)

Adrian, on a picture of the map's screen: "we don't do the buttons below any more... take out the alerts, the
timeline; the fleet shows at the top now, so you can take it out; take out the flight and the layout panels too, as
there will be no more panels... make the game lighter. What do you think?"

I agree: the drones' bar already says what the fleet's cards said (mode, battery, height, speed, link), and a desk
of windows was the old idea (a remote desktop); with one view at a time it only got in the way. So the map's screen
is now the map alone under the drones' bar: no taskbar, no remote session's bar, no fleet, alerts, timeline or
flight windows (they are not drawn; the code stays for the trials' old desk). What I kept, and why:
- **The layers' panel** on the map's left: it is the map's own (SAR or the final render, the AI's products).
- **The SAR's strip** in the lower right corner, as it is the radar's own picture (her way up, what she scans now);
  a tick in the layers' panel puts it away and back.
- **The alerts** have no window now, so a caution or a warning (a battery low, the link weak, a quadcopter lost) is
  said on the banner as it comes; the drones' buttons turn amber and red as well.
- The timeline's one useful line, the bingo (when the quadcopter must turn back), is not shown anywhere now; it could
  go on the quadcopter's button.

## The final map in the grid's tool (16 Dec 2026)

Adrian: "let's work on the renders... can you add the final render to the tool with the grid? to see what the final
map looks like."

Done in the map tool (`tools/harta/final.py`, a "final" layer beside the radar). What I found first: painted-map
had already rendered here four blocks of the RTS map in exactly the grid's view (35 degrees down, looking north,
a parallel camera): three of 7 km at 1 m a pixel and one of 24 km at 4 m. A parallel camera means a tile of the
grid is simply a piece of any block that covers it, so those blocks give tiles in seconds, with no Blender. The
only care: the blocks are in their own project's local metres (round 45.54 N, 25.25 E), the grid's round 45.5 N,
25.4 E: 0.9993 as wide across and 4.4 km further south, an affine map. Checked against the radar's tile on the
same id: the meadows, the forest's edges and the valley fall in the same places.

So "Render the final map" first cuts out every tile the blocks cover; a tile only the 4 m block covers is a draft
(amber on the map), shown but still due; the others are rendered one by one by painted-map's Blender, a block
exactly over the tile, from a painted-map project whose data hold its ground. Here now: 25 tiles round Piatra
Craiului and Zarnesti (2 whole at 1 m, 23 drafts), and tile 101-097 rendered as a test of the second way: 21 minutes, and it joins its
neighbour (cut out of a block) with no seam to see, the road going on across the edge.

My view: the look is right for the map (the Craiului's ridge, the fields round Zarnesti); the cost is the issue. A
4 km tile at 1 m is about 21 minutes of Blender on 4 cores: the first area's 130 tiles about two days here, and
it needs painted-map projects over all of it (today only Piatra Craiului's, 14 x 15 km). On Adrian's laptop it
needs painted-map beside project-odyssey and Blender's Python module.

## The final layer on Adrian's painted-map (16 Dec 2026)

Adrian's screenshot: "stopped by an error: RuntimeError: the render of 097-094 failed (map_render.py, code 1)". The
cause: his painted-map is its main branch (studio.bat's), and `tools/map_render.py` was made for the older branch
cloned here; main renders the game's view by its own **Map tiles** (`map3d/diorama/ortho.py`, 35 degrees down,
looking north, a parallel camera: the game's strategy map among its views), and its preparation no longer reads
the window map_render gave it. So the tool now renders through ortho.py when painted-map has it (`final.engine_of`):
a painted-map project of its own for the map (`grid_<map>`, made by `ortho.py new` over the ground of all its
tiles), each of our fixed tiles a window of its own (ortho's grid is the project's; ours is fixed for good, and the
project's metres across are 0.9993 of the grid's: so the window is a few metres larger and the tile cut out), its
chunk prepared once for its neighbours, one gain, one sun, one levels. Tried here on a clone of painted-map's main:
the project 3.5 min, the chunk 9 min, the tile 20 min, in the same place as the older render (the meadows and the
paths on top of each other); "Stop" ends its Blender too. The first "Render" on his computer will take long: the
project's data for the whole map first (relief, land cover, trees, houses: the downloads and their preparation).

## The final map's tiles in four pieces (16 Dec 2026)

Adrian's screenshot: Blender stopped on tile 097-094, exit 3221226505 (0xC0000409, Windows' "stopped at once"),
then: "it has 16 GB of RAM; if I render 2 km squares instead of 4, it should be safer, shouldn't it?" Yes: measured
here, one whole 4 km tile took Blender to 13 GB; a 2 km piece to 6-9 GB (the chunk's ground stays whole in it, so
not a quarter). So the tool renders each 4 km tile as the grid's own four 2 km tiles, a Blender each, and joins
them (exactly a quarter each, pixel for pixel: no seam to see where they meet, checked on 101-097); 26 min the tile
here against 20 whole. A tile's pieces share one chunk (the chunks a whole number of tiles).

Found on the way, in painted-map's main, not ours: the preparation of a map's second chunk stops in `fixstats.py`
("cannot reshape array of size 3 into shape ()"): two medians on one line of `fields.py` share one statistic's key;
the first chunk kept the 3-colour one (its single one had too few values to count), the second asks the single
one. A one-line fix in painted-map (keep the first chunk's value only when its size is the one asked); it is
painted-map's, so not pushed from here: asked Adrian. Until then a map of the tool renders the tiles of its first
chunk only (some 12 x 8 km).

## The final map, light and full (17 Dec 2026)

Adrian: "the final render of the map... we will have to make it as light as possible so it takes less... so two
options in the tool, or more... the first, light: Cycles still, but strictly the data from OSM and the 30 m DEM...
no other data worked over... except the rocks' colours differing; and the other the one of now."

Done: a quality chosen above "Render the final map": light and full, each its own painted-map project and tiles.
Light turns off what is not OSM's or the DEM's as it is: Meta's trees (the land cover's rules plant them), Sentinel-2's
colours, the relief's sharpening and landslides, the villages, yards, fences, details, grass, the meadows' bushes,
the parcels; the rocks keep their kind's colour; Cycles with fewer bounces and samples. Measured on 101-097: 10 min
the tile with its chunk (33 full): the chunk 54 s against 7 min, a 2 km piece 2 min against 6.5.

My view: the speed is there, about 3.3 times, and the forests and rocks read well; but the meadows came out pale,
almost cream (painted-map's own palette under the sun, Sentinel-2's tint being what made them green); asked Adrian
whether to keep Sentinel-2's colour only (a colour, no shapes) or to give the light look a greener meadow of its own.
The relief: GEDTM30 kept (also 30 m, Copernicus' with the ground under the forests), as Copernicus' own surface model
would lift the trees twice.

## The light map's greener palette (17 Dec 2026)

Adrian chose, of the two: "a greener palette" (not Sentinel-2's colour in the light quality).

Done: the light quality now renders with painted-map's "fresh" colours (look.py: meadow 150,170,78 instead of the
poster's ochre 184,186,120) and the ground at its full colour (`DIORAMA_LOOK=fresh`, `DIORAMA_GROUND_SAT=1.0` in
`final.LIGHT_ENV`), both switches painted-map already had, nothing changed there. Rendered 101-097 again: the
meadows a fresh yellow-green, near full's; the chunk 46 s.

My view: the meadows read as meadows now; the forests came out a little darker and cooler than full's (the fresh
look's conifers), a step to tune if Adrian finds them too dark.

## The council: should the project go on? (17 Dec 2026)

Adrian: "run the council and let me know if I should continue with this project". Four independent reviewers, each
reading the repository on its own (game design, scope and progress, technical health, devil's advocate). All four:
**continue, with changes**. Their common findings: there is no game loop yet (no mission, no choice, no end: "mission"
is only in the console's greeting); the concept restarted four times in 12 days and the look (fog, sky, renders, the
map tool) took far more commits than play (about 30 "Game:" commits of 251); the runtime and the trials are sound
and the pipeline works, but cockpit.gd is 3,337 lines and painted-map is followed unpinned. Their shared advice: two
weeks with the look, the bible and the renders frozen, one 15-minute mission in sector 01 on the 25 tiles that exist
(SAR, a quad into the fog, a red figure, Report or log as animal, an end screen), then people who are not Adrian
play it.

My view: I agree; the world is already beautiful enough to carry a first mission, and only play will say what is
worth deepening.

## Too much simulation? Flying by a click and by hand (18 Dec 2026)

Adrian: "the game is nice... but I think it's too much simulation... is it too much simulation and not fun?"

My view: yes, as it is now it is a simulation, not yet a game; not because it is realistic, but because there is
nothing to decide: no pressure, no surprise, nothing to lose. The games nearest his (Iron Lung, Papers, Please,
Return of the Obra Dinn) have a rich world and very few verbs. Proposed: the realism kept in what is seen (the
painted map, the fog, the LiDAR, the radar), three verbs (scan, investigate, decide), pressure (the shift's time,
the battery, the quota), surprise (what the fog hides is not always what the AI said), and the flight by a click.

His decision: both, "the option of a click and the drone moves, but also the manual option, to fly manually"
(DESIGN, "Flying: by a click, or by hand"). Proposed with it: the autopilot plays safe, flying by hand gets you
closer at the drone's risk.

## Flying by a click (18 Dec 2026)

Adrian: "yes, make the flight by a click and, as you say, the autopilot prudent, by hand you can go in more
dangerously".

Done: a click on the map picks the target and sends the drone flown there by itself. The quadcopter keeps 40 m over
the ground and 15 m over the tallest tree near its way (looked at up to 130 m ahead), climbing first where the ground
rises, and hovers over the place; dropped, its rotors start in time to stop it at that height. The Mother, sent,
circles over the place at her height. W S, the arrows, Space or the mouse moved well: by hand, where it is. A
quadcopter sent goes on by itself while the Mother is flown. The trial (autopilot.gd): 800 m up a slope 500 m higher
in 3 min (most of it the fall from the Mother), never under 38 m over the ground, 36 m over the trees round it, no
tree met. The trials of the mouse flight, the target, the quadcopter, the recovery, the map and the flight pass;
screens.gd had 2 off before this too (the SAR picture with no radar here).

My view: this is the first piece of play over the frame; the danger of going by hand is only a promise while the
drones cannot break (his 9 Dec rule), which is his to turn back on when the missions need it.

## The dive (18 Dec 2026)

Adrian: launched, a drone takes for ever to come down from the Mother; ejected harder, or a cannon firing it at the
ground, opening near it? Then, of a pod: "I'd rather not, so that the drone is reusable... it is taken back by the
Mother".

My view: a harder push is lost to the air in seconds; offered a reusable dive (arms folded, nose down), a powered
dive, the Mother coming down first, or the time sped up while it falls. He took the dive.

Done: dropped, the quadcopter dives at most 75 m/s (270 km/h, before 32), its way across held back as before; its
rotors start by themselves in time to stop it, as before (now some 330 m over the ground from full speed). From
5000 m, 4 km over the ground: about a minute (two minutes before), worked out with the game's own numbers. The
trials of the quadcopter, the autopilot, the recovery, the fleet, the timeline and the alerts pass.

## The radar's strip in the middle (18 Dec 2026)

Adrian: "why does it say SAR right?" Told: a synthetic-aperture radar looks aside, never straight down. Then: "it's
realistic, but could it be realistic with the camera in the middle? I want it to be fun, not to add more mechanics";
and: "make the strip in the middle... in reality the Mother would probably have an autopilot flying a grid and
scanning by herself... I don't know why in the lore she wouldn't; I wouldn't do it, it wouldn't be fun".

My view: a strip under her is a small licence (antennas on both sides, the narrow gap under her let go) that makes
the scan obvious: fly over it and it shows. On the grid: a reason can be found in the lore (her autopilot's grid is
slow and blind to what matters; the operator is there to choose where to look first; or the corporation wants a
human in the loop, to blame), so the player's choice of where to fly stays the game.

Done: the swath under her, 50 degrees either side (7.1 km wide at 3000 m over the ground), the map's label "SAR · 7.1
km wide", the SAR window's track in its middle and "BOTH SIDES"; O and the nadir gap gone (`CENTRED`, the side-looking
radar kept behind it). The trials of the radar, the feeds, the screens (with the radar's tiles) and the map pass.

## The strategic map, smooth (18 Dec 2026)

Adrian, over a picture of the map with all its layers: "the strategic map moves choppily, probably because of the
layers? can we make it run smoothly?" Yes, the layers. Measured in a new trial (`tools/trials/map_speed.gd`): the
drawing's own time on the processor, the map moved a little every frame, 7 ms with no layer, 76 ms with all of them
near (the contours alone 31: their 633 000 segments, one list a level, were all sent every frame, the ones off the
screen too; the roads and the rivers drawn again from scratch every frame, in GDScript). Now the lines are drawn into
a picture of the view and a margin round it, and moving the view only moves the picture: 7.5 ms. Zooming scales the
picture and draws it again once the wheel rests. The contours are cut in runs, so the ones off the picture are left
out whole. On Adrian's laptop (a 4K screen, Intel graphics) the gain should be larger still: the processor was the
part that grew with the layers.

## The quadcopter's two modes? (18 Dec 2026, a question)

Adrian: "for the quad, tell me your view: an exploration mode, where it moves slowly and uses less battery, and a
sport mode where everything goes on speed, or the battery used the same but at speed it cannot scan... now what do
you say". Claude's view: yes, with the second form: **SURVEY** (slow, the LiDAR scans) and **SPRINT** (fast, the
LiDAR off: the scanner cannot keep up), the battery drawn the same each second, so sprinting is cheaper for each km
and survey is where the battery goes. It is one choice the player understands at once (get there or look), not a
second economy; and the autopilot can use it by itself: sprint to the place clicked, survey once there. The battery
difference waits until the battery is turned back on. Adrian: "Fa modurile quad" (make the quad's modes): built
the same day (Z; README, "The quadcopter's two modes").

## Flying by hand, earned (18 Dec 2026, decided)

Adrian: "add it to the notes too... I would like the drones' part more automated at the start, and after you do
more missions you get the possibility of switching to manual". In DESIGN.md (Flying: by a click, or by hand). Claude
agrees: it is the onboarding the council asked for (the first mission only the verbs: scan, investigate, decide),
and hand flight becomes a reward that changes how you play. While testing, both stay open.

## Fine relief for all of Romania? (9 Dec 2026, a question)

Adrian: "what if we do fine relief for all of Romania? would it be worth it?"

Claude's view, with the numbers so far: the 2 m relief is Copernicus' 30 m with Blender's carving on it (the rock's
blocks, the sharpened crests, the gullies, the roadbeds): decoration, not measurement, as painted-map's scene.py
says itself. What it is worth in the game is that the painting lies on the relief it was rendered from. For all of
Romania (some 238 000 km², a thousand times the 224 km² done) it would take painted-map dioramas over the whole
country first (some 3 000 of the size of a block), then some six weeks of rendering here (55 s for 4 km²) and some
12-14 GB of tiles (fewer in the plains, which pack well); and in the plains, half the country, 2 m of decoration
shows next to nothing. So: not as one job. Each painted area gets its own as it is made (the two tools do it in an
hour or two); where there is no painting, the same kind of forms could be made by the game itself from the 20 m
ground (rock on the steep, gullies down the fall line): no data, everywhere. A probe of that would be the south-east
of the scene, which has no fine relief, beside Blender's.

## The story: probes on a silent Earth (7 Dec 2026, under discussion)

(Replaced on 8 Dec by Operator 14: `DESIGN.md`, and the section above. Kept as it was.)

Adrian: "how on earth do we do the story?" The first answer (a journey retraced from an old notebook, by the means it
names) was not taken. Adrian: "I'd make something more sci-fi... Alien Planet (2005): I liked the drones that
explore alien worlds." Then: "the people have disappeared... we'll have to find a reason, but I say it's better
without people." Taken from the film is the idea only (a mothership, autonomous probes, scarce energy, curiosity),
not its names or designs.

**The premise as it stands:**

- A mothership reaches Earth and sends down an autonomous probe. To it the planet is unknown: Romania as it is
  today, exactly as painted-map renders it. The probe does not know what roads, villages or parcels are.
- **The opening:** "For forty years we followed their voices: radio, television. When we arrived, the planet was
  silent. A single signal, from the shore of a sea." Why the probe came (it heard us), why the world is whole (it
  happened just before the ship arrived), why the country is crossed (the signal), where it ends (the sea).
- **No people, and no catastrophe:** no ruins, no dead, nothing broken; the world whole, as if left yesterday. The
  empty roads and car parks are a clue, not a flaw: they left in order, with their vehicles.
- **The reason** is the ending, found at the sea, not decided. The leaning (Claude's, and Gemini's in the review
  Adrian passed on): they saw the ship coming (a ship braking into the solar system would be seen months or years
  ahead) and withdrew, in order; the signal is their invitation, or a test, and they watch the probe all the way.
  In the story, never on screen. The other: they all left, and the signal is the message left for whoever comes.
- **What was built reads as the probe:** the big picture is the ship's view from orbit, the cockpit view the
  probe's camera, the panel its telemetry. The engine's fuel becomes a battery, charged in the sun when the probe
  is down (the scene knows where the sun falls).

**Gemini's review** (Adrian passed it on: "so we might have something here"), three brakes, all agreed by Claude:

1. One probe, not four (a glider, a balloon, a roller, a boat would be four physics and four sets of bugs): the
   glider that already flies, the variety from the places, the weather and upgrades. (Claude: the "creative ways"
   Adrian asked for on 6 Dec can come from how the one probe crosses: thermals, the wind on the slopes, the waves
   behind a range, a river; a second kind of probe only if the game proves itself.)
2. "Overnight" against empty roads: the organised withdrawal explains them.
3. Text pop-ups alone get dull: the probe needs things to do with the land and the mystery: take the signal's
   bearing from two high points, come down low over something to scan it well, lose the ship's link behind a
   rock wall.

**Open:** how the probe meets the places it should look at (Gemini's question: land beside them, or low passes in
flight; Claude's proposal: both, with different roles, in the log of 7 Dec); the reason; the first chapter.

## The seat's view as the game's view, and the world the ship knows (7 Dec 2026, under discussion)

Adrian, while the RTS map rendered: "does the FPV variant seem ok to you too? honestly it seems more immersive to
me...". Claude agreed: the view from the seat as the game itself (you are the probe, you see what it sees), the RTS
map as its tool (M: where you are, what has been scanned, how long the battery lasts), the 2.5D picture for some
moments. Where the seat's view is weak now: close to the ground it is soft (a pixel is 4 m) and nothing stands (the
trees and houses are painted on the ground); on Adrian's Intel UHD it stutters with a large window (the adaptive
quality is in, his test pending).

Adrian: "I don't know how to do it... the lower we go, the less clear the picture? blame it on a lack of signal?
or how do we make the lore?" Claude advised against the signal for the blur (it spoils the best moments, the low
pass and the landing: the player goes down to see better and is given less; it would read as a bug) and proposed
**the world as the ship knows it**; Adrian: **"the variant with the world the ship knows, I like it."** The three
levels:

1. **High up: the ship's picture from orbit** (what the cockpit view has now: the final render from straight above,
   4 m a pixel, as a real satellite's): coloured, soft close up, because no one has seen it close yet.
2. **Low, anywhere: the probe's own sensors, an "alien view"** (Adrian: "if we cannot get such a resolution... can
   we make an alien view... in which only the shapes are seen? the idea is it would be nice to be able to land
   almost anywhere"): only shapes, the relief in contour lines, the trees as silhouettes, the houses as clean
   volumes, the water as a smooth surface; the ship does not know what houses and roads are, only shapes set in
   order (the mystery). Made by the game itself, at run time, round the probe, from data painted-map already has
   for the whole scene (the relief; 2.9 million trees with their place, height, crown and kind; 58 319 houses with
   their outline and height; the roads, the water): no render needed, so landing is possible anywhere. For
   landing it is better than a photograph: the ground coloured by its slope (green: landable; red: too steep),
   the trees and houses clearly obstacles; choosing where to land becomes a real decision with an instrument.
3. **The scanned places: the picture "developed"**, fine and coloured, for a few places only (the places of
   interest, chosen landing places): a square of about 1 x 1 km rendered from above at 0.5 m a pixel (about 10
   minutes, 2000 x 2000 px, 2 MB), the relief there finer, and the trees and houses standing (painted-map's own
   trees and houses exported for the square, drawn as simple shapes all at once, coloured from the render). A low
   pass develops it: the soft picture turns fine behind a scanning line, the trees and houses rise. 10-15 minutes
   of rendering a place, once; 10-20 places for a chapter, 2-3 hours made beforehand. Close up it will not look
   like the 2.5D render (Cycles' light, real 3D trees): a fine game, not a poster. painted-map probably needs a
   small option for it: the ground rendered without the trees' crowns (not checked).

Also proposed, of the same family: the signal kept as tension, not blur (in the deep valleys the ridge cuts the
line to the ship for a few seconds: some noise, instruments frozen; the valleys flown with care); the thermals'
yellow columns as the probe's air sensor (it sees the warm air rising: the drawn help becomes one of its tools).
On the RTS map the scanned places shown sharp and coloured, the rest as the picture from orbit.

**Probe 45, the crashed ones, the attachment** (Adrian: "at the very start the first mission could be to send the
probe, and it is probe no. 45, for example... and you meet other crashed probes on the way... or even if you
wreck a probe totally you have to send another from orbit and the crash site stays... though I'd like you to get
attached to the probe emotionally and I'd prefer it can be repaired rather than replaced all the time"). Claude:
the number says it all (44 went before, the land is dangerous, the agency keeps trying); the wrecks of earlier
probes on the land as places to find (their last log, a part to salvage, the reason they fell: a lesson about the
terrain or the weather); repair as the rule (parts from orbit, the probe keeps its marks: its scratches, its
repaired wing, its log of hours: the attachment grows from its history), a total loss rare and heavy (a new probe
sent down, the old one's wreck stays on the land where it fell, and the new one can visit it).

**The order Claude proposed:** first the alien view (it makes landing anywhere possible and needs no render): in
the cockpit view, under about 150 m above the ground, the picture turns into the shapes view, first round the
airstrip; pictures of a descent. The developed places after. (Waiting for Adrian's yes.)

**Looking round from the seat** (Adrian: "maybe one more thing... the FPV camera with 360 degrees, so you can drag
with the mouse? what do you think? so from above you can also follow a point on the map?"). Claude: yes, flight
games' free look; in the lore the probe's camera on a gimbal (it turns on its own, the probe flies on). Useful:
looking down at the ground before landing, sideways at a place while circling in a thermal (circling is most of a
glider's flight). Proposed: dragging in the view turns the camera (the window moved by its title only), it stays
where it was left, a double click (or a key) brings it back forward; a small mark of where it looks against the
probe's nose (flying while looking back is easy to get lost in); then a target lock: a point picked in the view or
on the RTS map and the camera keeps on it as the probe flies, the scan's pass made while keeping it in sight. No
cost to the graphics card (the same picture, turned). Small: before or with the alien view.

**People, traffic, trains?** (Adrian: "I'm curious how the concept will be... I keep thinking whether to take the
people out of the equation or simulate the traffic, the trains etc."). Claude's view: keep the people out, but let
the world move without them. Nature (the wind on the grass and the trees, the clouds and their shadows, the rivers,
animals left behind: a flock without a shepherd, deer on a road) and **automated life**: what works on by itself
for no one (traffic lights changing over empty crossings, the street lamps lighting at dusk, the wind turbines,
perhaps one automatic freight train still running its line, and the one signal from the sea's shore). Movement
without people is eerier than a still world, cheaper than traffic, and keeps the opening line true ("the planet
was silent"). The traces as clues for the scans: cars parked in order, a train standing at a platform, the
departure board stopped at a date and an hour. Simulated traffic with people makes another game (contact,
watching people; people would have to look right from close up). A third way, as a twist to decide later: the
people are there but the probe's sensors do not perceive them (too small, too quick: filtered out as noise); the
player notices odd streaks along the roads, flickers at the crossings, and at the end understands. Waiting for
Adrian's choice.

**Back to humans** (Adrian: "it's a bit odd... you play as an alien but you have human knowledge... that's why it
seems to break the immersion... you dissociate... humanity wanting to return to Earth seemed better, but our map
shines with its buildings too, I wouldn't make a ruined one... the world is beautiful like this, anthropized").
Claude's proposal, keeping what was decided:

- **Who you are:** a human, an operator on the station in orbit, flying a probe (the glider) over the land ahead
  of the others' return. You know what a house, a road, a train are because you are human; it is your country.
- **Why the world is whole:** the absence was short (a year or two, not decades): an orderly withdrawal before a
  danger (to orbit and shelters), the danger passed, you are the first to come back. Nothing ruined: the meadows
  unmown and tall, the fields left fallow, at most grass between the paving stones; the buildings shine as on the
  map. The empty roads and the cars parked in order still say: they left in order.
- **The view's lore stays, and is truer now:** what you see is the world as the station knows it (from orbit the
  satellite picture; low down the probe's sensors, a LiDAR view of shapes, which is real human technology; the
  scanned places developed fine). Flown from orbit, the view is always the probe's, never human eyes: the soft
  ground close up is a sensor's limit, not a broken illusion.
- **The scans get a human meaning:** is the hospital whole, the dam, the bridge; where can the others land; the
  village you grew up in.
- **The journey:** the opening kept and turned: "For a year we listened from orbit. The planet was silent. Then a
  single signal, from the shore of a sea." Someone stayed, or something answers: the way across Romania to the
  Black Sea, which is the project's own name (an odyssey across Romania). Perhaps at the end the operator lands
  in person.
- Open for Adrian: what the danger was (to say little about it is also an answer), and whether the player stays
  in orbit (the lore of the view holds) or one day comes down.

**Torn** (Adrian: "yeah... but the alien variant seems more interesting too... I'm torn"). Claude laid out three
ways, each with the same scan as an example (the church in Zarnesti), and noted that the next steps (looking round,
the sensors' view, the developed places, the RTS map) are the same for all three: the choice changes the texts and
the ending, so it can wait.

- **Alien:** wonder, a documentary's feel (as Alien Planet); the gap between what the probe understands and what
  the player knows made the point, not a flaw (the probe names things in its own words, the player recognises
  them). "Structure 7, on a hill. Tall, narrow, pointing up. Hollow. Inside, rows of seats, all facing the same
  way. A gathering place? They all face east."
- **Human:** coming home; personal (your country), stakes (the others' return). "The church in Zarnesti. The door
  is locked. On the step, dried flowers. Someone came here before leaving."
- **Both (Claude's leaning):** you are human, and the aliens are the mystery: the world withdrew because something
  was coming from space; it came; you go down to see what it left (in the spirit of the Strugatskys' Roadside
  Picnic). Being human, you notice what is wrong: a pattern in a field that was not there, a missing roof, the
  meadows mown when no one has come back for a year. "The hay meadows by Zarnesti are mown. Who mowed them? No one
  has come back for a year."

**The game as the station's console** (Adrian: "what I like about the human operator variant is that we can make
the whole menu exactly like the interface on the ISS... the game starting with good morning or evening etc,
operator 14, for example, you log in and you have access to the cameras and you start to discover..."). Claude:
an interface that is part of the world (the game's menus are the station's screens), as in Duskers (drones
through a terminal), Observation (the station's own system) or Her Story (a database's screen). Sketched:

- The start: the station's time and the greeting by the player's own clock ("Good evening, Operator 14"), a login
  (operator, code), the console loading.
- The console is the menu and the game's hub, in modules: the probe's feed (the seat's view: link, delay,
  battery), the map (the RTS map: the land as the station knows it, the scanned places), the view from orbit (the
  satellite picture), the log and messages (the story told by the station's crew and mission control in messages,
  not pop-ups), the archive of scans (what has been found), the system (the settings).
- Sessions as shifts ("Shift 3, day 47 in orbit"). Operator 14 implies others: their notes in the log, and perhaps
  a question (where are operators 1 to 13?).
- The look: an agency's console (dark panels, telemetry, UTC times), a fictional station and agency, no real
  logos. In English (the game's language), Romanian later perhaps.
- Cheap next to the 3D work (Godot's interface nodes and themes), and it turns the prototype into a game's
  frame: a first step could be the start, the login and a console with two modules (the probe's feed: today's
  flight; the map: the RTS map).

**The flight, as real as can be** (Adrian, brainstorming: "I think we'll have to stress the flight's mechanics
too... as realistic as possible, what do you think? ... manual settings and automatic settings, with an autopilot?
at the start the automatic part offline... and with gear, maybe the main probe a balloon type as in Alien Planet
(2005) so it can hold a fixed point... and different kinds of drones, but for now only the fixed wing... and it
breaks too... and you could send parts from orbit?"). Claude's view, idea by idea:

- **Realism:** yes, the flight is the game (height is energy; where to go for the next climb). Now glider.gd is a
  point with its energy kept: a real polar (1:38 at 105 km/h, least sink 0.67 m/s at 80), the stall at 65 and
  never over 220 km/h, the bank, the airbrakes, the engine and its fuel; the nose sets a speed. The real step: a
  flight model with six degrees of freedom (ailerons, elevator, rudder; adverse yaw; the stall and the spin; the
  drift with the wind; flaps, trim, the gear's drag). With a keyboard real flight is hard: a gamepad or a joystick
  supported, or a mouse aim as an assist.
- **Manual and automatic:** layers of help (keeping it level, coordinated turns, centring in a thermal, flying to a
  point, the final glide, landing), which are also the difficulty settings. Offline at the start and brought back
  one by one (repairs, parts, the station's updates): progress that is part of the world. The first minutes must
  stay learnable: the simplest help on from the start, or the station guiding the first flight.
- **Instruments:** the vario's sound (the beeping that rises with the climb: what gliding sounds like; cheap, very
  immersive), netto, the speed to fly (McCready), the final glide computer: also candidates for the systems that
  come online.
- **The gear:** retractable; down to land, up for less drag; forgotten, a belly landing and damage (a glider
  pilot's classic mistake); a warning.
- **Breaking and parts from orbit:** wear and damage (a hard landing: the gear; overspeed: flutter; the battery
  ageing; dust on the solar cells). A part ordered from orbit comes in a capsule: a drop zone picked on the RTS
  map, a launch window (the next pass, not at once), the capsule down under its parachute with its scatter, the
  probe landed near it: a small loop that uses the map, the sensors' view and the landing. A "Logistics" module of
  the console.
- **A balloon as the main probe** (later): a base in the air holding a point (a pure balloon drifts with the wind:
  holding a point needs engines, an airship), a relay for the signal in the valleys, the glider's charging place,
  a landmark seen from the glider (home). Other drones later (a small copter for a close look into a village).
- Suggested order: the console and the look round first; then the flight model planned (real, with the layers of
  help) and done in steps; the first small step could be the vario's sound, the gear and the drift with the wind.

**The console, built** (Adrian: "yes, start the console"). `godot/scripts/console.gd`: the station's start (its
lines one by one: the relay, the probe's telemetry and camera, the terrain map loaded, the view from orbit offline,
the archive empty), the greeting by the player's clock ("Good morning / afternoon / evening, Operator 14.", "Working
late" at night), the login (any code; none: asked again), the console (modules on the left: PROBE FEED and MAP
online, ORBIT VIEW and ARCHIVE not yet; probe 45's state; the log: three messages, mission control, the probe's own
check, the station). Enter: the flight; M: the map (back to the console when closed); in the flight, Esc: the
console. A monospace face (Consolas on Windows), dark panels, a faint grid. `tools/trials/console.gd`, 23 checks;
all the other trials pass (a trial starts in the flight). Placeholders for the story (the station's name, the
messages) until it is decided.

**The login by itself** (Adrian, 7 Dec: "take out the enter-your-access-code box", "make it log in by itself"). The
login card stays (the greeting, operator 14) but there is no code to type: "Signing in..." for a second, "Access
granted.", then the console; a key or a click goes straight on. LOG OUT went too (it would only sign in again at
once); SHUT DOWN stays. The console's trial checks it.

**Everything as a LiDAR view?** (Adrian, while the console was built: "would a LiDAR-like scan of the map work, and
in the FPV I'd see the LiDAR shapes? that would help not to render shadows etc? so the trees, the houses and the
obstacles are seen but as a LiDAR render, not classic video? what do you think? and with time we add thermal layers,
sound etc?"). Claude: yes, the sensors' view as the seat's main view, everywhere and at every height, not only low
down: made from data the game has for the whole scene, no textures, no light, no shadows (each point coloured by its
height, its distance or its kind), so it runs well on a weak graphics card; the ground in scan lines or contour
lines, the trees as clouds of points, the houses as edges, a sweep as the scanner turns. The sensors as layers that
come online with time, the modules of the console: the thermal layer (the warm air rising: the thermals seen, as
the yellow columns are drawn now; the roofs warm in the sun, the water cold), sound, radio (where the signal comes
from), the camera (the colour picture from orbit). The painted render stays the map's and the orbit view's look, and
the developed places'. A risk: a view of points only for hours can feel cold and the same everywhere: some colour of
the land kept faintly under it, and a trial picture before deciding.

**Drawing only what is in view** (Adrian: "can we save memory by rendering strictly what is in the field of view?
as an optimisation... I saw it is done?"). Yes, it is the usual way (frustum culling), and Godot does it by itself,
but object by object: an object partly in view is drawn whole. The cockpit view's ground is now four large pieces
(one for each of the land's textures, about 15 x 15 km each), so most of the time nearly all of it is drawn. What
would help: the ground cut into small pieces (about 2 km) so the ones behind and beside the probe are left out
(with a 60 degree view a third of them or less is drawn), the far pieces coarser (level of detail: 120 or 240 m
between corners instead of 60), and for the alien view the trees in pieces of their own and only within 1-2 km.
It saves the graphics card's work each frame (the frames), not memory: the textures stay loaded; memory is saved
by loading only the pieces near the probe (streaming), needed later for the developed places. Hiding what lies
behind a mountain (occlusion culling) gains little from the air, where most is seen.

**The LiDAR view and the look round, built as a trial** (Adrian: "a LiDAR view trial, and combine it with looking
round from the cockpit, do both and tell me when they are ready").
- **Looking round** (`cockpit.gd`): the view dragged turns the eye, as a picture dragged by the hand (the place under
  the pointer stays under it): all the way round, up to 60 degrees, down to straight under the glider (to follow a
  point on the ground). A double click in the view turns it ahead again, smoothly. The window now moves by its title
  only (its edges still resize it). Looking away: the heading tape is the view's, the glider's heading a blue mark
  on it, the nose's mark where the glider points (gone when that is out of the view), "looking 110° right, 12° down"
  at the bottom. The eye turns with the glider (it is the probe's camera on its gimbal). Not done: a target lock.
- **The LiDAR view** (L, or its box in the panel; `lidar.gd`, `shaders/lidar_*.gdshader`): on the dark, no sun, no
  shadows, no textures.
  - The ground: points on a grid laid on the ground, coloured by their height (low blue, teal, green, yellow, the
    summits pale), brighter where the ground faces the eye. The grid's step doubles with the distance, so the
    points stay about 5 px apart however far (no shimmer; nearer, they fade in between); near, they are larger.
    Faint lines every 50 m of height. Where crowns cover the ground the points are the forest's green (from far
    off the forests read). A faint fill under the points, so a ridge stands out against the sky.
  - The trees: painted-map's own (2.65 million in the scene, the same as in the render), each a cloud of points on
    its crown (22 near: a cone for a conifer, a dome for a broadleaf, a ball for a bush, two down the trunk), within
    2 km; farther, fewer of them and fewer points each, dimmer.
  - The buildings (55 000): their edges as lines (the footprint on the ground, the walls' top, the corners, the
    ridge, the gables), within 2.6 km, dimmer far off.
  - The strip as its outline; the thermals as before.
  - Near the ground (under 90 m) the rings a scanning sensor draws round itself, one every 1.5 degrees under the
    eye; they bend with a slope: the ground near the probe reads for landing.
  - A pulse runs out from the eye every 5 s (the sweep). Beyond the scanned land: nothing (the known world).
  - How it runs: the trees and buildings stay on the graphics card as textures (`tools/export_lidar.py`, 17 MB of
    gzip files); the land is cut into 500 m chunks and only the near ones are drawn, each by a mesh shared by all
    chunks of its size that holds nothing but a count of vertices: the shaders read each vertex's tree or building
    from the textures. A chunk's trees are in a random order, so a far chunk draws its first ones only. Read the
    first time L is pressed (0.2-0.4 s here). From 250-300 m over the forest and over Zarnesti: about 100 chunks,
    13 000-25 000 trees, 6 000-8 000 buildings, 0.7-0.9 million vertices a frame. How fluid that is on his Intel UHD
    is not known here (no graphics card on this machine): his to say; if slow, the trees' reach is the knob.
- Tried: `tools/trials/lidar.gd` (15 checks, pictures on the strip, looking round, looking down, in the air, over a
  forest, over Zarnesti) and `window.gd` (dragged by its view the window stays, the eye turns); all trials pass.
- Seen in the trial pictures and changed: the first ground was too dark and empty near the probe (the low ground's
  blue on black; points 1 px and far apart): the colours brighter, the points nearer and larger near, the rings
  added; the buildings out to 6 km made a solid band at the horizon: 2.6 km, dimmer.
- Open: the layers to come (thermal, sound, radio, the camera); a target lock; how it runs on his laptop.

**Decided: the LiDAR is a layer, not the main view** (Adrian, after the pictures: "yes, I like how it looks, it can
be refined but the concept is super, and I like the colours... but this will be only a layer... it hurts your eyes
if you stay an hour on this screen"). The main view stays the camera's: the painted land. Claude's proposal for how
the layer is used (not built):
- **A ping over the camera's picture:** a key sends one sweep; the shapes it meets (the trees, the buildings, the
  wires, the ground's lines) light up as points and edges over the normal picture and fade in a few seconds. Easy
  on the eyes, and a choice to make (a ping can cost power, as the scan costs height).
- **The fallback when the picture fails:** at night, in cloud or fog, deep in a valley where the signal is weak (the
  camera's picture needs much of the link; the LiDAR's points little): the view falls back to the LiDAR by itself.
  This ties in with the signal lost in the valleys as tension.
- **The full LiDAR view on demand** (L, as now): for a landing in a strange place, for reading the shape of the
  ground.
- **Mixed:** the camera's picture dimmed under the LiDAR's points (a blend between the two), for those who like it.
- Refinements noted from the pictures: the far buildings still a dense band; the ground's triangles faintly seen in
  its fill; a far building could be drawn with fewer lines.

**A calm LiDAR style** (Adrian: "can you make a view that is less trippy?"). Built as a second style: L once calm,
again vivid, again the land's picture (the window's title says which).
- The ground a solid surface in muted slate greys (paler up high, not white), the forests a darker grey-green from
  the crowns' cover, shaded by its slopes as a relief map is (a light from the north-west and from above, no cast
  shadows; the normals from the surface's corners, smooth, no triangles seen), into a grey haze far off that meets
  a grey sky at the horizon (an overcast day); the points only a faint grain on it, the lines of height a little
  darker; no pulse; the rings near the ground soft.
- The trees muted sage, the buildings a soft warm white, both going into the ground's grey far off.
- What made the first one trippy: the rainbow of heights, the saturated greens and amber, the bright points on
  black, the pulse sweeping. The calm one keeps the shapes and drops those.
- `tools/trials/lidar.gd` goes through both styles (16 checks); all trials pass. Pictures sent to Adrian.

**Things vanishing from the LiDAR view as the eye turns** (Adrian, 8 Dec, a picture from his laptop: "when I move
the camera to a certain angle, data disappears from the LiDAR view... can we do something?"). Found: the engine
culls each 500 m chunk by a box, and the boxes stood some 330 m under the land (`export_lidar.py` writes each chunk's
heights from the diorama's own trees and houses, on the diorama's level, not the scene's). Looking down, the low
boxes were still in view; looking level or up, the near chunks' boxes fell under the view's lower edge, and their
trees and buildings went (from a place 80 m over Zarnesti, looking 14 degrees up, up to a tenth of the picture: the
town's near houses). The same wrong heights made the chunks seem a little farther than they are, so they drew a few fewer trees than meant.
Now `lidar.gd` makes each box from the cockpit's surface under the chunk (on which the shaders stand everything) up
by the data's own spread (its tallest thing, and more), 100 m wider on each side (the buildings and crowns past its
edge). A sweep of 45 angles, each drawn as it is and with nothing culled: before, up to 172 000 pixels differed;
now at most 145 scattered single pixels (points and lines at the same depth drawn in another order).

## What we were building (the first prototype, 1 Dec 2026, set aside)

A **post-apocalyptic exploration and survival game in the browser**, set on real places: the maps come from the
painted-map engine (mapnetic/painted-map), rendered as they would look years after the people left.

**The idea (1 Dec 2026):** humanity lives in orbit. The player is the coordinator of a field team that lands on Earth
with a mission: cross Romania from west to east and reach the sea (the story is to come). The player has a suite of
tools to guide the team safely: 2D maps, relief (DEM) maps, the rendered orbital photos, later weather and wind maps.
The player recommends where to go: someone is hurt, so the coordinator finds a former pharmacy on the old map and
tells the team where to get supplies; something needs repairing, so a former factory or industrial zone for tools;
and so on.

- **Real time, like an RTS, but no direct control:** the team acts on its own (its members pick their way, rest,
  search); the player gives orders (move there, search that place, hold, rest) and receives the team's data live.
- **Beacons, not people in the photo:** the team shows as its radio beacons over the map, always visible (no hiding
  behind trees or houses); the rendered photo is only one of the coordinator's tools.
- **The old map against the new photo:** the old map says what a place was; the decayed photo shows what is left
  (is the roof still on? has the road grown over?); the team learns the truth when it gets there.

## Decisions

| Date | Decision |
|------|----------|
| 1 Dec 2026 | The game is its own application, in its own private repository (this one); painted-map stays the map engine and only supplies the maps and their data. |
| 1 Dec 2026 | It runs in the browser (HTML and JavaScript): no install on the laptop, easy to put online later. |
| 1 Dec 2026 | Genre: exploration and survival. |
| 1 Dec 2026 | How the engine's diorama is used (a rendered picture as the map, or a real-time 3D scene) is not decided: a first prototype, then we choose. |
| 1 Dec 2026 | Small steps, one at a time; each step ends with something to play or look at. |
| 1 Dec 2026 | The concept: the coordinator in orbit, a field team crossing Romania west to east to the sea; real time, orders not direct control; the team as beacons always visible; the photo one tool among several. |
| 1 Dec 2026 | First, a test on the renders we already have, to see whether such a game holds up. |
| 1 Dec 2026 | The game runs in real time by default: the team walks as people walk (~1.3 m/s on a road); 2x and 5x at most (Adrian: not so fast). Later the team gets a vehicle, its own way to go faster (on the roads that are left). |
| 1 Dec 2026 | Other players: the teams of two players never meet; each sees only the traces the others left (asynchronous). |
| 1 Dec 2026 | A lost member, or a lost team: in principle nobody new is sent down from orbit; still to be seen. |
| 1 Dec 2026 | The game goes on while the player is away: the team keeps to its orders, and the player reads what happened on coming back. |
| 1 Dec 2026 | For now the only enemy is the world (distance, hunger, weather, ruins); random encounters later. |
| 1 Dec 2026 | Always render with the latest version of painted-map (its main merged into `decay` before every batch of renders), in its **Realistic** look: the game must look good. |
| 6 Dec 2026 | A line under the first prototype: it does not fit what Adrian wants to make. We start again from zero; no tiles. |
| 6 Dec 2026 | The world is not shown decayed: only painted-map's own renders of today's land, the realism at its most. |
| 6 Dec 2026 | The latest painted-map is its newest working branch (`orbit` on 6 Dec), not `main`; renders are made from it. |
| 6 Dec 2026 | Flying will be part of the game; first a test: a 2.5D glider simulator over Piatra Craiului (engine, fuel, thermals, take-off, landing). |
| 6 Dec 2026 | The game: Romania crossed from one end to the other, by ways as creative as can be. Flying is made first and made well; ground vehicles and boats may follow. |
| 6 Dec 2026 | A scene carries its own air (thermals, the wind on its slopes), worked out by the exporter from the ground, the sun, what covers the ground and the wind; the game only reads it. |
| 7 Dec 2026 | The flight is flown on the map as a whole (the RTS view), not on the first oblique picture; beyond the detailed map, the land from above laid round it. |

## The engine's side: decay over time

In painted-map, branch `decay` (work in progress, not merged): `DIORAMA_DECAY_YEARS` = t, the years since the people
left (0: the diorama as today). Each thing draws its own number u in [0, 1) from where it stands, so a house keeps its
fate at every t. The rules (game values, to calibrate):

- roofs damaged (rust, missing tiles) when u < 1 − e^(−t/15), fallen in (the walls alone) when u < 1 − e^(−t/50);
  concrete blocks with both times doubled;
- fences gone when u < 1 − e^(−t/8);
- fields, yards and gardens a meadow after ~3 years, then bushes and young trees at
  d(t, x) = d_forest · (1 − e^(−t/25)) · e^(−x/50 m), x the distance to the nearest forest's edge;
- roads narrower: w(t) = w₀ · e^(−t/20); trees on the local roads only after 20 years;
- water and relief unchanged.

How to try it: in the studio's diorama mode, the **Decay … years** field (`studio.bat decay`); or
`studio\decay_compare.bat <project> 1280 30` for today and 30 years later side by side, the same camera.

Open on the engine's side: t = 0 not yet verified byte-identical with the engine before; the young growth is sparse
far from forests (at Cluj's edge most wild ground lies ~370 m from one); the test on poster_128 (Cluj's edge,
46.779, 23.558) to be rendered on the laptop. Details: painted-map's ROADMAP.md, item 13 of "Now".

## The map: tiles rendered where the players are (decided 1 Dec 2026)

Adrian: renders only where needed, on a grid; all of them from the south looking north, a little oblique (not
straight from above). A team lands in a tile: that tile is rendered; around it nothing is seen (no renders yet);
while the team explores its tile, the next one is rendered, and so on. Every render is kept on the server: the map
grows where the players go. The rendering is done on the player's computer and the picture is sent to our server.
In the end: one seamless post-apocalyptic map, and one with the real data, over the whole of Romania.

How (painted-map, branch `decay`: `map3d/diorama/tile.py`, `tile_mosaic.py`):

- **One origin for the country** (45.94 N, 24.97 E: every place has the same metres in every tile, so a house keeps
  its roof, its colours and its fate whichever tile shows it; `panorama.py area --origin`).
- **One orthographic camera for all the tiles:** looking north, 60 degrees down; its picture plane u = x,
  v = y sin 60 + z cos 60 (no exaggeration, no earth's curve: a flat map). Tile (i, j) is the window
  u in [2000 i, 2000 (i+1)], v in [2000 j sin 60, 2000 (j+1) sin 60]: 2 km wide, 1.73 km tall on the picture,
  neighbours share their edges exactly whatever the relief (a hill shows a little south of its ground).
  Tile (i, j)'s picture: px = (x - u0) / S W, py = (v0 + S sin - v) / (S sin) H.
- **The same light in every tile:** the sun at 16:00 of the same summer day, the satellite's real colour with one gain,
  no vignette, no haze (the air can come in the game, over the mosaic).
- **The next tile:** the one the team's route enters next, or the nearest edge it heads for; the render takes minutes
  (here 4-5 min at 960 px on 4 processor cores), the team walks 2 km in ~30 min: there is time.
- **Two maps from the same tiles:** the decayed one for the game (30 years) and the real one (0 years), the same
  camera: a seamless map of Romania for painted-map's posters too.
- **Data tiles apart from photo tiles:** the walking grid, the heights, the old map's places and the buildings' fates
  come from OSM and the relief alone, no render needed: they can cover all of Romania; the photos come where the
  players are.
- **Open:** a player's computer must have the render client (Blender and the engine, as the poster studio: a
  download, not the browser); renders from players' computers must be checked before others see them (a second render
  of a sample, or the server's own); the same Blender version everywhere (diorama.py's pinned portable one).

## Field photographs (1 Dec 2026, Adrian: "can the team take photographs on the ground? one of them has a camera")

A team member takes a photograph where they stand, in a direction: a realistic render from the ground's level, made
with Blender by the same engine (painted-map `map3d/diorama/ground_photo.py <x> <y> <bearing>`: 1.7 m high, 60
degrees wide, the tiles' light, the decay's years). The first one, at the Arad landing at 30 years: 1.5 min at 960 px
on this machine. In the game: the photographer's order "photograph that way", the picture arriving over the radio
after the render's time; it tells what the orbit cannot (a roof's holes, a door, a street grown over) but costs time;
kept on the server like the tiles. To improve for the ground's level: the buildings' detail (broken windows, missing
doors, plants on the walls, rubble), a fallen-in roof's broken wall tops (from the ground it reads whole), more
bushes and young trees round the houses.

## The game, version 1 (1 Dec 2026: "make the game end to end, tell me when it works")

Chapter 1, **Arad to the east**: a block of 8 x 3 tiles (16 x 5.2 km; tiles -143..-136, 11..13; 24 orbital photos at
960 px, 363 places of the old map, 17 names), from the landing in Arad (tile -142/12) to a drop zone 15 km east by
the best way. In `game/game.js` (the simulation and the console) and `game/map.js` (the map):

- **Missions:** stop LIND's bleeding (a medkit); stock up (8 rations, 12 L of water); march east to the drop zone:
  within 300 m of it the supply pod (with a vehicle: the next chapter) comes down, the chapter is won. Lost when the
  last beacon goes silent. A briefing at the start, an ending either way, "New expedition" to start over.
- **Orders and a queue:** move, search a place, take a cache; shift+click queues an order; Hold drops them.
- **The team looks after itself:** rests when spent (fatigue 95, until 25), camps at night until dawn (a rule that can
  be turned off; never with a bleeding member), treats a wound when there is a medkit (10 min).
- **The world as the enemy:** food a ration a day each, water 2 L; none left: health falls (water faster). A search
  can hurt someone: 3% in an intact building, 12% damaged, 30% fallen in. The start: 3 rations, 6 L, no medkit.
- **Traces:** the team's trail; a sign at every place it searched; caches it leaves (half its food and water).
  Expedition KEPLER's, pre-placed at the start: its trail over the first 60% of the way, two caches (at 30% and 58%),
  three signs (a good water point, two fallen-in clinics). With a server these become other players' traces.
- **The game goes on while the player is away:** saved in the browser (localStorage, every 10 s and on leaving); on
  return the absence (7 days at most) is lived through in 5 s steps (the walking, the renders, the photographs), and a
  report lists what happened. Tried: orders queued, 9 hours away: the team searched, treated, marched and won.
- **Tools:** the orbital photos tile by tile, the old map (under the dark tiles, or over the photos), its names, the
  places' finder (the nearest of a kind), the terrain's difficulty, the camera spots and field photographs.
- **Tried** (headless, 600 times faster): a whole chapter played by a script: medkit at 08:59, stocked by 10:11, the
  drop zone at 17:55 of day 1, all four alive, one rest on the way; loading 1.8 s, the 15 km route found in 0.9 s.
- **Not yet, or simulated:** the renders are pre-made and only revealed (no render client); the traces of others are
  pre-placed (no server); photographs at 4 spots only; the fields' colour differs a little from tile to tile in the
  open country (the satellite's colour is still normalised per tile); weather, relief tool, the vehicle, encounters.

## Ideas under discussion (not decided)

**An autopilot (10 Dec 2026, Adrian: "at some point I'll want an autopilot feature too ... but we'll see later"):**
for later. What it could be: a quadcopter sent to a place picked on the map (the target, already there: a click),
flying there by itself at a safe height over the ground and the trees and holding it; the main drone flown along
a route or circling a place it is given. Not started.

**All of Romania, and a shared world (1 Dec 2026, Adrian):** other players are coordinators too, each with a team.
The teams leave traces where they walk (paths, other marks) that those who come later can see; they can leave
resources for others (an asynchronous shared world, the kind of social links Death Stranding made known: taken as an
idea, not copied).

- **Why it fits:** the world is the same for everyone by construction (OSM, the relief, each building's fate drawn from
  where it stands); only what the players change needs storing: small.
- **What it could hold:** the trails (a path walked often becomes a beaten track, easier for the next team); caches of
  supplies left at a place; marks from a fixed set of signs (bridge out, pharmacy empty, water here: no free text, so
  no moderation); places searched empty for everyone for a while (scarcity, a reason to share).
- **What it needs:** a server and a database (accounts, the shared marks), so the game is hosted, not only a file
  on the laptop; the walking grid and the old map in tiles for the whole country, loaded round the team (5 m cells
  over Romania would be ~9.5 GB: tiles, coarser in the open country); the orbital photos not pre-rendered everywhere
  (at the prototypes' detail ~33,000 renders, ~3,900 hours on this machine's processor) but where needed: the cities,
  the passes, the Danube, the routes the players take, rendered on request and kept for everyone (the station asks
  for a satellite pass, and the photo comes some time later); a 2D map and the relief for the whole country (cheap).
- **Steps, if we go on:** a corridor first (e.g. Arad up the Mureș towards Deva: the walking grid and the old map over
  the whole corridor, photos at a few places); then the shared marks between two browsers on a small server; then the
  whole country with photos on request.

## Prototype 1 (1 Dec 2026, on `main`)

`game/index.html`, opened straight in the browser. One area: `cluj-west` (painted-map's test project decay_near,
Cluj's western edge, 2.6 x 1.9 km, rendered at 30 years of decay, 1920 px), exported by `tools/export_area.py`.

- **The map:** the orbital photo; pan and zoom; a night falls over it (dawn 05:30-07:00, dusk 19:30-21:00).
- **The team:** four beacons (VEGA scout, OKAFOR medic, IONESCU mechanic, LIND engineer), always visible, a trail
  behind them. It walks by the best route it finds itself (A* over a 5 m walking grid: roads 1, meadows 1.6, woods
  2.4-2.6, scrub 3, slopes 1 + (slope/15 deg)^2, no way through water, buildings or slopes over 40 deg; the local
  roads 1.3 times harder after 20 years), 1.3 m/s on a road, slower when tired, by night, with a wounded man, without
  water. Fatigue rises with the ground's cost; at 95 the team makes camp by itself.
- **The old map's places** (OpenStreetMap): 27 medical, 7 tools and industry, 45 food shops, 13 water, 2 fuel. Each
  knows the state of the building it stood in (the render's roofs: intact, damaged, collapsed; or open ground), but
  the game only says it when the team arrives. Searching takes 15 / 25 / 40 / 10 min and finds something with a
  chance of 85 / 55 / 15 / 35%, the same for the same place every time.
- **The orders:** click the map (move there), click a place (search it), Hold, Rest, Find team; the clock real time
  by default, 2x or 5x, space pauses. **The tools:** the orbital photo on or off, the terrain's difficulty (the walking grid in colours),
  the old map's kinds of places.
- **The first mission:** LIND is bleeding (a point of health every 5 min, from 55) and the team has no medkit; a
  medkit and the medic stop it. Food (a ration a day each) and water (2 L a day each) run down meanwhile.
- **Tried** (headless browser): the team walks to the nearest medical place with an intact roof (a dentist), 0.3 km in 10 min, finds 2 medkits,
  LIND treated by 08:35; in an earlier run a dentist on open ground (no building near): nothing. No errors.

**Open (for the next steps):** does it feel good to follow and guide the team (Adrian's play on the laptop)? Then:
the 2D old map as its own tool (top-down, the names), the relief tool, the photo older or cloudy against what the
team sees; the scale of the crossing (~600 km: a 2D overview for the route, the detailed renders only at key places);
communication windows (the station sees an area only while it passes over); the story and the events.

## Log

### 1 Dec 2026

- In painted-map, branch `decay`: the decay option built (decay.py; prep.py, houses3d.py, scene.py; the studio's
  Decay field; decay_compare.py and decay_compare.bat) and tried on two test projects over Cluj's edge (decay_cluj,
  decay_near) at 0 and 30 years. Pushed as a work-in-progress commit; the ROADMAP note added.
- Decided to build the game from scratch as its own application: browser, exploration and survival, this
  repository. This journal started.
- The concept settled (the coordinator in orbit, the team crossing Romania; real time, orders, beacons), and
  prototype 1 built on decay_near's render at 30 years: `tools/export_area.py`, `game/` (index.html, game.js,
  style.css, data/cluj-west). README added.
- `odyssey.bat` (as the poster studio's studio.bat: gets the latest version, opens the game): works on the laptop.
- The clock real time by default (was 30x, up to 90x: too fast), 2x and 5x at most; a vehicle for the team noted
  for later.
- A second area, **Arad by the Mureș** (painted-map project odyssey_arad_m: 3 x 2.4 km round 46.172, 21.310, from
  the south, tilt 40, framing 0.6; rendered at 30 years, 1920 px, 16 samples, 7 min here): Aradul Nou on the south
  bank, the Mureș and its bridges to the old centre at the top right; 4078 buildings (1642 damaged, 1822 fallen in),
  99 places (32 medical, only 7 of them intact; 22 tools and industry). The landing ~580 m from the nearest medical
  place: the nearest pharmacy (640 m on foot) is damaged, the nearest intact one a laboratory at 1.0 km. A first try
  (odyssey_arad, round 46.1775, 21.305) framed only dense houses, no river, no forest: dropped.
- The game takes several areas: `game/data/areas.js` and the menu (Arad the default); the map may be panned out from
  under the panels; the landing lower in the middle of the photo, never under the radio.
- The time left as it is for now (real time). The idea of all Romania and a shared world (traces, resources left
  for others) noted under "Ideas under discussion".
- The map as tiles rendered where the players are (Adrian's design, section "The map: tiles"): in painted-map
  (branch `decay`) `tile.py` and `tile_mosaic.py`; a first 2 x 2 block over Arad (tiles -142..-141, 12..13, 960 px,
  ~4 min each here) joins without visible seams (the Mureș runs on across every edge). Next: the game on tiles (the
  mosaic as the map, the next tile's render), the colours calibrated (the real colour with one gain reads pale).
- **The game on tiles** (step 1 of the tiles): `game/map.js` (the map behind one interface: an area's single photo, or
  a block of tiles), `tools/export_tiles.py` (per tile its ground's data: the walking grid, the old map's kinds of
  ground, the heights, the places and their buildings' state; its photo when rendered). The map **Arad, tiles** (the
  default): a 3 x 3 block over Arad (tiles -143..-141, 11..13; 6 x 5.2 km); the landing tile's photo at once, the
  others dark with the old map (roads, water, buildings, woods) and the places on it; the station renders the next
  tile when the team comes within 600 m of it or its route enters it, one at a time, 3 min each (as long as a real
  render), "rendering 63%" and a scan line on the tile meanwhile. The team walks across the tiles on one walking
  grid. The renders are pre-made here and only revealed in the game; a real render client is still to come.
- **The Photograph button:** click it, then the direction on the map (a yellow cone); the scout frames and shoots
  (2 game minutes, the team stopped), the picture comes up after the render's time (90 real seconds) and opens with
  its caption (who, when, the sector, the direction, the clinic by it), kept in a gallery. Prototype: at 4 camera
  spots only (the landing, 8 directions; before the clinics Catena (intact), Policlinica cu Plată (fallen in) and
  City Med (damaged), 4 directions each, one of them towards the clinic), rendered here beforehand
  (`ground_photo.py` now one project per place, any number of directions; `tools/export_photos.py`).
- Adrian's answers on the design: the teams only see each other's traces; no replacements in principle; the game runs
  while the player is away; the world the only enemy for now (the decisions' table). Next idea: the game saved and
  caught up on return (what happened while away), orders in a queue (waypoints, standing rules).
- **Free hand to build the game end to end** (Adrian): version 1 made and played through by a script (the section
  "The game, version 1"); the map extended east to 8 x 3 tiles; the first 3 x 3 block's data folded into it.
- Adrian, after the first play: always the latest painted-map, and of its looks the **Realistic** one. painted-map's
  main had not moved (decay = main + today's work); the tiles were pale because they used the satellite's raw colour
  with one gain. Now `tile.py` renders in the realistic look (no air of its own, one levels' stretch for every tile);
  two neighbours join without a visible seam; the 24 tiles being rendered again at 1920 px (1 m a pixel, ~4.5 min a
  city tile here), then the field photographs in the same look.
- The whole block in the **realistic look at 1920 px** (1 m a pixel; ~3 min a tile here), the field photographs
  too. On the way, mended in painted-map: the wild ground's colour was each tile's own median (a tone's step at every
  edge on the plain; a tile with no meadow kept its crops' colours): one meadow colour for every tile now; the hay
  parcels' invented hedges (dark worms all over a plain gone wild): none on wild ground; from the ground, the air
  laid a grey band on the trees before a far bank: the field camera takes the mist's own distance. The 16 km mosaic
  is even from end to end; four tiles meeting in a village show no seam. The clock got 100x and 300x (Adrian).

### 6 Dec 2026

- Adrian drew a line under the first prototype ("it does not quite fit what I actually want to make"; then, when the
  tiles were being rendered again: "I said we draw a line and start from zero, no more tiles"). Asked about Godot
  (it can be run here headless; Blender renders can be combined with a real-time layer through depth passes) and
  about a deeper zoom; nothing decided there.
- His rules for every render from now on: the latest painted-map, the world not decayed, only painted-map's renders
  with the realism at its most. The latest painted-map turned out to be branch `orbit` (86 commits ahead of `main`,
  the realistic look's rounds 8-20), not `main`: the earlier tiles looked pale beside his own renders for that
  reason. In painted-map `orbit` was merged into `decay` and `tile.py` set to today's land before the tiles were
  dropped; `orbit` and `main` untouched.
- **The flight test, step 1** (section "The flight test"): `flight/` and `tools/export_flight.py`; the scene of
  Piatra Craiului from the relief alone; tried in a headless browser (the glider half faint exactly at the wall's
  edge when just behind it, its shadow on the rock, the heights' map, no errors). `odyssey.bat` now opens a start
  page (`game/index.html`): the flight test first, the first prototype (`game/v1.html`) under it.
- Adrian on where flying leads: "it will not be a flight simulator as such: it goes into our odyssey. I want this
  flying feature done very well; afterwards we may add ground vehicles or boats. The idea is that Romania must be
  crossed from one end to the other, and we want the ways of doing it as creative as can be." Other ways of
  travelling are ideas only for now; flying first.
- **The flight test, step 2** (section "The flight test"): the flight model, the engine and its fuel, the grass
  strip, take-off, landing, landing out, crashes. Tried in a headless browser with the model run directly and with
  real keys: lift-off after 13 s and 139 m, 2.7 m/s of climb, glide 1:38 at 105 km/h, the tank empty after 14 min,
  a landing on the strip from an approach with the airbrakes, a landing on a field and off again from it, the three
  crashes (a dive, the wall, a wing down), no errors. Not yet tried by Adrian.
- Adrian asked when Godot comes in ("do we start now?"). The answer given: not now; right after the flight test is
  whole (steps 2 and 3), when the test becomes the game. In the browser each step reaches him with one double click
  and is tried here first; the scene's format and the flight model move to Godot almost unchanged (only the drawing
  and the panel are written again). The signs that it is time: sound, shaders (hiding behind a crest per pixel,
  cloud shadows, haze, water), many scenes joined along the way, saves, a gamepad, a packaged game. Not decided by
  him yet.
- Adrian: "ok, go on with step 3, the thermals".
- **The flight test, step 3** (section "The flight test": the air, its map): the thermals from the sun, the slopes
  and what covers the ground; the wind rising on the slopes; the air's map; the bank that stays; an 8x clock. Tried
  in a headless browser: the air in a thermal (2.96 m/s in the core from 150 m up, half at 200 m from the axis,
  -0.3 outside, nothing over its top); from the strip by the keys: full throttle, 109 s to the thermal beside the
  strip (975 m, 2.6 L used), the engine off, 842 m gained in 10 minutes of circling on no fuel; a run along the
  wall on the wind (+2.2 m/s at 200 m over the slope); all of step 2's trials again; no errors. Not yet tried by
  Adrian.
- Adrian, asked again about Godot now that the test's three steps are whole: "yes, let's move to it... so far so
  good".
- **The game moved to Godot** (section "The game in Godot"): `godot/` (the project), `start.bat` (gets Godot and
  starts the game), `odyssey.bat` (calls it), `tools/trials/` (the model's numbers checked, pictures saved),
  `tools/export_flight.py` (writes the scene for Godot too). Run here under a virtual screen: the numbers equal the
  browser's, the pictures looked at (the panel, the banner, the thermals, the glider faint behind the crest), three
  window sizes. The start page in the browser (`game/index.html`), which the old `odyssey.bat` still opens, says
  where the game went and how to start it.
- Next: Adrian starts it on the laptop (the Windows launcher and the screen scaling could not be tried here).
- Adrian started it: "it is fine like this". Then asked for a first person window in the manner of a DOS flight
  game, the big picture staying the 2.5D map.
- **The cockpit view** (section "The game in Godot"): `godot/scripts/cockpit.gd`; `tools/export_flight.py` writes
  what covers the ground (`cover.u8`); two more moments in `tools/trials/look.gd` (on final, along the wall) and
  the cockpit's own picture saved at each. Adrian on it: "this is really nice that we can have this".
- Adrian: "can we actually make the first person view look less pixelated... maybe a 90s game is not what it
  should be". **The cockpit view made smooth** (section "The game in Godot"): the land painted from above by the
  exporter (`land.jpg`) and laid on a smooth surface, the screen's own pixels, a sky, haze; the facets, the large
  pixels, the green display and `cover.u8` are gone. Not yet tried by Adrian.
- Adrian: "make the first person window so that I can resize it and move it around, like Windows windows". Done
  (section "The game in Godot": a window as a desktop's windows are); `tools/trials/window.gd`. Not yet tried by
  Adrian.
- Next: his word on it (its look close to the ground); then the two maps as shaders and the pointer's height.

### 7 Dec 2026

- Adrian asked ("just asking, don't do anything") how possible it is for the first person view to look like the
  final 2.5D render; the answer and the recommendation: section "The final render in the game". Then: "do your
  recommendation".
- **The scene is the final render** (same section): the studio's diorama at its most realistic, 3840 px, 32
  minutes here; exported into the game; the trials pass. Pushed while the land from above renders.
- **The land from above:** the tool (`tools/land_render.py`), the second project under a camera high above, the
  exporter's `--land`, the cockpit view's land in pieces; a trial at 33 m a pixel went through the whole chain.
- **The land rendered in full** (4.2 m a pixel, nine squares, 96 minutes) and laid on the relief in the cockpit
  view: from altitude the seat sees the final render. `tools/land_project.py` added (the second project made by
  one command). Trials pass; pictures sent to Adrian.
- **The story** (section "The story: probes on a silent Earth"): Adrian asked how to do it; after a first answer
  he chose sci-fi (probes, after Alien Planet, 2005) and no people. A review by Gemini that he passed on: one probe,
  the organised withdrawal, things to do rather than text. Claude's proposal for the places of interest: scanned by
  low passes (the scan costs height, the thermals give it back); landing kept for the sun's charge and for a few
  places that need a touch, a real decision (a meadow in the sun, flat and long enough to take off again).
- **The map as a whole** (section "The map as a whole: an RTS view"): Adrian asked, before the chapter, for a map
  as in RTS games, the same detail over all of it, zoomable. painted-map's tile camera (oblique, parallel, from
  the first prototype) found on `decay`; the costs worked out; nothing rendered yet.
- **The RTS map's trial:** the map camera on painted-map's latest realism (its branch
  `claude/magical-davinci-5b946l`, not `orbit`), one window at Zarnesti at 1 and 2 m a pixel (11 and 4.5 minutes):
  the same detail everywhere; pictures sent to Adrian. `tools/map_trial.py`.
- Adrian tried the game on his laptop (Intel UHD Graphics, the processor's own): "fluid-ish... if I make the screen
  big it starts to stutter :(". The cockpit view now keeps itself fluid: drawn a step plainer when its frames come
  slower than 45 a second (MSAA 4x, 2x, none; then 0.8, 0.65, 0.5 of its pixels), finer again when they come fast,
  remembering the size each step was too slow at. Tried in `window.gd` with frame times given by hand (this
  machine has no graphics card: how it feels on his is his to say).
- **The angles' trial** (60, 45, 35 degrees, one window at Zarnesti's south-western edge): pictures sent to Adrian;
  the clouds to be left out of the map.
- **The ridge at 35 degrees** (La Om): it reads in relief; from the south only 8% of the ground round the summit is
  hidden (Claude's guess that the wall would hide was wrong). Picture sent.
- **The seat's view as the game's view** (section "The seat's view as the game's view, and the world the ship
  knows"): Adrian finds it more immersive; the lore chosen: the world as the ship knows it (from orbit soft; the
  probe's sensors an alien view of shapes, landing anywhere; the scanned places developed). Drawing only what is in
  view: the ground to be cut into small pieces, the far ones coarser. Nothing built yet.
- Looking round from the seat by dragging (the probe's camera on a gimbal), and a target lock: proposed.
- People or traffic: Claude's view, the people out and the world moving without them (nature, automated life); a
  twist to decide later: the people there but not perceived by the probe's sensors.
- Back to humans (Adrian: playing as an alien with human knowledge breaks the immersion; the world beautiful as
  it is, not ruined): a human operator in orbit flying the probe ahead of the return, a short absence; proposed.
- Adrian torn between alien and human: three ways with an example each (alien, human, human with the aliens as
  the mystery); the technical steps are the same for all, the choice can wait.
- The game as the station's console (Adrian: a menu like the ISS's, "good evening, operator 14", a login, the
  cameras): sketched; a first step proposed (start, login, console with the probe's feed and the map).
- The flight as real as can be (brainstorming: manual and automatic, autopilot offline at first, the gear,
  breaking, parts from orbit, a balloon probe later, other drones later): Claude's view recorded.
- Curiosity (Adrian): how hard an eight-legged walking machine on the terrain would be. Claude: moderate; legs moved
  by inverse kinematics (two segments solved by hand), each foot set on the ground by a ray and stepping when left
  too far behind, the legs in two alternating groups of four as a real spider's, the body's height and tilt from
  its feet; a simple version from basic shapes in a day or two of trials; steep rock, turning in place, weight and
  obstacles take longer; a fine model would want a 3D artist. A possible later drone for steep ground.
- **The map in the game** (section "The map as a whole"): 7 x 7 km at 1 m a pixel between Zarnesti and the ridge's
  north-eastern end, 57 minutes; two faults in what the engine prepared found and fixed (the ground box, the near
  corners: rendered twice); M opens it in the game; the trial's 21 checks pass on it. Pictures sent to Adrian.
- Probe 45, the earlier probes' wrecks on the land, repair rather than replacement (Adrian): recorded.
- **The station's console** built (start, greeting, login, modules, log; Enter: the flight; Esc: back); its trial's
  23 checks and all the others pass. A LiDAR view as the seat's main view, with layers (thermal, sound, radio)
  coming online: Adrian's idea, Claude's view recorded.
- **The LiDAR view (L) and the look round** (drag the view; double click: ahead) built as a trial (section "The
  seat's view as the game's view"): `tools/export_lidar.py`, `lidar.gd`, its shaders; the trials pass; pictures
  sent to Adrian. A trial script with an error in it now ends the game instead of leaving it hanging.
- Adrian likes the LiDAR view's look and colours, but it is to be a layer, not the main view (an hour of it tires
  the eyes); Claude's proposal recorded (a ping over the camera's picture, the fallback when the picture fails, the
  full view on demand, a blend).
- **A calm LiDAR style** (Adrian: "less trippy"): muted greys, a relief map's shading, a haze, no pulse; L: calm,
  vivid, off. Trials pass; pictures sent.
- **The login by itself** (Adrian: no access-code box, log in automatically): signing in, access granted, the
  console; LOG OUT gone. The console's trial passes.
- **The probe and the target on the map** (Adrian: "yes, start with 1 and 2"): the flight goes on under the map, the
  probe and its way flown on it, F follows it; a click picks a target, shown in the picture, the cockpit view and the
  panel; G keeps the cockpit view's eye on it. `target.gd` and all the trials pass; pictures sent.
- **The map as the flight's view** (Adrian: drop the original picture, the new map by default, with the glider and
  everything): the picture gone; the glider, its shadow, the strip, the thermals, the target on the map; the land
  from above laid round it out to the scene's edges, matched to its colours. All the trials pass; pictures sent.
- The whole country at the map's detail: Claude's estimate (about 200 days here at 1 m; days with machines in
  parallel) and advice (not the same detail everywhere). Squares rendered one by one: yes in how it is made, one
  continuous land on screen. **The second block** (west, the main ridge) rendered with the first's gain and laid
  beside it in the game; the join does not show (the colours and trees one; the rock drawn differently, hidden by
  the fade). All the trials pass; pictures sent.
- Higher up, a wider view without stutter (Adrian): yes, by levels of detail; Claude's view and proposal recorded.
- Everything as seen from 5000 m, all of Romania (Adrian): about 4 m a pixel would do; about 18 days here, a day
  with twenty machines; 1 m only where the game flies low. A comparison picture sent.
- A settlement game, or terraforming (Adrian, brainstorming; section "A settlement game, or terraforming?"): Claude's
  view recorded (the real houses appearing one at a time over a render without them; the player's own houses as
  rendered pictures; terraforming the hardest). Not decided.
- A world under water with the waters going down, or a desert growing green (Adrian, the story): Claude favours the
  waters (one render, the water drawn from the heights; Romania's own Paratethys); recorded.
- **The 4 m level round Piatra Craiului** (24 x 24 km, 77 minutes, about 450 km2 an hour; Romania about 22 days
  here): under the 1 m blocks in the game, its colours matched to theirs by `tools/map_match.py`; no line where the
  blocks end; good from high up, soft close in. All the trials pass; pictures sent.
- War or exploration (Adrian: war would catch on more, exploration is more to his liking; section "War or
  exploration?"): Claude's view, exploration at the core with war games' stakes (reconnaissance, mountain rescue,
  the empty world with a danger in it); a one-day mountain-rescue mission offered.
- From what height the cockpit view would look as the map does (Adrian): about 1000 to 1200 m above the ground at
  the game's zoom, 500 to 600 m at the most detail; today's 4.2 m ground matches only from about 2000 m; a render
  straight down at 1 to 2 m, and 3D trees low down, would close it. Recorded.
- **The comparison picture**: the cockpit view beside the map at 1, 2 and 4 m a screen pixel (560, 1000 and 1780 m
  above the ground): close from 1800 m up, soft at 1000 m, blurred at 560 m; its colours paler than the map's.
  Pictures sent.
- **Things vanishing from the LiDAR view as the eye turned** (Adrian's picture): the chunks' boxes stood 330 m under
  the land; now made from the surface. A sweep of 45 angles shows nothing culled that should be seen.
- **Flown by the mouse** (Adrian: "exactly like War Thunder", more versatile, the thermals dropped for now): V, an
  instructor flying the glider after the aim (never a stall, never past the never-exceed); the engine stronger, the
  tank an hour; the air left out. All the trials pass; pictures sent.
- **Not like War Thunder yet** (Adrian: "I can still move the camera 360 degrees"): the glider now seen from behind
  (a model of it), the eye on the aim's line; the aim kept within 45 degrees of its heading and 30 of its path,
  pulled round as it turns. All the trials pass; pictures sent.
- **Back to first person** (Adrian: he does not like the view from behind): the seat's view again, the aim kept
  within 35 degrees of the heading and 25 of the path; the model left behind a switch. All the trials pass.
- **The horizon tilts in the turns** (Adrian asked): the head turned in the banked seat towards the aim. All the
  trials pass; a picture sent.
- **The probe as a balloon and a glider** (Adrian: like the documentary's probe, a hydrogen or helium balloon and
  propellers, gliding and hovering; worried that slow is boring): Claude's view, two speeds rather than a middle
  one (the balloon full: float, look, land anywhere; the gas in: a fast glider), as underwater gliders and hybrid
  airships work. Recorded; the hover as a first step offered.
- **The mother probe and its fast drones** (Adrian's idea, instead of the assumed tanks): all of today's techniques
  (Ingenuity with Perseverance, the Macon's Sparrowhawks, Gremlins); the mother slow and lasting, the drones fast
  and short; today's flight becomes the drone's. Recorded; first steps offered.
- **The mother probe, step 1** (Adrian: "yes, start with step 1"): `probe.gd`, a small airship flown at first
  (60 km/h at most, turning where it stands, up and down on its air bag, its height held, set down anywhere, the
  battery and the sun); D: the glider. All the trials pass; pictures sent.
- **Back to the plane, a quadcopter from it** (Adrian did not like the airship: "it was better with a kind of
  airplane, and if I want to investigate something I send a quadcopter"): the glider flown at first again; D lets
  a quadcopter out (two aboard) and the glider circles over it; D near the glider takes it back. All the trials
  pass; pictures sent.
- **The veiled air, for the lore** (Adrian: in reality the visibility is very poor, fog or an eruption, and that is
  why the LiDAR is used): Claude's view, a fine haze (as Laki's "dry fog" over Europe in 1783) rather than fog or
  ash, which blind the LiDAR too; the colour picture fading, the LiDAR the main sense, the quadcopter down close for
  colour. Recorded; the haze in the cockpit view offered as a step.
- **The veiled air set aside** (Adrian: it would lose the main character, the beautiful rendering): the render stays
  clear; the LiDAR keeps its real reasons (under the trees, the exact heights, by night).
- **The mouse flight smoother** (Adrian: too choppy, the plane moves too abruptly): the roll and the climb eased,
  their rates and accelerations bounded; the bank twice the aim's offset, not three times; the tremble of the hand
  no longer rocks the horizon.
- **Operator 14, the design bible** (Adrian's concept of the whole game): `DESIGN.md` (translated); people hiding
  from the station's drones, the colour above and the LiDAR below, life as vectors, the radio link over the crests,
  three acts. Claude's view and the near steps in the journal ("Operator 14: the game's design bible").
- **The render as the main character** (Adrian: how do we make the 2.5D render look good and usable?): Claude's
  view, the render as the high drone's oblique camera and the main screen (alive with cloud shadows, the day's
  light, a picture of heights for mist and parallax; never enlarged past its pixel, the probes for closer); the
  colour cockpit view secondary. Recorded; first steps offered.
- **The mother sees both ways** (Adrian: a larger plane, not landing for now, high; its 360-degree camera sees by
  LiDAR and the 3D render; the probes LiDAR only): `DESIGN.md` updated. The 3D view from 3000 m looked at; four ways
  to make it better offered (the world's edge, the 1 m renders laid on the ground, clouds, finer relief).
- **The world's edge melted into the sky** (step 1 of the 3D view from high up): the land carried on from the
  scene's edge into the horizon's colour, the sun in the sky. The trials pass; pictures sent.
- **The painting laid on the 3D ground** (step 2): where the map's 1 m blocks reach, the 3D view shows the map's
  own oblique render on the relief, from the direction it was taken; behind the crests and on the steep north faces
  the picture from above, in the painting's tint. The trials pass; pictures sent.
- **2b: the painting by the way the eye looks, the colours matched place by place**: the painting wholly looking
  north, none looking south (the houses no longer lean); the picture from above brought to the painting's colours
  every 80 m (the 4 m map beyond the 1 m blocks), so no patchwork where they meet. The trials pass; pictures sent.
- **The clouds** (step 3): a cumulus over each thermal, flat based just over its top, lit white and blue-grey,
  grey underneath; their shadows on the land. Gone in the LiDAR view. The trials pass; pictures sent. (Dropped
  later the same day: too artificial.)
- **A sharper 3D view** (Adrian, a picture from 5926 m: "can we get a better resolution?"): the land's shader reads
  only what lies under each pixel (the same picture, far fewer reads); anisotropic filtering at 16x; the view steps
  down below 36 frames a second, not 45, and says when it is drawn at fewer pixels. More needs the relief at 20 m
  near the eye, and renders from painted-map (the painting from the north; the land from above at 2 m).
- **The relief at 20 m round the eye, the clouds dropped** (Adrian: "drop the clouds, they are too artificial"; section
  "The relief at 20 m, the clouds dropped; the probe dropped, the camera zoomed"): 4 km round the eye at the
  ground's own heights, turning into the 40 m surface before its edge. The trials pass; pictures sent.
- **The probe dropped from the mother** (Adrian): it falls, its rotors starting by themselves to stop it 30 m over
  the ground, or by Space on the way; then it hovers. **The camera's zoom**: the wheel over the cockpit view, 8 times
  at most. The trials pass.
- **The painting from the north** (`maps_north/0_0`, 68 minutes) and **the ridge's southern half at 1 m**
  (`maps/-1_-1`, 50 minutes): both laid on the 3D relief, the second also on the map (M). The land from above at
  2 m not done (7 hours here, too much for the laptop's graphics; reasons in the section). The trials pass;
  pictures sent.

### 9 Dec 2026

- **The game says its build; `start.bat` goes through `odyssey.bat`** (Adrian played an old copy, the cumuli
  still in it: he had started `start.bat`). Section "Unbreakable drones, the quadcopter by the mouse, solid houses".
- **The drones unbroken for now; the quadcopter by the mouse at first, its speed eased in** (the throttle 2.5 s
  to full, the speed by its square). The trials pass.
- **The LiDAR's houses solid**, their windows and doors on them; nothing seen through them. The trials pass;
  pictures sent.
- **The game starts at 6000 m, its height held; PgUp, PgDn (E, Q) 500 m higher or lower, H free** (Adrian). Section
  "The mother at 6000 m, its height in the player's hand". The trials pass.
- **The land beyond the scene, real, to the horizon** (Adrian: "do the terrain now"): Terrain Tiles' heights and
  ESA WorldCover's ground in the render's colours, 260 km round, the earth's curve, the haze by the height. Section
  "The land beyond the scene, out to the horizon". The trials pass; pictures sent.
- **The roads on the LiDAR view** (Adrian: "add the roads to the LiDAR view too"): roads, streets, tracks, paths and
  the railway in the ground's shader, sharp near, a pixel's line far off; in vivid as a LiDAR's intensity, in calm as
  a map. Section "The roads on the LiDAR view". The trials pass; pictures sent.
- **The 2.5D map and the 3D: which to work on** (Adrian: "is there still any point?"). Claude's view: the coloured 3D
  view as it is; the colour's work on the 2.5D map, the 3D's on the LiDAR. Section "The 2.5D map and the 360 camera's
  3D". Adrian: the mother at a fixed point sees the 2.5D render; later four mothers, one each side, the view switched
  between them. Claude's view and the first steps in the section.
- **The mother on her point, the map her camera's picture** (Adrian: "ok, start with step 1"): 6000 m, 6.4 km south
  of the picture's middle, circling it by herself, the 3D view's eye on the picture's middle; the map framed and
  captioned as her camera; P back to her point, a flight key off it. Section "The mother on her point, the map her
  camera's picture". The trials pass; a picture sent.
- **Her viewpoint is the Blender render** (Adrian: "I want that 2.5D Blender render to be the mother drone's
  viewpoint"): on her point her window shows the render itself, on the ridge's top, dragged and zoomed; her point
  moved 5.4 km south of the summit. Section "Her viewpoint is the Blender render". The trials pass; pictures sent.
- **A DEM from the Blender render, the probe** (Adrian: "can we get a DEM from the Blender render?", then "do the
  probe on a square of the ridge"): painted-map's scene.py writes the ground's heights from above
  (`DIORAMA_HEIGHTS`), `tools/blender_heights.py` makes them; 2 x 2 km round La Om at 1 m in 79 s. The same large
  shape as the game's (2.5 m RMS), the rock's sculpting and the couloirs added (slopes over 60 degrees on 5.2% of it
  against 1.0%). Section "A DEM from the Blender render". Pictures sent.
- **The ground at 2 m round the eye** (Adrian: "yes, do it at 2 m round the eye"): the whole fine area rendered from
  above, joined into tiles of 2 m (`tools/export_fine.py`, lossless WebP), and in the game: the painted 3D, the
  LiDAR (its trees and buildings standing on it) and the wheels on it, 1 km across round the eye. Section "The
  ground at 2 m round the eye". The trials pass; pictures sent.
- **The 2 m ground made smooth** (Adrian: "it's great but unfortunately it stutters"): no shader cuts pixels out
  any more (the coarse surfaces sink under the finer), 2 m within 250 m of the eye and 4 m beyond (half the
  vertices), its tiles read ahead on other threads. A frame on the processor's renderer: 20% over what it was
  without the 2 m ground -> 12% painted, 46% -> 35% LiDAR. Section "The 2 m ground made smooth". On the laptop:
  "yes, it's much better now, thanks".
- **Fine relief for all of Romania?** (Adrian: "would it be worth it?"): not as one job (a thousand times the area
  done, dioramas over the whole country first, six weeks of rendering, 12-14 GB, little to see in the plains);
  each painted area its own as it is made, and elsewhere forms the game makes itself. Section "Fine relief for all
  of Romania?".
- **The sensor's look** (ideas Adrian brought: "would you agree with them?"): the sweep from the drone over the
  ground, the trees and the buildings (B: a scan), depth in vivid, round points, what the drone is about to hit
  amber then red, a ladder and AGL in the middle, static as the quadcopter's link to the mother goes. Brackets for
  later (nothing to mark yet); no lines between trees. Section "The sensor's look". On the laptop: "it works well"; for later,
  the trees collidable, their shape drawn as white lines where they turn red.
- **The trees solid** (Adrian: "let's do the white lines first, and let it bounce lightly"): each tree a cone, a dome
  or a ball round its trunk (`trees.gd`, the records read as the scene opens), drawn as white lines in the LiDAR
  where its points turn red (`lidar_hulls.gdshader`), and the quadcopter bouncing off it gently (0.3 of its way into
  it). Section "The trees solid". The trials pass; pictures sent. On the laptop: the shapes drawn whole looked unreal ("any
  suggestions?"): now the trees' own points joined, on their side towards the drone, the shapes met not drawn.
  Then "do the bars with the distance too": the quadcopter's obstacle sensors, a ring of amber and red bars round the
  middle of the view with how far, in both views.

### 10 Dec 2026

- **People as red stick figures?** (Adrian: "how realistic would the movement be? ... the sensor would identify the
  people and draw them as red stick figures"): Claude's view, it can look very real, a person being known by how they
  move (the point-light walkers); feet planted, the body's rise and fall, each one different, never at a constant
  speed; the sensor's recognition the cinematic part. A probe offered (a few people on the paths, an animation of
  it). Section "People as red stick figures?".
- **People on the paths near the strip** (Adrian: "yes", to the probe): six on the tracks and paths by the strip
  (`people.gd`), walking as bodies walk (feet set down and kept, rolling onto the toe, the hips rising and falling
  some 3 cm, knees and arms), stopping to watch the drone (waving, pointing), drawn by the LiDAR's sensors as a red
  return, then "HUMAN" in brackets, then red stick figures. Section "People on the paths near the strip". The trial
  passes (25 checks); two animations sent (a tracking shot beside the two, the drone coming to them).
- **The trunks as four lines** (Adrian: "ok for now with the stick figures ... the trunk joined by white lines too
  ... four lines, so it is spatial"): each trunk a column of four lines up to its crown, as wide as the trunk the
  quadcopter meets. Section "The trunks as four lines". The LiDAR trial passes; a picture sent.
- **The sea of fog, and the map from before** (Adrian: "the whole plot centres on there being a sea of fog in the
  area ... over the fog the normal camera works, in the fog ... all white, and in the fog only the LiDAR works ... the
  map rendered from spatial data from before the game's event"): the fog's top at 2000 m in the painted view, only
  the peaks out of it, billowed and lit, the slopes going into it softly; in it all white, 3 m seen; the LiDAR sees
  through. The Blender map, in DESIGN, is the area as it was before the event, four renders from the cardinal
  points. Section "The sea of fog, and the map from before". The trials pass (`fog.gd` new, 22 checks); pictures
  sent.
- **Two kinds only** (Adrian: "there will be 2 types: the main drone that flies and quadcopter probes with
  fixed-point flight ... nothing else"): the mother's point (P), her circling it and her window as the render are
  gone; she starts south of the ridge flying towards it; the map is "the map from before". Section "Two kinds
  only". The trials pass.
- **The fog as in the Blender render** (Adrian: "dense and white, like in the Blender render ... textures that
  repeat ... visibility at 1 metre or none"): its top one dense white surface as painted-map's valley fog (its
  opacity the path to the ground, its edge on the contour, grey-blue in the mountains' shade, no repeating
  texture); half a metre seen in it. Section "The fog as in the Blender render". The trials pass; pictures sent.
- **An autopilot, later** (Adrian: "at some point I'll want an autopilot feature too ... but we'll see later"):
  noted under "Ideas under discussion"; nothing built.
- **The fog ultra-realistic at almost no cost?** (Adrian: "minimal to no GPU use? photographs? or how would you
  think?"; on the laptop the view drawn at 50%): Claude's view, first stop drawing the land under the fog (opaque
  where thick, its edge from a thickness baked once, no depth read), then its top as one picture rendered once in
  Blender from straight above; no real photographs except, perhaps, the sky. Section "The fog ultra-realistic at
  almost no cost to the graphics card?".
- **Two worlds drawn apart?** (Adrian: "split everything into 2 worlds rendered separately, one above the fog and
  one below ... what do you think?"): Claude's view, yes: over it only the sky, the fog's picture and the land out
  of it; under it, in the painted view, nothing (white), the LiDAR its own world as now; the change unseen, inside
  the fog. Section "Two worlds drawn apart".
- **The fog a little 3D, its waves moving?** (Adrian: "clouds with waves that move a bit ... I'd like it"): Claude's
  view, yes, cheaply: its top a surface of soft swells drifting slowly, lit by the sun from its own slopes, its edge
  lapping the slopes; no volume worked out per pixel. A probe offered. Section "The fog a little 3D".
- **The fog a little 3D, and two worlds: the probe** (Adrian: "yes, do the probe"): the fog's top soft swells that
  drift and change (five sizes, `FOG_SWELLS`), lit by the sun, opaque; its shore the land's own, rising and falling
  on the slopes; the game reckons the same swells (a swell can close over a hovering quadcopter); over the fog the
  land under its lowest not drawn, deep in it nothing drawn. On the software renderer: over the fog a third of the
  time a frame, deep in it a twelfth. `fog.gd` 36 checks. Section "The fog a little 3D, and two worlds: the probe".
- **The drone flown free; PgUp and PgDn only for debugging** (Adrian: "give the drone more freedom ... PgUp and PgDn
  only for debug ... in future the drone will behave like an ordinary airplane"): no height held at the start nor
  by H (gone); PgUp, PgDn take it 500 m higher or lower in seconds, then let it go. `flight.gd` 69 checks. Section
  "The drone flown free".
- **A stronger engine** (Adrian: "yes, make the engine stronger"): a powered drone's, about 14 m/s of climb at full
  throttle (was 4); off the strip after 6 s. Section "A stronger engine".
- **It would not go down except with PgDn** (Adrian): aimed down with the strong engine it hit its never-exceed and
  climbed; now the engine eases off and the airbrakes come out near it, so it goes down (16 m/s at 30 degrees).
- **Lines across the view** (Adrian): the radio static's hash froze on Intel (sin of large numbers) into fixed torn
  lines; now an integer hash. Section "Lines across the view that never went away".
- **The cloud up to 4000 m** (Adrian): the fog's top at 2300 m, over it a cloud thinning up to 4000 m (most of it
  low; 500 m seen at its top). Section "The cloud up to 4000 m, thinning".
- **The fog's top down to 2100 m** (Adrian: "so more peaks come out"). Section "The fog's top down to 2100 m".
- **Back to the abrupt fog** (Adrian: "2% out round Piatra Craiului", no cloud over it): its top at 2050 m.
  Section "Back to the abrupt fog, 2% of Piatra Craiului out of it".
- **The fog's top varying** (Adrian: "1% at every mountain group"): `tools/fog_field.py`, `fog.json`; 2100 m over
  Piatra Craiului, 300 to 2700 m elsewhere, the hills under it. Section "The fog's top varying: 1% out at every
  mountain group".
- **All of the land under the fog** (Adrian: "nothing seen, but the waves stay"; rendering kept light): the top
  80 m over the ground at least, in broad swells; over it only the fog drawn. Section "All of the land under the
  fog; only the fog drawn over it".
- **The fog's squares gone** (Adrian's screenshot): simplex noise for its swells, a cubic B-spline for its field.
  Section "The fog's squares gone; a texture from Blender?".
- **The fog as a cumulus deck** (Adrian: "a mask with Blender ... something dramatic"): `tools/fog_tile.py`, a
  seamless 1024 m tile of a cloud deck drawn by Blender as a volume. Section "The fog as a cumulus deck, drawn by
  Blender".
- **The cumulus deck in the game** (Adrian: "does the same texture repeat forever?" ... "ok"): three Blender tiles
  on a hex lattice, drifting, heads growing and melting. Section "The cumulus deck in the game".
- **The clouds' heads in 3D** (Adrian: "it's all 2D"; Antigravity's suggestions): domes worked out in the
  shader, lit from their shape, their shadows; the Blender deck out; in the fog, milky, brighter near the top.
  Section "The clouds' heads in 3D, worked out in the shader".
- **Back to the fine swells** (Adrian: "it's bad ... the fine texture from the start was better"): the fog as before
  Blender. Section "Back to the fine swells".
- **Four touches on the fine swells** (Adrian's suggestions): warm/cool light, the horizon melted, a thin layer of
  patches over the fog. Section "Four touches on the fine swells".
- **Milky fog, with no texture**: the patch layer removed, only the broadest swells gently lit. Section "Milky
  fog, with no texture".
- **The time of day, and the drone's camera**: the sun on its path (N, Shift+N), its light on the fog; the view as a
  drone's camera gives it. Section "The time of day, and the drone's camera".
- **The sky by the sun**: our own sky shader, following the time of day. Section "The sky by the sun".
- **The fog's real shape lit**: its field's slope lights it; its own mounds in its baked shade. Section "The fog's
  real shape lit".
- **Its mounds heaped higher**: `fog_field.py --heap 1.0`, every crest still under it. Section "Its mounds heaped
  higher".
- **Its hollows baked in Blender**: `fog_sky_bake.py`, the sky's light on its field, one picture over all of it.
  Section "Its hollows baked in Blender".
- **Its valleys filled**: `fog_field.py --fill 1.0 --raise 80`. Section "Its valleys filled, and it should move".
- **Moving**: the fog's broad swells lit and faster.
- **Not as thick everywhere**: `fog_depth.png`, greyer where it is thin. Section "Not as thick everywhere".
- **The fog as a volume, baked in Cycles**: `fog_volume_bake.py`; the land seen through it where thin. Section "The
  fog as a volume, baked in Cycles".
- **"We're on the right track"**: Adrian's picture from 10 km up. Section "We're on the right track".
- **The two finishing touches**: the sky from the true horizon, the land through the fog a soft grey shadow. Section
  "The two finishing touches".
- **Four more touches suggested**: darker sky up high, narrower horizon band, flatter tops, cirrus. Section "Four
  more touches suggested".
- **Darker sky up high, narrower horizon band**: touches 3 and 2 done. Section "Four more touches suggested".
- **Flat tops, wind bands**: `--flat`, swells stretched along the wind. Section "Four more touches suggested".
- **The forests in the LiDAR view**: crowns' relief, no green stains on the ground. Section "The forests in the
  LiDAR view".
- **The forests only as the trees' points**: crowns' relief and green ground taken out. Section "The forests in
  the LiDAR view".
- **No forests on the ground in the vivid style either**. Section "The forests in the LiDAR view".
- **How much land for a Steam game?**: about 20 by 20 km a region. Section "How much land for a Steam game?".
- **Regions**: mountain ones first, then Brasov. Section "How much land for a Steam game?".
- **A more dramatic sea of fog?**: 500 m higher tried, milkier, kept as it was; ideas. Section "A more dramatic
  sea of fog?".
- **Forward+ and a photographed sky**: Poly Haven sky (CC0), `SHOWN` so colours match GL; only with
  `--rendering-method forward_plus`. Section "Forward+ and a photographed sky".
- **A low sunrise sun**: Rocky Ridge (Poly Haven, CC0), made ready by `tools/photo_sky.py`. Section "A low
  sunrise sun in the photographed sky".
- **The photo sky on the laptop**: on GL too, by default; K for the drawn one. Section "The photographed sky
  on the laptop too".
- **The day cycle**: ten photographed skies faded through the day, dawn to dusk in 23 minutes; the fog's
  edge smoothed. Section "The day cycle and the fog's edge".
- **One sun**: the photos' suns taken out, one drawn where ours is. Section "One sun".
- **The night, with the moon**: the time round the clock; four night photos; a full moon drawn opposite the sun,
  the fog lit by it. Section "The night, with the moon".
- **The jagged line at the horizon**: the sun's and the moon's halos on the fog's melted far edge too. Section
  "The jagged line at the horizon".
- **The real hour**: the player's computer's clock; N a shift from it, Ctrl+N back; the sun by the real date too.
  Section "The real hour".
- **The bible of 12 Dec 2026**: DESIGN.md replaced by Adrian's new version (Operator 3742), translated; an appendix
  of what the game has; the differences listed for Adrian. Section "The bible of 12 Dec 2026".
- **The bible is the rule**: DESIGN.md Adrian's text alone; Operator 3742, `SECTOR 01` for the real names, the
  console's clock local. Section "The bible is the rule".
- **The mother over the fog**: starts at 5000 m; never nearer the fog's top than 150 m (held level there, free to
  climb); PgDn not under it; R in the game back into the air. Section "The mother over the fog".
- **The light dies out in the fog**: white at its top, cold grey halfway down, a heavy gloom at the ground, lit by
  the hour. Section "The light dies out in the fog".
- **The bible updated**: the map's 3 layers by the 3 drone classes (2 Blender renders), each drone's limits, the
  Mother's `SAFETY LOCK · ALTITUDE FLOOR` and `MANUAL OVERRIDE`, 7 mission types; DESIGN.md translated again. The
  floor's message says `SAFETY LOCK · ALTITUDE FLOOR`. Section "The bible updated".
- **The golden rule, and one giant map**: nothing out of the fog, ever (already so; Bucegi's top needs it about
  2650 m); one map of the whole area by blocks, tiled, 1 m a pixel, about 30 to 35 hours a layer here. Section "The
  golden rule, and one giant map".
- **One Blender render, with the houses**: the corporation already knows where the buildings are; the archive has
  them; the drones add the present, as vector marks. Section "One Blender render, with the houses".
- **DESIGN.md corrected**: one Blender render with the houses (sections 2, 3, 10).
- **The bible updated again**: extraction from the present (no houses on the starting map, the old data withheld,
  two renders again), 3 sectors (Fagaras out), an 8th mission type (geology, karst, soil). Section "The bible updated
  again: extraction from the present".
- **The mother maps the ground, from nothing**: no data at the start; the mother maps the schematic (DEM, contours,
  basic roads) from high up, over wide swaths (a radar would be the real way through cloud). Section "The mother maps
  the ground, from nothing".
- **The mother's radar in the bible**: Adrian: "yes, put the SAR radar in the bible". DESIGN.md sections 2 and 3:
  the mother maps the schematic with a synthetic-aperture radar (SAR / InSAR), through the clouds, coarsely (tens of
  metres); the fine detail is the small drones' LiDAR under the fog.
- **The map is 1:1**: what the drones scan appears on the Blender render as it is; the render and the LiDAR the
  same world, tree for tree. Section "The map is 1:1".
- **The map tiles**: made by painted-map's studio, 1 m a pixel, the StarCraft view from the south only (2.2% of the
  ground hidden), three layers on one grid, the world exported with them for a 1:1 LiDAR. Section "The map tiles".
- **The bible: what the SAR and the LiDAR really see** (13 Dec; Adrian: "correct the bible with the SAR and the
  LiDAR... with the SAR many things can appear, but general ones... with the smaller drones individual things
  afterwards"). DESIGN.md sections 2 and 3: the Mother's radar in the wide-swath mode (ScanSAR, about 10 to 30 m,
  as the mapping satellites: the more ground, the less detail); seen: the relief, forest and open ground, water,
  main roads and railways, streams from the relief; seen but not resolved: the built-up areas, bright patches,
  `[UNRESOLVED STRUCTURE]`; not seen: tracks and paths, under the canopy, people, animals, single trees and houses
  (GMTI, what moves, an idea for later). The LiDAR's range in dense fog some tens of metres: why the small drones go
  down. For the studio's schematic: tracks and paths off, the built-up areas as patches (land cover), no
  buildings.
- **The game's own map tool, step 1** (Adrian: "yes, start with harta.bat and the grid"): `harta.bat` beside
  `odyssey.bat`, `tools/harta/` (a Python server, a MapLibre page): the area with two corners, the grid of tiles as
  the StarCraft view from the south sees them, the geometry from painted-map's `ortho.py`; the default area 13 x 11
  = 143 tiles of 4 km, about 460 MB a layer. Saved plans in `harta/` beside the clone. Also noted: the first
  mission's idea, the Mother falling from orbit.
- **harta.bat beside odyssey.bat by itself** (Adrian: "it isn't here, it's in project-odyssey\project-odyssey... I'd
  like it in the first place, handier"): the game's `start.bat` copies `harta.bat` from the clone to beside
  `odyssey.bat` at every start, when it is missing or has changed.
- **The grid fixed for good** (Adrian: "each tile with an id, always at exactly the same coordinates"): one origin
  and one view for ever, ids "row-column", the area only picks the tiles it needs; 2/4/8 km nest. The first area:
  130 tiles.
- **The map tool's old window answered** (Adrian's picture showed the first grid still): the page is sent with no-store, and a new start asks a running tool to stop and takes its port (on Windows two could share it).
- **The radar layer** (Adrian: "yes, start the radar layer"): `radar.py`, `sources.py` in the map tool, "Render the
  radar" (background, stop and resume), "View it" (the tiles joined); relief 30 m as a side-looking radar sees it,
  ESA WorldCover land cover, speckle, contours, main roads and railways (Overture); the first area's 130 tiles in
  5.5 minutes, seamless.
- **The radar layer made real** (Adrian: "maximum reality in the results"): Sentinel-1's own backscatter (2021
  median, 10 m) instead of a simulation, Copernicus GLO-30 for the relief; the first area again in 6.5 minutes.
- **The radar's tiles anew when the radar changes** (Adrian: "it won't render again, I already rendered these
  tiles... how do I do it?"): the look has a version (`radar.VERSION`, now 2), the tiles a folder per version, so a
  new look makes every tile due by itself; and an "Again" button for this map's tiles.
- **No coloured roads in the radar** (Adrian: "the yellow and red stripes of the roads shouldn't be there... or what
  do you say?"): agreed, a radar draws no coloured lines, and Sentinel-1's picture already shows the big roads by
  itself as thin dark lines (smooth asphalt sends the pulse away). Taken out (look version 3, so every tile is due
  again); the roads' data is kept for a vector layer the game can switch on over the map, as the corporation's
  annotation.
- **The grain back, on the real radar** (Adrian: "honestly I liked it more before, with the higher film grain...
  tell me what you think, be honest"): he was right, and it is the more real of the two: the year's median is
  smooth because it is many passes averaged, while what the Mother would get is one pass, and one pass is
  speckled. So Sentinel-1's picture with a single pass's speckle on it (4 looks, 5 m cells fixed to the ground):
  the first look's grain, the real land under it (look version 4).
- **The contours out of the radar picture; the AI's products** (Adrian: "take them out of the picture... from the
  menu we can compute, with the corporation's AI, different outputs that stay in the game"): the radar tiles are
  now the raw picture only (look version 5); contours, roads, railways and the rest become products computed from
  a menu, drawn by the game as their own layers (DESIGN.md).
- **The radar in the game** (Adrian: "yes, put the radar tiles in the game"): the map tool's radar tiles laid on the
  game's map where the Mother has scanned (6 km round her, kept), H to hide them, the full tiles near; trial
  `tools/trials/radar.gd` (all as it should be, 81 tiles over the scene).
- **Black where not scanned; 6 km kept** (Adrian: "yes, the unscanned zone black... does 6 km seem decent?"): the
  land the Mother has not scanned is black on the map and the small map. On 6 km, Claude's view: decent for the
  game. A 12 km band at ~100 km/h maps some 1200 km2 an hour, so the scene's ~870 km2 takes 45 minutes to an hour of
  flying: long enough to be a task, short enough not to bore. Physically a real airborne SAR looks to one side, a
  band from ~2 to ~10 km off its track at 5000 m (more in a wide mode), and sees nothing straight under itself; that
  can come later if the realism is wanted (both sides, or a gap under her).

- **No airstrip** (Adrian: "take the landing strip out of the landscape entirely"): dropped from the game (map,
  cockpit view, LiDAR, panel, messages); kept only for the trials. All trials pass.

- **The AI's roads and railways** (Adrian: "make the roads and railways as an AI layer"): the map tool prepares the
  data, the game's CORPORATE AI menu computes them (time, confidence, misses) and draws them over the scanned ground;
  trial `radar.gd` extended, all as it should be.

- **The AI's contours** (Adrian: "make the contours as an AI product"): traced by the map tool from GLO-30, computed
  and drawn by the game's AI menu (50 m, 250 m brighter, the minor ones near); trial `radar.gd`, all as it should be.

- **The AI's water** (Adrian: "make the water as an AI product"): lakes, rivers and streams from Overture Maps'
  water, prepared by the map tool, computed and drawn by the game's AI menu (streams 80% sure); trial `radar.gd`,
  all as it should be.
- **The AI's forest** (Adrian: "make the forest as an AI product"): WorldCover's tree cover rendered by the map tool
  as tiles on the radar's grid (same view as the radar), computed and drawn by the game's AI menu (90% sure); trial
  `radar.gd`, all as it should be.
- **The AI's buildings** (Adrian: "make the buildings as an AI product"): Overture Maps' building outlines prepared
  by the map tool (with their ground and whether a ridge hides them), computed and drawn by the game's AI menu as
  one mesh (74% found: the small ones missed); trial `radar.gd`, all as it should be.
- **The AI's settlements** (Adrian: "make the villages as an AI product"): the built-up areas worked out from the
  buildings (tiles laid by the radar's camera) and the places' names (OpenStreetMap's, via Overture), computed and
  drawn by the game's AI menu; trial `radar.gd`, all as it should be.
- **Fix: "Render the radar" stopped with "ValueError: The truth value of an array ... is ambiguous"** (Adrian's
  screenshot): my forest change had given `radar.render` a `grain` switch while its loop still used `grain` for the
  grain itself, so from the second band of 400 columns on it tested an array. The loop's own one is `fine` now. The
  forest's and settlements' tiles (versions 2) are made again: version 1 had the grain on past their 400th column.
- **No single buildings from the radar** (Adrian: "individual buildings we can map when we get there with the small
  drones"): the buildings' product out of the AI's menu; the settlements' areas get a speckle of bright points
  (nothing individual); trial `radar.gd`, all as it should be.
- **The settlements' grain** (Adrian asked why the white points; I explained the walls' double bounce; then: "make
  them fainter, as a grain; round like that they do not look real on the noise already there"): the points are now a
  faint soft grain (value noise on the 10 m lattice, brighter here and there, at most 38% over the fill); trial
  `radar.gd`, all as it should be.
- **No outline round the settlements** (Adrian: "drop that purple outline... if we make the points whiter or the
  contrast higher, we need not circle the area"): no edge and no lilac fill; the grain white, with more contrast
  (dark gaps, bright patches), fading out softly at the area's edge.
- **The Mother's 360 camera shows only what she scanned** (Adrian: "under her, with the 360 camera, you can see
  strictly what you have scanned"; his choice: the radar picture): the SAR picture draped on the 3D relief, black where
  not scanned, the sky as is, no fog sea; the radar trial checks it (`radar_7_camera`).
- **Her camera back; radar shadow; the stutter** (Adrian: "the camera with the clouds and the sun is not seen any
  more", "do the radar shadow on the slopes too", "when I move the camera it stutters"): her camera in real light
  first, **L** her SAR next among the camera's kinds (then the LiDAR, as before); dark radar shadow on the slopes the ridges hide from her and those the map's view does
  not see; the 3D view's radar mosaic at most 8 million px (the game's own work measured at 2 to 3 ms a frame).
- **The ground station, researched** (Adrian: "do it all from zero... rooted in reality... on a remote desktop, the
  windows can move"): `docs/ground_station/GROUND_STATION.md` (MQ-9 Block 50, AFRL's Vigilant Spirit, MIT's multi-UAV
  studies, QGroundControl, DJI FlightHub 2, Skydio, MISB 0601, ISA-101) and `mockup_v1.png`; nothing in the game yet.
- **The desk** (Adrian: "do the window system and the map in the centre"): the screen as the ground station's
  remote desktop, a session bar on top, a taskbar below, the map's window in the middle, the flight's on the left,
  the camera's upper right; moved, resized, snapped, filled, put away, remembered.
- **The fleet's cards** (Adrian: "make the cards for each drone"): a FLEET window, a card per drone (the Mother,
  QUAD-1, QUAD-2, the four places not aboard yet), their mode, height, speed, battery or fuel and time left, link,
  grey / amber / red; LAUNCH and RECOVER on the card; a click puts the map on the drone.
- **The alerts' list** (Adrian: "make the list of alerts"): an ALERTS window under the fleet, the newest first, red,
  amber, grey; raised by the batteries, the fuel, the link, the ground under the Mother, a drone lost; cleared past
  their thresholds; acknowledged by a click or ACK ALL.
- **The timeline** (Adrian: "make the timeline for the next 15 minutes"): a TIMELINE window under the map, lanes for
  the Mother's fuel, the quadcopter's battery and its BINGO, the AI's products, the light; the BINGO also an alert.
  Found: dropped 4 km under the Mother, a quadcopter's BINGO is about 80% (the climb back).
- **The Mother comes down for the recovery** (Adrian: "make the mother come down after the quad at the recovery"):
  RECOVER or D far off: she descends to meet the quadcopter, to her floor over the fog at most, and takes it aboard
  when they meet; the card, the timeline, the alerts and the BINGO follow it. A trial (`recovery.gd`).
- **The camera's view on the map** (Adrian: "draw on the map the area seen by the cameras"): the window's view laid
  on the map's ground (its outline, its middle and how far), 5 times a second; a trial (`seen.gd`).
- **The radar's swath** (Adrian: "draw the radar's swath on the map"): the radar now side-looking, 20 to 60 degrees
  off straight down (a nadir gap under her), O for the side; on the map the ground lit now, its edges ahead, its range.
- **The SAR and the LiDAR in windows of their own** (Adrian: "make separate windows for the SAR and the LiDAR"): the
  SAR's a strip map (track up, what she has scanned), the LiDAR's its 3D view from the camera's eye, both beside the
  camera's picture; L the LiDAR's window, I the Mother's SAR camera; a trial (`feeds.gd`).
- **The LiDAR every second frame** (Adrian: "make the LiDAR draw every second frame"): its picture drawn in every
  other frame, the last one kept between; the camera's every frame.
- **One view at a time** (Adrian: "so that only one rendering appears on the screen at once"): the drone's camera
  fills the screen; L its other sight (the Mother's SAR, the quadcopter's LiDAR); M the map filling the screen, the
  camera not drawn; the LiDAR's window taken out; a trial (`screens.gd`).
- **The SAR: no sky, no sun** (Adrian: "is it realistic that the sun and the sky are seen like that?"): the SAR's
  view on a black of its own, the unscanned ground's; the horizon's ladder on it.
- **The drones' buttons along the top** (Adrian: "make the drones' buttons at the top, and maybe each drone has a
  status, battery and whatever else"): one per drone, its mode, battery, height, speed, link; a click flies it (the
  quadcopter left to itself hovers); the one aboard: LAUNCH.
- **The map's screen** (Adrian: "make the map full screen with the layers"): M, the map filling the screen, the
  fleet, the SAR's strip, the alerts and the timeline over it; the layers on its left (SAR or the final render, the
  AI's products over either).
- **The map alone** (Adrian: "take out the alerts, the timeline, the fleet, the flight and the layout panels... make
  the game lighter"): no bars, no windows on the map's screen but the SAR's strip (a tick in the layers); the
  cautions and warnings on the banner.
- **The final map in the grid's tool** (Adrian: "add the final render to the tool with the grid, to see what the
  final map looks like"): a "final" layer; tiles cut out of painted-map's RTS blocks (25 round Piatra Craiului), the
  rest rendered by its Blender tile by tile.
- **painted-map found by itself** (Adrian's screenshot: "painted-map is not found (None)"): the tool looked only
  beside project-odyssey; now it looks where studio.bat usually puts it, else the page asks for the folder once and
  keeps it. The renders use painted-map's own Blender (on Windows the portable one), not only bpy.
- **The final layer through painted-map's Map tiles** (Adrian's error on 097-094: map_render.py was for the older
  painted-map): on painted-map's main the tiles are rendered by its ortho.py, a project of its own for the map, each
  tile a window of its own; tried on a clone of main (20 min a tile).
- **painted-map updated before each render** (Adrian: "yes, make it update itself", to my question whether the
  render runs on painted-map's latest main: it ran on whatever studio.bat last fetched): the tool fetches and moves
  it to the latest main as studio.bat does; another branch (a test) is left alone; the page shows the version.
- **The final tiles in four pieces of 2 km** (Adrian: "16 GB of RAM; 2 km squares instead of 4 should be safer"):
  13 GB a whole tile, 6-9 GB a piece; joined with no seam. Open: painted-map's fixstats stops a second chunk.
- **painted-map's fixstats fixed on its main** (Adrian: "yes, put the fix on painted-map's main"): 2057933, the
  first chunk's statistic used only when of the size asked; a second chunk prepares again (tried here).
- **The final map light and full** (Adrian: "two options, the first light: strictly OSM and the 30 m DEM"): light
  3.3 times faster (10 min a tile here); its meadows pale, asked.
- **Light map greener** (Adrian: "a greener palette"): painted-map's fresh colours for the light quality; meadows
  green now, forests a little darker.
- **Light map's forests kept** (Adrian: "the forest is good as it is"): no tuning of their darker tone.
- **The council** (Adrian: "should I continue?"): four reviewers, all "continue, with changes": freeze the look,
  build one playable mission.
- **Too much simulation?** (Adrian): yes, nothing to decide yet; flying by a click and by hand, both (his choice).
- **Flying by a click** (Adrian: "the autopilot prudent, by hand more dangerously"): a click sends the drone, it
  flies there well clear and hovers; a key or the mouse takes it by hand.
- **Drones stay unbreakable** (Adrian: "for now the drones stay indestructible until we get further... so I can play
  with them"): the risk of flying by hand waits.
- **Endless battery while testing** (Adrian: "for now make the drones' battery endless... while I test"):
  `ENDLESS_BATTERY` in main.gd; the trials spend it as before.
- **The dive** (Adrian: "the first option is good"): dropped, the quadcopter dives with its arms folded, 75 m/s;
  4 km in a minute, not two.
- **The camera's cone off the map** (Adrian: "delete the cone... we keep only the SAR strip"; it drew from a stale
  eye on the map's screen): `seen_on_map` off; the SAR strip stays.
- **The radar's strip in the middle** (Adrian: "make the strip in the middle... fun, not more mechanics"): both
  sides at once, under her; O gone.
- **Why the Mother does not grid by herself** (Adrian chose: "a human to blame"): the corporation keeps a human in
  the loop to carry the blame; the operator signs every pass and entry (DESIGN).
- **The planned way on the map** (Adrian: "when I click where the Mother should go, I want to see the way she will
  follow, the same for the quadcopter"): a ghost of each drone flown ahead by its autopilot, every second; dashed at
  its height, her circle round the place; the quadcopter there 0.3 s off the time planned.
- **The radar's strip narrower** (Adrian: "make the SAR's range smaller? so more passes are needed... only
  narrower"; the clarity by height offered, for later): 30 degrees either side, 3.5 km wide at 3000 m (7.1 before).
- **The Mother straight to the place** (Adrian's picture: "I put the target there but see, the Mother flies more to
  the north"): her circling law took her 45 degrees aside all the way in, a long spiral; now straight from two radii
  off (there in 71 s, not 91, in the trial); her circle drawn on the ground round the place, not at her height.
- **A cylinder from her height to the ground** (Adrian: "to some the dashed line would seem to end farther north... an
  illusion of the height"): the planned way hangs over a faint curtain down to its track, her circle a cylinder.
- **The strategic map smooth** (Adrian: "it moves choppily, probably because of the layers"): the lines drawn once
  into a picture, moved with the view, drawn again past a margin or once a zoom rests; the contours in pieces. The
  drawing's time on the processor 76 ms a frame to 7.5 in the new trial `map_speed.gd`.
- **Flying by hand, earned** (Adrian): at the start the drones by click; by hand after more missions (DESIGN.md).
  **The quad's two modes** asked: Claude proposed SURVEY (slow, scanning) and SPRINT (fast, no scanning).
- **The quad's two modes built** (Adrian: "Fa modurile quad"): Z switches SURVEY (65 km/h, LiDAR) and SPRINT (144
  km/h, no LiDAR, the battery as at SURVEY's full ahead); a click sends it sprinting, SURVEY once there. New trial
  `modes.gd`.
- **The map, still choppy** (Adrian, a picture: "it still moves choppily; when I tick roads the roads do not appear
  but it goes more choppily"): the roads were drawn on the wrong node (none shown, a thousand errors each time the
  lines' picture was drawn); the map from before no longer drawn under the radar; F9 shows the pace on the map, for
  Adrian's machine to say where the time goes (this container has no graphics card: its numbers do not tell).
- **SPRINT keeps the LiDAR's view** (Adrian: "leave the LiDAR on in sprint... I cannot see where I go in the fog"):
  only B's scan is refused while sprinting.
- **The LiDAR's rings near the ground taken out** (Adrian, a picture: "the white lines in half circles... wouldn't it
  be less disturbing without them?"): yes; the obstacle lines on the trees stay.
- **New keys** (Adrian: "new controls, as in today's games... we can go by Cyberpunk's controls... or am I wrong?";
  then "and make it so you can stop the engine with I whenever you want"): the quadcopter W S power, A D sideways,
  Space Ctrl up and down, the mouse turns it where you look; the Mother + - power, W A S D her way; I the engine (the
  quadcopter's rotors: it dives; I again: on). Launch and back aboard moved from D to Enter, the start in the air from
  A to Shift+R. Claude: not sure Cyberpunk 2077 has a drone you fly (as far as Claude knows, no); this is the usual
  layout of drone and helicopter games on a keyboard, with the mouse as the camera. New trial
  `controls.gd`.
- **SPRINT climbs faster** (Adrian: "make the quad's climb rate bigger in sprint mode... it climbs too slowly"): 15
  m/s up and 10 down in SPRINT (SURVEY keeps 5 and 4); the autopilot uses them too (a 2 km trip by a click: half of
  SURVEY's time, not 0.7).
- **The ground under the drone turns red again** (Adrian, with a picture: "the terrain turns red near only at the
  top... it seemed to turn red below too", then "maybe I'm wrong"): he was right that it did not. The warning only
  counted ground from 3 m under the drone to 2 m over it, so the slope rising ahead turned red but the ground right
  under a low quad never did. Now the ground near it also turns amber within 120 m and red within 30 m, whatever its height (12 and 40 m
  at first: too near, under an 8 m hover that ground is below the camera's view). He also asked that the quad's
  lowest throttle should move it as with its rotors cut, then took it back ("cancel, I didn't say it right"): nothing changed.
- **Trees each a little their own; the ground's red less eager** (Adrian: "the trees look much the same... and the
  trunks are rather high, or am I wrong?" and, on the ground's new red, "too sensitive... the ground goes red before
  the trees do, so it's not ok"). He was right about the trunks: a broadleaf's crown began at some 60% of its
  height, with two points on 12 m of bare trunk, so crowns floated; and every tree was the same template. Now the
  crown's lowest comes from each tree's own hash (conifers 12-40% of the height, broadleaves 28-50%), a conifer's
  cone in tiers of branches, a broadleaf's crown a whole lobed ellipsoid, and 4 points up the trunk instead of 2
  (24 a tree). The shape is one function in `lidar_common` for the points and the white lines, with `trees.gd`
  computing the same numbers, so what the quad hits is still what is seen. The ground under the drone now turns
  amber within 25 m and red within 10 m, nearer than the trees' 25 m red.
- **The quad flies with weight** (Adrian: "and the quad drone... can you study how it is controlled in the game
  Bodycam and how it works, and let's implement that fluid movement too?"). The guides' pages could not be read from
  here (their hosts are not allowed); what the search gave: Bodycam's FPV drone has a Casual mode (it levels
  itself and holds its place when let go) and an Acro mode (all by hand), and its fluid look comes from momentum and
  the drone leaning into its moves. Ours is now like Casual: its way over the ground follows the one asked 0.4 s
  late (0.6 at first slid 35 degrees round a full turn and cut the autopilot's ground margin: too much like ice),
  and it leans into what pushes it, up to 20 degrees, banked into turns and sideways pushes, nose down as it speeds
  up; its camera leans with it, so the horizon tilts as in an FPV view. A full Acro mode (no levelling, gravity,
  throttle as lift) could come later, unlocked after missions as the note on automation says.
- **Less slide** (Adrian, having tried it: "less sliding"): the quad's way now follows the one asked 0.2 s late, not
  0.4 (round a full-speed turn its way trails its heading by about half as much); the lean into its moves kept.
- **Back to level slowly** (Adrian: "it's good like this now, but after 1 second it goes back to horizontal by
  itself... can we make it go level slower, not so fast?"): the quad still leans into a move in 0.2 s, but goes back
  to level with a 1 s time constant (some 3 s in all; a second after a full turn it still leans 17 of its 20 degrees).
- **Back as it was** (Adrian, after opening Bodycam to compare: "actually it was fine before as it was... so let's go
  back to the original version"): the slow return to level undone; the quad levels as quickly as it leans (0.2 s),
  the slide kept at 0.2 s.
- **No slide, no lean** (Adrian: "no, no... I want the original version, without the sliding and the leaning"):
  the quad's fluid flight taken out entirely; it flies as before (its way at once the one asked, its camera held
  level on its gimbal).
- **The quad dives like an eagle** (Adrian: "when the quad falls with its motor off... let's somehow make it
  simulate the wind, since there's no control? make it wobbly? and with its nose lower, and when the motors start it
  goes level? would that be a good effect? do you have another idea?", then "like an eagle, I was thinking... you
  know"). Done: a stoop, its nose 25 to 55 degrees down as it speeds up, tossed by the air (bank, nose, heading, a
  gust across), its camera tipped with it, level in a quarter of a second once its rotors start. Claude's view: a
  good effect, it tells you without words that nothing is holding it; other ideas, for later: the wind's roar
  rising with the speed, the video feed breaking up a little as it shakes, a beep as it nears the ground, and the
  rotors' whine as they catch.
- **Sound at the end** (Adrian: "we'll work on sound at the end"): noted in DESIGN under the sound policy. Claude
  noted that the sound ideas offered for the dive clash with the bible's mute drone ("AUDIO FEED: NOT INSTALLED"),
  so when sound comes, cockpit-side sounds (a beep from the ground station) fit it better than the drone's own.

## BOT-1, the walking robot (18 Dec 2026)

Adrian: "it looks good how the drone falls..... how complex is it to make a biped robot that walks on the ground?"
Claude laid out three levels: an animated walker (the body kept on the ground, procedural steps), IK legs placing
each foot on the ground with the body swaying, or a robot balancing by physics (weeks of work, always stumbling,
hardly better to look at: not recommended), and asked what it is for, since a shooter sits oddly with the bible's
office and its mute drone. Adrian: "yes, it's good like that... steps 1 and 2, let's put a weapon in its hand
too... and I want it all first person... what do you say? are you in?"

Step 1 done: `robot.gd`, a Glider like the quadcopter (so the cockpit, the map and the fleet read it as the others),
in the drones' bar where ROVER-1 waited (DEPLOY: set down under the Mother at once). Walked by the cockpit's mouse
aim, which already looks as a first-person game does; the aim may look down to its feet. Its eye 1.75 m over the
fine 2 m ground, its head bobbing; 38 degrees up at most; trees pushed out of at its knees and head. The Mother
circles over it. Under the fog the painted view is empty (as for the drones: the fog's rule), so down in the valley
it walks by its LiDAR, which looks fine at eye height: the road's dashes, the forest's points, the village. Next,
step 2: its legs (IK) and the weapon.

Step 2 done: its legs and its weapon. Each leg is two bones (0.5 m and 0.5 m) solved by IK from its hip to a foot
set down on the ground: the foot stays put while the other swings ahead in an arc, so it does not slide; standing,
both come back under its hips. Looking down it sees its legs and feet; its chest and hips are hidden from its own
eye (with a wide view their bottom edge filled the screen). The weapon is drawn the way first-person games do it,
in its own small 3D world over the view, so it never sinks into a slope or a tree; it sways with the steps and
kicks back with each shot. The left button fires, 8 shots a second, from the eye's line to whatever the shot meets
first (the ground, refined to a few cm, or a tree's trunk or crown), with a tracer, a flash and a scar that fades.
Each shot kicks the aim up a little, so a long burst climbs. For now it hits only the ground and the trees: what
the weapon is for, and whether it may hit the walkers, is Adrian's call.

Then Adrian changed his mind on the targets: "and don't put target practice any more... it's fine without", so the
range was reverted (its commit undone with a revert, nothing rewritten); the weapon hits the ground and the trees.
He also asked: "it doesn't look bad... we'll need a separate vision for the robot... I'd like to see the white lines
joining the green points... to see the obstacles better... and the white lines should be seen farther than at the
quad", and "I'd like to somehow spawn it at different points of the map". Done:
- **Its own LiDAR view**: every tree round BOT-1 is drawn as white lines (the crown's web, the trunk, the side
  facing it), not only those it would hit as for the quadcopter, out to 130 m, fading from 90 m (the quad's lines
  reach some 64 m at a hover). Up to 512 trees' lines, the nearest. Claude's note: standing right under a big crown
  its lines fill the top of the view; if that is too busy, the nearest few metres can be faded out.
- **Set down anywhere**: while it walks, a click on the map (V) sets it down there at once, facing on from where the
  Mother is, and she flies over to circle it; with a place picked while aboard, DEPLOY sets it down there.
- **The near crowns back** (Adrian: "not really ok.... put the crowns back as they were"): the fading of the near
  trees' crowns undone; BOT-1 sees every tree's lines round it again, near ones too, out to 130 m.
- **Solid crowns, BOT-1's view only** (Adrian: "let's try it this way too: strictly for the biped bot's view, make
  the trees' crowns opaque... like the houses, fill the gaps between the lines... let's see how it looks"). Done:
  the trees with white lines round it get their crowns filled with faces across the same web of points, a muted
  green-grey shaded from the north-west, just inside the lines, so the lines lie on them and whatever is behind a
  crown is hidden. Not in the quad's or the Mother's LiDAR. A trap met on the way: the faces' shade passed from
  their corners came out black on the big crowns reaching behind the eye (the software renderer's clipping), so
  each face's shade is worked out where it is drawn.
- **The far trees the same** (Adrian, after a picture of the solid crowns: "it's great like this, but can we make
  the ones farther off look the same too?"). Done: in BOT-1's view every tree within 450 m is drawn with its lines
  and its solid crown, by the LiDAR's chunks as the green points are (no list of the nearest any more), fading
  into the ground's grey towards the edge; beyond, the points. In a forest that is some 8000 trees, about 1.6
  million more vertices: Claude's note, to watch on the laptop's Intel graphics; if it stutters, the reach can come
  down (300 m would be less than half).
- **Smooth on the laptop** (Adrian: "it runs smoothly"): the 450 m reach of BOT-1's lines and solid crowns stays.

## 19 Dec 2026: the fauna, the deer first

- **Fauna** (Adrian: "can we add fauna?"). Claude's proposal: begin with the deer, as the bible has the animals,
  orange vector figures in the LiDAR layer (people red), not in the painted view, not hit by BOT-1's weapon; then
  wolves, bears, birds. Adrian: "yes, start with the deer".
- **Done** (`fauna.gd`): eight herds of 3 to 6 at the forest's edges and in clearings round the one flown, grazing,
  heads down, a few steps now and then; BOT-1 within 90 m: heads up, turned to it; within 45 m: the herd bolts
  together into the forest, 110 to 160 m, then watches and grazes again. Its shots are heard (look up within
  250 m, run within 135 m). A quad low over them counts; the Mother high up does not. The sensors draw each deer's
  figure (a stag's antlers, legs walking or bounding) and one bracket round the herd, "DEER ×6 · STAG 94% · 64 m".
  Claude's note: at 60 to 100 m a deer is only some ten pixels tall on the 1080 screen, so the zoom (wheel) is what
  shows them well; on Adrian's 4K screen they are twice as big.
- **Wolves** (Adrian, after the pictures of the deer: "on to the wolves"). Done: two packs of 3 to 6 in the forest,
  trotting in a file behind the one leading; a herd near, they hunt it, the deer bolt and the wolves gallop after
  them for 20 s, then give up (Claude's choice: nothing is caught, no kills for now; the deer's flight is the
  sign that wolves are about). BOT-1 near: they stop and watch it; nearer, they slink off; a shot: they run.
  Drawn orange like the deer, a lower, longer figure, ears pricked, tail hanging; "WOLF ×4". In the code the
  deer's class became `Animal` (a deer or a wolf), the herds' `members`, all of them `animals`.
- **Bears** (Adrian, after the wolves: "on to the bears"). Done: three in the forest, one at least a sow with one
  or two cubs; they forage slowly, nose down, the cubs at her side; the deer bolt from a bear within 50 m. BOT-1
  near: a grown bear rises on its hind legs to look, then watches on all fours; nearer, a lone bear lumbers off,
  a sow with cubs charges it, a bluff (Claude's choice: she stops short, about 10 m, stares, then leads the cubs
  away; she does not touch it, as the wolves catch nothing). A shot: they run. Drawn orange, heavy, a hump, a
  long low snout; "BEAR + 2 CUBS".
- **Birds** (Adrian, after the bears: "on to the birds"). Done: three flocks of 8 to 20 small birds feeding in
  clearings; BOT-1 near (or a quad low) or a shot flushes them: up together, wheeling off over the land, down again
  some 350 m away. Two raptors soar in wide circles high over the forest, drifting with the wind. Drawn orange,
  beating wings or broad gliding ones; "BIRDS ×17", "RAPTOR". Claude's note: the small birds are a few pixels on
  the screen, dots in a bracket unless zoomed; the flush is what the eye catches (the whole flock lifting at once).
  With them the fauna the bible names (deer, wolves, bears, birds) is all in.
- **The map tool: made stays made, and 1 km squares** (Adrian, with a picture of harta.bat: "if I pick 4 km squares
  they show as made, if I pick 2 km they vanish... can't the data, once made, stay made in the project whatever
  the squares' size? can we make 1 km squares too?"). Done (`tools/harta/nest.py`): the sizes nest exactly, so a
  tile made at one size counts as made at every size, a finer one cut out of a coarser one, a coarser one joined
  from its finer ones once all are made; its file is written in its size's folder the first time it is wanted
  (shown on the page or the joined view, or a render's turn), nothing rendered again. 1 km added to the sizes.
  Claude's note: a 1 km row is 573.5 m, so at 1 m a pixel its picture rounds to 574 px and is half a pixel off at
  the seams (at 0.5 m it is exact); the same was true already of 2 km at 2 m.

- **harta: deleting data** (19 Dec 2026). Adrian: "one more thing... if I want to delete data... can you make a
  button to delete the data? I want to run an updated version and don't know how to delete them? or make a new
  project? how do I do it? it's not intuitive". Added a "Delete data" section at the bottom of the page: this map's
  tiles of a layer (every size and metres a pixel, and the coarser tiles holding them, since nest.py would cut them
  back out), the old versions' tiles, every tile plus the AI's data, the downloads; each button shows its MB and
  asks first, and is off while a render runs. Plans and settings are never deleted. "Again" now wipes the map's tiles
  at every size too (before, the 4 km tiles left behind could still show under a 2 km "again").
  Claude's note: an updated version mostly needs no delete: when a layer's look changes its version number goes up
  and its tiles render into a new folder by themselves; the delete is for disk space and for the final layer after
  a newer painted-map (its version does not change with painted-map's).

- **BOT-1 faster, and jumping** (19 Dec 2026). Adrian: "make the biped robot walk a bit faster and be able to jump
  high into the air and go far ahead". Walking 5.8 -> 9 km/h, running 15 -> 25 km/h, quicker to its pace. Space
  jumps: 10 m/s up, at least 12 m/s ahead (the way W A S D ask): some 5 m high and 24 m long on level ground, about
  15 m on the 17-degree slope under the Mother in the trial. It keeps its speed in the air (the keys only turn it a
  little), lands with a squat, its speed halved; feet tucked under it in the air; trees still keep it out at its
  height. Claude's note: a robot can jump so with leg actuators storing energy, but 5 m is far past anything real;
  kept as asked, easy to tone down (JUMP_UP, JUMP_AHEAD in robot.gd). No fall damage yet.

- **No names on the map** (20 Dec 2026). Adrian: "one more thing... we will have to take all the names off the
  map... I don't want us to have names of anything... let where the action happens be a mystery". The only names the
  game showed were the AI layer's settlements (Overture's localities): now only their dots, the line reads
  "N settlements, unnamed" (`ai_layer.gd` NAMED = false), and the map tool writes `settlements.json` without names
  (press "Prepare the data" again to clean an old file). Claude's note: DESIGN already said "no real names in the UI";
  the settlement names had slipped past it. Searched the game's texts for other real names (towns, mountains,
  Romania, the time zone's name): none shown. Left as they are: the files' coordinates (scene.json's origin, the
  places' lat/lon), the data folder's name "craiului", and the sun's latitude: not shown, but a curious player
  digging in the files could find the place; to be hidden later if wanted.

- **Where it happens: hidden in the files too** (20 Dec 2026). Adrian: "hide everything that can be hidden and
  delete everything that can be deleted". What ships (godot/) no longer names the place or says where it is:
  - the scene folder `data/craiului` is `data/sector01`; scene.json lost its title ("Piatra Craiului"), its source
    and its origin (latitude, longitude): instead `grid`, its place on the map tool's grid in metres; lidar.json's,
    the maps' and the fine heights' sources (the painted-map projects' names) dropped;
  - the map tool's products are written in the grid's metres (`frame: grid`), no latitude, longitude or area box;
    old ones are refused with "Prepare the data again";
  - the sky photos renamed `sky_<hour>.png` (they were named after the photos' place); the sun keeps a latitude
    (45.5, a band round the world) and its hour ahead of UTC instead of a longitude; comments naming places in
    cockpit.gd and rts_map.gd reworded; `SceneData.place` (the real name, never shown) removed;
  - `tools/hide.py` keeps what the tools need (the origin, the real name, the projects) in tools/scenes/, outside the
    game; every export tool calls it when done, so a new export stays clean.
  Claude's notes: kept on purpose: the licences' credits (OpenStreetMap, Copernicus, Meta: required, and they name the
  data's makers, not the place); the scripts' comments in general (Adrian's words and the design's history; Godot's
  export writes scripts as binary tokens, without comments); the repository's docs and tools (they are the
  workshop, not the game); the browser prototype's copy (flight/data/craiului), not part of the game. The land
  itself is real and a determined player could still recognise the mountains: that is the "curious players can
  discover" of DESIGN.md.

## 20 Dec 2026: the LiDAR's look, a probe (plexus webs and split colours)

- Adrian (showing a picture of orange plexus lines with chromatic edges): "as a style, to make the LiDAR look
  cooler... should we use lines that move like that... I saw these lines in Crimson Desert and thought of our LiDAR
  style... but I don't know how, or if it could be done". Claude proposed a small probe (the figures as webs, the
  frame's colours split, a key to compare), then the scan wave and particles if he liked it. Adrian: "Do the probe".
- Done: cockpit.gd `_plexus` draws a known figure as a web over its bones (points sliding along the bones and
  breathing, linked to near ones, fading with length, some flickering, its own red and blue copies shifted a pixel
  or two); camera_feed.gdshader got a `glitch` uniform (colours split everywhere, a slight tremble of the frame, now
  and then a band thrown sideways, a wider split in short pulses). P toggles both (main.gd); on by default with the
  LiDAR. The people trial checks the key.
- Claude's notes: people kept red and animals orange (the bible's colours, and the player must tell them apart at a
  glance) rather than all orange as in the reference picture. Cost: a few hundred short lines a figure, drawn in
  three batched calls; the frame's split costs nothing more (the camera feed already read the view three times).
  The HUD and the weapon stay sharp (they are drawn over the feed): readable.

## 20 Dec 2026: the trees in the wind; the proximity arcs gone

- Adrian: "we keep the effect but don't use it for now... that's not quite what I meant... rather, could we make the
  points and lines that make up the vegetation move a little, a gentle movement? does it make sense? would it be
  worth it? more dynamic?" Claude: yes, and cheap: every LiDAR tree (points, white lines, solid crowns) is drawn
  from one formula on the graphics card (lidar_common's tree_point), so a sway added there moves them all together,
  consistent. Done: `wind()`, each tree swaying from its foot by up to some 2 per cent of its height at the top,
  more in gusts that run over the land in long waves from the west-south-west, each tree its own time; the crown's
  points fluttering some 5 cm. The plexus look (P) kept but off by default.
- Adrian (a picture of the quadcopter's ring of amber and red arcs with distances): "and we'll drop the half-circle
  proximity alerts; only the sensors' warnings will stay, the trees turn red when they are too near, and the ground".
  Done: the bars, their distances and the chevrons over and under the middle taken out, and with them what fed them
  (quad.gd obstacles, its sensing ten times a second, the cockpit's constants); the quad trial's checks of them too.
  The red trees and ground (the shaders' `obstacle`) stay as they were.
- Claude's notes: the wind is only drawn: the trees the drone bounces off (trees.gd) stand still, a 20 m tree's top
  being at most some 40 cm off in a gust, about its rotors' reach.

## 20 Dec 2026: BOT-1's view on the quadcopter; green lines

- Adrian: "it's OK for now... what next: let's try that biped bot's view on the quad... only I don't like that the
  lines are white and the fill green... shall we make the lines greenish too, or orange, but another shade than the
  fill?"
- Done: the quadcopter flown, its LiDAR shows every tree within 450 m as BOT-1's does (lines over solid crowns, by
  chunks). The lines are a pale mint green (0.70, 0.90, 0.58) over the crowns' muted green-grey, for BOT-1 too. What
  it is about to hit turns amber, then red, on the lines and the crowns (lidar_common's obstacle, as the points and
  the ground do), the crowns' red muted so a crown near it is not a wall of red.
- Claude's notes: green rather than orange for the lines, orange being the animals' and the warnings'. The old
  "trees it would hit as lines" (show_hulls, listed near the drone) is not used while BOT-1's view is on; kept
  for now.
- Adrian: "it runs rather jerkily... :( shall we bring the filled trees nearer?" Done: the quadcopter's filled trees
  out to 160 m (lidar.gd QUAD_FAR) instead of 450 m, some eight times fewer trees drawn whole; past it, the points.
  BOT-1 keeps 450 m (no complaint there). If still jerky: 100 m next, or the lines left out past some 80 m.
- Adrian, 21 Dec: "it runs smoothly now". The quadcopter's filled trees stay at 160 m.

## 21 Dec 2026: the quadcopter back as it was

- Adrian: "on the quad side... we'll take the wind out after all... and take out the filled trees too... as it was
  before the wind... it's much smoother, and for what we need it's fine as it is".
- Done: the quadcopter's LiDAR as before the wind (its points, and lines only on the trees it is about to hit); the
  wind is BOT-1's only (a global `lidar_wind`, 1 for BOT-1, 0 otherwise; the shaders skip it at 0); lidar.gd back as
  it was (QUAD_FAR gone). BOT-1 keeps its filled trees, mint lines and wind.
- Claude's notes: one thing is not quite as before: the quadcopter's lines were white; they now take the mint green
  and turn amber and red with the points (the same shader as BOT-1's lines). Easy to make white again if wanted.
- Adrian: "make them as they were". Done: the quadcopter's lines white again (lidar_hulls: white unless BOT-1's
  view); BOT-1's stay mint.

## 21 Dec 2026: WING-1, the fast fixed-wing drone, with all the aerobatics

- Adrian: "let's also make an agile and very fast drone that flies, has fixed wings and reaches high speeds". Asked,
  he chose: dropped from the Mother; up to some 300 km/h; its camera and its LiDAR.
- Then, while it was being built: "and the new fixed-wing drone, I want it to be able to do all the aerobatics an
  aerobatic plane can do".
- Done: WING-1 (wing.gd, extending the glider). J drops it from under the Mother and flies it; J again takes it back.
  A first version flew as the Mother does (by the mouse's aim, banked 80 degrees at the most): fast (295 km/h) and
  quick to turn, but it could not loop or fly upside down. So its flight was made again on all three axes: its own
  frame, the mouse a stick (roll 240 degrees a second; pull 9 g, push -6 g), A D roll, the arrows pull, push and
  rudder, W S throttle; its camera fixed to it. The Mother circles where it was dropped while it flies; left to
  itself it circles where it was left. Its card in the fleet is live (LAUNCH, RECOVER).
- The trial (tools/trials/wing.gd): 305 km/h on full; a roll in 1.5 s; a loop at 9 g, 20 m from where it began,
  heading the same; 10 s upside down hands off, 31 m lower; a hammerhead, its nose falling through, still flying.
- Claude's notes: the model is simple on purpose (no angle of attack, no spin of its own: its nose follows its way),
  so it is easy to fly and hard to break; a real snap roll or a flat spin would need more. Not yet: flying it by a
  click on the map, its LiDAR scan (B), WING-2.

## 21 Dec 2026: BOT-1's LiDAR as the shapes' echo (a probe)

- Adrian sent a picture of a game's "eye" view (a stone room, a man, everything dark, the edges glowing ice blue, a
  frost of sparks) and asked: "would the LiDAR cost much if we made it look like this?"
- Claude's view: the effect itself is cheap (one full-screen pass: edges from the depth, a rim, the rest dark); what
  makes that picture rich is its dense geometry (every brick a shape). Ours: the relief, the houses and BOT-1's
  filled crowns have shapes for it; the points do not. Best suited to BOT-1, on the ground.
- Adrian: "do the probe on BOT-1". Done: lidar_edges.gdshader, on by default for BOT-1's LiDAR, O toggles it. The
  ridge lines, the ground's folds and the crowns' outlines glow; the ground is dark with a fine frost; the trunks
  and the LiDAR's own points show through. Its weapon stays as it was (drawn in its own little world).
- To see on the laptop: how it looks moving (the frost should stay put on the ground), and whether the frames hold.

## 21 Dec 2026: Hedera, a community settlement project (a plan of its own)

- Adrian, over a painted tile near Zărnești: "if I drop an NPC... and it starts to live there?"; then a wild valley,
  the houses taken out, people putting little men in it who live, cut trees, build; then his older idea, Hedera Villa
  (real LEGO houses in his garden, live), made digital: a small subscription, construction points, your house placed
  on a 2D map, natural paths between the houses, a village growing.
- "Hedera - a community settlement project, it will be called for now; make the plan for what we talked about so far
  and I'll make a new chat with this project". The plan: `docs/hedera/PLAN.md` (to move to a repository of its own
  when the project gets one).

## 24 Dec 2026: the places' names in the map tool's view

- Adrian: "at harta.bat... put the places' names too, please, so I can find my way better".
- Done: the map tool's view (view.html, "View it") draws the towns', villages' and hamlets' names over the rendered
  tiles, where each lies in the oblique picture (`/api/names` in harta.py: Overture's places, the same as the
  settlements product, placed by the fixed grid); the towns always, the villages and hamlets as one zooms in; behind a
  ridge, dimmer. N toggles them. The game's own maps stay unnamed (his choice of 20 Dec).
- Checked on the grid round Zărnești (1 km tiles): Zărnești, Poiana Mărului, Șinca Nouă, Holbav, Tohanu Nou, Paltin,
  Între Văi found and placed; not seen over his real painted tiles here (none in this machine), so to look at on the
  laptop. The first time, the tool reads Overture's index (some seconds, once).

- Then, over the planning map's screenshot: "the places' names on this map I wanted to appear, not in the render".
  Done: the tool's first page (the relief with the grid) shows the cities, towns, villages and hamlets, each from its
  zoom, in warm yellow beside the white tile ids; a "names" box turns them off. Checked over Brașov's area (2229
  places read, Zărnești, Râșnov, Bran, Predeal... where they are).
- Also today: the final render stopped in Blender ("No module named 'scipy'": Blender's own Python has numpy alone);
  painted-map now installs scipy and Pillow into it once (painted-map main 3b326e1, with his go-ahead). An Overpass
  server's 504 after it is only a note: the next server is asked.

## 25 Dec 2026: a seam between two final tiles

- Adrian, with the first final tiles (Cheile Turzii): "it's a different tile": 523-264 paler than 523-263, a straight
  edge across the fields.
- Found: painted-map prepares the map in chunks, and each chunk read its fields' July day off its own Sentinel-2 tile:
  chunk 43_23 off 34TFS (1 July 2025, the cereals still golden), 43_24 off 34TGS (26 July 2025, harvested). The seam
  is the chunks' edge.
- Fixed in painted-map (sentinel2.area_days, ortho.area_s2): one day for the whole map, the best every tile over it
  saw clear (here 1 July 2025); a chunk prepared before on another day is prepared again and its tiles redone, and
  final.py deletes and makes again the tool's tiles cut from it (here 523-264 and 523-265; 43_23 kept as it is).

- Adrian: "put it in, I want to test a resolution of 0.1 m a pixel too".
  Done: 0.1 m in the map tool's Pixel list; at it the tiles are 1 km only and the final layer its own painted-map
  project, prepared at 0.1 m (the 0.5 m one untouched). Claude's view, told him: 25 times the pixels of 0.5 m, so
  about 25 times the render (his 0.5 m tiles take ~10 min: a 0.1 m tile some hours); what gets sharper is what
  Blender builds (the trees, the houses, the walls), while the ground's colour maps stay at 2 m, so the fields
  themselves will not gain much. A small map of one or two tiles first. Checked here: the plan (10000 x 5735 px a
  tile) and the page; no Blender render at 0.1 m tried.

- Adrian, another game in the same world: a civilian who must evacuate as the fog comes, with a car, across the
  country, seen winding on the 2D map, any road free to take, with fires, sleep and houses to explore. Then: "write the
  idea down, but we stay with the drone operator for now". Written in `docs/evacuation/IDEA.md`, parked; Odyssey stays
  Operator 3742's game. (Claude had told him the road network was ready: it is not, only the roads' lines are; the
  page says so.)

- Adrian: "what do we want, actually... I want to do a super high resolution... can you make the 100 metre square? I
  know it is small, but for the 0.1 resolution". Done: 100 m tiles in the map tool, at 0.1 m a pixel, nesting in the
  1 km ones, and a "0.1 m test here" button. Rendered for real this time (Blender's own bpy 5.2.3 from PyPI): two
  neighbouring tiles in the middle of Petreștii de Jos, 5207-2633 and 5207-2634: 6 min of preparation, 2 min 50 s and
  2 min 41 s of render, no seam between them; tiles on the roofs, windows, fences, the road's lines all read. What
  does not hold at 0.1 m: the ground, whose maps are 2 m a pixel (stepped edges of the fields and the garden beds).
  A 1 km tile at 0.1 m is now rendered in 200 m pieces (not tried).

- Adrian, with two of their own 100 m tiles at 0.1 m a pixel (a bend, trees, a lone house): "I think this would suit a
  game with a car in which you drive on the road... what do you say?" Claude: yes, it is the evacuation idea seen from
  close (`docs/evacuation/IDEA.md`): the way chosen on the 2D map, the places that matter driven in this view; hard
  are the rendering of long roads, the car behind trees and houses, and the fixed angle. Adrian: "make the car probe".
- Done (`drive.bat`, `drive/`): an old saloon with its owners' things on the roof, on 400 x 400 m of Petreștii de Jos
  at 0.1 m a pixel. What was in doubt works: the car goes under crowns and behind houses, which open round it, it
  darkens in the shade, its shadow lies on the ground. On 4 cores: the picture 18 min, all of it 31 min; 12 MB of
  data. Checked by a car that drives itself: a 937 m loop with no bump, never stuck; the gas held into walls and
  fences: it never goes through. Not checked: how it feels in the hand, and its speed on Adrian's laptop. The drone
  operator stays the main project.

- Adrian, of the car probe: "omg... it looks super... could we add in a window that LiDAR view which appears in the
  game? I was thinking as a first person view, to complete what one sees?" Done: a window over the picture, from the
  driver's seat over the bonnet, in the game's two looks (calm; the echo). The houses are the very ones of the picture,
  so what is above and what is ahead agree, window by window. Claude's view: the two complete each other (above, where
  you are going; ahead, what you are about to hit), and in fog or at night, for the evacuation, the window could be
  all one has. Not checked: its cost on Adrian's laptop (L turns it off).

- The drive probe with the LiDAR's window runs "super smoothly, and that on my potato laptop" (Adrian).
- **From the drone to the car** (Adrian, 25 Dec 2026). Asked whether the car and the LiDAR together suit a game, Claude
  said yes if the two views know different things. Adrian wanted no more fog and to "think outside the box"; then a
  deserted Romania (no traffic to make), a happy atmosphere, Arad to Constanța, and, after Claude's lighter ideas (the
  village's courier; a country gone to the seaside), "something with the evacuation, more realistic": houses to enter,
  petrol stations, a super realistic car that breaks. "Would it catch on better than the drone?" Claude: yes, in its
  opinion, with no figures behind it (one sentence explains it, one grows fond of a car); its risks are the content and
  the games already there. Adrian: "We switch to the car." The drone waits. All in `docs/evacuation/IDEA.md`.
- The first step: the engine, fuel, heat, tyres, what can be found, the sounds. Meanwhile Adrian sent a picture from
  *Jalopy*: "could we make the LiDAR look like the inside of the car, show the speed etc.? extend the LiDAR view?" Done:
  the cabin, its wheel, its needles. Checked: 23 checks of the car's troubles, the loop with no bump, pictures. Not
  checked: how it feels and sounds to a person, and its speed on Adrian's laptop with the larger window.
- Adrian, while that was being checked: "when the car is in first person... I want to be able to look 360 degrees in it".
  Done: the rest of the cabin (seats, bench, a suitcase, the rear window, the boot), the mouse, the whole screen. 29
  checks of the car now; not tried by a hand yet.
- Adrian: "it's ok... take the sound out for now, so I can concentrate". Off by default; M turns it on.
- Adrian: "would it be a lot to make the game co-op? I mean you can play solo, but a partner can come too if they want
  to be with you in the car?" Claude: not much for two people in one car, and it suits the two views (one drives, one has
  the map); hard are the internet connection and testing in two; solo first, written ready for two. Adrian: "Note it down
  and go on."
- The petrol station and the houses. Asked for three houses, the village gave 65 with a real door and a way to it, so all
  of them open. Checked by the trial (60 lines): every house lets one in and out, all their 315 chests and cupboards can be
  reached, the station fills the car and a can, a second person takes the second seat and walks by its own orders. Not
  checked: how it feels to a hand, its speed on Adrian's laptop, anything over a network (there is none).
- Adrian: "Make the village's goal". A broken car, a list of five things for 200 km, the way out in the east; one may
  leave unready and learns how far it went. Found while checking: the village has one wheel, so whoever put it on in place
  of the flat could never tick "a spare wheel"; a patch kit now counts too, and the station's shelf always has one.
  Checked by a trial, a whole game of it through what is offered (the trial moves the player from place to place). Not
  known: how long it takes a person, and whether it is fun. Claude's view: that is what to learn next, from Adrian's play,
  before anything else is built.
- Adrian: "just go back to the driving... it's too much for now". The probe starts as driving alone: no fuel, breakdowns,
  getting out, station, houses or goal; all kept in the code behind `--all`. Claude's view: right, too much came at once;
  from here one thing at a time, first the driving itself until it is a pleasure.
- Asked what to change first in the driving, Adrian: "How it holds the road". Till now it went as if on rails (the wheel cut
  at the grip's limit, one ground under the whole car, gas and brakes without effect in a curve). Now real tyres, front and
  back (`hold.gd`). Checked by figures on a flat ground and by a lap of the village without a hit; how it feels in the hand
  only Adrian can say.
- Adrian asked whether the map can be made in painted-map and go from there into the game (yes: so was this village made;
  four commands by hand till now, a button proposed), then: "let's not choose anything for now".
- Adrian: "there was something with which I could get out of the car and enter the house"; offered back in `drive.bat`
  without fuel and breakdowns: "yes, put them". Done; in the houses only jars and pages, as nothing needs mending.
- Adrian: "maybe the story should be worked on... maybe not an ordinary car... do we use an off-road one?" Claude proposed
  "the last car", which brings the people by the sea what they forgot at home. Adrian: "yes, it does not sound bad... we
  will have to find a reason and we will have to visit several cities". Claude's proposals for both (a storm on the sun,
  light only round Cernavodă; eight stops, a quarter of each) are in `docs/evacuation/IDEA.md`, not decided yet.
- Adrian: "what remains is for me to find a captivating story... we'll see", then: "maybe an idea like covid was... maybe
  the people are not evacuated, but have to stay in the house?" Claude finds it better than the evacuation (IDEA.md).
- Adrian: "yes... you are practically a courier"; "it has a little of Death Stranding in it... and I liked the game"; then
  "as for first person... I think it will be hard to find a style... for now it seems so dry". Claude: the LiDAR suited
  the drones, not a person behind a windscreen. Adrian: "Make the three pictures". Made from one seat: painted, model,
  evening (`docs/evacuation/looks/`). The game itself unchanged; nothing chosen yet.
- 27 Dec. Adrian, of the painted picture: "not bad like this in the day... what do you say?", then "put it in the game". It is the seat's first
  view now (L goes on to the LiDAR); made anew, light, for his laptop: how smoothly it runs there is not known yet. While it was made: "the
  buildings' interiors need no longer be there... it is a pandemic and we do not go inside... maybe in the future you will go into a
  block's stairwell, but that is about all". The houses are closed; their rooms stay asleep in the code. Claude: a courier stops at the
  door; what happens there (a knock, a voice, a light) is the next thing to think of.
- Adrian, after driving in the painted view on his laptop: "yes, it runs smoothly, I like it". The seat's look is settled: painted, by day.
- Adrian: "how do we make time pass? the shadows are rather pre-rendered... :(". Claude: in the seat's view they stand apart, in a map of
  their own, so they can be worked out while playing. "Make the trial with the time": done, a whole day in the painted view, with dusk,
  lit windows, headlights, stars, the moon; T runs it. Against the former shade the new one agrees at 98 of 100 places. The
  picture from above still knows only day.
- Adrian, of the time that passes: "yes, it runs smoothly... the problem is the map in Blender" (its light is painted in). Claude: Blender can give the
  colours, the directions and the sky's light apart, and the game puts the sun on them. Done: the map from above goes through the same
  day, dusk and night as the seat's view, its windows lit.
- Adrian, of the map that follows the hour: "it's super nice but it runs jerkily...". Claude's reading, not measured on his laptop: the map was drawn at his
  screen's full 4K, each pixel now with more to work out, and the shade came in five heavy frames. Now 1920 wide at most, the shade
  in small strips, the detail going down by itself if need be, F3 to see the pace.
- Adrian: "the situation is better but it still moves harder... it seems the resolution dropped too... and the edges of the houses flicker... maybe
  we can make it update more rarely... or make 4 renders that change during the day?" Claude: his "more rarely" is the way. The game paints the
  picture itself every few seconds, a strip a frame, and shows it as a picture in between: hundreds of renders a day, not four. The screen's full
  resolution is back.
- Adrian, of the map painted every few seconds: "yes, it's much better... can we put an fps meter to check?" Done: on from the start, F3 hides it.
- Adrian, with the meter on: "ohhh... it's between 20 and 28 at most... it's not too OK". Claude measured the parts: the seat's view, not the map, was
  the heavy one, and in it the far forest. Made lighter with the same look, some 1.7 times faster here; his laptop has yet to tell.
- Adrian: "if I stop the FPS camera... it gets to 40... so let's not do both at the same time... to be able to go to first person with a key... but be
  third person the rest of the time". Done: from above by default, V to the seat and back, never both drawn. Claude took "third person" as the
  view from above that is there; a camera behind the car would be another thing.
- Asked whether the third person is the view from above or a camera behind the car, Adrian: "it stays from above". Decided.
- Adrian, with a picture from near: "when zoomed in one sees that the ground is beyond the maximum resolution... did you lower the quality or is it the
  photograph's resolution?" The picture's: 0.1 m a dot, never lowered. Of three ways (finer detail made by the game, less zoom, a render at 5 cm)
  he took the first: "add the fine detail". Done: grass, gravel, asphalt; the houses stay as they were.
- Adrian, of the fine detail: "the fps drops... take the grass out and do step 2, limit the zoom, let's see how it comes out then". Done: the nearest view
  is the one the drive starts with, 90 m across; 63 m on foot.
- Adrian, with a picture from the nearest view: "it seems the pixels are still seen... is it because of the render?" Yes: 0.1 m a dot. Then: "make the
  village Neudorf... 5 cm a pixel... let's see what it does", and, while it was begun: "use the latest version of painted map". Done with it, the
  project made from nothing: 540 x 540 m, two hours of render. The tiles, the window frames, the fences' boards are seen one by one. The car now
  starts there; the nearest view is 60 m. A frame costs the same here as in the old village, the start takes some 4 s longer; his
  laptop has yet to tell. Learned: the new painted-map puts lamps and cables along the streets, and the cables threw striped shadows; left out of the shade.
- Adrian, of Neudorf at 5 cm on his laptop: "it runs smoothly". 0.05 m a pixel is good for the places to come.
- Adrian: "honestly I would see us giving up the fpv...". Done: the game is seen from above only; the seat's view sleeps in the code and is no
  longer loaded. Then: "after that make the off-road car, I'm leaving, we have guests... good night".
- The off-road car made while he was out: drawn in code, four wheels driven, at home on the grass, each wheel over the bumps by itself. Learned: with half of
  the engine on the front wheels it missed the curves on the road, so there they get an eighth. The colour (blue, a light roof) is Claude's choice, to
  be seen well on green and brown; Adrian has not seen it yet.
- 28 Dec. Adrian: "everything runs at 45 fps... if we did not make the shadows dynamic, would we gain some fps?" Measured: some 12 %, so they stay. "And if we did not
  make it in Godot, with code of your own?" Claude: the heavy part would be the same. "Could we find some tricks?" Then his own finding: "there is no
  difference if I lower the resolution, about 44 still... so we should look elsewhere", and "you can take the small map out, we don't need it now".
  Done: the picture read more cheaply, the tracks in pieces, the small map asleep, and F5, a test that tells where the time goes on his laptop.
- Adrian's screenshot after it: 58 FPS at the full 3840 px, 8.5 ms on the card (45 before). Which of the changes did it was not measured apart; now and then a frame of 33 ms.
- Adrian: "at night though I get 45 fps..." The headlights were being worked out for the whole screen; now only for the wedge in front of the car that they can reach. Their cost here is less than half of what it was, the picture the same; not yet tried on the laptop.
- Adrian, at night on the laptop: "better... 50 - 52".
- Adrian: "if instead of the car we put a drone that flies and drops parcels in people's yards? would we gain more fps?" Claude: hardly any, the picture is what costs;
  as a game it is good, best with both, the drone taking off from the car's roof. Not decided.
- Adrian: "for now I am not really a fan of these graphics... it seems so correct... too, too...". Claude made three looks on a picture of the game
  (`drive/looks/above.py`): painted, ink on paper, a misty morning. Claude's pick: ink on paper. Nothing changed in the game.
- Adrian, with a sheet of painted-map's own look `miniature` (red and blue roofs, round trees, lively greens): "in painted-map I made this style, more candy...
  what do you say? would it be more fun maybe?" Claude: yes, better than the three above. Tried on 112 m of Neudorf at 5 cm (`DRIVE_LOOK=miniature
  DRIVE_PARTS=picture` for `render.py`), put under the car in the game for a picture only. The whole village in it, with the time of day, waits for Adrian's word.
- Adrian, of the `miniature` look in the game: "I don't like it... I don't like the trees and I'd want it to look more realistic... it's hard to find something...
  something like Euro Truck Simulator's graphics would go well". Claude: that look comes mostly from the camera low behind the truck and from a worn world;
  offered two trial pictures, one from behind the car, one from above but worn. Not answered yet.
- Adrian: "in harta.bat give me the option to render with this" (0.05 m a pixel) and "make also the option to delete projects from harta.bat... and the tiles and the
  project to be deleted from the computer". Both done.
- Adrian: "Put the clean houses" (in harta.bat, as in the car game). Done for new projects; those with tiles made keep the drawn ones.
- Adrian: "take the dynamic shadows out... put the shadows rendered in Blender, they are much more realistic... 5 renders a day or so and we only
  change the pictures... what do you think?" Claude: agreed; the shadows no longer creep, a change of hour belongs to a pause; the bare grass is
  worth working on before the whole village is rendered for every hour. Then "Make the trial with the shadows" and "make only one day render...
  later we do others... for now we work on one render". Done: 15:00 on the first 200 m, N compares it with the game's own shadows.
- Adrian: "Render the whole village", then "would a render with fewer polygons come out better? even if we get a stylized terrain?", "cancel the full
  render and do it on a small piece", then a picture of the village in thick impressionist strokes: "what if you do this effect but in Blender so
  that it looks more realistic? cancel what you do now and let's concentrate on this", then "change of plan... can we make the render in the style
  of Dishonored... show me an example" and, of the first one, "it does not look like Dishonored to me... take some examples from the game and look...
  it's different". Done: the strokes (`looks/strokes.py`), a first Dishonored try (`looks/dunwall.py`, not liked). Pictures of the game cannot be
  reached from Claude's machine; asked Adrian for one or two. The village's full 15:00 render is stopped, nothing of it kept.
- Adrian sent a painting of a moor with a ruined stair, a portrait and a night street from Dishonored, and the paintings' page of its wiki: "look at
  the site too and then take a final decision". Claude: the look is not dirt (the first try's mistake) but painting: big melted dark shapes,
  detail only here and there, chalky light on the edges. Decided: the land after the moor, the houses after "Street scene" (plum shadows, burnt
  orange roofs), painted over the Blender render by brushes from wide to narrow (`looks/oil.py`); tried under the game's own car, in a picture.
  To do if Adrian likes it: the car painted the same way, the whole village.
- "Put it in the game": rendered again as the game has it (the houses their real height, its sun at 16:18, dark panes so that no window is
  lost), the ground under the houses painted in the same colours, the car painted by its shader. The probe starts on that piece; N compares.
  The trials pass; the pace on Adrian's laptop is to be measured.
- Adrian has improved the rendering further (painted-map: roofs, gardens, walls by age); the whole village waits for it.
- Adrian: "I was wondering... two ways... how well can we animate human movement... keep getting out of the car... or the car to be driven from a
  distance, without a driver... to have fixed fpv cameras too... to be able to carry the drone on it?" Claude: from a distance; it suits the
  pandemic and the view from above, and spares the hard animations. Adrian: "it seems good to me too... and we can use the LiDAR cameras as lore
  then, to be more immersive". Done as a probe: the drone, four yards, parcels, the fixed LiDAR cameras. Claude's idea for the lore: the map is a
  painting from before; only the LiDAR shows what is there now (IDEA.md).
- Asked whether the LiDAR should show things that are not on the map, Adrian: "Yes, make a LiDAR probe". Done: the fallen tree, somebody in a yard,
  an open van; what a camera has seen is drawn on the painted map in chalk. Who waits in the yard fetches the parcel only once the drone is gone.
- Adrian asked whether Godot is fine, or Claude's own code would do ("so that we do not hang on a 3rd party"). Claude: Godot stays; it is free and
  open, what makes the game ours is written by us already, and the pace depends on what is drawn, not on the engine.
- Adrian on the unseen tree: "it is too dangerous for a car to do such a thing... realistically"; proposed proximity sensors, the stop, the object
  drawn in 3D into the map; then "a smart car, I think, would scan by itself what is in front... what do you propose? I want it to be fun too". Done:
  the car scans as it goes, points and then the painted thing, it brakes only if nobody does; the chalk is gone; C is optional.
- Adrian: "I want the drone's control to be with the mouse, exactly the same as in the project with the operator in orbit". Done: that quadcopter's
  controls and figures (turn, power that stays, sideways, up and down, the aim's lead, look round, zoom). Different, and why: Space is "up" as there,
  so the parcel goes down by the left button; it still lifts itself over roofs, as the village is low and close; no SPRINT (144 km/h) nor rotors
  off, the radio reaching only 130 m. It starts seen from above; C puts one in its camera, the controls the same.
- Adrian tried it: "not really ok... when it is not fpv, leave the controls as they were before... when it is fpv, with the mouse... W to go ahead,
  when I no longer press W the drone stops... to turn left, right with it as I like with the mouse... maybe give it a subtle weight, or see what is
  more realistic". Done: from above as before; through its camera the mouse, no limit to the turn, the keys only while held. The weight is a real
  quadcopter's: a lean, then the speed; leaning back to stop.
- Adrian: "it's ok... but the mouse's cursor must disappear" in the drone's camera. It was hidden, but the LiDAR's screen (`lidar.gd`, `_lay`) showed
  it again whenever it was laid out; now it leaves the pointer to the drone, which keeps it hidden as long as it is flown through its camera.
- Adrian: "we will have to make the difference between the map from the archive... and the reality from the LiDAR be so shocking"; then "a wider
  story... some research, good that we have fresh data... abandoned cars in the street and in car parks that do not appear on the map". Claude had
  proposed a house gone and a tree grown through another; Adrian: "I would not go that far with the tree through the house, I want things to
  happen during the pandemic". Agreed, and better so: nothing older than months.
- Done: the research and a proposed story (`docs/evacuation/STORY.md`: the empty road and the column of those who came home; the end, the Easter
  light carried from gate to gate), and the first of it in the probe: a queue of five cars behind the tree, none of them on the map.
- Adrian: "some corpses would work too in the future, but we will see about that at the right time". Noted in the story's rules; nothing done.
- Adrian: "not with the night of the light... it seems cringe to me... I would start the game with the car coming out of a bunker... does it make
  sense?" The light is out; the bunker is the beginning (`STORY.md`). Claude: it also explains why the operator trusts an old map.
- Adrian: the operator should work from home, as whoever plays sits at home too, with "a simulated virtual desktop... change the theme, you have the
  folders... we do not do it yet, but for the future". Noted in `STORY.md`: the operator at home, the car in the bunker, the desktop for later.
- Adrian: the whole country by regions, a car with upgrades and the drone the same, from a small sedan to a 4x4 or a muscle car. Noted
  (`STORY.md`, 5), with Claude's proposal of what each opens.
- Adrian, of a car chosen each day: "I was thinking of a journey across the country, and then it is harder to keep combining the cars". Noted instead:
  one journey, one car that changes on the way; the regions its chapters.
- Adrian, 29 Dec: "I have progressed some more with the renders, do you want to make 2 streets of the village to see how it looks?" Made from the newest
  painted-map (vegetable gardens, chimneys, tiles, yards, the churches), 270 x 540 m at 5 cm, and put in the game. The first way of painting hid the
  new details, so a lighter one was made: finer brushes, the render's own colours. Claude's view: this is the best the village has looked; next the
  LiDAR and the walls from the same new render, so that both views tell the same.
- Adrian: "the player sits at their computer and in fact remote controls a car that is in Romania... what do you say?" Claude: yes, it is the game's
  strongest idea, for nothing on the screen has to be pretended; noted as section 6 of STORY.md.
- Adrian asked for the two streets as the pure render, "without any filter"; and whether one could render small and enlarge with AI. Claude: one can, the
  squares given with a margin; better the light at 10 cm and the edges at 5 cm, both real. "Not now."
- Adrian: "the sound will be a problem... I have nothing realistic to put in", then "can we make the car electric and be done with it?" Claude: yes, an old
  saloon turned electric; the charge becomes the journey's worry in place of petrol. Section 7 of STORY.md; not built.
- The two streets as painted-map's pure render are in the game, in its morning sun; the painted ones stay in the history (964f84f).
- "Go electric": done the same day. Claude's choice: plates in the ground instead of cables, for nobody is there to plug one in; and an empty battery only
  slows the car, never ends the game.
- Adrian, of the pure render: "this picture gives me a more countryside vibe"; 56 frames a second on their laptop at 3840 px, 11.8 ms on the card, one
  frame of 80 ms.
- Adrian: bunkers across the country to unlock, and vehicles that drive themselves on the roads we have scanned. Claude: this is the game's reason, the
  first that ties the car, the LiDAR, the wrong map and the parcels together; STORY.md, section 8. To be proved small: two bunkers, one road.
- Adrian: a very simple picture at first, the pandemic's where one has scanned, and the lively one of now when the supplies arrive. Claude: the best idea of
  the day, for the map itself becomes what one plays for; STORY.md, section 9. Not built.
- "Do the trial with the scanning": built. The village starts as a sheet of an old map, the houses flat on it; the car's LiDAR covers it with points and the
  houses, the trees rise out of them. The yards behind the fences stay paper until the drone flies there: nobody planned that, it came from the rays.
- Adrian, for later: larger loads with a trailer; antennas one connects with the drone, a national network without which the vehicles do not set out
  (STORY.md, sections 10, 11). "If I make this map at national level, is it too ambitious? would it take many gigabytes?" Rendered: terabytes, centuries.
  Drawn, with a dozen places rendered: yes, it can be done (section 12).
- Adrian: "it is really nice how you made the effect... it affects the FPS... we have 47" (56 before). Every pixel asked, each frame, what stands there, where,
  and whether it was scanned, and the picture under the paper was worked out though nobody saw it. Now one small question first. Here, without a graphics
  card, a frame of the whole village: 60 -> 37 ms; near the car 43 -> 40. On the laptop: to be told.
- On the laptop: "about 50, I caught 56 too... not bad... I still aim for 60, but for now that is it"; and "if I choose a lower resolution the FPS falls".
  Claude: with fewer pixels each looked at the picture four times instead of once; now once until the dots are well smaller than a pixel (here, three pairs
  of runs: 38 -> 36 ms). Whether that was all of it, the laptop will tell.
- Adrian: the cars that stand into the render itself, for towns full of them. Agreed: with the pandemic's render (STORY.md, section 9).
- "Make the street from pieces": made, beside the true one (STORY.md, section 12). 67 pieces, 0.7 MB, and it looks close. Adrian, before seeing it: it will not be
  as original as the whole render; and then: "is there really no other way? some trick? I would really insist that we can put the rendered version in the game,
  for everything is unique, no place is like another." Claude agrees that this is what the game has and others do not: the pieces stay a reserve, and the way
  to more country is to render only a strip along the roads one drives. Not tried yet.
- The strip along the road: "yes, as in Euro Truck Simulator, we keep to the road, off it we break the car anyway"; "this way we no longer need the whole area".
  All the roads of the country? Ten years of rendering, 300 GB: no; a chosen net: yes. Adrian: a long way from west to east, "or a round piece... Fagaras, Bucegi,
  Piatra Craiului... and several side routes". Claude: the round one, one comes back there to what one has changed.
- "I will want to see the mountains from afar too, that is how they will be beautiful"; his render of the Bucegi over Busteni, "and maybe a pin where the car is".
- "I would honestly like the towns with all their streets"; and "the town opens gradually, by the deliveries you make": decided. STORY.md, section 13.
- Adrian drew the zone: "Bucegi, Brasov, Piatra Craiului... is it feasible to have all the roads and render everything?" and, the forests left out, "but the towns
  and all the roads through them? the villages too, all?" Measured: yes, 2700 km, 3 months on these 4 cores, 7 GB. "Yes, we stay with the third row":
  every road and every street, no forest tracks. STORY.md, section 13.
- Where to begin at 0.05 m: Adrian thinks of "Zarnesti, Sirnea, Moeciu"; Claude: Magura first, small and the hardest. Then "cancel Neudorf... start rendering, as you said,
  a trial of 1 km of hairpins between Zarnesti and Magura". The strip west of Neudorf stays as pictures (585 m, about 1 h; the join with the village cannot be
  seen); it was not put in the game. The hairpins climb a slope that looks north, away from the eye: if the road can be seen there, it can nearly anywhere.
- Magura's hairpins, first quick renders: from the view of now 15% of the road is seen, the forest hides the rest (the ground hides nothing). Three ways put
  to Adrian in pictures: as now, 50 degrees down, or looking south. Claude would take 50 degrees with the roadside cleared (STORY.md, 14).
- Adrian: "and isn't it all right if it is covered by the forest? it becomes transparent where the car goes anyway". Right: the view stays at 35 degrees, the woods whole.
  Claude's addition, accepted: the transparency runs ahead along the road. Done in the game (scripts/way.gd); the hairpins at 0.05 m are being rendered.
- The hairpins at 0.05 m are done and in the game: G goes between Neudorf and Magura. Adrian, of the forest, when Claude was making it lighter: "the forest is ok, leave it
  exactly as it is rendered". Left so.
- The first drive there failed three times, each for another reason: at full lock the front tyres braked a car that stood (it could not set off uphill; hold.gd); the car
  that drives itself braked too late for a hairpin; and the road lies on the natural slope, tilted by up to 60%, so the car slid off it. The first two are mended, the third
  is softened in the game (STORY.md, 14) and should be mended in painted-map. Driven by itself uphill: 1261 m, never off the road. Downhill it still
  leaves the road once, after some 600 m; not looked into. Every trial is ok; the FPS on Adrian's laptop not measured.
- Adrian, shown the claim that the road is not cut into its slope: "but I have the option in painted map, no?" Right, and it was on. Claude's claim was wrong: measured, the
  road is nearly level across; the game's data take it for 9 m wide instead of some 5, and the car ran on its edge (STORY.md, 14). Not mended yet.
- Adrian: "repair and render". The hairpins are being rendered again with the roadbed as fine as painted-map asks (the level width measured: 4.75 m, it was 3.5).
- Adrian: "it runs with a low fps... if we delete Neudorf, is it better?" No: one map is loaded at a time. In the LiDAR all 1.5 million of the forest's points were drawn at
  every frame, even those behind the camera (34 FPS on Adrian's laptop, 22.2 ms on the card). Now only the squares in sight, the far ones thinner: some 320 to 400
  thousand triangles, points and lines a frame in three places looked at. From above, the opening along the road is worked out once a frame on a small picture, not
  at every pixel of the screen; the view is the same to the eye. What either brings on Adrian's laptop is not measured.
- Adrian: "in lidar... can you show the car in third person? and with the same details as in 2.5D?" Done: C is first the view from behind the car, then its nose.
- Adrian measured 50 FPS after this (34 before): "it is decent". And: "if I lower the detail the FPS drops, but it does not matter... put the highest detail by default, we want to
  use only that one for now anyway, that is the benchmark". Done: it starts at the most and no longer goes down by itself; F4 stays, by hand. Why fewer pixels cost FPS there is not known.
- Magura's road is mended in the game (STORY.md, 14): level heights, its true width. The fine picture was not rendered again after all: its first column came out the same,
  so Claude stopped the rest. Driven by itself up and down: never off the road, no hits; the two ends, where it must turn round, it does not manage. Every trial ok.
- Adrian, with a picture of Magura half on the archive's paper, the road under the car too: "I would like the LiDAR to detect about the whole zone when the car passes... would that
  be realistic? it looks strange like this". Claude: yes, a real one's pulses go between the leaves and it adds up what it sees along the way. Three causes, all mended: the
  ground itself hid all below the road's edge; the reach was 38 m (now 62, farther up a slope that faces the car); and on a slope that rises toward the eye the trees
  before the road stand 100 m nearer, not scanned, so paper was drawn over a scanned road (now a tree is there when the ground behind it is). Houses and full fences still hide
  what is behind them: the yards stay the drone's. 0.9 ms a frame while driving, it was 0.4 (measured here, not on Adrian's laptop).
- "Prepare the whole of Magura." Done with painted-map's newest version (project `magura_sat_0p05m`, kept out of git): 3.9 x 4.5 km, from the edge of Zarnesti up the hairpins, through
  the village to the first houses of Pestera; 12 minutes; a picture of the whole at 1.5 m a pixel. Roads for a car there: about 24 km, tracks not counted. Poles and cables are missing: the OSM servers refused; to ask again.
- Adrian: "oh damn... like this we don't fit in 7 GB". Claude: not as the hairpins are packed (94 MB for one place). A crop of its picture as WebP 75 takes a third of the JPEG 93;
  the light of all hours can go (one hour was chosen). Guess for Magura 200 to 300 MB. The 7 GB came from Neudorf, a plain; wood weighs 2 to 3 times more.
- The same hairpin rendered at 5 and at 7 cm: 119 s and 69 s, 0.31 and 0.16 MB. Side by side hardly a difference; at the 4K screen's size the leaves are a little softer.
  Claude proposes 7 cm in the woods, 5 cm in villages; Adrian has yet to say. Fine stripes across the road in both come from the finer roadbed (`adaptive_pixel_size` 0.2 / PX in
  looks/strip.py), not in the game's picture, which is older: take that setting out before the village's render.
- "What if we render at a lower resolution and upscale with AI? And lower than 10 cm?" Tried on the same hairpin (96 x 54 m, 4 cores, no graphics card), up to 5 cm with Real-ESRGAN,
  its big model (x4plus) and its small one (animevideov3). Render: 10 cm 43 s, 15 cm 23 s, 20 cm 19 s; the big model adds 102, 44 and 27 s, the small one 1 to 2 s.
  The big model from 10 cm is slower (145 s) than 5 cm rendered (119 s), and it smears needles and leaves into flakes; at 15 cm the big model turns the stripes on the road into cracks, at 20 cm the trees are
  melted. Claude's view: 7 cm rendered (69 s) looks better than any of them; no upscaling with ready-made models. One taught on our own renders might do better; it needs a graphics card.
- Adrian: "I keep feeling that something doesn't fit... something I don't like"; then, with a painted render of theirs of Neudorf from afar: "my render is more for from a distance...
  look how good it looks from here"; and "I would rather make a journey with a plane... or a motor glider... through the country... what do you say?" and "Make the glider probe".
  Asked whether it takes an orthophoto at 35 degrees, then decided by Adrian: "no... I would like it to be 2.5D... that is the best quality of the picture, isn't it?", "it's ok, it stays 2.5D".
- **The glider probe** (`glide/`, `glide.bat`): Magura, Zarnesti and Pestera, five parcels between five meadows. Claude's reasons for it: seen from a distance a pixel can be 0.4 m and not 0.05, so
  the same ground weighs some 60 times less; the picture is shown as it was made to be seen; no walls to hide the road, no edge of a strip. What it loses: the driving, and the car's LiDAR.
- Found by a trial that flies the deliveries itself: the first flight model was too harsh (the first tree ended it). Now treetops only slow the glider, the motor climbs 8 m/s, the airbrakes bite, and it follows
  the meadow's slope when landing. All five delivered. How it feels in the hand only Adrian can say.
- The fine picture (0.4 m) is rendered in 60 pieces, the middle first; the first took 7.4 minutes, 4 cores.
- Adrian, of the glider: "I would like us to add the first-person LiDAR version too... it helps with landing"; then, while it was being made: "honestly... I like the driving much, much more than the glider".
  **Decided: back to the car.** The glider probe stays as it is, set aside; its LiDAR view was stopped before it ran and is not in the repository; its fine picture stopped at 7 pieces of 60 (one is in the probe).
- Adrian: "what if we make a single town? and a few villages around the town? would the job be lighter?" Claude: yes, much; a small area with clear edges can be finished. The hard part is the town's many streets,
  so a small one: Zarnesti, with Magura (prepared), Pestera, Sirnea and Moieciu; it can open street by street with the deliveries. Its size and hours of rendering are to be worked out. Not decided.
- Then Adrian: "or on the plain? Arad and the villages around it?"; "or would it be more practical to choose only something rural?"; and "Magura would do better, with Sirnea and Pestera... only I was thinking that
  the map would start more deserted, and then if I deliver seeds, crops appear, etc." So: rural, leaning to Magura, Pestera and Sirnea; no town for now.
- Claude, of the map that comes to life: it can be done with rendered pictures. The place is rendered bare; each thing that can come (a potato field, a garden, an orchard, mown hay, sheep, a mended roof) is rendered once more,
  only its own patch, same camera and light, and laid over when its delivery is made. Up there it would be potatoes, gardens, orchards, hay and animals rather than wheat. Proposed: a trial on one place at Magura. Not started.
- Adrian: "or it would work really well if everything were a ruin... and I hitch the trailer with which I will carry materials and the village gets built". Claude: the strongest form of the idea so far, it gives the trailer
  (asked for on 28 Dec) its reason. Proposed: a mountain village its people left and are coming back to, not a war or a disaster; some 12 to 20 houses that can be rebuilt, each in three pictures (ruin, scaffolding, house),
  the other houses left out or left as ruins; one house with somebody in it from the start. Trial proposed: one house and the trailer. Not started, not decided.
- Adrian: "now, well... I would honestly like a linear story too". Claude: it suits rendered pictures (the order is known, so each place needs only the states the story asks for). Outline proposed, NOT decided, "The last page":
  your grandfather was the driver who carried everything for three mountain villages; you inherit his car, his ruined house at Magura and his notebook of deliveries he never got to make. Each page is a chapter:
  Magura (his house, the first neighbour back), Pestera (the road, the school's bell), Sirnea (the farthest, the first snow near). Each delivery raises a house and tells something of why people left. The last page has no parcel:
  it is your grandmother, to be brought home from the town, at night, through villages whose windows are lit again. The order of the chapters is fixed; within one, the player chooses which delivery first.
- Adrian: "what if I make a single road... rendered from Arad to Constanta? would it be feasible... everything linear?" Claude's estimate, from the hairpin's 7 cm render (69 s for 96 x 54 m, wood) and Magura's guess (some 10 MB a km
  of road in the mountains, 4 on the plain), not measured on such a road: some 800 km, two pictures across: about 320 hours of rendering here and 3 to 8 GB, the preparing of the map apart; at 60 km/h 13 hours of driving.
  It can be computed; what cannot be done is filling and checking 800 km. Proposed: the same journey from 8 to 10 true stretches of 3 to 5 km, some 40 km: about 16 hours and 160 to 400 MB, a map between them. A road one does not
  come back on loses the village that is rebuilt; the two ideas pull apart, and Adrian has to choose. Not decided.
- Adrian: "do Magura in the meantime at 0.05, with the woods at 0.07, as you proposed". Begun: `drive/looks/road_plan.py` cuts the picture into squares of 76.8 m and keeps those the screen can reach from a road (cars' roads, no tracks):
  1178, of which 805 have a house in them (0.05 m a dot), the rest 0.07; the main roads alone 550. `drive/looks/road.py` renders them window by window, the village's middle first, and goes on where it was when stopped.
  Next: the game has to show such squares as one drives (now it knows places of 540 m).
- Measured on the village's first squares: a scene of 540 m does not fit in 16 GB there (the gardens), one of 230 x 154 m of picture does; 12 samples 409 s a square, 6 samples 176 s, side by side the same to the eye: 6.
  With the picture without what stands and the scenes, some 5 minutes a square to begin with; 1178 squares would be some four days, so it goes outwards from the village's middle and is of use at any stop.
- Adrian: "make the game load the squares while driving", and then "render as much as you can by morning, I am leaving the PC". Done: G, the third place, is all of Magura (`drive/scripts/wide.gd`, `drive/tools/squares.py`): squares of picture and
  blocks of ground read on other threads round the car, 23 km of main road from the village to both ends of the map. The car that drives itself went over nearly all of them in pieces (some 23 km), and left the road only in the hairpins it took too fast.
  Where the render has not come yet the picture is soft (the glider's 0.4 m, or 1.5 m), so the whole can be driven now and gets sharper as the squares come. `road.py` now keeps, for each dot, where what it shows stands:
  the game needs it to hide the car behind trees and houses; the four squares rendered before that were done again. Found: two games of the old places opened beside the render took all the memory and ended it; it now begins again by itself.
- The first squares of all Magura at 0.05 m in the game: the picture, the houses that open round the car and its shadow are right, and the road runs on without a step into the soft squares. Found: the windows of the render were too low for two
  rows of squares (their height is only sin 35 of their width), so the upper row came out cut; they are 268.8 m wide now, and a square that does not fit stops the render instead. Under the houses the ground is filled with what lies round it: no
  light comes there, and it was a black stain once the house opened.

**30 December, the first fine squares on the laptop.** The render ran through the night: 106 fine squares
of 1178, the middle of the village, a part of the road to the west and the one through the woods to the south.
On the laptop (Intel UHD 620, 3840 px, the highest detail) the large place holds 60 FPS, 11.1 ms on the card,
the slowest frame 18-22 ms.

Adrian, after driving it: "I like it a lot how it looks, picturesque like this... I still have work to do on the
render, to make it even nicer... but for now I say it's not bad."

Claude's view: the speed is settled, the squares cost the card nothing extra. What is open is the order: a
square rendered now has to be rendered again once the render in painted-map changes, and all of Magura is
some 65-70 hours more. The game side (loading, opening, the ground) does not change with the look.
- Found by a trial that would not end: the car's game could hang on closing (Esc, or G to another place) in the large place, when squares were still being read on other threads. It now waits for those begun and drops the rest.
- Adrian: "can't we find some method of compression, so that the game holds only about 7 giga?"; "is it worth it with AVIF?" (no: 35-40 % smaller, a decoder of our own, slower to load); "another method to keep the details, but simplify the code so that the same details appear when it is unpacked?"; "and for the wood we don't find a solution... we render the same fir from different angles or something?" **Probe: a wood from a sheet of trees** (`drive/looks/trees_sheet.py`, `trees_list.py`, `trees_compose.py`; nothing in the game). Painted-map's woods are already a few forms repeated, turned, scaled and tinted; the view and the sun stay, so a form in 16 turns, rendered once, serves everywhere. A square then keeps the list of its trees (2 KB), a soft picture of the light four times coarser (about 20 KB in a mixed wood) and the ground between the trees as it is.
  Measured on two squares, the picture alone: a dense broadleaf wood 460 -> 73 KB; a mixed one, 42 % trees, 235 -> 173 KB: there the grass weighs, not the trees. The sheets: 3 MB for the whole game (16 forms, the broadleaves also large; birch, larch, poplar are not there yet). Every tree falls on its place; the shades between crowns come out softer, the firs a little flatter, a dense wood flatter as a whole. Not measured: the time to put a square together on the laptop; how much rendering it spares.
- Adrian, with two pictures, near (56 m across the screen) and farther (134 m): "I like it zoomed out too... so we gain here as well then, no?" Yes: at 134 m a 4K screen shows 3.5 cm a dot, and 7 cm is hardly told from 5. Then: "you know what... make a trial at 10 cm", and "stop this morning's render of Magura then". **The render of Magura at 5 cm stands still** until Adrian chooses (rendered so far: 152 of 1178).
  The trial: the 17 squares in the middle of the village really rendered at 10 cm, in the game on the key X (`s10/`). Measured, the scene's share with it: 125 s a square at 10 cm, 177 at 7, 334 at 5; 180 KB a square against 540. What is left of Magura would take about 36, 50 or 82 hours. Seen at 4K: near, 10 cm is plainly soft (grass, stones, fences); at 134 m the houses hold, the grass and the tiles lose their grain.
- Adrian: "Go on at 10 cm". The 1026 squares left are rendered at 10 cm a dot, woods too; the 152 done stay as they are (0.05 and 0.07), so where the two meet the grass changes its grain. Open: whether the nearest zoom is to be held back, as 10 cm is soft from near.
- Adrian: "the zoom at 10, make it the most where the resolution is at its most". Read as: no nearer than where 10 cm still looks sharp. The nearest is now 140 m across the screen (his second picture, till now the farthest), the farthest 180. Dot for dot on a 4K screen would be 384 m, the car a speck: not taken. The plan's strip is wider for it (80 x 45 m round the car): 1375 squares, 197 more, about 7 hours.
- Adrian: "go on as I said, I will decide the distance afterwards". The zoom in the large place now goes out to 384 m across (10 cm a dot, dot for dot on 4K), the nearest stays 140; F3 tells the metres across, for him to choose. The plan's strip stays for 160 m until then: farther out its edges are soft.
- Adrian: "and that Neudorf, take it out, and the hairpins... as we no longer work on them". Both out of the game with their 186 MB; it opens in all of Magura, and G is gone. With them goes, for now, what only they had: the LiDAR, the drone, the archive's map (the code stays; the large place has none of it yet). Both can be brought back from commit d723205. The old village, Petrestii de Jos, stays for the trials alone.
- Adrian: "the houses are fine like this... but if we make the car larger... say it is a utility truck, the one we use, that can carry materials and provisions?" I agreed (seen better from afar, the courier's work shown on its bed, maybe no trailer needed), at its true size, not blown up: the houses would turn to toys. "Make the trial with the truck."
  A 4x4 of 6.9 x 2.3 m in worn orange, no driver, sensors on its roof; three loads (B), the old car beside it (K). Loaded with materials 0 to 30 km/h takes 3.6 s, empty 2.2. It climbs the steep lanes (with less pull the first version stood still on one). At one tight bend by a fence the car that drives itself touches it, as the old car did, the truck more often. Open: which of the two stays; the load as real work (what, where to, how heavy).
- Adrian: "We stay with the truck." **The truck is the game's vehicle**; the key K is gone, the old off-road car sleeps in the code (`--car`).
- Could the render be shorter? The ground under the trees is of use only near a road: with 20 m to spare, 380 of the 1193 squares left could do without it, 3.5 of some 43 hours. Adrian: "We don't skip squares... it's ok like this." So every square keeps its ground. Not tried: a whole window rendered in one piece instead of square by square (perhaps 8 hours less, by the 16 s each render seems to lose at its start).
- Adrian: "listen... what if instead of the truck we make a machine with eight spider's legs... larger than the car... much larger... and it walks over the ground like a spider?", then "and roads are no longer needed", "make the trial with the spider", and during it: "yes... and you must go round the houses too, so as not to damage them".
  Claude: it would give the game a face of its own, and the hills of Magura suit it; the price is the render (all the map: some 2150 squares, 73 hours more) and a story that leans to science fiction; worn plant, not a robot. In the game on K beside the truck: 14 m across, up to 22 km/h empty, 14 with materials; steps over fences, climbs a slope of 75%, gets through thin woods and sticks in thick ones; a house hit loses some rubble and is counted. 0.04 ms a step on this machine; its FPS on Adrian's laptop not known yet. Found on the way: at the change of a square everything drawn on the picture was dark for one frame (the truck too); mended.
  Open: truck or spider; then the whole map or the strips.
- Adrian: "We go on with the spider", then "it is nice but I want it larger, what do you say? to pass over the houses?".
  Decided: the walking machine is the game's vehicle; K is gone (`--truck`, `--car` for the older ones). Three times larger: 40 m across, the hull 13 m up; Magura's houses are 6 m to the ridge as a rule, nine in ten under 9 m, so it walks over them, lifts itself over the taller ones and over the woods, and puts no foot on a house. Checked: over houses, over the tallest one of the map, through the thickest wood, up 75%.
  Claude: this is the game's face now. What it costs: a house can hardly be damaged any more, as it steps by itself where there is room; if care is to be a part of the game, it must come from elsewhere (the load, people, fences, crops).
  The render goes over the whole map, from the village outwards: 4020 squares, 3819 left, some 129 hours at 122 s each (more than the 116 first said: the count was an estimate).
- Adrian: "it is just right... then the resolution stays at 10 cm... you can do all of Magura". The machine's size and the 10 cm are settled.
  Rendered since in one piece, a window of six squares at a time: 551 s against 808, the picture the same (0.04 to 0.25 of 255 apart on average): some 98 hours for what is left, not 129.
- Adrian: "with this resolution, from further away... would a whole town be feasible?", "only 1.5 GB??", then "finish Magura" and "tell me when pieces are ready in the game".
  Answered (estimates from the measured square, not tried): Brasov's 40 to 50 km2 take 5 to 9 days of rendering and 1 to 1.5 GB; Zarnesti's 5 to 6 km2 take 15 to 30 hours and 0.1 GB. Blocks and dense streets have not been tried yet.
  Decided: all of Magura first, in batches told to Adrian; then a trial on a quarter of Brasov, blocks and houses, about a screenful.
- Adrian: "can we make spidy move a bit faster?". From 38 to 54 km/h empty, 47 with provisions, 36 with materials (`FAST` in `spider.gd`); its steps are quicker, not only longer, and it gathers way sooner. The trial passes; a leg over-stretched at the tallest house, so a stretched leg holds the hull back earlier.
- Adrian: "make a pause with the render for now": stopped at 347 of 4020 squares.
- A talk on the vehicle's shape. Adrian: "as lore, how plausible is the spider?", "if not a spider this large, what other shape?", "I chose something gigantic so that the renders can be from farther away, less space and time", "I want it to be interactive too: with an airship I think it is boring; with the spider there is uneven ground, obstacles", then "the truth is that the spider is spectacular".
  Spoken of and left: a small walker, a mule, a centipede of modules, an airship, a flying crane, a gantry on legs, a cargo snake, a giant wheel. The spider stays. Claude: its origin could be a Romanian forestry machine for the mountains, changed in haste to carry supplies (not decided).
- Adrian: "a render without houses... and the spider brings materials and the houses are built? or all the houses are in ruin... and the spider brings what repairs them, glass, wood?" Claude: ruins; the map rendered once with every house in ruin, and for each house a patch of picture, mended, laid over it at the delivery. 4400 buildings on 806 of Magura's 4020 squares, some 10% of the picture: under 100 MB and about a day of rendering a stage (an estimate).
  Adrian makes the decay in painted-map ("a rendering mode that shows deterioration"); the request for it was written for that chat: a decay from 0 to 1 a house, nothing changed outside the house and its yard.
- Adrian: "I liked the idea with wheels too... when you want it on wheels the legs let the body down, lift and fold, and it goes on wheels". A trial of it: Q (`rolls.gd`). On its wheels it is 8 m wide; on 95% of the map's roads there is room for that between the houses and the tall trees, so it can go through the village too (Claude had said it could not).
- Adrian, of the wheels: "not bad, but I would like the truck variant to look cooler; maybe the legs fold differently, over the load somehow". Three ways drawn: a cage (crossed along its sides), ribs over the load, a scorpion. In the game: the ribs (Claude's choice, Adrian has not chosen yet); the wheels larger, 4.4 m across instead of 3.6.
- Adrian, of the ribs: "something is off, I don't like how it looks; but I want it realistic too, the legs must not just disappear".
  Claude: the legs are 33 m long and the hull 19: folded in any way they buried it. Now they are built in pieces that slide into one another, as a crane's arms do, and only then fold: short, along its sides, its cab and its load in sight. Three ways drawn (upright as a timber truck's stakes, along its sides, a fan); in the game: along its sides.
- Adrian, with a picture of it on a lane: "make the spider narrower, so that it fits on this road when it is folded".
  The village's lanes are 4.1 m wide (the tracks 3.3, the larger roads 6 to 7.6); it was some 10. Rebuilt: 4 m wide with its legs folded, 21 m long, as an articulated lorry's proportions; a real cab, thinner legs, three truck loads instead of nine, an axle ahead and two behind. On its legs it is as large as before, 40 m across. Through the village by the keys it now touches something 2 times, not 13.
- Adrian, of 0, 0.3, 0.6 and 1 of painted-map's decay: "that is not how a house is built... the ruined house is demolished, then built from 0". So: ruin, cleared ground with its foundation, bare walls and rafters, finished;
  decay only for how the village is found. The map stays as it is ("when the houses are finished I want the map to look exactly as it does now... each house is unique"): over each house a small picture of the
  earlier stage, taken off at the end. Adrian: "the roads too... they no longer exist, they will appear bit by bit". Claude's proposal: grass laid over the roads by the game, by a mask, nothing rendered; on legs where there is no road, on wheels where there is. Not built yet.
- Adrian, of the narrow machine: "I like the thin legs of the new spider, but I liked the old body more". Drawn both as it was (over 7 m wide) and narrowed; in the game: the old body, narrowed to fit the lane (4 m with its legs folded).
- Adrian: "make the zoom that is the farthest now the nearest... and let one zoom out from there". 384 m to 1200 m across. Beyond the rendered squares the far picture shows, soft. Key X (5 or 10 cm) taken out: from there it shows no difference.
- Adrian, seeing the narrowed old body in the game: "I don't want the narrowed version". So the old body as it was, almost 10 m wide with its hips (7 its bed), with the thin telescoping legs; it does not fit on the lanes, it rolls on the grass beside them.
- The roads' trial built: gone under the grass, made from the render itself, and mended by driving along them on wheels with materials. Half the speed on grass, so that legs are the way where there is no road, wheels where there is one.
- Adrian, of the spider's shadow cut off at its picture's edge: "it's OK, not urgent, don't do it now, it isn't the final render anyway". Of the folded truck: "I like how it looks now".
- Adrian: "how realistic is it to have such thin legs?", then "shall we make tips that change with the ground?" Yes: broad pads on soft ground, claws on slopes and in woods, flat on a road, changing by themselves at each step.
- The feet built: pads, claws, soles, each step what its ground asks for.
- Adrian: "and yes... the machine can have the tools it needs to clear the road". So a road has two passes: cleared (a blade and a mulcher ahead, no load needed: bare earth), then mended with materials.
- The blade built: it comes down by itself over a lost road. Empty, the machine leaves bare earth; with materials it clears ahead and mends behind in one go. To decide: how many metres of road a load is good for (now no end to it).
- Adrian, of the blade: "I say the clearing tools should be under the machine, hidden, not seen, we don't have to render them... what do you say?" Claude: yes, as a road planer's drum, between the wheels; the silhouette stays clean. Done: the blade is gone, the road clears under the machine, with dust and chips.
- Adrian: "you know what we do? The machine is wide and big... it doesn't clear the road itself... it lets out 2 small drones, like balls maybe, and they follow the plan of the roads and do the job?" Claude: yes, balls of 2 m fit the lanes; one clears, one presses and lays gravel; battery for some 300 m, back to the machine for more. Not built yet; Adrian first asked about the renders.
- Adrian: could they render the maps with harta.bat and give the results over? Claude: harta.bat saves the picture alone, the game needs the heights and the ground under the forest too; a "render for the game" button could make and pack all of it there, to be tried on one window first. Ruins: the whole map once, then only small windows round the houses, laid over it as patches; both with one version of painted-map.
- Adrian: legs like Doctor Octopus'? Claude: possible; better two tentacles as arms that unload and build. Adrian: "it's ok for now... but I don't like those soles... I would like some more inspired by real nature." Three built after the beetle, the chamois and the heron, U changes them. Adrian is to choose.
- Adrian, before choosing: "I liked it when it had the sharp tip... we don't have to explain that it sinks... it doesn't, because if it sinks, some horizontal ones come out of the sharp tip that stop the sinking, and that's it." Built and made the machine's own: the sharp point back, four steel fins that open on the ground. The other three stay under U for now.
- Adrian: "no no, what I meant... make the legs exactly as they were at the beginning... and what is not seen but is in the lore is under the ground: fins extend, and retract if needed." So the sharp legs as they were; every sole and fin taken out of the picture; the fins are a line of the story.
- "Do the trial with the balls": done. X lets them out; without materials both clear, each its own way; with materials the second lays the road behind the first. The machine itself clears nothing any more. To see on Adrian's laptop: the FPS; to decide: do the materials run out.
- Adrian, of the materials: "leave them unlimited". So a load has no end.
- Adrian: "could we render Spidey with Blender, to give it a look that belongs in the landscape?" Claude: not as pictures (it turns, leans, bends eight legs), but as a model made in Blender, with its wear and its dark corners baked in, lit in the game as the map is. Adrian: "yes". Built, with the wheels too: the same silhouette, rounded edges, bolts, hoses, grilles, worn orange, rust, dust, mud on the points. U shows the first look beside it. Not redone yet: the load, the two round drones. To see on Adrian's laptop: the FPS.
- Of the ruins, painted-map proposed broken fences and yards, each kind in its own way. Adrian: "I say if we cover absolutely everything with vegetation they won't be needed". Claude agrees: after 20 to 30 years the green swallows the yard; a post here and there tells where it was; whole fences come back with the finished house. What a yard adds to the patches' size is to be measured on the trial with 5 or 6 houses.
- Adrian, then: "40 years have passed... there is no fence any more, and if there is, it can't be seen. When it is cleared around, the ground stays clean anyway, and then the new fences are built too, and that's it." Decided: ruin = the house in the green, no fence, no yard; cleared = bare ground; the new fences come with the finished house, as on today's map; the one between two neighbours with the first of the two.
- "Redo the load and the balls": done in Blender too. Provisions: pallets of crates, sacks, drums, water tanks, parcels, bundles under a sheet; materials: planks, beams, bricks, cement, pipes, roof sheets, a mixer. The round drones: worn orange shells with panels, eyes, a toothed belt. Adrian: "take that ladder off": the ladder behind the bed is gone, from both looks.
- Adrian: "make the bed covered, in a half circle, as a greenhouse is; it looks more like a spider too". Then: "the load need not be made any more, it needn't be drawn with a cover over the bed; I say the cover is always on". Done: canvas over hoops, round and closed behind, a spider's belly. The load's models made an hour before are taken out again (they are in the history, 67e5638); B tells in words what is under it.
- Adrian, of the round canvas in the game: "it looks too much of a spider... something more modern should cover it". Done: a closed module of rigid panels, chamfered, with solar panels, a hatch, a cooler, doors behind.
- Adrian: "I want the tips of the legs to go slightly into soft ground... when it walks on rock they should not go in". Done: up to 0.8 m into meadow and earth, nothing on rock, scree and roads (painted-map's own rock map, tools/firm.py); the holes stay about 50 s.
- Adrian, of the holes: "make Spidey's legs go into the ground, but don't make the black hole, make no hole". Done: no hole nor earth; the tip ends in the grass.
- Adrian: "I was thinking all communication should be in Morse code, with subtitles; would that be too far-fetched?" Claude: no, it suits a dead network and needs no voices. Adrian: "note it, but we do nothing for now." In STORY.md, section 17.
- Adrian: "I like the ruins, they are ready there." So the trial with six houses of Magura: ruin, foundation, walls and rafters, finished, laid over the map in the game (key I builds, G shows all). 143 KB a house; a render of the four squares takes 8-9 minutes a stage. Seen: on a slope the foundation's slab is partly under the ground (painted-map's construction.py), and the new painted-map draws tall grass where today's map has short.
- Adrian: the new tall grass of painted-map is the official one, for all renders. The ruins should be more overgrown, "maybe forests grow over the houses", and clearing them one more step of the game; "what do we do with all the timber?" Noted in STORY.md, section 18; the text for painted-map's chat (woods over the ruins, foundations on slopes, short grass in finished yards) given to Adrian.
- Adrian: "can you make the Godot window open at exactly 1080p? the laptop's video card gets very hot at 4K." Then: "or let it run at 1080p and let me change to 4K; that is better." Done: it opens as a window of 1920 x 1080; F11 is the whole screen in all its pixels, and back; F4 goes down from either.
- Adrian, on the whole screen drawn 1920 across: 43 FPS, 15.7 ms on the card, F4 does not help, "but if the window is small it runs at 60 fps". So the stretching to 4K and the letters over it cost, not the picture: now the whole frame is made at 1920 x 1080 and stretched once. F11 goes window, whole screen at 1080p, whole screen at 4K. To be measured on Adrian's laptop.
- Adrian: "super... but now I no longer have 4K." It was F11's second step, unsaid, and lowered too if F4 had been pressed. Now 4K has a key of its own, F6, always at full detail, and a line on the screen says what is drawn; F11 is only the whole screen and the window.
- Adrian: "we are making it complicated. The game opens windowed full screen at 1080p; if I press F3 it goes to 4K, F3 again and it goes to 1080." Done so; F11 is gone, the FPS meter is on F6.
- Adrian: "it is perfect, only I put it wrongly: I do not want it full screen like that, I want it windowed, so I can press the X when I want." It opens maximized, with its title bar; F3 as before.
- 31 Dec 2026. Adrian brought the other chat's work (painted-map `398d5c4`, branch decay-houses): foundations dug into the slope, yards mown to their fence, the wood over a ruin. The same six houses rendered in five stages (`tools/houses.py`), their four squares of the map renewed with them, passing into the old ones at their edge.
- Adrian: "the trees... should we make them after the render? put them in? so that one sees they are cut?" Claude's answer, agreed ("yes"): they stay in the render, the picture of the woods opens behind the round drones, and in the same place a tree falls, rendered once in Blender (`tools/fell.py`, `scripts/fell.gd`). Where each stood, of which kind, how high, comes from Blender's scene itself. The logs lie there for some nine seconds; the timber is a number.
- Adrian: "we must make the spider look as natural as possible... on steep rock a leg slips and it tries several positions." Next.
- 31 Dec 2026. The spider's more natural walk made (`scripts/spider.gd`): slipping on steep rock with stones and other places tried, feeling for a hold, its weight moved before a foot lifts, its feet no more in unison, breathing and shifting a foot when it stands. Steep rock already rendered: 186,1505. Left as seen: on the steepest rock small light flecks stay in the machine's shadow.
- 31 Dec 2026. Adrian: "Make the trial with the birds." Made (`scripts/birds.gd`): a flock flies up from a tree the machine comes near and settles in others. At their real size they were not seen from so high, so they are twice as large. The stones under a slipping foot are now lit from the right side too. Still to be measured on Adrian's laptop: the FPS while they fly (F6).
- 31 Dec 2026. Adrian: "Make the clouds' shadows." Made (`scripts/clouds.gd`, key K). Seen while making them: the films of the birds and of the slipping foot were taken 90 m across, the game shows 384 m at the nearest; there the birds were specks, so they now grow with the height of the view, and the stones under a foot are hardly seen. From now on films are taken at the game's own width. To be measured on Adrian's laptop: F6 with and without K, or F5.
- 31 Dec 2026. Adrian, of the clouds: "the FPS is about the same... but now squares flicker when I zoom in and out... from blurred they become sharp", and "zooming in they flicker one after the other, as if they grew lighter". Two faults: the coarse picture under the squares was seen while they were read, and lay under no cloud; and each square just laid was drawn one frame without the clouds. Both mended (`tools/mid.py`, `scripts/wide.gd`).
- 31 Dec 2026. Adrian: "one more idea... maybe it is strange... the spider to have a sprint mode too: on each side it has 4 legs, two and two join, or come very close, and it breaks into a sprint like an animal with 4 legs... haha I think it is a bit whacky". Claude: not too strange; two thin legs together carry like one thick one, and the outline changes enough to be seen from the game's height. Tried (Shift): long heavy strides, a stride 1.45 s, so that it does not look like a toy; kept in check by the battery, the load and the ground, so that wheels, sprint and eight legs each have their use. To be judged by Adrian in motion.
- 31 Dec 2026. Adrian: "I'd like us to make a forest over the whole zone... too much?", "perhaps only a few natural clearings", "can't we put the trees there after the render?", "I'll want us to deforest and arrive at the map as it is now". Then the journey: the machine stops at the forest's edge, small drones clear the road and take a census of the houses, the corporation's plan says what is felled. The Cluj zone was weighed and left; the zone round Piatra Craiului chosen, the dam to its west a place of its own on one road (STORY.md, 21). Tried: trees laid over the finished render (`drive/tools/wood`), so that today's map stays whole beneath and no second render is needed.
- 31 Dec 2026. Adrian: "the spider can go over the trees with difficulty... but its fuel will run out... and maybe it takes damage in future? we'll see... yes... put the forest in". Put into the game round the six houses (`drive/scripts/wood.gd`): a layer over the untouched map, laid into each square as it is read; where trees fall only that piece is made anew. Felled whole, it gives today's map back to the dot (`trials/wood.gd`). No damage yet; the battery: "leave it infinite, it isn't worth implementing yet", and "anyway it will not charge from the sun, but in the bunker". Adrian, of the first pictures: "the prerendered trees look different from the new ones": true, they were young, small and of a colder green. Large round trees like the old ones were rendered (lime, beech) and mixed in, and the leaved kinds' colours fitted to the old crowns measured on the map. The price: a few seconds more at the start until the forest stands sharp. To be measured on Adrian's laptop: that wait, and the FPS (F6).
- 31 Dec 2026. Adrian: "could you take a step forward and take on a very generous task? ... would it be better with ultracode or without? I want you to render all of Magura from scratch and make the game end to end, without missions, only the mechanics working, everything we have talked about till now." Claude: without; the render is held by the computer, not by how many agents work, and the mechanics hang together. The plan: `docs/evacuation/PLAN.md`; about 103 hours of rendering for the whole map, the village's middle first.
- 31 Dec 2026. Adrian: "do only Magura, it is enough for a demo... right?" Claude: yes; and measured anew, the whole map would take some 152 hours, not 103, so within 1 km of the village's middle: some 21 hours. Adrian: "yes, we stay at 1 km". The first window matched today's ground, roads and houses' places, but had the houses' other style; rendered again with painted-map's `homes`.
- 31 Dec 2026. Adrian: "just do it there, don't make the bunker, it is fine without it for now, let us have the mechanics ready only... that's all I want", then "do there what has to be done and tell me when it is ready". Made: the start on the old road from Zarnesti at the zone's edge; the scout (Z); the census and its map (Tab); the clearing plan by parcels, begun from the house one chooses (P, a click); building only with materials on board; smoke from finished houses; the game kept on closing, a new game (N twice on the map). Found on the way: in the map's own tall woods the machine crept at 6 to 17 km/h, its legs stretched to the end; now it draws its feet in under itself and goes some 25 km/h uphill. Not yet: the forest over the whole zone and the other houses' stages (both wait for the render), lit windows (they need a night), materials brought from somewhere. The trials, run beside the render, took its memory and cost it some windows; it takes them up again.
- 31 Dec 2026. Adrian: "why am I so far from the parcels... it takes me 100 years to test". The game now begins at the forest's edge, by the first parcels ("just put the machine by the parcels, don't complicate it"). The far start stays for later (`--gate`).
- 1 Jan 2027. Adrian: "tell me when the middle of the village is ready", and "in the render you make all the houses ruins, don't you?" Claude: not in this one; it is the map as it is at the end, every house finished; the ruins come in a second pass over it, the ruin first, then the stages of building. The middle (174 squares, some 1.15 km across) is packed into the game. The lost roads showed as dark smooth strips in the new tall grass: `tools/lost.py` now takes that grass itself from beside the road.
- 1 Jan 2027, later. Adrian: "so the final zone will be 1 km by 1 km?" (2 km across was planned, the ruins only in the middle 1 km2), then "do you think we have a decent zone now for a demo, so as not to render for nothing?" Claude: yes; what is missing is the ruins, not the ring. Adrian: "yes, stop the ring and start the ruins". 408 squares packed and in the game, 234 of them new; the eleven trials pass.
- The ruins: 240 houses in the village's middle, each ruined differently (0.7 to 1). Only the houses a window can show are built as ruins: all five thousand of the map at once did not end. The first window beside the whole village: fences, sheds and mown yards gone under the grass, the roads and the trees the same.
- Adrian: "so many houses in 2 by 2 km? wow". They are all buildings, sheds and barns too; Claude's proposal, not decided: a homestead is built again as one, its outbuildings with the house the player chooses.
- Adrian: "everything goes by the book for now... add to the notes that it would be good to make unpredictable things appear"; nothing to be made yet. Noted in STORY.md, section 22, with Claude's proposals.
- Adrian: "I would still like the game to be a journey... the rebuilding could be a kind of bonus, and we need not make it in such detail... I don't know yet." Not decided. Claude's view: the journey as the spine, a place on the way rebuilt by choice, and seen changed when one comes back through it; then a house needs two pictures, the ruin and the finished one, and the foundation and the shell need not be rendered. The ruins being rendered now serve either way.
- Adrian: rivers to cross, bogs to get stuck in, rocks to slide on, a route to reckon; a coarser map to cover more land; "yes... we can put in the forces of nature too". Noted in STORY.md, section 23. The trial of 20 cm a dot is in the game: key F7, nothing rendered anew.
- Adrian stopped the ruins (38 squares kept) for a trial at 20 cm a dot in a window four times as large: 747 s against some 54 min for the same ground at 10 cm, 13 GB of memory; a little softer. Adrian: "I wouldn't say it is game breaking". Then: take all the trees out of the render and lay them after ("then take out absolutely all the trees"); the same for the houses, each still its own. Trials of it under way.
- Adrian, asked by Claude about a way round Piatra Craiului ending at the dam: "I would start from Pecineagu and go towards Zarnesti, Zarnesti to be the endgame". Noted in STORY.md, section 24.
- Adrian chose: "demo from the dam". Its surroundings (4 x 4.8 km) are being prepared at 20 cm; Magura stays the place where the mechanics are tried.
- The dam rendered three times: as painted-map makes it (its face of pale stone), as a grown-over slope, and with the real forest. With trees 11 min, without 14: taking the trees out saves no time. Claude's proposal, not decided: trees laid after only along the road and the river, where they can be felled; farther off left in the render. The river's line runs over the dam in the map, a fault; asked of Adrian: a whole dam without water on it, or an overflow.
- Adrian: "if we made the whole game a desert, would we have better fps and render faster?" Claude: hardly, neither; the map is a picture whatever is on it. Perhaps the bed of a dried lake as a stretch of the route.
- Adrian: "if we put the physics of fluids into the map, the water to rise and fall, do we touch the fps? let's do it". Made as a trial in Magura's gorge: the water reckoned once outside the game at four flows, the game passes between them; the machine wades a ford and is slowed and pushed where it is deep. The software drawing here shows no difference in a frame's time with and without it (read coarsely, some 200 ms each); not measured on Adrian's laptop. The water does not yet undermine anything, and does not take the machine away.
- Adrian chose: "a dam with gates to open". The river begins at the dam's foot now; its bed, which the 30 m relief had going up and down by 10 m, falls all the way. Four windows rendered (40 min), packed as a second place beside Magura (F9). Opened from the house by the dam, later by radio; the water takes some 45 s to the ford, where the road goes through the river, and makes 0.1 m into 3.1. Not there yet: the outlet itself cannot be seen (it stands behind the trees at the dam's foot), the lake does not fall, no current comes of it.
- Adrian: "what if we make the map with Piatra Craiului and flood the area more?", and "it would be nice to find things on the road to collect". Both noted in STORY.md (25, 26) with Claude's proposals.
- Adrian: "in Death Stranding too you make roads that are laid out beforehand... only we need more mechanics". Claude: yes, and bound to one another; of a list, Adrian chose the load: "you take more, but you slip and sink more easily: a mega good idea, the rest we'll see", then "with a greater weight one should see its feet sink in... and add what you think". Made: the load in tons (key B: 0, 4, 8, 14 t). Empty, its feet stand 0.4 m in a meadow, with 14 t 2.6 m; in the mud the river leaves, 0.9 and up to 5.5 m, deeper the longer it stands. Loaded it hangs lower, sways and turns slowly, climbs badly, slips sooner and farther, draws its feet out with an effort, does not run above 9 t; but the river pushes it less. Mud stays on its legs as high as they stood in it, dries, and is washed off in water. A line at the top left tells the load and the ground (`trials/load.gd`).
- Adrian: "don't make the forest under the spider transparent any more". The trees stay whole under it; on its wheels, low among them, the picture still opens.
- Adrian's next ideas, noted in STORY.md, 27: containers set down one by one, and empty, gliding down from a hill like a flying squirrel.
- Adrian: "make the containers". Made: what closed its bed is now four containers (it looks as before when all are on); B sets the hindmost down on two cables, in the nearest free place behind it; V takes one up again; 3 t of materials in each, 0.5 t itself. I by a ruin: the two round drones carry from the container to the house until it stands; one container builds one house. The old roads are mended out of them too, 5 m for 20 kg. An empty one stays where it is. Claude's choices, to be judged by Adrian: a game begins with four full ones, so slow and heavy; for trying things Y gives four full ones at once, since there is no place yet where they are filled. Not yet: the river takes none away; gliding when empty.
- Adrian: "I'd prefer them to be containers that it leaves there", then "yes, make them stay for good, of a single use... and they disappear after they are emptied". Made: a container that is begun cannot be taken up any more; emptied, its walls fold down and it is gone; only a full one can still be taken back.
- Adrian: "Make the gliding". Made (`scripts/glide.gd`): empty, `F` down a slope; speed only out of height, no engine, no climbing; it lands by itself on its feet and walks on. Claude's view: it is the reward for having set everything down, and it makes the heights worth going back to. Not measured on Adrian's laptop: how many frames a second the quicker flight leaves while the squares load.
- Adrian: "What else can we add to make the game more interactive?" Claude proposed five: things to find, parts that change the machine, weather, a world that answers, a cable. Adrian: "the parts that change the machine will be at the bunker... do 1 for now." Made: ten things to find in the two places, heard by radio and found where two bearings cross (`scripts/finds.gd`).
- Found on the way and mended: both places were kept in one file, so a game at the dam wrote over the one at the village. Each has its own now.
- Adrian: "Make the bunker with parts." Made: a concrete bunker in both places, its doors open when asked (E), six parts of which the machine wears two; each answers one thing the land does (`scripts/bunker.gd`, `scripts/parts.gd`). Claude's view: two and not all six, so that it is a choice; they could later be earned by what is found on the way.

## 2 January 2027

- Adrian, for the notes: carry poles from the hydroelectric plant, plant them along the road, give current; "though I prefer to put the current under the ground". Written down as STORY.md section 29, with Claude's view: buried costs more in reality, less in the game, and suits the machine and its drones. Nothing made yet.
- Adrian: "The parts are upgrades that you make in the bunker... as you advance with the progress", then: "for now you can leave them free, for testing." Made: progress (things found, houses built, parcels cleared, in both places together) lets one more part be made, and one chooses which; one switch (`FREE` in `bunker.gd`) leaves them all free for now.
- On painted-map and the game: Adrian asked whether rules and assets made for the studio's panoramas reach the game too (yes, where it is the realistic diorama, at the next render), and set the rule: "what we do strictly for the game stays for the game." So: a thing made for the game alone is off by default in painted-map, and the game's renders turn it on. Agreed order of the two repositories: painted-map makes maps (Studio, Game map), project-odyssey is the game; `decay-houses` is to be joined to painted-map's main after a comparison of pictures.
- `decay-houses` joined to painted-map's main (the same place of Măgura before and after: with the yards' mowing off nothing differs). On the mown grass Adrian: "does it make sense for the grass to be cut in people's yards?"; Claude: yes, on everywhere, the hay and the ruins' surroundings tall.
- Adrian: "Take out harta.bat." Done: `harta.bat` and `tools/harta` are gone from here; the map tool is the studio's tab Game map (painted-map's `gamemap/`), and the maps in the folder `harta` stay where they are.
- Adrian: "Make the ruins and the button." Made: in the studio's Game map, houses as they stand, in ruin or under the wood, and **Render for the game**, which makes the ground between the map's corners into a place the game opens (`F9`). By Adrian's rule the work itself is a script of the game's (`drive/tools/for_game.py`); painted-map only starts it. Its part in painted-map waits on the branch `game-render` for Adrian's word. Claude's view: small places first (half a kilometre), for a laptop takes long over a whole village.
- Adrian: "Put the button on main." Done: painted-map's `main` has the ruins and Render for the game. Not yet tried on Windows, where Blender is the portable one.
- Adrian: "I will want to be able to go into the map that exists now, or all the maps, to have the option to delete them and make them from nothing exactly where I want... on the final map I want zones where no drone will get, so I want them rendered faster: we put only forest where nobody walks. How do we do it, or is it not worth it? To the final FPS it adds nothing anyway, no?" Claude's view: worth it for the time and the space, not for the FPS. Written in PLAN.md, section 4; not begun.
- Adrian, on the woods where nobody walks: "Don't complicate it with that for now... we render everything end to end and see afterwards." Put off; the whole map is rendered the same way.
- Adrian deleted the 24 old branches of painted-map that were wholly in main (Claude's session is not allowed to delete branches); main and 9 with work of their own are left.
- Adrian: "Make the list of maps." Made, in the studio's Game map: Enter, Show, Delete; for the two maps that come with the game Hide, since drive.bat would bring them back.
- Adrian, with a picture: "It looks odd when I go uphill now, with its nose up like that... it did not do that, or perhaps in the high forest." The cause: the hull's lean was reckoned from the hull's place, not from the middle of its feet, so the feet left behind in walking counted as a slope: up to 30 degrees of nose up, even on the level and downhill. Now it lies on its feet's own plane, a little flatter than the hill. `trials/lean.tscn` measures it.
- Adrian, on the limit of 10 x 10 km: "Good... but you know how I want it... to be able to do it in tiles... and then I run tiles without limit... each tile rendered separately." Begun: 1 km tiles of the studio's fixed grid, each prepared and rendered by itself (`drive/tools/game_tiles.py`), all in the same metres, joined into one map that grows (`drive/tools/join.py`); a game being played on it is meant to go on when tiles are added. The first trial, two small neighbouring tiles, is being rendered: whether they meet without a seam is not known yet. The studio's part waits for Adrian's word; today's button still uses `for_game.py`.
- The first two tiles are rendered (Măgura, 250 m wide each, one window of Blender or two): the houses, the roads, the colours and nearly all trees meet; a step of up to 1.7 m in the ground showed at the join. The cause: painted-map shaped each landslide by its number in the list of the ground prepared, and two tiles have two lists. Mended by its place on the map, for the game's tiles only; being prepared again to be compared. Where the edge of two tiles goes through a block of ground, `join.py` sews it of both.
- Two more things found by comparing the two tiles, both mended. The step in the ground came not only from the landslides: painted-map chose the woods' species, the forests' edges and the height of the ground under them by chance thrown over each tile's own window; for the game's tiles the chance now goes by the place on the map. And in places made in the studio the houses stood, for the machine, some way from where they are drawn (34 m in the first trial); the village and the dam were never touched by it.
- The two tiles rendered again on the mended land: no line where they meet; the ground differs by 0.2 m at most in what is seen (1.7 before). A game begun on one tile went on after the second came, with the houses found. A place now holds only the houses and trees near its own squares (64, not 684 from kilometres round). A straight dark strip by the join looked like a cut and was not: a small bank that painted-map draws, the same in both tiles. Ordinary maps of painted-map: the land of one prepared before and after the change is the same to the last number. Next: Adrian's word to put the studio's part on painted-map's main.
- Adrian: "yes": the tiles are on painted-map's main. The first tool (`for_game.py`, one rectangle at a time) taken out.
- Adrian: "make the maps playable". Agreed order: where a game begins, chosen on the map; the streams as real water; things to find on every new tile. All three are in, for maps made in the studio; `tools/life.py` lays them out each time tiles are joined, from what the map already has, in seconds.
- The streams: no flood is reckoned as at the dam; the water stands as high over the nearest stream's bed as its kind and its slope give, at four flows, so tiles meet whatever is added. O makes it rise. First depths were too mild for so large a machine (1.6 m hardly slowed it): a stream in flood now stands at 2.2 m where F8 leads, and slows and pushes. Depths are a choice for the game, not a measurement. A lake has a bottom it can stand on; tried only on an invented one, the trial tiles have none.
- The bunker stands by itself on level ground near the beginning, off the road, clear of houses, trees and water. Some five things to find a kilometre tile (containers, lorries with beams, cars, tents, letters, recorders, a mast on every other tile), 18 stories that fit any valley, no place names. A tile's stay where they are when others come.
- Found on the way: the ground of each square was flattened at its north and south edge (smoothed by itself), some 0.7 m from one square to the next, in Magura and at the dam too; it showed once water lay across the edge. Mended as the squares are read, so nothing needs rendering again. And shapes cut kilometres from the origin came out with gaps (shadows of the bunker and of what is found): cut near the origin now.
- In the studio, "Start here": a click on the map, a mark that can be dragged. On painted-map's main, with Adrian's word ("put Start here on main").
