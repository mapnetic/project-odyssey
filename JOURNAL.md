# Project Odyssey — journal

The running notes of the game: what was decided, what was done, what is open. Read this first in every new session,
then add to the log at the end of each one (newest last). Everything in this repository is in English; the
conversation may be in Romanian.

## What we are building

A **post-apocalyptic exploration and survival game in the browser**, set on real places: the maps come from the
painted-map engine (mapnetic/painted-map), rendered as they would look years after the people left.

## Decisions

| Date | Decision |
|------|----------|
| 1 Dec 2026 | The game is its own application, in its own private repository (this one); painted-map stays the map engine and only supplies the maps and their data. |
| 1 Dec 2026 | It runs in the browser (HTML and JavaScript): no install on the laptop, easy to put online later. |
| 1 Dec 2026 | Genre: exploration and survival. |
| 1 Dec 2026 | How the engine's diorama is used (a rendered picture as the map, or a real-time 3D scene) is not decided: a first prototype, then we choose. |
| 1 Dec 2026 | Small steps, one at a time; each step ends with something to play or look at. |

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

## Next step (proposed, not started)

Step 1, a playable prototype in one HTML page, opened straight in the browser:

- the map: the decayed diorama of Cluj's edge at 30 years, as a picture;
- a character moved with WASD, kept out of the water;
- the fallen and damaged houses as places to search: food, water, tools by chance;
- hunger and thirst falling with time; day and night darkening the map;
- a small script that takes the data from painted-map: the picture, the houses with their state, the water.

Open before starting: which branch the first commits go on (`main`, the repository being new, or `prototype`).

## Log

### 1 Dec 2026

- In painted-map, branch `decay`: the decay option built (decay.py; prep.py, houses3d.py, scene.py; the studio's
  Decay field; decay_compare.py and decay_compare.bat) and tried on two test projects over Cluj's edge (decay_cluj,
  decay_near) at 0 and 30 years. Pushed as a work-in-progress commit; the ROADMAP note added.
- Decided to build the game from scratch as its own application: browser, exploration and survival, this
  repository. This journal started.
