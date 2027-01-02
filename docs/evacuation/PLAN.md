# All of Magura, and the game from end to end (plan, 31 Dec 2026)

Adrian: "I want you to render all of Magura from scratch, and make the game end to end, without missions, only the mechanics working, everything we have talked
about till now." The order and the numbers are Claude's; the mechanics are those of STORY.md, sections 8, 18 and 21.

## 1. The render, from scratch

One version of painted-map (`decay-houses`) for everything, so that the grass, the trees and the houses agree everywhere.

**A demo: Magura alone, within 1 km of the village's middle** (Adrian: "do only Magura, it is enough for a demo", "yes, we stay at 1 km").

| What | Pieces | Time on the cloud's 4 cores |
|---|---|---|
| The map's data prepared again (it was not kept) | the whole | done, 17 min |
| The map as it is at the end, every house finished | 612 squares, 102 windows | some 12 min a window. **408 squares are in the game (1 Jan)**, 1.6 km across the picture; the ring round them was stopped (Adrian: "do we have a decent zone for a demo now, so as not to render for nothing?") |
| The houses' other four stages, the middle 1 km2 | 240 houses, 112 squares in 27 windows, x 4 | the ruins first, being rendered (1 Jan), some 4 to 6 h a stage |
| ... and the rest of the rendered zone | 168 houses more, 21 windows x 4 | not decided |

Beyond it the map stays as it is now; the demo's edge is a forest one cannot enter (Claude's proposal).
painted-map's style is `homes` ("Photo, clean houses", its studio's default): without it the houses come out with drawn walls and roofs.

The middle of the village first, then outwards; each batch packed, tried and pushed, so the game grows while it renders and a stop loses little.
The old squares stay in the game until new ones replace them.

## 2. The mechanics, in the order they are played

| | What | Now |
|---|---|---|
| 1 | The journey begins on the old road from Zarnesti, 1 km from the village, no bunker for now; **while things are tried the game begins by the first parcels** (Adrian: "it takes me 100 years to test") | works; the far start with `--gate` |
| 2 | The **forest** over the whole zone, natural clearings only; the machine wades through it slowly | in the game round six houses; to be spread |
| 3 | The round drones **open the old road** | works; roads have to join up from the bunker on |
| 4 | The **fast scout drone** (Z) flies along the old roads, first where it has not been; 1500 m on a charge | works |
| 5 | The **census**: each house within 55 m of its way, how ruined it is; a map of what is known (Tab) | works; only the six houses have building stages |
| 6 | The corporation's **clearing plan** (P), parcels of 48 m numbered in their order; the round drones carry it out near the machine | works, on the 32 parcels of today's forest |
| 7 | The operator chooses **which house is first** (a click on the map): the plan is reckoned again from it; built in stages, only with materials on board | works on six houses; materials are put on board with B, brought from nowhere yet |
| 8 | **Roads laid** with materials; on them the machine goes on its wheels | works |
| 9 | **Life comes back**: smoke, lit windows, birds | smoke from finished houses, birds; lit windows wait for a night |
| 10 | What was done is **kept** when the game is closed (`user://magura.save`, every 15 s); a new game: Tab, then N twice | works |

Each is shown to Adrian when it works, before the next.

## 3. Left out for now

Missions. The battery (infinite, Adrian). Damage from the trees ("perhaps, we'll see"). Morse, the LiDAR view, the trailer, antennas, vehicles that drive
themselves, night, the dam, Pestera and Sirnea.

## 4. Next in the map tool (Adrian, 2 Jan 2027)

- **Every map in one list: made, 2 Jan 2027** (the village and the dam are hidden, not deleted): those that exist already too (the village, the dam, the ones made with the button): opened, deleted, made anew from nothing exactly where one wants.
  The village and the dam are in the game's repository, so there deleting has to mean more than a folder on one's own disk.
- **Woods where nobody walks: put off** (Adrian, the same day: "don't complicate it with that for now, we render everything end to end and see afterwards"). The idea, kept: on the final map there are zones no machine and no drone reaches: only forest there, made fast. Proposed: one draws on the map the zone that is
  walked; only that is rendered in Blender, the rest is filled with forest drawn without it, as round the dam (`tools/faraway.py`). The gain is in the rendering time and the space,
  not in the FPS, for the game reads only the squares around the machine. How much time: to be measured.
- **The map by tiles of 1 km, an unlimited number, each rendered by itself** ("I want to be able to do it by tiles"): made, 2 Jan 2027, tried on two small tiles; a whole kilometre and Windows still to be tried.
