# Project Odyssey / Operator 3742: Game Design Bible

> A living design and story document: the final decisions and the approved ideas, kept apart from the technical
> side (README.md) and from the discussion that led to them (JOURNAL.md). Adrian's; this version of 12 Dec 2026
> (updated the same day: the map's 3 layers extracted from the present, the fleet's limits, the Mother Drone's
> `MANUAL OVERRIDE`, 8 mission types, 3 sectors) replaces the earlier one (Operator 14) whole and is the rule: the new lore, over everything decided before it
> (Adrian: "what I sent you is the new rule and the new lore... overwrite everything"). Written in Romanian and
> translated here; in-game text is kept as written.

> **On hold since 25 Dec 2026** (Adrian: "we switch to the car"): what is worked on now is the drive across an evacuated
> Romania, `docs/evacuation/IDEA.md`. Everything below stands as it was for when it is taken up again.

---

## 1. Core and tone (logline)

- **Genre:** psychological corporate/desktop drone thriller (*Severance* + *Oblivion* + *Iron Lung*).
- **Premise (the fourth wall: "at the office, in orbit"):** you are **Operator 3742** (*37 random, 42 on purpose:
  a project, a shift, that starts by chance and comes to mean something; it shows you are an ordinary employee of
  a corporation with thousands of operators*), recruited from Earth's inhabited zones on a fixed-term contract
  (`ROTATION HOME: 14 days`) and kept isolated on the Corporation's **Orbital Station**. But the interface is an
  ordinary office Remote Desktop, with no sci-fi noise, so that the player at home feels they really have "started
  their shift". You remotely operate the Mother Drone and the LiDAR/thermal micro-probes over a real mountain area
  (with no names in the UI).
- **What you are told:** the sectors under the fog have been evacuated completely (the planet still has inhabited
  zones, but under the ceiling no human lives any more). Your job, "unskilled routine", is **ecological
  monitoring: indexing the flora (forests, meadows) and the fauna (orange animals)** left in the area.
- **The psychological stake:** why did Probes 1 to 44 fall? Why, in an area declared "evacuated" where you scan
  plants and animals, does **red** suddenly appear (living people, and bodies)? Why does `ROTATION HOME` not count
  down, and what does the Supervisor actually do when you press `Escalate`?

---

## 2. The look, and optimisation (a ThinkPad, integrated Intel graphics)

The design plays to the engine's strengths without forcing the integrated graphics:

- **Clean visual modes (no textured ground up close on integrated Intel):**
  - **The map / 3D panorama (progressive "developing" in 3 layers: extraction from the present):** the working map
    starts deliberately empty of urban detail: only **the DEM, contours and basic roads (a minimal OSM style, no
    houses pre-loaded)**. The Corporation knows where the houses were, but does not give you the old data
    (*`PRE-EVENT DATA WITHHELD TO PREVENT OPERATOR BIAS — EXTRACT PRESENT-DAY TELEMETRY ONLY`*). As you extract fresh
    data from the present, the 3 classes of drones build the map in **2 Blender renders + 1 vector layer** (a cost of
    about 0 on the GPU):
    - *Before them, the ground itself (Adrian, 12 Dec):* when the game starts you have **no data at all**, not even
      the DEM: the Corporation has it but does not share it, and the mapping starts from zero. The **Mother Drone**
      maps the ground from high up, over wide swaths as she flies, with her **synthetic-aperture radar (`SAR` /
      `InSAR`)**: the DEM, the contours and the basic roads appear on the map round her path (the schematic, the
      layer under all the others). *On the map (Adrian, 13 Dec 2026):* the land she has not scanned is **black**, no
      data; her radar shows the ground **6 km round** the point under her as she flies, and what it has shown stays.
      *Its swath (Adrian, 14 Dec 2026):* as a real SAR, it looks to one side: a swath beside her way (at 4000 m over
      the ground from about 1.5 to 7 km), not under her (the nadir gap); the side switched by the player (O).
    - *No airstrip (Adrian, 13 Dec 2026):* the landscape has no landing strip; the Mother is always in the air.
    - *The map is 1:1 (Adrian, 12 Dec: "it would be too confusing... everything the drones render appears on the
      Blender render... the map will be 1:1"):* what the drones scan appears on the Blender render exactly as it is:
      the render and the LiDAR are the same world, tree for tree, house for house; the vegetation, every single
      tree, lives in the Blender layers (the radar's schematic only tells forest from open ground).
    - *Why a radar, and what it really sees (Adrian, 13 Dec: "correct the bible with the SAR and the LiDAR... with
      the SAR many things can appear, but general ones... with the smaller drones we can do individual things
      afterwards"):* an optical sensor does not get through a dense cloud, a radar does, by day and by night (it is
      how the ground under clouds is mapped from orbit and from the air, its heights by interferometry: `InSAR`).
      An airborne SAR could see finely, but the Mother maps a whole sector from zero on a light solar glider's
      power, so she works in the **wide-swath mode** (`ScanSAR`, as the real mapping satellites): swaths tens of
      kilometres wide at **about 10 to 30 m**. The more ground at once, the less detail: **the general things,
      everywhere**:
      - **seen:** the relief (the DEM) and the contours drawn from it; forest against open ground; lakes and big
        rivers (smooth water is black to a radar); the main roads and the railways in the open (smooth asphalt
        dark, rails bright); the small streams worked out from the relief, where the water must run;
      - **seen, but not resolved:** the built-up areas. Buildings are the brightest things on a radar (a wall and
        the ground make a corner that sends everything back), but at 10 to 30 m the houses cannot be told apart:
        the schematic marks the villages and towns as bright patches, **`[UNRESOLVED STRUCTURE]`**: you know from
        the first day that something is built there, not what; the Quadcopter resolves them;
      - **not seen:** forest roads, tracks and paths (too narrow), anything under the canopy, people, animals,
        single trees, single houses. *(Later, for the story: a real airborne radar can also catch what moves,
        `GMTI`: a vehicle moving on a road of an "evacuated" sector.)*
      The individual things, tree by tree and house by house, are the small drones' work, down in the fog.
    - *The scan, then the products (Adrian, 13 Dec 2026: "the radar does a scan and we get a coarse picture; from
      the menu we can compute, with the help of the corporation's AI, different outputs that then stay in the
      game... the complete SAR picture, and the options the AI can compute: roads, contours, railways etc."):* the
      Mother's pass gives only the **raw SAR picture** (grey, grainy, nothing drawn on it). From a menu the operator
      asks the **Corporation's AI** to compute **products** from it, each one a vector layer the game draws over
      the map, kept for good and switchable on and off: the **contours** (from the `InSAR` heights), the **roads**,
      the **railways**, the **water** (lakes, rivers, the small streams from the relief), **forest / open ground**,
      the **`[UNRESOLVED STRUCTURE]`** patches, and later the **changes** between two passes. Each product takes
      time to compute and comes with a **confidence** (`ROADS · 87% CONFIDENCE`): the AI can miss a road or invent
      one, which the small drones confirm or correct down in the fog (and which the story can use: what the AI
      chooses not to see).
      *The settlements (Adrian, 13 Dec 2026: "make the villages as an AI product"):* the **built-up areas**,
      outlined, each place marked by a dot, **unnamed** (Adrian, 20 Dec 2026, below: no names of anything).
      Inside them only **noise**, a faint grain (what a 10 to 30 m radar makes of houses; Adrian: "as a grain, round
      points do not look real"): likely dwellings, **nothing individual**. *No single buildings from the SAR (Adrian, 13 Dec 2026: "individual buildings
      we can map when we get there with the small drones"):* a house is a radar pixel, its outline is not in the
      picture; the buildings, one by one, are mapped by the small drones once in the area.
    - `blender_terrain_only` *(the buildings' collection hidden)*: extracted by the **Aeroplane** (the relief,
      valleys and forests as they are now).
    - `blender_full` *(with all the houses and structures there now)*: extracted by the **Quadcopter** (buildings,
      villages, caves, wrecks).
    - *A live vector layer / overlay*: extracted by the **Rover** (passable roads, barricades, what is under the
      canopy, soil analyses, confirmed evidence).
    - *Scientific and narrative justification (`AI SURFACE RECONSTRUCTION · PRESENT LIDAR SYNTHESIS`):* the
      station's software turns your raw data from the present into a clear photorealistic reconstruction; but the
      corporation's algorithm automatically "smooths" away and hides human, compromising traces from the
      reconstruction!
    - *Starting pace (Steam):* the first scan takes under **30 to 60 s** (or a small circle is already extracted
      at the start), so the player sees at once how superb the render is and wants to map the whole valley;
      2 or 3 suspicious areas stay locked as **`[CLASSIFIED]`**. It starts with **1 or 2 cardinal angles** per
      sector, with pre-rendered masks only for **3 to 5 key story moments**.
  - **The optical camera (above: the infinite sea of clouds, and the gradient of the descent):** no 3D terrain is
    rendered at all out of the clouds. Above the ceiling you see only an **infinite, clean sea of clouds** under a
    deep blue sky (altitude about 10 km). As you go down through the buffer zone (about 50 to 150 m) and sink into
    the fog, the light falls realistically with height: **bright white above, cold grey in the middle, very dark
    grey / heavy gloom at the ground, black in caves** (visibility about 0, forcing the switch to LiDAR/thermal).
  - **The LiDAR camera (below: geometry and navigation):** the only way to see the relief, the forests, the
    buildings, the caves, the wrecks and the bodies through the fog, **up close**. *(Realism, 13 Dec: a real LiDAR's
    laser is scattered by dense fog, so its useful range falls to some tens of metres; this is why the small drones
    must go down into the fog, and why the Mother, far above, uses a radar instead.)*
  - **The thermal camera (below: heat and life):** a complementary mode, very light on the GPU; through the fog it
    shows heat sources (animals, living people, generators, freshly exploded engines and wrecks), against the
    **cold bodies** (seen only on the LiDAR).
- **How life is shown (minimal rendering, maximal impact):**
  - **Animals:** **orange vector** silhouettes / skeletons (deer, wolves, bears, birds) in the LiDAR layer, warm on
    the thermal.
    - **The deer first** (Adrian, 19 Dec 2026: "can we add fauna?" … "yes, start with the deer"): herds at the
      forest's edges, grazing; a drone near on the ground (or low over them) makes them look up, then run off
      together into the forest; BOT-1's shots are heard. Orange figures in the LiDAR layer of every drone, none in
      the painted view; the weapon does not hit them.
    - **Then the wolves** (Adrian, 19 Dec 2026: "on to the wolves"): packs in the forest, trotting in a file; they
      hunt the deer (the deer bolt; nothing is caught), watch a drone near, slink off from it nearer, run from a
      shot.
    - **Then the bears** (Adrian, 19 Dec 2026: "on to the bears"): alone or a sow with cubs, foraging slowly in
      the forest; a drone near, they rise on their hind legs to look; nearer, a lone bear goes off, a sow with
      cubs makes a bluff charge (stops short, stares, leads them away); a shot: they run.
    - **Then the birds** (Adrian, 19 Dec 2026: "on to the birds"): flocks of small birds feeding in clearings,
      flushed by a drone near or a shot, flying off together to land elsewhere; raptors soaring in wide circles
      high over the forest.
  - **People:** **red vector** silhouettes / stick figures in the LiDAR layer; warm on the thermal if alive, cold
    if dead.
  - **The LiDAR's look, on probation (Adrian, 20 Dec 2026):** "as a style, to make the LiDAR look cooler... lines
    that move like that... I saw these lines in Crimson Desert": the figures (people red, animals orange) as moving
    plexus webs, the frame's colours split and trembling a little; P switches back to stick figures and a clean
    frame. Adrian, the same day: "we keep the effect but don't use it yet... that's not quite what I meant": what he
    meant is the vegetation itself moving a little (below).
  - **The LiDAR's trees in the wind (Adrian, 20 Dec 2026):** the points and lines of the vegetation move a little,
    a gentle sway, for more life in the view.
  - **No proximity arcs (Adrian, 20 Dec 2026):** the half-circle proximity alerts are dropped; only the sensors'
    warnings stay: the trees and the ground turning amber, then red, when the drone is too near.
  - **Lines green, not white (Adrian, 20 Dec 2026):** BOT-1's trees' lines another shade than the fill (a pale mint
    over the muted green-grey; not orange: orange is the animals' and the warnings').
  - **The quadcopter stays as it was (Adrian, 21 Dec 2026):** "on the quad we'll take the wind out, and the filled
    trees too... as before the wind: much smoother, and for what we need it is fine as it is": points, lines only on
    what it is about to hit, trees still. The wind and the filled trees are BOT-1's.
- **Close-up detail on the LiDAR (without loading the GPU):**
  - **90% of the flying at 100 to 400 m (for the low probes):** the best height, where the 4 m-a-pixel ground, the
    white houses and the green forest look clean; going down near the ground is only occasional (downloading a
    black box, a detailed scan).
  - **Key objects in wireframe / vector:** at the map's 5 to 10 points of interest (the probes' wrecks, parked
    cars, antennas, huts, fires), light models of glowing lines and points are placed (almost no rendering cost on
    integrated Intel).
  - **Local "High-Density Ping":** at low height, a scan raises the LiDAR's density of points only in a small cone
    / radius (about 30 m) in front of the probe, outlining the target object clearly.

---

## 3. The fleet, and how it is operated

- **The Mother Drone (above: a stratospheric solar glider, locked above the fog as a rule):**
  - It flies smoothly (cruising, wide orbits over the sea of clouds), with no VTOL.
  - *Lore / justification:* light solar wings that need the sun above the ceiling to recharge the batteries and
    keep the orbital link; under the ceiling it risks damage from turbulence and condensation (`SAFETY LOCK ·
    ALTITUDE FLOOR`).
  - Where it is matters tactically: it has to stay **within radio range** (line of sight over the crests) while you
    operate the drones below.
  - *The climax exception (`MANUAL OVERRIDE`):* at a desperate moment (probably near the end), the player can turn
    off the safety lock, switch **the Mother Drone to manual control** and take it down, at great risk, under the sea
    of clouds towards the ground (one way only / the highest stake).
  - *Her own part in the map (Adrian, 12 Dec):* from high up, over wide swaths, she maps the ground itself (the DEM,
    the contours, the basic roads: the schematic), starting from nothing, with her **synthetic-aperture radar
    (`SAR`)** in its wide-swath mode (about 10 to 30 m): it sees through the clouds the general things everywhere
    (the relief, forest and open ground, water, main roads, the built-up areas as `[UNRESOLVED STRUCTURE]`); the
    individual things are the small drones' LiDAR, at short range, under the fog.
  - *What she sees (Adrian, 13 Dec 2026):* she has no other vision than the camera in real light (the sky, the clouds,
    the sun) and the SAR: under her, in the 360 camera, the ground is strictly what her radar has scanned (the radar
    picture on the relief; black where not scanned yet).
    Both sights are hers, switched by the player (I): the camera first, then the SAR; in the SAR, the slopes her radar
    cannot see are dark (radar shadow).
  - *Each sensor its own window (Adrian, 14 Dec 2026):* the SAR and the LiDAR each have a window of their own on the
    station's desk, seen at the same time as the camera: the SAR's as a strip map (her way up, what she has scanned),
    whatever is flown; the LiDAR's as its 3D view from the camera's eye.
  - *One view at a time (Adrian, 15 Dec 2026):* "so that only one rendering appears on the screen at once". The
    drone's camera fills the screen with its HUD; one key (L) switches it to the drone's other sight and back (the
    Mother: her SAR; a quadcopter: its LiDAR). M: the 2.5D map, full screen, live, with its layers (SAR, forest,
    water...) and the final render; nothing else rendered while it is open. At the top, a button per drone: a click
    switches to it, each with its own HUD. (This replaces the LiDAR's own window; the SAR's strip map stays on the map.)
  - *No panels (Adrian, 15 Dec 2026):* "we don't do the buttons below any more... there will be no more panels...
    make the game lighter". The map's screen is the map alone, with its layers; the drones' bar says each drone's
    state.
  - *Taking a quadcopter back (Adrian, 14 Dec 2026):* the Mother comes down after it at the recovery: she descends
    to meet it, as low as her floor over the sea of fog (never into it), and the quadcopter climbs the rest; so a
    quadcopter sent deep under the fog must still climb from the fog's floor to its top to come home.
- **The Mother Drone's fleet: 6 specialised micro-drones (`2 + 2 + 2`, each with clear limits and its own part in
  rendering the map):**
  - **2 aeroplane drones (the fast cartographer: Layer 1, relief and forests):**
    - *On the map:* it quickly "develops" the base of the Blender render (`blender_terrain_only`: mountains, valleys,
      meadows, forests) and catches wide signals on the thermal/LiDAR. The villages and structures stay unclear
      (`[UNRESOLVED STRUCTURE]`).
    - *Limits:* it flies too fast and too high: it cannot hold a fixed point and cannot resolve buildings, caves or
      what hides under the trees.
    - **The first aeroplane drone is WING-1, small, agile and very fast** (Adrian, 21 Dec 2026: "let's make an agile
      and very fast drone that flies, has fixed wings and reaches high speeds"; his choices: dropped from the Mother,
      up to some 300 km/h, its camera and its LiDAR; then: "I want it to be able to do all the aerobatics an
      aerobatic plane can do"). J drops it from under the Mother and flies it; it flies on all three axes, as an
      aerobatic plane: the mouse is its stick (roll, pull and push, up to 9 g and -6 g), A D roll, the arrows pull,
      push and the rudder; loops, rolls, inverted flight, Immelmanns, split-Ss, hammerheads, knife-edge. Hands off
      it flies straight where it points, the right way up or upside down. Left to itself it circles where it is; J
      again: back aboard. By hand only, for now.
  - **2 quadcopter drones (precision and caves: Layer 2, buildings, villages and caves):**
    - *On the map:* flying on a fixed point (hover, a 360-degree gimbal), it "develops" the real buildings and
      villages (`blender_full`), the entrances of **caves**, the wrecks and the cut clearings; it scans bodies and
      stationary targets in detail.
    - *Limits:* slow, a short battery, sensitive to strong wind (Bucegi), and it cannot get under the forest's very
      dense crowns.
  - **2 wheeled ground drones / rovers (endurance and under the canopy: Layer 3, roads, under the forest, and
    evidence):**
    - *On the map:* it traces the real network of **passable roads** (with moved cars and barricades), reveals **what
      hides under the dense canopy** and **physically confirms** the signals, black boxes and relays (turning `?`
      into clear evidence on the map). No consumption when stationary, it works in strong wind (Bucegi) and between
      blocks of flats (Brasov), and it is quieter (it frightens the red silhouettes and the animals less).
    - *Limits:* very slow, and stopped by steep slopes and rocks: it depends on the Aeroplane and the Quadcopter to
      find it a free route first.
    - *Technical note (integrated Intel / scope):* no heavy wheel/suspension physics on the 4 m-a-pixel DEM:
      simple movement stuck to the ground and the roads (raycast / heightmap), built **after** the aeroplane and
      the quadcopter work flawlessly.
    - **The first ground drone is a biped robot, BOT-1, walked in the first person, a weapon in its hand**
      (Adrian, 18 Dec 2026: "how complex is it to make a biped robot that walks on the ground?", then "steps 1 and
      2... let's put a weapon in its hand too... and I want it first person"). Set down under the Mother, walked
      by W S A D and the mouse, quick on its feet (9 km/h walking, 25 running) and jumping high and far with Space,
      some 5 m up and 24 m ahead (Adrian, 19 Dec 2026: "walk a bit faster and be able to jump high into the air and go
      far ahead"); under the sea of fog it sees only by its LiDAR. Its legs step by IK; its weapon
      fires from the left button, 8 a second, at the ground and the trees: no practice targets (Adrian, 18 Dec
      2026: "don't put target practice any more... it's fine without"). Its LiDAR view is its own: every tree round
      it as white lines, seen farther than the quad's (Adrian: "seen farther than at the quad"). It is set down
      anywhere picked on the map (Adrian: "spawn it at different points of the map").
- **The limited stock at stake (`2 / 2`):** every drone lost really hurts (e.g. after the Supervisor detonates
  **Quadcopter #1** in the cave, the `HANGAR` shows **`1 / 2`**; a fallen drone becomes the source of the relay and
  of the sign **`3742?`**). *(The wrecks of Probes 1 to 44 stay on the ground as traces of the earlier
  operators.)*

---

## 4. The story's shape (the contrast: *Alien Planet* turning into *Severance* / *Oblivion*)

1. **Act I, the ecological routine (bio-indexing):** the mission seems calm and dull: you scan and index
   **plants / flora** and **animals (orange silhouettes)** in Sector 01 (officially evacuated, with no human
   presence). You get used to the Remote Desktop, the censored chat with your fellow operator and the quiet above
   and under the fog. The first small suspicious details appear: changes between missions seen on the
   LiDAR/thermal (a car moved, a new heat source) and a first red silhouette at the edge of the range, which the
   system classifies as **`ARTIFACT · SENSOR NOISE`**.
2. **Act II, the first red silhouette, and paranoia on the LiDAR:** you clearly discover the colour **RED**:
   living people (**children** among them, and the person in the cave) and bodies (`[CONFIDENTIAL]`). You escalate
   to the Supervisor: the **Hijack** follows, and `TARGET NEUTRALIZED · OPERATOR 3742`. The repeated moral game
   begins (you report the silhouettes, or hide them as "animal"); you find key wrecks of Probes 1 to 44 and
   decipher the signals in the fog.
3. **Act III, the truth, and an ending in two beats:** you understand the corporation's mechanism; your colleague
   in the chat breaks the AI filter (`"eu ma num"`, cut off midway) and saves the situation; the survivors from
   all the sectors appear together on the crest, and the fog lifts for one last real image, in colour.

---

## 5. The "Remote Desktop OS" interface, and corporate censorship

- **UI concept:** the menu and the console work as a **light Remote Desktop with windows** (movable, minimisable, a
  taskbar): `PROBE_FEED`, `SECTOR_MAP`, `ARCHIVE` (with a **comparison slider** between archive versions and a
  LiDAR overlay), `HANGAR/DIAGNOSTIC`, `SETTINGS`, and the **Chat** application.
- **Corporate psychological mechanics (minimal GPU cost, maximal impact):**
  - **The `TUTORIAL / TRAINING` button:** answers curtly **`"Your position does not require a tutorial"`**.
  - **`OP3741_NOTES.txt`, which changes:** the file left on the desktop by the post's former operator (`OP-3741`)
    holds at first only the basic commands. As you advance you discover hidden lines (white text on white, or
    hidden at the end): *"don't press Escalate"*, *"count the probes"*.
  - **The productivity score (`EFFICIENCY: 94%`):** it falls in real time when you do "unproductive" things
    (following a red silhouette, staying too long in the chat): the corporation punishes you exactly when you
    behave humanly.
  - **The logged pause screen:** when you pause the game the system counts coldly: **`UNSCHEDULED BREAK ·
    00:03:12 · logged`**.
  - **Automatic "wellbeing" messages:** cynical notifications like **`"Remember to hydrate, Operator 3742 💙"`**,
    sent right after traumatic scenes.
  - **The "Operator of the Month" banner:** shows on the desktop the colleague who "performed" best; later you
    learn he pressed `Escalate` on the most cases.
- **The sound policy (office quiet):**
  - **The ground and the drone 100% MUTE (`AUDIO FEED: NOT INSTALLED — COMPANY POLICY`):** the drone has no
    microphones on purpose, so the operator hears nothing uncomfortable from below (voices, screams, explosions).
  - **No ambient noise of servers or the station:** no music or background noise, only a few cold, sterile sounds
    of the OS and of Chat notifications (and perhaps a single audio payoff near the end).
  - **Sound comes last** (Adrian, 18 Dec 2026: "we'll work on sound at the end"): no sound work until the rest
    is done; ideas for it (the dive's wind, a ground-proximity beep, the rotors catching) wait for then, and must be
    weighed against the drone's muteness above.
- **The real local time, and the fixed-term contract (`ROTATION HOME: 14 days`):** the Remote Desktop's clock uses
  **the real local time of the player's PC**. The taskbar shows **`ROTATION HOME: 14 days`**: along the way it
  resets, is extended (*"due to operational needs"*) or becomes **`PENDING REVIEW`**, showing that nobody goes home
  any more.
- **Permanent surveillance:** the taskbar icon (`AUDIT_RECORDER · ACTIVE`) shows that everything is recorded; it
  turns red (`SUPERVISOR VIEWING SESSION`) at tense moments.
- **Corporate chat, and NPC operators:**
  - A list of fellow operators (`Online` / `Idle` / `Offline`), with a main recurring colleague (e.g.
    `Operator 3709`) with whom you can build a relationship during the flights.
  - **No free text:** the message box shows **`"Personal input is not required"`**: you communicate **only**
    through the suggestions the AI has approved.
  - **Conversation directions in corporate language:** a menu with fancy labels, e.g. **`[RAPPORT BUILDING /
    LEISURE]`**, **`[OPERATIONAL ALIGNMENT]`**: you try to get to know each other through sterile sentences
    approved by the AI.
  - **The final payoff (breaking the filter):** the colleague you grew attached to hacks the filter for a moment
    and sends you the first real human message, with typos: ***"nu e adevarat ce ne spun. eu ma num"*** ("what
    they tell us isn't true. my nam"): the link is cut exactly before the name (you learn it only at the end).
  - **`Request Supervisor` / `Escalate to Supervisor` buttons:** tickets with a queue, template answers, and
    consequences (colleagues who suddenly go `Offline` after an escalation).

---

## 6. Key missions, investigation mechanics, and moments on the LiDAR / thermal

- **The gameplay pillar: extraction from the present ("the Living Map"), and the forbidden comparison (`ARCHIVE`
  against the `LiDAR` / thermal):**
  - **Blind extraction from the present (what the Corporation wants):** the Corporation does not want you to compare
    with the past; it asks you strictly to extract a clean set of present-day data (the map starts with no houses,
    only the DEM and minimal roads). As you extract the data with the `2+2+2` fleet, the villages and the relief
    "bloom" into the Blender render (**`blender_terrain_only`**, then **`blender_full`**, then **the Rover's
    layer**), and you gradually notice clear evidence of active life at 4 m a pixel: **cars moved, barricades on the
    roads**, **clearings cut for firewood at the forest's edge** (20 m to 0 m), **improvised buildings and
    antennas**, and **warm houses and chimneys on the thermal**.
  - **The map that "develops" from the FPV (3 light layers):**
    1. *Developing 2D/DEM into Blender:* every area scanned with the drones blooms into the photorealistic Blender
       render (`AI SURFACE RECONSTRUCTION`), an immediate visual satisfaction after every flight.
    2. *The vector / UI layer:* although the corporation's software automatically "cleans" the people out of the
       beautiful reconstruction, every wreck, cave, orange fauna, red silhouette, barricade or heat source found on
       the LiDAR/thermal stays marked as a vector on the map, turning it into an investigation board. *(Optional:
       the system may sometimes try `ARCHIVE AUTO-SYNC: UNAUTHORIZED MARKER REMOVED`.)*
    3. *Pre-rendered masks / patches (only 3 to 5 key moments):* scanning the `[CLASSIFIED]` areas, or laying the
       old archive over it, "peels off" the lie directly on the Blender image.
  - **The forbidden comparison (`ARCHIVE v1.0` against the present / `v2.4`: a trailer moment):** precisely because
    you were not allowed to have old data, finding the archive **`ARCHIVE v1.0`** in secret (on a fallen probe, or
    in `OP3741_NOTES.txt`) and comparing it with a **slider** over the present / official map becomes a breach of
    the rules: it reveals **the Corporation's own compromising installations and traces** (e.g. a geo-engineering
    dispersal station in the mountains, a sealed quarantine point, or a failed evacuation site) retouched or covered
    with `[CLASSIFIED]`. *The image's beauty becomes the screen.*
- **The key scene: "the cave, and the Supervisor's hijack":**
  1. **The discovery:** following clues on the LiDAR you take the probe into a cave and find a living person (a
     **red stick figure**).
  2. **The escalation:** you are ordered to, or choose to, press **`Escalate to Supervisor`**.
  3. **The Remote Desktop hijack:** the Supervisor takes control (`INPUT LOCKED`: you no longer see the drone's
     feed).
  4. **Back to calm, and the blame in your name:** control returns, the probe in the cave is `OFFLINE`, and you
     are up at the **Mother Drone**. The admin override erases the takeover from the external audit and writes on
     your ID: **`TARGET NEUTRALIZED · OPERATOR 3742`** (*human-in-the-loop*).
  5. **The consequence (a free choice):** if you launch another probe and go back into the cave, you find **the
     earlier probe exploded (hot on the thermal)** and **the person dead (cold)**, realising that the Supervisor
     used your drone as a weapon.
- **The repeated moral mechanic (report or hide):**
  - Every red silhouette found can be **reported officially** or **hidden in the log as "animal"**.
  - The corporation makes random checks and audits: if it catches you, **`EFFICIENCY`** falls, penalty days are
    added to **`ROTATION HOME`**, **`SUPERVISOR VIEWING`** comes more often, and a cold notification of a cut in
    the O₂ allowance appears *(without complicating the game with a separate survival bar)*.
- **Story moments on the LiDAR and thermal (minimal GPU cost):**
  - **Early gaslighting (`ARTIFACT · SENSOR NOISE`):** the first red silhouette appears at the edge of the LiDAR's
    range and vanishes; the system classifies it as a sensor error.
  - **The children:** smaller red silhouettes (about 0.6 times) that move differently: no explanation in text,
    maximal emotional impact.
  - **A living world between missions (adapted to the LiDAR/thermal):** when you come back to a sector, details
    seen on the sensors have changed (a parked car moved to another road, a new barricade or path, a house's
    chimney turned **warm on the thermal**).
  - **The signal in the fog (thermal):** the survivors communicate by lighting fires in a repeating pattern (a
    code); deciphering it you learn of the meeting on the crest before the end.
  - **The recovered probe: the relay, and the sign `"3742?"`:** a probe you lose for lack of battery or by damage
    is recovered by the survivors. They read your call sign (`OP-3742`) off it and use it to build a relay for the
    ending. Later, instead of running from your drone, a red silhouette raises a hand beside a message of stones or
    fires visible on the LiDAR: **`3742?`**: they know you.
  - **The wrecks of Probes 1 to 44 (6 to 8 key wrecks on the map):** instead of 44 repetitive objects, 6 to 8 key
    wrecks found on the LiDAR have black boxes with the last 10 seconds of log; put in order, they tell the story
    of the earlier operators of this sector (up to `OP-3741`).
  - **Scanning bodies, and the data censored:** the personal fields appear as **`[CONFIDENTIAL]` / `[REDACTED]`**;
    only for people key to the story do real data appear.

---

## 7. The world's scale, and its zones (the final scope)

Instead of all of Romania, the map covers a compact but spectacular region, divided into **3 connected sectors /
zones** (loaded separately for performance on integrated Intel):

- **No real names in the game:** although the ground is rendered precisely after real places, the UI and the
  console show **no real names of towns or mountains**: the corporation uses only cold codes (`SECTOR 01` to `03`,
  `GRID-XX`). Curious players can discover for themselves that the places exist. **Not even on the map** (Adrian,
  20 Dec 2026: "we will have to take all the names off the map... I don't want us to have names of anything... let
  where the action happens be a mystery"): the AI's settlements carry no names, only their dots. And not in the
  game's files either (Adrian, 20 Dec 2026: "hide everything that can be hidden and delete everything that can be
  deleted"): no names, no source projects, no latitude or longitude in what ships (README: `tools/hide.py`).

1. **Sector 01 *(Piatra Craiului and Zarnesti)*:** limestone, caves, steep mountains, forests, small villages (the
   starting zone, and perhaps the Steam demo).
2. **Sector 02 *(Bucegi)*:** conglomerates, a high plateau, radio and weather relays, wind and high-altitude fog.
3. **Sector 03 *(Brasov: the Big City)*:** a strong psychological contrast: exploring on the LiDAR/thermal over a
   whole empty city, with blocks of flats, boulevards and infrastructure still running.

---

## 8. Planetary lore: climate geo-engineering (*cloud brightening*) and the sea of clouds *(decided)*

- **The real cause (100% aligned visually and scientifically):** a global **geo-engineering programme
  (*tropospheric / marine cloud brightening*)** injected condensation particles strictly into the low troposphere
  (below about 2 to 3 km) to reflect the sun, and got out of control. The result: a **global, dense, opaque sea of
  white / cream clouds** that covers the relief completely, leaving **the sky at 10 km perfectly blue and clear**,
  and below, a white-grey gloom with zero visibility (navigable only by LiDAR and thermal).
- **What Operator 3742 knows at the start (`[ORIGIN: RESTRICTED]`):** in the office manuals the origin and the
  corporation's responsibility are censored; the player puts the pieces together along the way and realises that
  the corporation / consortium itself set off the disaster.
- **Why you are in orbit although people still live on Earth *(the psychological mechanism: the key to the
  game)*:**
  - **1. Inhabited zones exist, but your home depends on the Corporation *(this settles the "Safe Sectors")*:** on
    the planet there are still **states, laws, a press and competition** (the real reason the Corporation fears a
    scandal and leaked evidence), but the Corporation controls the **residential enclaves, the rents and the work
    contracts** from which operators are recruited. Your place there when you come back depends 100% on obeying the
    corporation.
  - **2. The fixed-term contract (`ROTATION HOME: 14 days`):** the Corporation keeps its operators and its
    technology on the Orbital Station, outside the jurisdictions on Earth, so that they cannot talk. The countdown
    in the taskbar resets, is extended (*"due to operational needs"*) or goes to **`PENDING REVIEW`**: the player
    understands alone that nobody goes home any more.
  - **3. Why people and not AI (`human-in-the-loop` / "moral crumple zone": the scapegoat):** the Corporation could
    automate the drones completely, but legally it needs a human for the blame to fall on. After the hijack in the
    cave, the Supervisor's admin override **erases / blocks the record of the takeover in the external audit** and
    signs the action directly on your session's ID: **`TARGET NEUTRALIZED · OPERATOR 3742`**. Only in the **hidden
    raw telemetry** (which your colleague in the chat cracks near the end) does the proof remain that control was
    taken remotely. This also explains why the earlier operators of this sector (up to `OP-3741`) "disappeared"
    (scapegoats, used and thrown away).
  - **The trap in short:** *the Corporation keeps you up there so that you cannot talk, so that you need it, and so
    that the blame stays on you.*
- **The evacuation of the zones under the ceiling (Sectors 01 to 03):**
  - **Why they were evacuated (and why there are whole houses, bodies and survivors):** zero visibility collapsed
    supply, transport and farming, and in the deep valleys pockets of unbreathable air / long-term hypoxia appear.
    The quick evacuation explains the neatly parked cars; the bodies are those left without filters or transport,
    or eliminated by the Corporation; the survivors hold out in ventilated caves and buildings (where the air
    gradually becomes breathable again).
- **The lie, and the Corporation's secret:** everyone up there is told that **under the ceiling of fog no human can
  live any more**, only resistant flora and fauna (justifying the dull job of **bio-indexing**). In reality people
  were abandoned and survive below (caves, cities), and if this gets out, the corporation's monopoly and cover-up
  collapse.

---

## 9. An idea for the ending: "the rescue, and the moment on the crest" *(Gandalf on the hill)*

- **The feeling wanted:** when all seems lost (the last probe, a small group cornered in the valley, the system
  locked), a crescendo in two beats:
  1. **Beat 1, the colleague from the chat saves the situation:** the operator you socialised with all game (whose
     first message through the filter had been cut off brutally at *"nu e adevarat ce ne spun. eu ma num"*)
     suddenly reappears, brings out **the raw telemetry of the hijacks**, blocks the Supervisor's takeover, and at
     last says their real name.
  2. **Beat 2, the people on the crest (LiDAR):** right after, on the crest above the valley, **tens or hundreds of
     red stick figures** appear at once: the survivors of all 3 zones (Piatra Craiului, Bucegi, Brasov),
     who joined in secret through the fog (using, among other things, the relay built from your probe that fell
     earlier) and come down together, backed by the other operators back `ONLINE`.
- **How a handful of survivors beats a corporation in orbit (realistic logic):**
  - **The orbit is blind without the ground:** the station depends on the relays on the crests (Bucegi) and on the
    automatic drone base in Brasov; once the survivors occupy or physically disconnect them, the corporation loses
    its "hands" in the valley.
  - **The evidence leaked:** the corporation holds out only by secrecy; the operators up there and the survivors at
    the relay send to the press and the states of Earth's inhabited zones **the raw telemetry of the Supervisor's
    hijacks**, the bodies' records and the black boxes of Probes 1 to 44.
- **The moment "the Mother Drone comes down" (`MANUAL OVERRIDE`: to be defined exactly):** near the end, with no
  other option (out of small probes, or with the signal jammed), you turn off the altitude lock and **take the whole
  Mother Drone down by hand under the ceiling of clouds**, towards the ground and the crest, with the Corporation's
  alarms lit (`SOLAR INPUT: 0%`, `ALTITUDE VIOLATION`): either as a direct relay of last resort, or as a final
  sacrifice (landing / delivering the base and the evidence straight to the survivors).
- **The game's last image (the final visual payoff, and the supreme comparison):** after it all, the fog lifts a
  little, for the first and only time in the game, and the **optical camera** catches **a real render of the area
  as it is now, in colour** (smoke from the fires, the people on the crest as small dots), set right beside or over
  the corporation's falsified Archive. *(Technically: done from a middle height, or as a final photorealistic frame
  pre-rendered in Blender, for the best quality on integrated Intel; ideal also as "Before and Now" material for the
  Steam page.)*

---

## 10. Types of scientific mission (taxonomy and narrative role)

All 8 types of mission use **the same basic mechanics** (flying / driving, then a LiDAR/thermal scan, then the map
developed, then the log) and keep the rigorous tone of scientific remote sensing, letting the signs of human
habitation appear naturally along the way:

1. **Topographic mapping (`LIDAR DEM SURVEY`), *Aeroplane***
   - *Official purpose:* a purely scientific scan of the relief, erosion and landslides (**it develops the map's
     Layer 1: `blender_terrain_only`**). A clean introduction to flying and the LiDAR.
2. **Plant inventory and biomass (`CANOPY & FLORA INDEXING`), *Aeroplane + Rover***
   - *Official purpose:* going down into the fog to measure the canopy height and the forests' state in diffuse
     light.
   - *What appears along the way:* **the first signs of human habitation**: clearings freshly cut for firewood near
     the villages, paths cut under the canopy.
3. **Fauna census (`FAUNA BIO-CENSUS`), *Aeroplane + Quadcopter + Rover***
   - *Official purpose:* cataloguing the animals (**orange** silhouettes / thermal) to study the ecosystem.
   - *What appears along the way:* the first **red** silhouette (`ARTIFACT · SENSOR NOISE`), then **the children**,
     then the moral dilemma of hiding the people in the log as "fauna".
4. **Infrastructure audit (`STRUCTURAL INTEGRITY SCAN`), *Quadcopter***
   - *Official purpose:* checking the decay of the buildings, bridges, dams and evacuated villages (**it develops
     Layer 2: `blender_full`**).
   - *What appears along the way:* **clear signs of human habitation**: barricades, improvised antennas on barns,
     warm houses and chimneys on the thermal, inhabited caves, and bodies (`[CONFIDENTIAL]`).
5. **Atmospheric profile and fog sampling (`ATMOSPHERIC / AEROSOL SAMPLING`), *Aeroplane / Quadcopter / Rover***
   - *Official purpose:* going down in steps of height (e.g. 2,200 m, then 1,400 m, then 700 m) to measure the
     density of the aerosols, the humidity and the O₂/CO₂.
   - *What appears along the way:* the data from the ground prove scientifically that **the aerosols thin and the
     air becomes breathable again**, contradicting the Corporation's official report (`UNINHABITABLE`).
6. **Thermal anomaly detection (`THERMAL / GEOTHERMAL SURVEY`), *Aeroplane + Quadcopter***
   - *Official purpose:* identifying abnormal heat sources (underground and peat fires, hot springs).
   - *What appears along the way:* **the signal in the fog** (fires lit in a repeating code by survivors), hidden
     generators, and hot wrecks.
7. **Telemetry recovery and sensor maintenance (`SIGNAL & BLACK-BOX RECOVERY`), *Quadcopter + Rover***
   - *Official purpose:* locating the lost probes (6 to 8 key wrecks of the 1 to 44) and calibrating the relays
     (**the Rover traces Layer 3: roads and confirmed evidence**).
   - *What appears along the way:* the black boxes of the earlier operators (up to `OP-3741`), the old archive
     **`ARCHIVE v1.0`**, and the relay the survivors built.
8. **Geological mapping and soil analysis (`GEOLOGICAL / KARST & SOIL SURVEY`), *Quadcopter + Rover***
   - *Official purpose:* identifying the type of rock (limestone in Sector 01, conglomerates in Sector 02),
     detecting the voids underground (*karst voids*) and the chemical analysis of the soil.
   - *What appears along the way:* scanning the voids in the limestone leads naturally to **the discovery of the
     caves** (the cave of the hijack scene among them), and the Rover's soil analysis detects **synthetic aerosol
     residues** on the rock: the first scientific proof of the artificial geo-engineering.

## The final map's two qualities (Adrian, 17 Dec 2026)

The map tool renders the final map in two qualities: **light**, Cycles but strictly OSM's data and the 30 m relief,
no other data worked over, only the rocks' colours differing by their kind; and **full**, painted-map's realistic
look. Light's meadows in a greener palette of their own, not the satellite's colour (Adrian, 17 Dec 2026).

## Flying: by a click, or by hand (Adrian, 18 Dec 2026)

Both: "the option of a click and the drone moves, but also the manual option, to fly manually". A click on the map
sends a drone there on its own (it climbs, flies and keeps its distance from the ground and the trees by itself); a
key takes it by hand at any moment, and gives it back to the autopilot.
The autopilot plays safe (Adrian, 18 Dec 2026: "the autopilot prudent, by hand you can go in more dangerously"):
it keeps well clear of the ground and the crowns (40 m over the ground, 15 m over the trees), does not go under the
trees or into narrow gaps, so flying by hand is what gets you lower, closer and faster, at the risk of the drone; the
scan, the investigation and the choice stay the game, the flight their tool.
Flying by hand is earned (Adrian, 18 Dec 2026: "at the start the drones' part more automated, and after you do
more missions you get the possibility of switching to manual"): the first missions fly the drones by click alone;
flying by hand opens after a few missions done (a licence, a rating from the corporation). For now, while testing,
both stay open.
The keys (Adrian, 18 Dec 2026: "as in today's games"): the quadcopter W S its power, A D sideways, Space Ctrl up
and down, the mouse turning it where you look; the Mother + - her power, W A S D her way; I stops the engine (the
quadcopter's rotors: it dives), I again starts it.
The quadcopter's two modes (Adrian, 18 Dec 2026, on Claude's proposal): SURVEY, slow (65 km/h), its LiDAR scanning;
SPRINT, fast (144 km/h), no LiDAR; the battery drawn alike each second, so a km sprinted costs less and the looking
is where it goes. A click sends it sprinting; there, SURVEY.

## The radar's strip under the Mother (Adrian, 18 Dec 2026)

"Make the strip in the middle... I want it to be fun, not to add more mechanics": her radar scans a strip centred
under her, both sides at once, about 1.15 times her height over the ground wide (narrowed the same day, Adrian:
more passes needed; 3.5 km at 3000 m); fly over a place and it is scanned
(no side to choose, no gap under her: a licence, a radar with antennas on both sides). Why she does not grid the
sector by herself, as a real one would: it would not be fun. **The lore's reason (Adrian, 18 Dec 2026): a human to
blame.** She could; the corporation wants a human in the loop, so that when something is "lost" in the log there is
someone to blame: Operator 3742 signs every pass, every product, every entry (it ties to "Report or log as animal"
and to the Supervisor).

