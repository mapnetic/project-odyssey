# Project Odyssey

A post-apocalyptic exploration and survival game in the browser. Humanity lives in orbit; the player is the
coordinator of a field team that has landed on Earth with a mission: to cross Romania from west to east and reach the
sea. The player never moves the team's people directly. The team walks on its own, in real time, and the player
watches its beacons and radio and guides it with the tools the station has: orbital photos, the old maps from before
the fall, relief, and later weather and wind.

The maps are real places, drawn by the [painted-map](https://github.com/mapnetic/painted-map) engine as they would
look years after the people left (its diorama's decay option).

## Play

The easy way on Windows: put `odyssey.bat` in a new, empty folder (e.g. `Documents\odyssey`) and double-click it.
The first time it downloads the game; every time after, it updates it to the latest version and opens it in the
browser (it needs Git, as the poster studio does). Or open `game/index.html` in a browser yourself (nothing to
install, no server needed).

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
- For testing: `index.html?speed=300&render=20&photo=5` (the game 300 times faster, renders of 20 s, photographs of 5 s).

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
by default; `index.html?area=<name>` opens another).

## Notes

See [JOURNAL.md](JOURNAL.md): decisions, what was done, what is open. Read it first in every session.

Map data © OpenStreetMap contributors (ODbL); relief and colours contain modified Copernicus data; canopy height
© Meta and World Resources Institute (CC BY 4.0).
