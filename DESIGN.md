# Project Odyssey / Operator 3742: Game Design Bible

> A living design and story document: the final decisions and the approved ideas, kept apart from the technical
> side (README.md) and from the discussion that led to them (JOURNAL.md). Adrian's; this version of 12 Dec 2026
> replaces the earlier one (Operator 14) whole. Written in Romanian and translated here; in-game text is kept as
> written. The appendix at the end is Claude's, not Adrian's: what the game already has of it.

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
  - **The map / 3D panorama (progressive "developing" from 2D/DEM to Blender: a pillar of investigation and of
    reward):** the map starts as a cold **2D / DEM schematic in an OSM style** (contour lines, roads, flat
    patches of vegetation and settlements). As you scan areas low down with the LiDAR, the scanned patches
    **"develop" into the photorealistic Blender render** (done ultra-cheaply with 2 textures and a 2D reveal mask,
    almost no cost on the GPU).
    - *Scientific and narrative justification (`AI SURFACE RECONSTRUCTION · LIDAR + ARCHIVE ALBEDO`):* the
      station's software combines the LiDAR geometry you scanned with the colours from the pre-fog archive to
      reconstruct the clear image; but the corporation's algorithm automatically "smooths" away and hides human,
      compromising traces from the reconstruction!
    - *Starting pace (Steam):* the first scan takes under **30 to 60 s** (or a small circle is already developed
      at the start), so the player sees at once how superb the render is and wants to uncover the whole valley;
      2 or 3 suspicious areas stay locked as **`[CLASSIFIED]`**. It starts with **1 or 2 cardinal angles** per
      sector, with pre-rendered masks only for **3 to 5 key story moments**.
  - **The optical camera (above: the infinite sea of clouds, and the gradient of the descent):** no 3D terrain is
    rendered at all out of the clouds. Above the ceiling you see only an **infinite, clean sea of clouds** under a
    deep blue sky (altitude about 10 km). As you go down through the buffer zone (about 50 to 150 m) and sink into
    the fog, the light falls realistically with height: **bright white above, cold grey in the middle, very dark
    grey / heavy gloom at the ground, black in caves** (visibility about 0, forcing the switch to LiDAR/thermal).
  - **The LiDAR camera (below: geometry and navigation):** the only way to see the relief, the forests, the
    buildings, the caves, the wrecks and the bodies through the fog.
  - **The thermal camera (below: heat and life):** a complementary mode, very light on the GPU; through the fog it
    shows heat sources (animals, living people, generators, freshly exploded engines and wrecks), against the
    **cold bodies** (seen only on the LiDAR).
- **How life is shown (minimal rendering, maximal impact):**
  - **Animals:** **orange vector** silhouettes / skeletons (deer, wolves, bears, birds) in the LiDAR layer, warm on
    the thermal.
  - **People:** **red vector** silhouettes / stick figures in the LiDAR layer; warm on the thermal if alive, cold
    if dead.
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

- **The Mother Drone (above: a stratospheric solar glider; it never goes below the fog):**
  - It flies smoothly (cruising, wide orbits over the sea of clouds), with no VTOL.
  - *Lore / justification:* light solar wings that need the sun above the ceiling to recharge the batteries and
    keep the orbital link; under the ceiling it would be destroyed by turbulence and condensation.
  - Where it is matters tactically: it has to stay **within radio range** (line of sight over the crests) while you
    operate the drones below.
- **The Mother Drone's fleet: 6 specialised micro-drones (`2 + 2 + 2`, all with LiDAR and thermal below):**
  - **2 aeroplane drones (fast cartographers):** high speed and long endurance, ideal to **"develop" large patches
    of the map quickly** (2D/DEM to Blender) and to catch wide signals on the thermal/LiDAR; but they **cannot hold
    a fixed point** and cannot do fine stationary scans.
  - **2 quadcopter drones (precision and caves):** slower, with a shorter battery, but **the only ones that can
    hold a fixed point (hover)**, go into **caves** and scan bodies, wrecks or stationary targets in detail (a
    360-degree gimbal).
  - **2 wheeled ground drones / rovers (endurance, and under the canopy):**
    - **A distinct role:** no consumption when stationary (you can watch on the LiDAR/thermal without the pressure
      of hovering), they work in strong wind (Bucegi) and under dense crowns or between blocks of flats (Brasov),
      they are quieter (they frighten the red silhouettes and the animals less) and can get physically close to
      relays and wrecks.
    - *Technical note (integrated Intel / scope):* no heavy wheel/suspension physics on the 4 m-a-pixel DEM:
      simple movement stuck to the ground and the roads (raycast / heightmap), built **after** the aeroplane and
      the quadcopter work flawlessly.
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

- **The gameplay pillar: investigation by discrepancies (`ARCHIVE` against the `LiDAR` / thermal), and the living
  map:**
  - **The villages stay on the map; how people live in them is hidden:** everyone knows the settlements exist (the
    fog is recent); the corporation marks them officially **`DEPOPULATED / ZERO ACTIVITY`**. The player compares
    **the clear Blender Archive** with the **LiDAR and thermal** and marks the clear evidence of active life at 4 m
    a pixel: **cars moved, barricades on the roads**, **clearings cut for firewood at the forest's edge** (20 m to
    0 m), **improvised buildings and antennas**, and **warm houses and chimneys on the thermal**.
  - **The map that "develops" from the FPV (the progression loop: 3 light layers):**
    1. *Developing 2D/DEM into Blender:* the map starts flat (DEM/OSM), and every area scanned with the probe
       blooms into the photorealistic Blender render (by a 2D mask: `AI SURFACE RECONSTRUCTION`), an immediate
       visual satisfaction after every flight.
    2. *The vector / UI layer:* although the corporation's software automatically "cleans" the people out of the
       beautiful reconstruction, every wreck, cave, orange fauna, red silhouette, barricade or heat source found on
       the LiDAR/thermal stays marked as a vector on the map, turning it into an investigation board. *(Optional:
       the system may sometimes try `ARCHIVE AUTO-SYNC: UNAUTHORIZED MARKER REMOVED`.)*
    3. *Pre-rendered masks / patches (only 3 to 5 key moments):* scanning the `[CLASSIFIED]` areas, or comparing
       with old archives, "peels off" the lie directly on the Blender image.
  - **The corporation erases its own traces (`ARCHIVE v1.0` against `v2.4`: a trailer moment):** the player finds
    an old version of the archive (on a fallen probe, or in `OP3741_NOTES.txt`) and compares it with a **slider**
    over the official version: not erased villages, but **the Corporation's own compromising installations and
    traces** (e.g. a geo-engineering dispersal station in the mountains, a sealed quarantine point, or a failed
    evacuation site) retouched or covered with `[CLASSIFIED]` in `v2.4`. *The image's beauty becomes the screen.*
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

Instead of all of Romania, the map covers a large but manageable region, divided into **4 connected sectors /
zones** (loaded separately for performance on integrated Intel):

- **No real names in the game:** although the ground is rendered precisely after real places, the UI and the
  console show **no real names of towns or mountains**: the corporation uses only cold codes (`SECTOR 01` to `04`,
  `GRID-XX`). Curious players can discover for themselves that the places exist.

1. **Sector 01 *(Piatra Craiului and Zarnesti)*:** steep mountains, forests, small villages, caves (the starting
   zone, and perhaps the Steam demo).
2. **Sector 02 *(Bucegi)*:** a high plateau, radio and weather relays, wind and high-altitude fog.
3. **Sector 03 *(Fagaras)*:** massive crests, alpine roads, deep valleys.
4. **Sector 04 *(Brasov: the Big City)*:** a strong psychological contrast: exploring on the LiDAR over a whole
   empty city, with blocks of flats, boulevards and infrastructure still running.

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
- **The evacuation of the zones under the ceiling (Sectors 01 to 04):**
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
     red stick figures** appear at once: the survivors of all the zones (Piatra Craiului, Bucegi, Fagaras, Brasov),
     who joined in secret through the fog (using, among other things, the relay built from your probe that fell
     earlier) and come down together, backed by the other operators back `ONLINE`.
- **How a handful of survivors beats a corporation in orbit (realistic logic):**
  - **The orbit is blind without the ground:** the station depends on the relays on the crests (Bucegi) and on the
    automatic drone base in Brasov; once the survivors occupy or physically disconnect them, the corporation loses
    its "hands" in the valley.
  - **The evidence leaked:** the corporation holds out only by secrecy; the operators up there and the survivors at
    the relay send to the press and the states of Earth's inhabited zones **the raw telemetry of the Supervisor's
    hijacks**, the bodies' records and the black boxes of Probes 1 to 44.
- **The game's last image (the final visual payoff, and the supreme comparison):** after it all, the fog lifts a
  little, for the first and only time in the game, and the **optical camera** catches **a real render of the area
  as it is now, in colour** (smoke from the fires, the people on the crest as small dots), set right beside or over
  the corporation's falsified Archive. *(Technically: done from a middle height, or as a final photorealistic frame
  pre-rendered in Blender, for the best quality on integrated Intel; ideal also as "Before and Now" material for the
  Steam page.)*

---

## Appendix: what the game already has of it (Claude's notes, 12 Dec 2026)

Not part of Adrian's text: only what is built and agrees with it, with the section it belongs to. Where the game
differs from the bible it is not listed here (it is in JOURNAL.md, "The bible of 12 Dec 2026", for Adrian to
decide).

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
