# All of Magura, and the game from end to end (plan, 31 Dec 2026)

Adrian: "I want you to render all of Magura from scratch, and make the game end to end, without missions, only the mechanics working, everything we have talked
about till now." The order and the numbers are Claude's; the mechanics are those of STORY.md, sections 8, 18 and 21.

## 1. The render, from scratch

One version of painted-map (`decay-houses`) for everything, so that the grass, the trees and the houses agree everywhere.

**A demo: Magura alone, within 1 km of the village's middle** (Adrian: "do only Magura, it is enough for a demo", "yes, we stay at 1 km").

| What | Pieces | Time on the cloud's 4 cores |
|---|---|---|
| The map's data prepared again (it was not kept) | the whole | done, 17 min |
| The map as it is at the end, every house finished | 612 squares, 102 windows | about 21 h (measured: some 12.5 min a window; the whole map would take some 152 h) |
| The houses' other four stages, the middle 1 km2 | about 100 squares x 4 | about 14 h |

Beyond it the map stays as it is now; the demo's edge is a forest one cannot enter (Claude's proposal).
painted-map's style is `homes` ("Photo, clean houses", its studio's default): without it the houses come out with drawn walls and roofs.

The middle of the village first, then outwards; each batch packed, tried and pushed, so the game grows while it renders and a stop loses little.
The old squares stay in the game until new ones replace them.

## 2. The mechanics, in the order they are played

| | What | Now |
|---|---|---|
| 1 | The game begins at the **bunker**; one comes back to it for materials (and, when the battery is made real, to charge) | to make |
| 2 | The **forest** over the whole zone, natural clearings only; the machine wades through it slowly | in the game round six houses; to be spread |
| 3 | The round drones **open the old road** | works; roads have to join up from the bunker on |
| 4 | The **fast scout drone** flies along the road ahead and shows what is there | to make |
| 5 | The **census**: each house by the road scanned, how ruined it is; a map of what is known | to make |
| 6 | The corporation's **clearing plan**, parcel by parcel; the drones carry it out | felling works; the plan is to make |
| 7 | The operator chooses **which house is first**; materials brought, the ruin taken down, built in stages | stages work on six houses; materials to be tied to it |
| 8 | **Roads laid** with materials; on them the machine goes on its wheels | works |
| 9 | **Life comes back**: smoke, lit windows, birds | birds are there; the rest to make |
| 10 | What was done is **kept** when the game is closed; a new game | to make |

Each is shown to Adrian when it works, before the next.

## 3. Left out for now

Missions. The battery (infinite, Adrian). Damage from the trees ("perhaps, we'll see"). Morse, the LiDAR view, the trailer, antennas, vehicles that drive
themselves, night, the dam, Pestera and Sirnea.
