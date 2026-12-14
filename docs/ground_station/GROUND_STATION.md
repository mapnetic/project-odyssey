# The ground station: what the player sees (research, 14 Dec 2026)

Adrian (14 Dec 2026): "on the whole... how would the display of a pilot flying one drone, or several, look? Do an
investigation, look for sources and make something coherent and rooted in reality. Don't forget that practically
everything is on a remote desktop, so the windows can be interactive, move... Research how someone sitting at a
computer and controlling drones from afar would look. Even if you have to delete everything done with the display, it
doesn't matter, it doesn't look spectacular... do it all from zero, checking as many sources as possible, so it looks
practical and cool." Before that: "a squarer design, like Windows has... corporate, colder, calculated."

The mockup: `mockup_v1.png` (pictures from the game; not yet in it).

## What the real ones are like

- **Military, one aircraft (MQ-9 Reaper).** Two seats side by side, the pilot and the sensor operator. The older
  stations had four screens a person; the Block 50 "Advanced Cockpit" has six 24-inch touchscreens in two rows of three:
  the top three a wide synthetic-vision view (the terrain drawn from a database, the nose camera fused in, the flight
  instruments over it, the middle one as a head-up display), the bottom centre a touch **moving map and mission
  planning**. Most missions mean watching five or six screens of data at once.
- **Military, several aircraft (AFRL's Vigilant Spirit Control Station).** A research station for one operator
  supervising several UAVs: a **tactical situation display** (the map), a **vehicle status display**, route planning,
  and a **timeline** of each vehicle's next minutes. NASA's studies with it: one pilot for three aircraft raises the
  workload considerably; the interface decides how far it goes.
- **Studies of one operator, many vehicles (Cummings, MIT).** The problem is where attention goes. What helps: a
  colour-coded **timeline of every vehicle's next 15 minutes** beside the map (MAUVE), predicting busy moments before
  they come; help shown where the problem is (local), not summaries over everything; one operator can hold 4 or 5
  vehicles, up to about 12 when they fly themselves and are only supervised.
- **Civil, open source (QGroundControl).** A map and the video, swapped with a click; the video window can be torn off
  and moved and resized like any window; an instrument panel of pages (telemetry, camera, health).
- **Civil, from the cloud (DJI FlightHub 2, Skydio Remote Ops).** In the browser, from anywhere: the drones on a map,
  live feeds in a grid of 1, 4, 9 or 16, a "virtual cockpit" flown by mouse and keyboard, one screen for every drone at
  every site.
- **Swarms (Anduril Lattice, Auterion).** The operator gives intent (the area, the task) and authorises; the software
  splits it among the vehicles. One operator, many drones: supervising, not flying each.
- **The video's data (MISB ST 0601, STANAG 4609).** Every frame carries where the aircraft is, where the sensor looks,
  the slant range, the frame's centre: the ground station draws the **sensor footprint on the map** and moves the
  sensor from the video or the map. TAK (ATAK, WinTAK) shows the video half screen beside the 3D map.
- **SAR.** A radar picture is a strip beside the flight path (stripmap); shown flat, scrolled, its contrast adjustable.
- **Control rooms (ISA-101, "high-performance HMI").** Grey by default; **colour only for what is abnormal** (amber a
  caution, red a warning), always with a shape and a word too; numbers where they are needed, not decorations.

## What follows for the game

1. **A desktop at a distance.** The player is at a computer far away: a thin remote-session bar on top (the station,
   the latency, the hour), a taskbar below (the windows, saved layouts: survey, descent, map only).
2. **Windows, square, that move.** Each a title bar (its name, its source, a few toggles), moved, resized, snapped to
   the others, torn off, minimised to the taskbar. Grey, thin lines, one blue for what is selected.
3. **The map in the middle.** Everything on it: the Mother and her heading, the SAR swath, the route's legs and
   waypoints, each quadcopter with its camera's footprint and the line of its link, what is to be checked (POI), the
   scanned ground. The map is where the player decides.
4. **The fleet.** One card per drone: its mode (auto, manual, docked), height, speed, link, battery or fuel and how
   long it lasts. Six slots (the fleet is 2 + 2 + 2); the empty ones dim.
5. **The feeds.** The Mother's EO 360 camera, her SAR, each quadcopter's LiDAR or camera: each in its own window, the
   data in its corners (where, how high, where it looks, how far), no fighter's HUD. A small horizon ladder at most.
6. **The timeline.** Each drone's next 15 minutes: the Mother's survey legs, when the AI's products are ready, when a
   quadcopter must come back (its battery), the fog and the light.
7. **Alerts.** A list, the newest first, with time; amber a caution, red a warning, a triangle and words; acknowledged
   with a click.
8. **The cost on a laptop.** Each 3D feed draws the world again: small windows at a lower rate (10 to 15 a second, as
   real feeds often are), the map and the lists in 2D, cheap.

## Sources

- MQ-9 ground station: [AIN, 2017](https://oldain.ainonline.com/aviation-news/defense/2017-07-03/general-atomics-rolls-out-improved-ground-station-reaper),
  [GA-ASI, Advanced Cockpit at Farnborough](https://www.ga.com/ga-asi-demonstrates-advanced-cockpit-gcs-at-farnborough),
  [Military.com, 2014](https://www.military.com/defensetech/2014/07/17/general-atomics-unveils-enhanced-drone-cockpit),
  [AFCENT, a Reaper pilot](https://www.afcent.af.mil/News/Article/1672028/leading-into-the-future),
  [USAF fact sheet](https://www.af.mil/About-Us/Fact-Sheets/Display/Article/104470/mq-9-reaper/)
- Vigilant Spirit: [AFRL report ADA606578](https://apps.dtic.mil/sti/pdfs/ADA606578.pdf),
  [AFRL report ADA622648](https://apps.dtic.mil/sti/pdfs/ADA622648.pdf),
  [NASA, 1:N detect and avoid](https://ntrs.nasa.gov/api/citations/20190027572/downloads/20190027572.pdf),
  [Military Embedded Systems](https://militaryembedded.com/news/air-force-shares-uav-software-with-focus-on-improved-humanmachine-interface/)
- One operator, many vehicles: [MIT HAL2008-02](https://dspace.mit.edu/bitstream/1721.1/46737/1/HAL2008_02.pdf),
  [Cummings and Mitchell](https://dspace.mit.edu/bitstream/1721.1/90289/1/CummingsMitchell_AST06.pdf),
  [Frontiers in Psychology, 2016](https://www.frontiersin.org/articles/10.3389/fpsyg.2016.00568/pdf),
  [NATO RTO-TR-HFM-170](https://www.sto.nato.int/publications/STO%20Technical%20Reports/RTO-TR-HFM-170/$$TR-HFM-170-ALL.pdf),
  [ARL review](https://apps.dtic.mil/sti/pdfs/ADA499739.pdf)
- QGroundControl: [Fly View](https://docs.qgroundcontrol.com/master/en/qgc-user-guide/fly_view/fly_view.html)
- DJI FlightHub 2: [16 feeds](https://enterprise-insights.dji.com/blog/flighthub-2-new-functions),
  [Virtual Cockpit](https://enterprise-insights.dji.com/blog/dji-flighthub-2-virtual-cockpit-now-available?hsLang=en),
  [live flight controls](https://enterprise-insights.dji.com/blog/dji-dock-live-flight-control)
- Skydio: [Remote Ops](https://www.skydio.com/resources/datasheets/remote-ops),
  [Remote Flight Deck in a browser](https://www.skydio.com/blog/skydio-unveils-ability-to-remotely-fly-x10-drone-from-a-browser-anywhere-with-5g-connection)
- Swarms: [Anduril Lattice for Mission Autonomy](https://breakingdefense.com/2023/05/andurils-new-tech-could-allow-single-operator-to-control-hundreds-of-autonomous-systems/),
  [Auterion, one operator](https://auterion.com/auterion-global-first-drone-swarm-live-fire/)
- Video metadata and the map: [Skydio on MISB 0601 footprints](https://www.skydio.com/blog/can-an-organic-drone-deliver-isr-precise-enough-for-sensor-to-decision-actions),
  [Lockheed Martin mGCS guide](https://www.lockheedmartin.com/content/dam/lockheed-martin/rms/documents/cdl/mGCSCapabilitiesGuide-2013.pdf),
  [NWCG on ATAK video](https://fsapps.nwcg.gov/nirops/docs/upload/11b_Redacted_ATAK_TFRSAC_Presentation.pdf),
  [TAK, military](https://tak.gov/solutions/military)
- Synthetic vision for UAV stations: [NASA](https://ntrs.nasa.gov/api/citations/20100035163/downloads/20100035163.pdf),
  [TU Delft](https://repository.tudelft.nl/file/File_3806c4b3-a658-4851-a666-e755473ac728)
- SAR: [ICEYE product guide](https://sar.iceye.com/5.1/productguide/products/)
- Control rooms: [ISA-101 contents](https://www.isa.org/documents/d/isa-public/isa-101-01-toc),
  [Control.com, Going Gray](https://control.com/technical-articles/going-gray/)
- Ukraine (multi-feed on a map): [Militarytimes, 2026](https://www.militarytimes.com/unmanned/2026/02/09/ukraine-seeks-god-mode-with-new-control-app-for-drone-war/),
  [Delta](https://cepa.org/article/the-heart-of-war-ukraines-key-battlefield-system/)
