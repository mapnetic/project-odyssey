# The evacuation: a drive across the country (an idea, parked)

*Written down on 25 Dec 2026 and set aside the same day. Adrian: "write the idea down, but we stay with the drone
operator for now". Nothing here is being built. No name yet. Adrian's words are translated from Romanian; what is
marked "Claude" is Claude's view, to be argued with.*

## 1. The idea, in Adrian's words

"I also thought of a game... the plot with the fog stays... but you are a civilian and you have to evacuate the
zone... and you have a car... and you have to cross the country to reach your destination, and on the 2D map you see
the car winding along... you can turn onto any road you want and get to the destination... you make a fire, you sleep,
you explore houses..."

## 2. What it is

- You are a civilian, on the ground, as the fog comes.
- You have a car and a destination on the other side of the country.
- You travel on the 2D painted map: the car is seen winding along the real roads, and any road can be taken.
- You stop on the way: a fire, a night's sleep, a house to explore.

## 3. How it meets Odyssey

Same world, same fog, seen from below. The design bible has the event already (DESIGN.md, section 8): the zones under
the ceiling were evacuated in a hurry when zero visibility stopped supplies, transport and farming; in the deep
valleys the air turns bad; the cars were left neatly parked; some people never got out.

- (Claude) So this would be the days *before* Operator 3742: the drives whose parked cars, cold fires and searched
  houses the drones find later.
- Open: a game of its own, a prologue, or a mode of Odyssey.

## 4. A day on the road (Claude's proposal)

1. **Drive:** pick the road at each junction. Fuel runs down, roads are blocked, a forest road is a shortcut and a risk.
2. **Stop:** a village, a house: fuel, food, a map, sometimes somebody.
3. **Night:** a fire, sleep, the car mended, a page in the journal.
4. **The fog** rises behind and from the valleys, so the short road is not always the open one. High roads stay clear
   longest, and the passes matter.

## 5. What there is, and what is missing

| Needed | Today |
|---|---|
| The map to travel on | The painted tiles of the map tool (`harta.bat`), for small areas only |
| A whole country of it | Missing. A 1 km tile at 0.5 m a pixel takes about 10 minutes on Adrian's laptop: a corridor along a route, or a coarser map, not all of Romania |
| The roads | Their lines (Overture / OpenStreetMap), used to draw them |
| Turning at any junction | Missing: a network made from those lines (which road meets which, bridges that only cross) |
| The houses | Their real footprints, no interiors |
| Interiors to explore | Missing, and the largest work: a few kinds of Romanian house, varied |
| The fog | Odyssey's sea of fog has a fixed ceiling; one that advances over days is new |

## 6. If it is taken up: the first small proof (Claude)

One car on one rendered map: click a road, the car winds along it and stops at each junction to ask which way. No
fuel, no houses, no fog. If that alone is pleasant to watch, the idea holds.

## 7. Questions left open

- One long journey with an end, or a new route every time?
- Alone, or with somebody in the car?
- Houses in first person, or as small scenes over a picture?
- What waits at the destination, given what Odyssey says about the evacuation?
