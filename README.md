# Project Odyssey

A post-apocalyptic exploration and survival game in the browser. Humanity lives in orbit; the player is the
coordinator of a field team that has landed on Earth with a mission: to cross Romania from west to east and reach the
sea. The player never moves the team's people directly. The team walks on its own, in real time, and the player
watches its beacons and radio and guides it with the tools the station has: orbital photos, the old maps from before
the fall, relief, and later weather and wind.

The maps are real places, drawn by the [painted-map](https://github.com/mapnetic/painted-map) engine as they would
look years after the people left (its diorama's decay option).

## Play the prototype

The easy way on Windows: put `odyssey.bat` in a new, empty folder (e.g. `Documents\odyssey`) and double-click it.
The first time it downloads the game; every time after, it updates it to the latest version and opens it in the
browser (it needs Git, as the poster studio does). Or open `game/index.html` in a browser yourself (nothing to
install, no server needed).

- **Click the map:** the team walks there by the best way it finds (roads, meadows, woods, slopes; no way through
  water, walls or cliffs).
- **Click a place of the old map** (pharmacies, hospitals, hardware, industry, food shops, water, fuel): the team goes
  and searches it. What is left there is only known when it arrives, or by reading the orbital photo: is the roof
  still on?
- **Hold, Rest, Find team;** the clock: real time by default (the team walks as people walk, ~1.3 m/s on a road),
  2x or 5x at most, space pauses; the layers: the orbital photo, the terrain's
  difficulty, the old map's kinds of places.
- The first mission: one of the team is bleeding, and there is no medkit.
- **The areas** (the menu at the top left): Arad by the Mureș (the default) and Cluj's western edge, both at 30 years.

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
