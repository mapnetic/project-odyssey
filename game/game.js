// Project Odyssey, prototype 1: the coordinator in orbit guides a field team over one area of the old world.
// The team walks on its own (the route found over the walking grid: roads, meadows, forests, slopes, water,
// buildings); the coordinator only gives orders (move there, search that place, hold, rest) and reads the team's
// beacons and radio in real time. The orbital photo is a decayed diorama rendered by painted-map; the old map's
// places (pharmacies, hardware, industry, food, water, fuel) come from OpenStreetMap, and what is left of them is
// only known when the team gets there (or by reading the photo: is the roof still on?).
'use strict';

const $ = id => document.getElementById(id);
// the map (map.js: an area's perspective photo, or the tiles' seamless orthographic map rendered as the team goes)
const MAP = window.MAP;
const WALK = MAP.walk;
const toPhoto = MAP.toPhoto, toWorld = MAP.toWorld, heightAt = MAP.heightAt;

// --- walking ---------------------------------------------------------------------------------------------------
const cellOf = (x, y) => [Math.floor((WALK.y1 - y) / WALK.cell), Math.floor((x - WALK.x0) / WALK.cell)];
const centre = (i, j) => [WALK.x0 + (j + 0.5) * WALK.cell, WALK.y1 - (i + 0.5) * WALK.cell];
const inGrid = (i, j) => i >= 0 && i < WALK.ny && j >= 0 && j < WALK.nx;
const costAt = (x, y) => { const [i, j] = cellOf(x, y); return inGrid(i, j) ? WALK.cost[i * WALK.nx + j] / WALK.scale : 0; };

function nearestOpen(i, j, maxR = 60) {        // the nearest cell one can stand on (rings outwards)
  if (inGrid(i, j) && WALK.cost[i * WALK.nx + j] > 0) return [i, j];
  for (let r = 1; r <= maxR; r++) {
    let best = null, bd = Infinity;
    for (let di = -r; di <= r; di++) for (let dj = -r; dj <= r; dj++) {
      if (Math.max(Math.abs(di), Math.abs(dj)) !== r) continue;
      const a = i + di, b = j + dj;
      if (inGrid(a, b) && WALK.cost[a * WALK.nx + b] > 0 && di * di + dj * dj < bd) { bd = di * di + dj * dj; best = [a, b]; }
    }
    if (best) return best;
  }
  return null;
}

class Heap {                                  // a binary min-heap of (key, value)
  constructor() { this.k = []; this.v = []; }
  push(key, val) {
    const k = this.k, v = this.v; let n = k.length; k.push(key); v.push(val);
    while (n > 0) { const p = (n - 1) >> 1; if (k[p] <= key) break; k[n] = k[p]; v[n] = v[p]; n = p; }
    k[n] = key; v[n] = val;
  }
  pop() {
    const k = this.k, v = this.v, top = v[0], lk = k.pop(), lv = v.pop(), len = k.length;
    if (len) {
      let n = 0;
      for (;;) {
        let c = 2 * n + 1; if (c >= len) break;
        if (c + 1 < len && k[c + 1] < k[c]) c++;
        if (k[c] >= lk) break;
        k[n] = k[c]; v[n] = v[c]; n = c;
      }
      k[n] = lk; v[n] = lv;
    }
    return top;
  }
  get size() { return this.k.length; }
}

function findPath(x0, y0, x1, y1) {            // A* over the walking grid (8 neighbours); world points, or null
  const s = nearestOpen(...cellOf(x0, y0)), t = nearestOpen(...cellOf(x1, y1));
  if (!s || !t) return null;
  const nx = WALK.nx, N = nx * WALK.ny, C = WALK.cost, sc = WALK.scale, cell = WALK.cell;
  const g = new Float32Array(N).fill(Infinity), from = new Int32Array(N).fill(-1), done = new Uint8Array(N);
  const S = s[0] * nx + s[1], T = t[0] * nx + t[1], ti = t[0], tj = t[1];
  const h = (i, j) => { const a = Math.abs(i - ti), b = Math.abs(j - tj); return cell * (Math.max(a, b) + 0.4142 * Math.min(a, b)); };
  const heap = new Heap();
  g[S] = 0; heap.push(h(s[0], s[1]), S);
  const DI = [-1, -1, -1, 0, 0, 1, 1, 1], DJ = [-1, 0, 1, -1, 1, -1, 0, 1];
  while (heap.size) {
    const k = heap.pop();
    if (done[k]) continue;
    done[k] = 1;
    if (k === T) break;
    const i = (k / nx) | 0, j = k - i * nx, ck = C[k];
    for (let n = 0; n < 8; n++) {
      const a = i + DI[n], b = j + DJ[n];
      if (a < 0 || b < 0 || a >= WALK.ny || b >= nx) continue;
      const q = a * nx + b, cq = C[q];
      if (!cq || done[q]) continue;
      if (DI[n] && DJ[n] && (!C[i * nx + b] || !C[a * nx + j])) continue;   // (no corner cutting past a wall)
      const ng = g[k] + (DI[n] && DJ[n] ? 1.4142 : 1) * cell * (ck + cq) / (2 * sc);
      if (ng < g[q]) { g[q] = ng; from[q] = k; heap.push(ng + h(a, b), q); }
    }
  }
  if (from[T] < 0 && S !== T) return null;
  const cells = [];
  for (let k = T; k !== -1; k = from[k]) cells.push(k);
  cells.reverse();
  const pts = cells.map(k => centre((k / nx) | 0, k % nx));
  pts[pts.length - 1] = [x1, y1].every(Number.isFinite) && costAt(x1, y1) > 0 ? [x1, y1] : pts[pts.length - 1];
  return smooth(pts);
}
function smooth(pts) {                         // the grid's stairs eased (moving averages; the ends kept)
  if (pts.length < 5) return pts;
  let p = pts;
  for (let it = 0; it < 2; it++) {
    const q = [p[0]];
    for (let k = 1; k < p.length - 1; k++) q.push([(p[k - 1][0] + 2 * p[k][0] + p[k + 1][0]) / 4, (p[k - 1][1] + 2 * p[k][1] + p[k + 1][1]) / 4]);
    q.push(p[p.length - 1]); p = q;
  }
  return p;
}
function withLengths(pts) {
  const out = [{ x: pts[0][0], y: pts[0][1], s: 0 }];
  for (let k = 1; k < pts.length; k++) {
    const a = out[k - 1], dx = pts[k][0] - a.x, dy = pts[k][1] - a.y;
    out.push({ x: pts[k][0], y: pts[k][1], s: a.s + Math.hypot(dx, dy) });
  }
  return out;
}
function pointAt(path, s) {
  if (s <= 0) return [path[0].x, path[0].y];
  const L = path[path.length - 1].s;
  if (s >= L) return [path[path.length - 1].x, path[path.length - 1].y];
  let lo = 0, hi = path.length - 1;
  while (hi - lo > 1) { const m = (lo + hi) >> 1; if (path[m].s <= s) lo = m; else hi = m; }
  const a = path[lo], b = path[hi], t = (s - a.s) / Math.max(b.s - a.s, 1e-6);
  return [a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t];
}

// --- the game's state ------------------------------------------------------------------------------------------
const WALK_MS = 1.3;                           // m/s on a good road, rested, by day
const DAY0 = 8 * 3600;                         // the landing at 08:00 of day 1
const SEARCH_S = { intact: 15 * 60, damaged: 25 * 60, collapsed: 40 * 60, 'open ground': 10 * 60 };
const FIND_P = { intact: 0.85, damaged: 0.55, collapsed: 0.15, 'open ground': 0.35 };
const STATE_SAYS = {
  intact: 'The building is standing, roof intact. Going in.',
  damaged: 'Roof half gone, rain has been getting in for years. Searching what is dry.',
  collapsed: 'Roof has caved in. Digging through the rubble, this will take a while.',
  'open ground': 'No building left standing here. Searching the area.',
};
const LOOT = {                                 // kind -> [supply, least, most]
  medical: ['medkits', 1, 3], tools: ['tools', 1, 2], food: ['food', 2, 6], water: ['water', 3, 10], fuel: ['fuel', 5, 20],
};
const WHAT = { pharmacy: 'pharmacy', hospital: 'hospital', clinic: 'clinic', doctors: 'doctor', dentist: 'dentist',
               hardware: 'hardware shop', doityourself: 'DIY store', car_repair: 'car repair', car_parts: 'car parts',
               trade: 'trade supplies', works: 'works', industrial: 'industrial zone', fuel: 'fuel station',
               supermarket: 'supermarket', convenience: 'corner shop', greengrocer: 'greengrocer', bakery: 'bakery',
               butcher: 'butcher', general: 'general store', drinking_water: 'drinking water', water_point: 'water point',
               water_tower: 'water tower', water_well: 'well', spring: 'spring', laboratory: 'medical laboratory',
               physiotherapist: 'physiotherapy', optometrist: 'optician', blood_donation: 'blood bank',
               rehabilitation: 'rehabilitation clinic', alternative: 'clinic' };
const COLOURS = { medical: '#ff5d6c', tools: '#ffb347', food: '#b6e36b', water: '#5cc8ff', fuel: '#d78cff' };

const G = {
  t: DAY0, speed: 1, over: false,               // (1: real time, the default; 2x and 5x at most)
  team: {
    x: MAP.landing.x, y: MAP.landing.y, path: null, s: 0, order: null, state: 'landed', timer: 0, resumeAfterRest: false,
    trail: [[MAP.landing.x, MAP.landing.y]],
  },
  members: [
    { call: 'VEGA', role: 'scout', health: 100, fatigue: 10, lag: 0 },
    { call: 'OKAFOR', role: 'medic', health: 100, fatigue: 10, lag: 6 },
    { call: 'IONESCU', role: 'mechanic', health: 100, fatigue: 10, lag: 12 },
    { call: 'LIND', role: 'engineer', health: 55, fatigue: 25, lag: 18, bleeding: true },
  ],
  supplies: { food: 8, water: 10, medkits: 0, tools: 0, fuel: 0 },
  places: MAP.places.map((p, k) => ({ ...p, id: k, searched: false })),
  layers: { photo: true, terrain: false, places: { medical: true, tools: true, food: false, water: false, fuel: false } },
};
for (const m of G.members) { m.x = G.team.x + (Math.random() - 0.5) * 6; m.y = G.team.y + (Math.random() - 0.5) * 6; }

// --- field photographs ------------------------------------------------------------------------------------------
// The photographer (the scout) photographs from where the team stands, the way the coordinator clicks: a render from
// the ground's level (painted-map's ground_photo.py), sent up after the render's time. In the prototype only at the
// camera spots, where the photographs were rendered beforehand (data/<map>/photos.js); a render client will make them
// anywhere.
const PHOTOS = window.PHOTOS || [];
const PHOTO_SPOT_M = 60;                       // m: the team this near a camera spot can photograph there
const SHOOT_S = 120;                           // game seconds the photographer takes to frame and shoot
const PHOTO_SEND_S = +(new URLSearchParams(location.search).get('photo') || 90);   // real seconds the render takes
const SPOTS = [...new Map(PHOTOS.map(p => [p.x + '_' + p.y, p])).values()];
G.photos = []; G.pending = []; G.aim = false; G.mouse = null;
const compass = b => ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][Math.round((((b % 360) + 360) % 360) / 45) % 8];
const sectorOf = (x, y) => window.TILESET ? `${Math.floor(x / TILESET.S)}/${Math.floor(y / TILESET.S)}` : '';
function nearPlace(x, y, r = 80) {
  let best = null, bd = r;
  for (const p of G.places) { const d = Math.hypot(p.x - x, p.y - y); if (d < bd) { bd = d; best = p; } }
  return best;
}
function aim() {
  if (G.over) return;
  if (!PHOTOS.length) { radio('No camera link on this map.', 'team', 'alert'); return; }
  G.aim = !G.aim;
  $('btn-photo').classList.toggle('aim', G.aim);
}
function shoot(bearing) {
  const T = G.team, cam = G.members.find(m => m.role === 'scout' && m.health > 0) || G.members.find(m => m.health > 0);
  radio(`Photograph facing ${compass(bearing)}.`, 'ops', 'ops');
  let spot = null, bd = Infinity;
  for (const p of SPOTS) { const d = Math.hypot(p.x - T.x, p.y - T.y); if (d < bd) { bd = d; spot = p; } }
  if (!spot || bd > PHOTO_SPOT_M) {
    radio(`${cam.call}: picture taken, but it will not go up from here. (Prototype: photographs only at the camera spots on the map.)`, 'team', 'alert');
    return;
  }
  const diff = p => Math.abs(((p.bearing - bearing) % 360 + 540) % 360 - 180);
  const photo = PHOTOS.filter(p => p.x === spot.x && p.y === spot.y).sort((a, b) => diff(a) - diff(b))[0];
  T.shot = { photo, by: cam.call, resume: T.state === 'moving' ? 'moving' : 'holding' };
  T.state = 'photographing'; T.timer = SHOOT_S;
  radio(`${cam.call}: framing it, facing ${compass(photo.bearing)}.`);
}
function shot() {                              // the picture taken: on its way up (the render's time)
  const T = G.team, sh = T.shot;
  G.pending.push({ ...sh, t: G.t, due: performance.now() / 1000 + PHOTO_SEND_S, t0: performance.now() / 1000 });
  radio(`${sh.by}: picture taken, sending it up. It takes a few minutes.`);
  T.state = sh.resume === 'moving' && T.path ? 'moving' : 'holding'; T.shot = null;
}
function received(p) {
  G.photos.push(p);
  radio(`Photograph from ${p.by} received: facing ${compass(p.photo.bearing)}, sector ${sectorOf(p.photo.x, p.photo.y)}.`, 'ops', 'ops');
  const img = document.createElement('img');
  img.src = 'data/' + MAP.name + '/' + p.photo.file; img.title = caption(p);
  img.addEventListener('click', () => view(p));
  $('gallery').append(img); $('gallery-box').hidden = false;
  view(p);
}
function caption(p) {
  const pl = nearPlace(p.photo.x, p.photo.y);
  return `${p.by} · ${clock(p.t)} · sector ${sectorOf(p.photo.x, p.photo.y)} · facing ${compass(p.photo.bearing)} (${Math.round(p.photo.bearing)}°)`
    + (pl ? ` · by the ${WHAT[pl.what] || pl.what}${pl.name ? ' ' + pl.name : ''}` : '');
}
function view(p) {
  $('viewer-img').src = 'data/' + MAP.name + '/' + p.photo.file;
  $('viewer-cap').textContent = caption(p) + '   (click to close)';
  $('viewer').hidden = false;
}

function hash01(a, b) {
  let h = Math.imul(a | 0, 73856093) ^ Math.imul(b | 0, 19349663);
  h ^= h >>> 13; h = Math.imul(h, 1274126177); h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
function clock(t) {
  const d = Math.floor(t / 86400) + 1, s = t % 86400;
  return `Day ${d}  ${String(Math.floor(s / 3600)).padStart(2, '0')}:${String(Math.floor(s / 60) % 60).padStart(2, '0')}`;
}
function daylight(t) {                         // 0 night .. 1 day (dawn 05:30-07:00, dusk 19:30-21:00)
  const h = (t % 86400) / 3600;
  const ss = (a, b, x) => { const u = Math.min(Math.max((x - a) / (b - a), 0), 1); return u * u * (3 - 2 * u); };
  return ss(5.5, 7, h) * (1 - ss(19.5, 21, h));
}

// --- the radio -------------------------------------------------------------------------------------------------
function radio(text, who = 'team', cls = 'team') {
  const el = document.createElement('div');
  el.className = cls;
  el.innerHTML = `<span class="t">${clock(G.t)}</span>  ${who === 'team' ? '<b>FIELD</b>' : who === 'ops' ? '<b>ORBIT</b>' : ''} ${text}`;
  $('radio').append(el);
  $('radio').scrollTop = $('radio').scrollHeight;
}

// --- orders ----------------------------------------------------------------------------------------------------
function order(kind, x, y, place = null) {
  if (G.over) return;
  const path = findPath(G.team.x, G.team.y, x, y);
  if (!path) { radio('Orbit, we see no way through to there. Water, walls or cliffs.', 'team', 'alert'); return; }
  G.team.path = withLengths(path);
  G.team.s = 0;
  MAP.route(path);
  G.team.order = { kind, x, y, place };
  if (G.team.state !== 'resting') G.team.state = 'moving';
  else G.team.resumeAfterRest = true;
  const km = (G.team.path[G.team.path.length - 1].s / 1000).toFixed(1);
  if (kind === 'search') radio(`Search the ${WHAT[place.what] || place.what}${place.name ? ' "' + place.name + '"' : ''}, ${km} km by the best way.`, 'ops', 'ops');
  else radio(`Move to the marked point, ${km} km by the best way.`, 'ops', 'ops');
  radio(G.team.state === 'resting' ? 'Copy. We move out once we have rested.' : 'Copy, on our way.');
}
function hold() {
  if (G.over) return;
  G.team.path = null; G.team.order = null; G.team.state = 'holding'; MAP.route(null);
  radio('Hold your position.', 'ops', 'ops'); radio('Holding.');
}
function rest() {
  if (G.over) return;
  G.team.state = 'resting'; G.team.resumeAfterRest = !!G.team.order;
  radio('Make camp and rest.', 'ops', 'ops'); radio('Setting up camp.');
}

// --- the simulation --------------------------------------------------------------------------------------------
function teamFactor() {                        // how fast the team goes, besides the ground
  const fat = Math.max(...G.members.filter(m => m.health > 0).map(m => m.fatigue));
  let f = 1 - 0.45 * fat / 100;
  if (G.members.some(m => m.health > 0 && m.bleeding)) f *= 0.7;
  if (daylight(G.t) < 0.3) f *= 0.6;
  if (G.supplies.water <= 0) f *= 0.8;
  return f;
}
function step(dt) {
  if (G.over) return;
  G.t += dt;
  const T = G.team, alive = G.members.filter(m => m.health > 0);
  // food and water: a day's ration and two litres each a day, taken a little at a time
  const need = alive.length * dt / 86400;
  G.supplies.food = Math.max(0, G.supplies.food - need);
  G.supplies.water = Math.max(0, G.supplies.water - 2 * need);
  for (const m of alive) {
    if (m.bleeding) m.health -= dt / 300;                     // (a point every 5 minutes)
    else if (m.health < 100 && G.supplies.water > 0 && G.supplies.food > 0) m.health = Math.min(100, m.health + dt / 1800);
    if (G.supplies.water <= 0) m.health -= dt / 2400;
    if (m.health <= 0) {
      m.health = 0;
      radio(`${m.call} is gone.`, 'team', 'bad');
      if (m.bleeding) { G.over = true; radio('Mission failed: the medical supplies did not reach the team in time.', 'ops', 'bad'); }
    }
  }
  // a medic and a medkit: the bleeding stopped
  const medic = alive.find(m => m.role === 'medic');
  const hurt = alive.find(m => m.bleeding);
  if (hurt && medic && G.supplies.medkits >= 1 && T.state !== 'treating') {
    T.prev = T.state; T.state = 'treating'; T.timer = 10 * 60;
    radio(`${medic.call} is treating ${hurt.call}.`);
  }
  if (T.state === 'treating') {
    T.timer -= dt;
    if (!hurt || !medic) { T.state = T.path ? 'moving' : 'holding'; return; }
    if (T.timer <= 0) {
      G.supplies.medkits -= 1; hurt.bleeding = false; hurt.health = Math.min(100, hurt.health + 20);
      radio(`${hurt.call} is stable. Bleeding stopped.`, 'team', 'ops');
      radio('Mission update: the team is out of danger. Explore the area freely: food, water and tools are still short.', 'ops', 'ops');
      $('mission').textContent = 'Explore. Keep the team fed, watered and rested.';
      T.state = T.path ? 'moving' : 'holding';
    }
    rested(dt, 0.5);
    return;
  }
  if (T.state === 'moving' && T.path) {
    const c = Math.max(costAt(T.x, T.y), 1);
    const v = WALK_MS / c * teamFactor();
    T.s = Math.min(T.s + v * dt, T.path[T.path.length - 1].s);
    [T.x, T.y] = pointAt(T.path, T.s);
    const last = T.trail[T.trail.length - 1];
    if (Math.hypot(T.x - last[0], T.y - last[1]) > 15) T.trail.push([T.x, T.y]);
    for (const m of alive) m.fatigue = Math.min(100, m.fatigue + dt * c * 100 / (7 * 3600));
    if (alive.some(m => m.fatigue >= 95)) {
      T.state = 'resting'; T.resumeAfterRest = true;
      radio('We are spent. Making camp, we go on once rested.', 'team', 'alert');
    } else if (T.s >= T.path[T.path.length - 1].s - 0.01) arrive();
  } else if (T.state === 'resting') {
    rested(dt, 1);
    if (alive.every(m => m.fatigue <= 25)) {
      if (T.resumeAfterRest && T.path) { T.state = 'moving'; radio('Rested. Moving on.'); }
      else { T.state = 'holding'; radio('Rested and ready.'); }
      T.resumeAfterRest = false;
    }
  } else if (T.state === 'searching') {
    rested(dt, 0.2);
    T.timer -= dt;
    if (T.timer <= 0) searched();
  } else if (T.state === 'photographing') {
    rested(dt, 0.3);
    T.timer -= dt;
    if (T.timer <= 0) shot();
  } else rested(dt, 0.4);
}
function rested(dt, k) {
  for (const m of G.members) if (m.health > 0) m.fatigue = Math.max(0, m.fatigue - k * dt * 100 / (4 * 3600));
}
function arrive() {
  const T = G.team, o = T.order;
  T.path = null;
  if (o && o.kind === 'search') {
    const p = o.place;
    if (p.searched) { radio('Already been through here. Nothing left.'); T.state = 'holding'; T.order = null; return; }
    radio(`At the ${WHAT[p.what] || p.what}. ${STATE_SAYS[p.state] || STATE_SAYS['open ground']}`);
    T.state = 'searching'; T.timer = SEARCH_S[p.state] || SEARCH_S['open ground'];
  } else {
    radio(`At the point. Ground height ${Math.round(heightAt(T.x, T.y))} m. Awaiting orders.`);
    T.state = 'holding'; T.order = null;
  }
}
function searched() {
  const T = G.team, p = T.order.place;
  p.searched = true;
  const r = hash01(Math.round(p.x * 10), Math.round(p.y * 10)), r2 = hash01(Math.round(p.y * 10), Math.round(p.x * 10) + 7);
  const [what, lo, hi] = LOOT[p.kind];
  if (r < (FIND_P[p.state] ?? 0.35)) {
    const n = lo + Math.floor(r2 * (hi - lo + 1));
    G.supplies[what] += n;
    radio(`Found ${n} ${what === 'water' || what === 'fuel' ? 'litres of ' + what : what}.`, 'team', 'ops');
  } else {
    radio(p.state === 'collapsed' ? 'Nothing we can reach under the rubble.' : 'Picked clean, or ruined. Nothing usable.', 'team', 'alert');
  }
  T.state = 'holding'; T.order = null;
}

// --- drawing ---------------------------------------------------------------------------------------------------
const cv = $('map'), ctx = cv.getContext('2d');
const V = { s: 1, ox: 0, oy: 0, fit: 1 };
let hover = null;
const B = MAP.bounds, BW = B.X1 - B.X0, BH = B.Y1 - B.Y0;

function resize() {
  const dpr = window.devicePixelRatio || 1;
  cv.width = innerWidth * dpr; cv.height = innerHeight * dpr;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  V.fit = MAP.kind === 'tiles' ? Math.min(innerWidth / BW, innerHeight / BH) : Math.max(innerWidth / BW, innerHeight / BH);
  if (V.s < V.fit) { V.s = V.fit; }
  clampView();
}
const PAN_MARGIN = { left: 250, right: 320, top: 20, bottom: 190 };   // (the photo's edges may come out from under the panels)
function clampView() {
  const W = BW * V.s, H = BH * V.s, M = PAN_MARGIN;
  const lo = innerWidth - W - M.right - B.X0 * V.s, hi = M.left - B.X0 * V.s;
  V.ox = lo > hi ? (lo + hi) / 2 : Math.min(hi, Math.max(lo, V.ox));
  const lo2 = innerHeight - H - M.bottom - B.Y0 * V.s, hi2 = M.top - B.Y0 * V.s;
  V.oy = lo2 > hi2 ? (lo2 + hi2) / 2 : Math.min(hi2, Math.max(lo2, V.oy));
}
const toScreen = (p) => [p[0] * V.s + V.ox, p[1] * V.s + V.oy];
const fromScreen = (x, y) => [(x - V.ox) / V.s, (y - V.oy) / V.s];
function centreOn(x, y) {
  const p = toPhoto(x, y); if (!p) return;
  V.ox = (innerWidth + PAN_MARGIN.left - PAN_MARGIN.right) / 2 - p[0] * V.s;   // (the middle of the free space)
  V.oy = (innerHeight + PAN_MARGIN.top - PAN_MARGIN.bottom) / 2 - p[1] * V.s; clampView();
}

function draw() {
  ctx.fillStyle = '#050807'; ctx.fillRect(0, 0, innerWidth, innerHeight);
  ctx.save(); ctx.translate(V.ox, V.oy); ctx.scale(V.s, V.s);
  MAP.drawBase(ctx, G.layers.photo);
  const dl = daylight(G.t);                    // the night over the map
  if (G.layers.photo && dl < 1) { ctx.fillStyle = `rgba(4,10,30,${0.62 * (1 - dl)})`; ctx.fillRect(B.X0, B.Y0, BW, BH); }
  if (G.layers.terrain) MAP.drawTerrain(ctx);
  ctx.restore();

  // the route and the target
  const T = G.team;
  if (T.path) {
    ctx.setLineDash([6, 5]); ctx.strokeStyle = 'rgba(127,224,168,0.9)'; ctx.lineWidth = 2; ctx.beginPath();
    let on = false;
    for (let k = 0; k < T.path.length; k++) {
      if (T.path[k].s < T.s) continue;
      const p = toPhoto(T.path[k].x, T.path[k].y); if (!p) { on = false; continue; }
      const q = toScreen(p); on ? ctx.lineTo(...q) : ctx.moveTo(...q); on = true;
    }
    ctx.stroke(); ctx.setLineDash([]);
  }
  if (T.order) {
    const p = toPhoto(T.order.x, T.order.y);
    if (p) { const [x, y] = toScreen(p); ctx.strokeStyle = '#7fe0a8'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(x - 8, y); ctx.lineTo(x + 8, y); ctx.moveTo(x, y - 8); ctx.lineTo(x, y + 8); ctx.stroke(); }
  }
  // the old map's places
  for (const pl of G.places) {
    if (!G.layers.places[pl.kind]) continue;
    const p = toPhoto(pl.x, pl.y); if (!p) continue;
    const [x, y] = toScreen(p);
    if (x < -10 || y < -10 || x > innerWidth + 10 || y > innerHeight + 10) continue;
    ctx.beginPath(); ctx.arc(x, y, hover === pl ? 7 : 5, 0, 7);
    if (pl.searched) { ctx.strokeStyle = COLOURS[pl.kind]; ctx.lineWidth = 2; ctx.stroke(); }
    else { ctx.fillStyle = COLOURS[pl.kind]; ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.lineWidth = 1; ctx.stroke(); }
  }
  // the camera spots, the photographs taken (a wedge their way), and the aim while choosing a direction
  if (G.layers.spots) for (const p of SPOTS) {
    const q = toPhoto(p.x, p.y); if (!q) continue;
    const [x, y] = toScreen(q);
    ctx.fillStyle = 'rgba(10,15,13,0.8)'; ctx.fillRect(x - 8, y - 6, 16, 12);
    ctx.strokeStyle = '#e8f2ec'; ctx.lineWidth = 1.5; ctx.strokeRect(x - 7, y - 5, 14, 10);
    ctx.beginPath(); ctx.arc(x, y, 3, 0, 7); ctx.stroke();
  }
  for (const p of G.photos) {
    const q = toPhoto(p.photo.x, p.photo.y); if (!q) continue;
    const [x, y] = toScreen(q), b = p.photo.bearing * Math.PI / 180, h = (p.photo.hfov || 60) * Math.PI / 360, r = 40;
    ctx.fillStyle = 'rgba(232,242,236,0.18)'; ctx.beginPath(); ctx.moveTo(x, y);
    ctx.lineTo(x + r * Math.sin(b - h), y - r * Math.cos(b - h)); ctx.lineTo(x + r * Math.sin(b + h), y - r * Math.cos(b + h));
    ctx.closePath(); ctx.fill();
  }
  if (G.aim && G.mouse) {
    const q = toPhoto(T.x, T.y);
    if (q) {
      const [x, y] = toScreen(q), [mx, my] = G.mouse, b = Math.atan2(mx - x, -(my - y)), h = Math.PI / 6, r = 120;
      ctx.fillStyle = 'rgba(255,207,90,0.18)'; ctx.strokeStyle = 'rgba(255,207,90,0.9)'; ctx.lineWidth = 1.5;
      ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + r * Math.sin(b - h), y - r * Math.cos(b - h));
      ctx.lineTo(x + r * Math.sin(b + h), y - r * Math.cos(b + h)); ctx.closePath(); ctx.fill(); ctx.stroke();
    }
  }
  // the trail and the beacons (always seen: they are radio beacons, not people in the photo)
  ctx.fillStyle = 'rgba(127,224,168,0.5)';
  for (const tp of T.trail) { const p = toPhoto(...tp); if (p) { const [x, y] = toScreen(p); ctx.fillRect(x - 1, y - 1, 2, 2); } }
  const pulse = (performance.now() / 1000) % 1.6 / 1.6, labels = [];
  ctx.font = '10px ui-monospace, Consolas, monospace';
  for (const m of G.members) {
    const p = toPhoto(m.x, m.y); if (!p) continue;
    const [x, y] = toScreen(p);
    let ly = y;                                // (the labels stacked where the beacons are close)
    while (labels.some(l => Math.abs(l[0] - x) < 70 && Math.abs(l[1] - ly) < 13)) ly += 13;
    labels.push([x, ly]);
    const col = m.health <= 0 ? '#777' : m.bleeding ? '#ff6b5a' : '#7fe0a8';
    if (m.health > 0) { ctx.strokeStyle = col; ctx.globalAlpha = 1 - pulse; ctx.lineWidth = 1.5;
      ctx.beginPath(); ctx.arc(x, y, 4 + 14 * pulse, 0, 7); ctx.stroke(); ctx.globalAlpha = 1; }
    ctx.fillStyle = col; ctx.beginPath(); ctx.arc(x, y, 3.5, 0, 7); ctx.fill();
    if (ly !== y) { ctx.strokeStyle = 'rgba(255,255,255,0.35)'; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(x + 3, y); ctx.lineTo(x + 6, ly); ctx.stroke(); }
    ctx.fillStyle = 'rgba(0,0,0,0.6)'; ctx.fillRect(x + 6, ly - 7, ctx.measureText(m.call).width + 6, 13);
    ctx.fillStyle = col; ctx.fillText(m.call, x + 9, ly + 3);
  }
}

// --- the panels ------------------------------------------------------------------------------------------------
const STATE_TEXT = { landed: 'landed, awaiting orders', moving: 'moving', holding: 'holding', resting: 'resting in camp',
                     searching: 'searching', treating: 'treating the wounded', photographing: 'photographing' };
function eta() {
  const T = G.team; if (!T.path) return null;
  let t = 0;
  for (let k = 1; k < T.path.length; k++) {
    if (T.path[k].s <= T.s) continue;
    const a = T.path[k - 1], b = T.path[k], len = b.s - Math.max(a.s, T.s);
    t += len * Math.max(costAt(b.x, b.y), 1) / WALK_MS;
  }
  return t / teamFactor();
}
function panels() {
  $('clock').textContent = clock(G.t) + (daylight(G.t) < 0.3 ? '  night' : '');
  const bar = (v, col) => `<div class="bar"><i style="width:${Math.max(0, Math.min(100, v))}%;background:${col}"></i></div>`;
  $('team').innerHTML = G.members.map(m => `<div class="member"><div class="nm"><span>${m.call}</span><span class="st">${m.role}${m.bleeding ? ', bleeding' : ''}${m.health <= 0 ? ', lost' : ''}</span></div>
    ${bar(m.health, m.health > 50 ? '#7fe0a8' : m.health > 25 ? '#ffcf5a' : '#ff6b5a')}${bar(m.fatigue, '#5cc8ff')}</div>`).join('');
  const S = G.supplies;
  $('supplies').innerHTML = `Food ${S.food.toFixed(1)} days · Water ${S.water.toFixed(1)} L<br>Medkits ${S.medkits} · Tools ${S.tools} · Fuel ${S.fuel} L`;
  const T = G.team, e = eta();
  let o = `Team: ${STATE_TEXT[T.state] || T.state}`;
  if (T.state === 'searching' || T.state === 'treating' || T.state === 'photographing') o += `, ${Math.ceil(T.timer / 60)} min left`;
  for (const q of G.pending) o += `<br>Photograph on its way up: ${Math.min(99, Math.floor(100 * (performance.now() / 1000 - q.t0) / PHOTO_SEND_S))}%`;
  if (T.path) o += `<br>${((T.path[T.path.length - 1].s - T.s) / 1000).toFixed(2)} km to go, about ${Math.round(e / 60)} min`;
  o += `<br>Ground ${Math.round(heightAt(T.x, T.y))} m · ${groundName(costAt(T.x, T.y))}`;
  const ms = MAP.status();
  $('order').innerHTML = o + (ms ? `<div class="mapstatus">${ms}</div>` : '');
}
function groundName(c) {
  return c === 0 ? 'no way' : c < 1.3 ? 'road' : c < 2 ? 'open ground' : c < 3 ? 'rough: woods or slope' : 'very rough';
}

// --- input -----------------------------------------------------------------------------------------------------
let drag = null;
cv.addEventListener('mousedown', e => { drag = { x: e.clientX, y: e.clientY, ox: V.ox, oy: V.oy, moved: false }; });
addEventListener('mouseup', e => {
  if (!drag) return;
  const was = drag; drag = null;
  if (was.moved || e.target !== cv) return;
  if (G.aim) {                                 // the photograph's direction: from the team towards the click, on the ground
    const w = toWorld(...fromScreen(e.clientX, e.clientY));
    G.aim = false; $('btn-photo').classList.remove('aim');
    if (w) shoot((Math.atan2(w[0] - G.team.x, w[1] - G.team.y) * 180 / Math.PI + 360) % 360);
    return;
  }
  const pl = placeAt(e.clientX, e.clientY);
  if (pl) { order('search', pl.x, pl.y, pl); return; }
  const w = toWorld(...fromScreen(e.clientX, e.clientY));
  if (w) order('move', w[0], w[1]);
});
cv.addEventListener('mousemove', e => {
  G.mouse = [e.clientX, e.clientY];
  if (drag) {
    if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 4) drag.moved = true;
    if (drag.moved) { V.ox = drag.ox + e.clientX - drag.x; V.oy = drag.oy + e.clientY - drag.y; clampView(); }
  }
  hover = placeAt(e.clientX, e.clientY);
  const tip = $('tip');
  if (hover) {
    tip.style.display = 'block'; tip.style.left = (e.clientX + 14) + 'px'; tip.style.top = (e.clientY + 10) + 'px';
    tip.innerHTML = `<b>${hover.name || (WHAT[hover.what] || hover.what)}</b><br>${WHAT[hover.what] || hover.what} · old map${hover.searched ? '<br>searched' : ''}<br><span style="color:#8fa69a">click: send the team to search it</span>`;
  } else tip.style.display = 'none';
});
cv.addEventListener('wheel', e => {
  e.preventDefault();
  const [px, py] = fromScreen(e.clientX, e.clientY);
  V.s = Math.min(Math.max(V.s * Math.exp(-e.deltaY * 0.0015), V.fit), 8);
  V.ox = e.clientX - px * V.s; V.oy = e.clientY - py * V.s; clampView();
}, { passive: false });
cv.addEventListener('contextmenu', e => e.preventDefault());
function placeAt(sx, sy) {
  let best = null, bd = 9 * 9;
  for (const pl of G.places) {
    if (!G.layers.places[pl.kind]) continue;
    const p = toPhoto(pl.x, pl.y); if (!p) continue;
    const [x, y] = toScreen(p), d = (x - sx) ** 2 + (y - sy) ** 2;
    if (d < bd) { bd = d; best = pl; }
  }
  return best;
}
document.querySelectorAll('#speed button').forEach(b => b.addEventListener('click', () => setSpeed(+b.dataset.speed)));
function setSpeed(s) {
  G.speed = s;
  document.querySelectorAll('#speed button').forEach(b => b.classList.toggle('on', +b.dataset.speed === s));
}
let lastSpeed = 1;
addEventListener('keydown', e => {
  if (e.code === 'Space') { e.preventDefault(); if (G.speed) { lastSpeed = G.speed; setSpeed(0); } else setSpeed(lastSpeed); }
  if (e.code === 'Escape') { $('viewer').hidden = true; G.aim = false; $('btn-photo').classList.remove('aim'); }
});
$('lyr-photo').addEventListener('change', e => { G.layers.photo = e.target.checked; });
G.layers.spots = true;
$('lyr-spots').addEventListener('change', e => { G.layers.spots = e.target.checked; });
$('btn-photo').addEventListener('click', aim);
$('viewer').addEventListener('click', () => { $('viewer').hidden = true; });
if (!PHOTOS.length) $('lyr-spots').parentElement.hidden = true;
$('lyr-terrain').addEventListener('change', e => { G.layers.terrain = e.target.checked; });
document.querySelectorAll('.lyr-place').forEach(c => c.addEventListener('change', () => { G.layers.places[c.value] = c.checked; }));
$('btn-hold').addEventListener('click', hold);
$('btn-rest').addEventListener('click', rest);
$('btn-center').addEventListener('click', () => centreOn(G.team.x, G.team.y));
addEventListener('resize', resize);
for (const a of window.AREAS) {               // the areas: another one reloads the page with it
  const o = document.createElement('option'); o.value = a.name; o.textContent = a.title; o.selected = a.name === MAP.name;
  $('area').append(o);
}
$('area').addEventListener('change', e => { location.search = '?area=' + encodeURIComponent(e.target.value); });

// --- the loop --------------------------------------------------------------------------------------------------
function follow(dt) {                          // each beacon after the team's leader, its place in the file
  const T = G.team;
  G.members.forEach((m, k) => {
    if (m.health <= 0) return;
    let tx, ty;
    if (T.path && T.state === 'moving') [tx, ty] = pointAt(T.path, T.s - m.lag);
    else { const a = k * 1.7; tx = T.x + Math.cos(a) * (k ? 4 : 0); ty = T.y + Math.sin(a) * (k ? 4 : 0); }
    const f = Math.min(1, dt * 0.8);
    m.x += (tx - m.x) * f; m.y += (ty - m.y) * f;
  });
}
let last = performance.now();
function frame(now) {
  const real = Math.min((now - last) / 1000, 0.1); last = now;
  let gdt = real * G.speed;
  while (gdt > 0) { const d = Math.min(gdt, 5); step(d); gdt -= d; }
  MAP.tick(real, G.team);
  for (const q of G.pending.filter(q => performance.now() / 1000 >= q.due)) { G.pending.splice(G.pending.indexOf(q), 1); received(q); }
  follow(real * Math.max(G.speed, 1));
  draw(); panels();
  requestAnimationFrame(frame);
}
$('credit').textContent = MAP.credit + ' · Orbital photos: painted-map diorama, ' + MAP.years + ' years after.';
$('mission').textContent = 'LIND is bleeding. Find medical supplies before it is too late.';
resize();
MAP.onReady(() => {
  V.s = MAP.kind === 'tiles' ? Math.max(V.fit, Math.min(innerWidth, innerHeight) / (MAP.bounds.X1 - MAP.bounds.X0) * 3 * 0.8) : V.fit * 1.6;
  centreOn(G.team.x, G.team.y);
}, (text, cls = 'ops') => radio(text, 'ops', cls));
radio('Touchdown. Team of four on the ground, all beacons live.');
radio('LIND took a bad cut on landing, bleeding. We have no medkits. Orbit, where do we find some?', 'team', 'alert');
requestAnimationFrame(frame);
