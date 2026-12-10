# Project Odyssey / Operator 14: Game Design Bible

> A living design and story document: the final decisions and the approved ideas, kept apart from the technical
> side (README.md) and from the discussion that led to them (JOURNAL.md). Adrian's, 8 Dec 2026, written in
> Romanian and translated here. The story is still being worked on.

---

## 1. Core and tone (logline)

- **Genre:** psychological sci-fi drone thriller, reconnaissance (*Oblivion* + *Alien Planet* + *Iron Lung*).
- **Premise:** you are **Operator 14**, alone on an **orbital station** above Romania. You set down and operate
  **Probe 45** from afar, in **Piatra Craiului**.
- **What you are told:** the planet was evacuated completely (nothing destroyed, an organised departure). Your
  mission is to scan the villages and the valleys, to confirm that the area is empty, and to mark any anomaly or
  "sensor echo".
- **The sea of fog** (10 Dec 2026; Adrian: "the whole plot centres on there being a sea of fog in the area... and
  the fog reaches about to the mountains' tops, only a little of the tops showing"): the valleys and the villages
  lie under it; only the highest ridges and peaks come out of it. Over it the normal camera works; in it the
  visibility is nothing, all white, and **only the LiDAR works**. (In the game, since 10 Dec: **all of it under the
  fog**, the crests too; its top rising over the mountains in broad swells, their shape under it; over it only the
  fog is drawn, the sky, the drones. Adrian: "our rendering capacity is very limited ... with the LiDAR view we can
  play, that is how the sensors see the relief ... we do not give up the strategic map ... when the drone lands in
  the area, the operator's computer renders the terrain from archived data, so there are landmarks to guide by.") Its look (10 Dec, Adrian: "dense and white, like in the
  Blender render ... only the upper layer must be rendered ... the lower layer no special texture, visibility at 1
  metre or none"): a dense white top, as painted-map's morning valley fog, its edge following the contour on the
  slopes, the ground showing through only where it is thin; inside, half a metre seen. Then (Adrian: "a bit 3D ...
  like clouds, with waves that move a bit"): its top soft rounded swells, tens of metres high and hundreds across,
  drifting and slowly changing shape (faster than a real one's, gently, as in a time-lapse), white where the sun is
  on them and grey-blue in their hollows; its shore rising and falling on the slopes as they pass; a swell can close
  over a drone that hovers just over it. Then (Adrian: "a mask with Blender ... something dramatic", a cumulus deck
  as seen from an airliner): on the swells, heads of cloud, round and soft, from a kilometre and more across down
  to a couple of hundred metres, in 3D (their silhouettes on the horizon), a warm white where the sun is on them,
  a cool blue-grey in their creases and shadows, drifting with the wind, growing and melting; no fine grain. In it:
  a plain milky white, brighter near its top (the sun through a thin veil), greyer deep down. Over the
  fog and under it are two worlds, drawn apart: over it, only what
  stands out of it; in it, nothing but white (and the LiDAR's own world).
- **The psychological stakes:** why did Probes 1 to 44 fall? Why are the hay meadows by Zarnesti mown? And why,
  when your drone shows up on the LiDAR, do the things down there hide from **you**?

---

## 2. The look, and what the laptop can carry (a ThinkPad, integrated Intel graphics)

The design plays to the engine's strengths without forcing the integrated graphics:

- **Two clear ways of seeing (the contrast: beauty above, tension below):**
  - **Above: the high mother drone (2000 to 4000 m, in colour and by LiDAR).** A larger plane crossing Piatra
    Craiului safely, high up. Its **360-degree camera** sees both ways: the render in colour (the superb view of
    the mountains, the game's main actor, seen from where it looks best) and the LiDAR. It is also the **radio
    relay**. (Adrian, 8 Dec: "the mother drone, a larger plane... for now it does not land... it flies at a
    considerable height... with the 360-degree camera it can see by LiDAR and the 3D render from above".)
    Its camera zooms (up to 8 times). The relief round it at the ground's own 20 m (the crests sharp); the sky
    clear (clouds over the thermals tried and dropped: too artificial). On the relief the render painted from two
    sides (the map's camera looking north, and once more looking south over the ridge), each where it saw best.
    Round the scene the real land goes on to the horizon (9 Dec 2026): the Fagaras, the Bucegi, the plains, on their
    real heights and in the render's colours, the earth curving away.
    **Two kinds only** (10 Dec 2026, Adrian: "there will be 2 types: the main drone that flies and quadcopter
    probes with fixed-point flight ... nothing else"): the main drone flies, always (it is a plane: it has no
    point of its own to hold); holding a place is the quadcopters' part. Dropped with this: the mother at a fixed
    point seeing the 2.5D render as her camera (9 Dec), and the four mothers, one at each cardinal point (an idea
    for later); the four sides live on as the four maps of the story (below).
    **The render in the story: the map from before** (10 Dec 2026, with the sea of fog; Adrian: "the Blender
    render stays... as lore there will be 4 renders of the area, from the 4 cardinal points, but it will only be
    a virtually rendered map (as it is), part of the story: the map rendered from spatial data from before the
    game's event"). The painted map is not what a camera sees now: it is the area as it was, drawn from the data
    gathered before the event; four of them, from the south, the north, the east and the west (the south and the
    north rendered so far). What the cameras see now is the sea of fog with the peaks out of it, and under it
    only the LiDAR. The coloured 3D view is the live eye, over the fog; the work on the 3D goes to the LiDAR.
  - **Below: the micro-drones, the LiDAR probes (LiDAR only, monochrome).** Launched from the mother drone to go
    down into the valleys, the local fog and under the forest's thick canopy. Dropped from it, a probe falls with
    its rotors folded and stops by itself in a hover near the ground (30 m over it), or wherever the operator starts
    its rotors on the way. They see **only by LiDAR**: through
    the leaves, and never the stretched textures of the ground seen close.
- **How life is shown (the least drawing, the most effect):**
  - **Animals:** **orange vector** silhouettes or skeletons (deer, wolves, bears, birds) in the LiDAR layer.
  - **People:** **red vector** silhouettes, stick figures, in the LiDAR layer: almost nothing for the graphics to
    draw, wholly believable as a drone's recognition overlay, and very tense to look at (a red dot running
    between the white houses in the fog). Known by how they move (the point-light walkers): feet set down and kept,
    the body rising and falling a little, the arms against the legs, each one different, never at one speed. The
    sensor's moment is the cinematic part: a red return far off, then brackets and "HUMAN" as it is recognised, then
    the figure as the drone nears, broken under the trees; they hear the drone, stop, turn to it, wave or point
    (10 Dec 2026, a probe on the paths by the strip: `people.gd`).
- **Detail close up on the LiDAR (without loading the graphics):**
  - **90% of the low probes' flight at 100 to 400 m:** the height where the ground at 4 m a pixel, the white
    houses and the green forest look clean; down near the ground only at points (downloading a black box, a
    detailed scan).
  - **Key objects as wireframes, vectors:** at the 5 to 10 points of interest on the map (the probes' wrecks,
    parked cars, antennas, cabins, fires), light models made of glowing lines and points (almost nothing to draw
    on integrated Intel graphics).
  - **The sensor's look** (9 Dec 2026, ideas Adrian brought, taken): the sweep out from the drone lights what it
    passes (B: a scan); things dim with the distance; round points; what the drone is about to hit, near it and at
    its height, amber then red (a terrain warning's way, not lines between the trees: those would clutter the view);
    a faint pitch ladder and AGL in the middle; static from the edges as the quadcopter's link to the mother goes.
    Brackets round what is found (animals, people, wrecks) when those are in the game.
  - **The trees solid, drawn where they turn red** (9 Dec 2026, Adrian: "in the future I'll want to make the
    vegetation collidable ... join the points with white vectors, from which the collidable surface results ...
    but only where they start to turn red"; then "let's do the white lines first, and it bounces lightly"): each
    tree one shape, a cone, a dome or a ball round its trunk, the one its points lie on: what the quadcopter meets.
    Shown by its own points joined with white lines, each to its nearest, on its side towards the drone, only where
    the warning turns from amber to red: the web lies on the shape met, so what is seen is what is hit. Not the shape
    itself drawn: drawn whole (six lines down a cone, rings round a dome), so simple a shape made the game look
    unreal (Adrian: "I don't know if the trees' outline is a good idea ... such simple shapes come out that the game
    doesn't look real any more"). Its trunk as four lines up to the crown, a column as wide as the trunk met, all
    four drawn (10 Dec, Adrian: "four lines, so it is spatial, not just one line joining the points"). **And the bars
    with the distance** (Adrian: "yes, do the bars with the distance
    too"): the quadcopter's obstacle sensors as a drone's own screen shows them, a ring round the middle as the view
    looks, a bar towards what is near (trees, the ground rising to its height), amber then red, how far written by
    the nearest; a chevron for a crown over it or under it. In both views: the painted 3D shows no trees standing,
    so there they are the only sign of them. Met, it bounces off gently (0.3 of its way into it, its way
    along it kept), unbroken. The glider flies over the trees: neither for it. Later, perhaps: the buildings the
    same way (their walls and roofs are already solid in the view); damage, once the drones can break.
  - **A local "high-density ping":** low down, a scan raises the density of the LiDAR's points only in a small
    cone (about 30 m) ahead of the probe, outlining the object looked at clearly.
  - **The houses solid on the LiDAR** (9 Dec 2026): walls and roofs as the data gives them, the sensor's return off
    their faces and nothing seen through them, their **windows and doors** marked (a floor every 2.8 m, a window
    every 3.2 m, the door on the ground floor). Later, perhaps: **going into a house** to inspect it (Adrian: "in
    the future we may need to go into a house to inspect things"): the probe in at a door or a broken window, the
    inside made up from the house's size and kind, scanned as it turns.
  - **The roads on the LiDAR** (9 Dec 2026): OpenStreetMap's roads, streets, tracks, paths and railway on the
    ground, as a LiDAR's intensity shows them (asphalt dark, its paint bright, gravel paler, the rails bright), seen
    under the forest too; in the calm style as a map draws them. Later, perhaps: the rivers as black ribbons (water
    returns nothing), the marked trails in their colours.
  - **The ground at 2 m nearest the eye** (9 Dec 2026, Adrian: "yes, do it at 2 m round the eye"): the relief
    Blender draws for the map's render (its rock sculpted into blocks and steps, the crest, the couloirs), not
    only the 20 m grid, 1 km across round the eye, in the LiDAR and in the painted 3D (so the painting lies on the
    ground it was rendered from), and under the wheels; read in tiles as the eye moves, the 20 m ground beyond.
    Smooth first (Adrian, the same day: "it's great but unfortunately it stutters"): at 2 m within 250 m of the
    eye, at 4 m out to 500 m, its tiles read ahead on other threads. Later, perhaps: wider (an 8 m ring), the rest
    of the scene.

---

## 3. The drones and how they fly

**Two kinds, and nothing else** (10 Dec 2026, Adrian: "there will be 2 types: the main drone that flies and
quadcopter probes with fixed-point flight ... nothing else"): the main drone, which flies, and the quadcopter
probes, which hold a place.

- **The mother drone, the main drone (above: winged flight, high):**
  - A larger plane. It flies smoothly (cruising, or wide orbits over the valley), no vertical take-off or landing;
    for now it does not land at all.
  - It starts at 6000 m (9 Dec 2026). It always flies: no point of its own to circle (10 Dec); in the game it
    starts south of the ridge's top, flying towards it, over the sea of fog. It flies as an ordinary airplane does,
    its height its own (10 Dec: "give the drone more freedom"; no height held); PgUp, PgDn take it 500 m higher or
    lower in seconds, but only as a debug hand. Later, an autopilot (an idea under discussion).
  - Where it is matters: it has to stay **within radio range** (a line of sight over the crests!) while you
    operate a probe below.
- **The descent probes, quadcopters (below: micro-drones, LiDAR only; e.g. Probe 45 and those after it):**
  - Launched from the mother drone for reconnaissance low down, right down near the ground, with a **360-degree
    LiDAR** on a gimbal: they see by LiDAR only.
  - **Fixed-point flight** (10 Dec 2026): they hold a place, hovering (the main drone cannot); dropped, one stops
    by itself 30 m over the ground and stays there until flown. Later, an autopilot (Adrian: "at some point ...
    but we'll see later"): not decided.
  - **Resources and stock at stake:** each probe launched has a limited battery, and down there it can be lost
    or brought down (which explains the wrecks of Probes 1 to 44 naturally). You can recover or repair it, or
    launch the next probe from the mother drone's stock.
  - **For now nothing breaks** (9 Dec 2026, Adrian: "make the drones indestructible for now"): a drone that meets
    the ground stops there, unbroken; only an empty battery loses a probe. The losses come back with the story.
  - Flown by the mouse at first; its speed eased in, slow and fine at low throttle for tight places.

---

## 4. The story's shape (after *Oblivion*)

1. **Act I, the routine:** you fly over the empty villages of Piatra Craiului and mark sectors `VACANT`. You
   notice the first suspicious details (mown hay meadows, a faint electrical signal). The station tells you to
   ignore them.
2. **Act II, paranoia on the LiDAR:** night or fog falls (10 Dec: the fog is there all along, the sea of fog over
   the area; under it, always, the LiDAR alone). You are left with the LiDAR alone. **Orange**
   silhouettes appear (animals), then the first **red vector** silhouettes, hiding from the drone. You find the
   wrecks of **Probes 1 to 44**: brought down on purpose, or switched off by the station when they saw too much.
3. **Act III, the truth and the choice:** the people were not evacuated; they are hiding from the station's
   drones. You learn what happened to Operators 1 to 13 and choose whether to carry out the station's last order
   or to sabotage the link so that the people below can get away.
