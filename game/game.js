// Project Odyssey: the coordinator in orbit guides a field team across the old world. The team walks on its own, in
// real time (its route found over the walking grid); the coordinator gives orders (move, search a place, take a
// cache, hold, rest, photograph; shift+click queues them), reads the beacons and the radio, and uses the station's
// tools: the orbital photos (painted-map's decayed diorama, tile by tile as the team goes), the old map from before
// the fall (roads, water, buildings, woods, names, the places: pharmacies, shops, water...), field photographs.
// The game goes on while the player is away (saved in the browser; caught up on return, with a report).
// Chapter 1: stop the bleeding, stock up, march east to the drop zone.
'use strict';

const $ = id => document.getElementById(id);
const QS = new URLSearchParams(location.search);
const MAP = window.MAP, WALK = MAP.walk;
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
// A* over the walking grid (8 neighbours); its arrays kept between searches, only the cells touched reset
const A_N = WALK.nx * WALK.ny;
const A_g = new Float32Array(A_N).fill(Infinity), A_from = new Int32Array(A_N).fill(-1), A_done = new Uint8Array(A_N);
let A_touched = [];
function findPath(x0, y0, x1, y1) {            // world points [[x, y], ...], or null
  const s = nearestOpen(...cellOf(x0, y0)), t = nearestOpen(...cellOf(x1, y1));
  if (!s || !t) return null;
  for (const k of A_touched) { A_g[k] = Infinity; A_from[k] = -1; A_done[k] = 0; }
  A_touched = [];
  const nx = WALK.nx, C = WALK.cost, sc = WALK.scale, cell = WALK.cell;
  const S = s[0] * nx + s[1], T = t[0] * nx + t[1], ti = t[0], tj = t[1];
  const h = (i, j) => { const a = Math.abs(i - ti), b = Math.abs(j - tj); return cell * (Math.max(a, b) + 0.4142 * Math.min(a, b)); };
  const heap = new Heap();
  A_g[S] = 0; A_touched.push(S); heap.push(h(s[0], s[1]), S);
  const DI = [-1, -1, -1, 0, 0, 1, 1, 1], DJ = [-1, 0, 1, -1, 1, -1, 0, 1];
  while (heap.size) {
    const k = heap.pop();
    if (A_done[k]) continue;
    A_done[k] = 1;
    if (k === T) break;
    const i = (k / nx) | 0, j = k - i * nx, ck = C[k];
    for (let n = 0; n < 8; n++) {
      const a = i + DI[n], b = j + DJ[n];
      if (a < 0 || b < 0 || a >= WALK.ny || b >= nx) continue;
      const q = a * nx + b, cq = C[q];
      if (!cq || A_done[q]) continue;
      if (DI[n] && DJ[n] && (!C[i * nx + b] || !C[a * nx + j])) continue;   // (no corner cutting past a wall)
      const ng = A_g[k] + (DI[n] && DJ[n] ? 1.4142 : 1) * cell * (ck + cq) / (2 * sc);
      if (ng < A_g[q]) { if (A_g[q] === Infinity) A_touched.push(q); A_g[q] = ng; A_from[q] = k; heap.push(ng + h(a, b), q); }
    }
  }
  if (A_from[T] < 0 && S !== T) return null;
  const cells = [];
  for (let k = T; k !== -1; k = A_from[k]) cells.push(k);
  cells.reverse();
  const pts = cells.map(k => centre((k / nx) | 0, k % nx));
  if (costAt(x1, y1) > 0) pts[pts.length - 1] = [x1, y1];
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
    const a = out[k - 1];
    out.push({ x: pts[k][0], y: pts[k][1], s: a.s + Math.hypot(pts[k][0] - a.x, pts[k][1] - a.y) });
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

// --- the rules' numbers ----------------------------------------------------------------------------------------
const WALK_MS = 1.3;                           // m/s on a good road, rested, by day
const DAY0 = 8 * 3600;                         // the landing at 08:00 of day 1
const SEARCH_S = { intact: 15 * 60, damaged: 25 * 60, collapsed: 40 * 60, 'open ground': 10 * 60 };
const FIND_P = { intact: 0.85, damaged: 0.55, collapsed: 0.15, 'open ground': 0.35 };
const HURT_P = { intact: 0.03, damaged: 0.12, collapsed: 0.30, 'open ground': 0.02 };   // a search's chance of an injury
const STATE_SAYS = {
  intact: 'The building is standing, roof intact. Going in.',
  damaged: 'Roof half gone, rain has been getting in for years. Searching what is dry.',
  collapsed: 'Roof has caved in. Digging through the rubble, this will take a while.',
  'open ground': 'No building left standing here. Searching the area.',
};
const LOOT = { medical: ['medkits', 1, 3], tools: ['tools', 1, 2], food: ['food', 3, 8], water: ['water', 6, 16], fuel: ['fuel', 5, 20] };
const WHAT = { pharmacy: 'pharmacy', hospital: 'hospital', clinic: 'clinic', doctors: 'doctor', dentist: 'dentist',
               hardware: 'hardware shop', doityourself: 'DIY store', car_repair: 'car repair', car_parts: 'car parts',
               trade: 'trade supplies', works: 'works', industrial: 'industrial zone', fuel: 'fuel station',
               supermarket: 'supermarket', convenience: 'corner shop', greengrocer: 'greengrocer', bakery: 'bakery',
               butcher: 'butcher', general: 'general store', drinking_water: 'drinking water', water_point: 'water point',
               water_tower: 'water tower', water_well: 'well', spring: 'spring', laboratory: 'medical laboratory',
               physiotherapist: 'physiotherapy', optometrist: 'optician', blood_donation: 'blood bank',
               rehabilitation: 'rehabilitation clinic', alternative: 'clinic' };
const COLOURS = { medical: '#ff5d6c', tools: '#ffb347', food: '#b6e36b', water: '#5cc8ff', fuel: '#d78cff' };
const FOOD_GOAL = 8, WATER_GOAL = 12;          // the march's stock: person-days of food, litres of water
const DROP_M = 300;                            // the pod comes down when the team is this near the drop zone
const AWAY_MAX = 7 * 86400;                    // the game catches up at most this long an absence
const SAVE_KEY = 'odyssey.v2.' + MAP.name;
const PHOTOS = window.PHOTOS || [];
const PHOTO_SPOT_M = 60, SHOOT_S = 120;
const PHOTO_SEND_S = +(QS.get('photo') || 90);  // real seconds a field photograph's render takes
const SPOTS = [...new Map(PHOTOS.map(p => [p.x + '_' + p.y, p])).values()];

// --- the state -------------------------------------------------------------------------------------------------
const PLACES = MAP.places.map((p, k) => ({ ...p, id: k }));
function newGame() {
  const L = MAP.landing;
  return {
    v: 2, t: DAY0, clock: 0, speed: 1, over: null, started: false,
    team: { x: L.x, y: L.y, path: null, s: 0, order: null, queue: [], state: 'landed', timer: 0, night: false, trail: [[L.x, L.y]] },
    members: [
      { call: 'VEGA', role: 'scout', health: 100, fatigue: 10, lag: 0 },
      { call: 'OKAFOR', role: 'medic', health: 100, fatigue: 10, lag: 6 },
      { call: 'IONESCU', role: 'mechanic', health: 100, fatigue: 10, lag: 12 },
      { call: 'LIND', role: 'engineer', health: 55, fatigue: 25, lag: 18, bleeding: true },
    ].map(m => ({ ...m, x: L.x + (Math.random() - 0.5) * 6, y: L.y + (Math.random() - 0.5) * 6 })),
    supplies: { food: 3, water: 6, medkits: 0, tools: 0, fuel: 0 },
    searched: {}, photos: [], pending: [], caches: [], signs: [], kepler: null, drop: null, dropKm: 0,
    mission: { stage: 0 }, rules: { camp: true }, log: [],
  };
}
let G = newGame();
const LAYERS = { photo: true, old: false, terrain: false, traces: true, spots: true,
                 places: { medical: true, tools: true, food: true, water: true, fuel: false } };
const UI = { aim: false, mouse: null, flash: null, report: null, catching: false };

function hash01(a, b) {
  let h = Math.imul(a | 0, 73856093) ^ Math.imul(b | 0, 19349663);
  h ^= h >>> 13; h = Math.imul(h, 1274126177); h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
function clock(t) {
  const d = Math.floor(t / 86400) + 1, s = t % 86400;
  return `Day ${d}  ${String(Math.floor(s / 3600)).padStart(2, '0')}:${String(Math.floor(s / 60) % 60).padStart(2, '0')}`;
}
function span(s) {                             // a time for people: 3 h 12 min, 45 min, 2 days 4 h
  s = Math.round(s / 60);
  const d = Math.floor(s / 1440), h = Math.floor(s % 1440 / 60), m = s % 60;
  return d ? `${d} day${d > 1 ? 's' : ''} ${h} h` : h ? `${h} h ${String(m).padStart(2, '0')} min` : `${m} min`;
}
function daylight(t) {                         // 0 night .. 1 day (dawn 05:30-07:00, dusk 19:30-21:00)
  const h = (t % 86400) / 3600;
  const ss = (a, b, x) => { const u = Math.min(Math.max((x - a) / (b - a), 0), 1); return u * u * (3 - 2 * u); };
  return ss(5.5, 7, h) * (1 - ss(19.5, 21, h));
}
const compass = b => ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][Math.round((((b % 360) + 360) % 360) / 45) % 8];
const alive = () => G.members.filter(m => m.health > 0);
const count = (n, what) => what === 'water' || what === 'fuel' ? `${n} litre${n === 1 ? '' : 's'} of ${what}`
  : `${n} ${what === 'food' ? 'ration' : what === 'medkits' ? 'medkit' : what === 'tools' ? 'tool kit' : what}${n === 1 ? '' : 's'}`;
const placeName = p => `${WHAT[p.what] || p.what}${p.name ? ' "' + p.name + '"' : ''}`;

// --- the radio -------------------------------------------------------------------------------------------------
function radio(text, who = 'team', cls = 'team') {
  const e = { t: G.t, who, cls, text };
  G.log.push(e);
  if (G.log.length > 300) G.log.splice(0, G.log.length - 300);
  if (UI.catching) UI.report.push(e); else radioLine(e);
}
function radioLine(e) {
  const el = document.createElement('div');
  el.className = e.cls;
  el.innerHTML = `<span class="t">${clock(e.t)}</span>  ${e.who === 'team' ? '<b>FIELD</b>' : e.who === 'ops' ? '<b>ORBIT</b>' : ''} ${e.text}`;
  $('radio').append(el);
  $('radio').scrollTop = $('radio').scrollHeight;
}

// --- orders ----------------------------------------------------------------------------------------------------
// an order: {kind: 'move' | 'search' | 'take', x, y, place (id), cache (id)}; queued ones start when the one before ends
function describe(o) {
  if (o.kind === 'search') return 'search the ' + placeName(PLACES[o.place]);
  if (o.kind === 'take') return 'take the cache';
  return 'move to the marked point';
}
function order(o, append = false) {
  if (G.over) return;
  const T = G.team;
  if (append && (T.order || T.queue.length)) {
    T.queue.push(o);
    radio(`Then: ${describe(o)}.`, 'ops', 'ops');
    return;
  }
  T.queue = [];
  start(o, true);
}
function start(o, say) {
  const T = G.team;
  const path = findPath(T.x, T.y, o.x, o.y);
  if (!path) {
    radio('Orbit, we see no way through to there. Water, walls or cliffs.', 'team', 'alert');
    T.order = null; T.path = null;
    if (T.state === 'moving') T.state = 'holding';
    return next();
  }
  T.path = withLengths(path); T.s = 0; T.order = o;
  MAP.route(T.path);
  const km = (T.path[T.path.length - 1].s / 1000).toFixed(1);
  if (say) radio(`${describe(o)[0].toUpperCase() + describe(o).slice(1)}, ${km} km by the best way.`, 'ops', 'ops');
  if (T.state === 'resting') radio(T.night ? 'Copy. We move at dawn.' : 'Copy. We move out once we have rested.');
  else if (T.state === 'searching' || T.state === 'photographing' || T.state === 'treating') radio('Copy. As soon as we are done here.');
  else { T.state = 'moving'; if (say) radio('Copy, on our way.'); }
}
function next() {                              // the order done: the next of the queue, or wait
  const T = G.team;
  T.order = null; T.path = null;
  if (T.queue.length) { const o = T.queue.shift(); radio(`Next: ${describe(o)}.`); start(o, false); }
  else { if (T.state !== 'resting') T.state = 'holding'; MAP.route(null); }
}
function hold() {
  if (G.over) return;
  const T = G.team;
  T.path = null; T.order = null; T.queue = []; MAP.route(null);
  if (T.state !== 'resting') T.state = 'holding';
  radio('Hold your position.', 'ops', 'ops'); radio('Holding.');
}
function rest() {
  if (G.over) return;
  G.team.state = 'resting'; G.team.night = false;
  radio('Make camp and rest.', 'ops', 'ops'); radio('Setting up camp.');
}
function leaveCache() {                        // half of the food and the water left here for whoever comes after
  if (G.over) return;
  const S = G.supplies, f = Math.floor(S.food / 2), w = Math.floor(S.water / 2);
  if (f < 1 && w < 1) { radio('We have nothing to spare for a cache.', 'team', 'alert'); return; }
  S.food -= f; S.water -= w;
  G.caches.push({ id: G.caches.length, x: G.team.x, y: G.team.y, items: { food: f, water: w }, by: 'you', taken: false });
  radio('Leave a cache here.', 'ops', 'ops');
  radio(`Cache left: ${count(f, 'food')}, ${count(w, 'water')}. Marked for whoever comes after us.`);
}

// --- field photographs (painted-map's ground_photo.py; in the prototype only at the camera spots) ---------------
function aim() {
  if (G.over) return;
  if (!PHOTOS.length) { radio('No camera link on this map.', 'team', 'alert'); return; }
  UI.aim = !UI.aim; $('btn-photo').classList.toggle('aim', UI.aim);
}
function shoot(bearing) {
  const T = G.team, cam = alive().find(m => m.role === 'scout') || alive()[0];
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
function caption(p) {
  let pl = null, bd = 80;
  for (const q of PLACES) { const d = Math.hypot(q.x - p.photo.x, q.y - p.photo.y); if (d < bd) { bd = d; pl = q; } }
  return `${p.by} · ${clock(p.t)} · sector ${MAP.sectorOf(p.photo.x, p.photo.y)} · facing ${compass(p.photo.bearing)} (${Math.round(p.photo.bearing)}°)`
    + (pl ? ` · by the ${placeName(pl)}` : '');
}
function thumb(p) {
  const img = document.createElement('img');
  img.src = 'data/' + MAP.name + '/' + p.photo.file; img.title = caption(p);
  img.addEventListener('click', () => view(p));
  $('gallery').append(img); $('gallery-box').hidden = false;
}
function view(p) {
  $('viewer-img').src = 'data/' + MAP.name + '/' + p.photo.file;
  $('viewer-cap').textContent = caption(p) + '   (click to close)';
  $('viewer').hidden = false;
}

// --- the simulation --------------------------------------------------------------------------------------------
function teamFactor() {                        // how fast the team goes, besides the ground
  const a = alive();
  let f = 1 - 0.45 * Math.max(...a.map(m => m.fatigue)) / 100;
  if (a.some(m => m.bleeding)) f *= 0.7;
  if (daylight(G.t) < 0.3) f *= 0.6;
  if (G.supplies.water <= 0) f *= 0.8;
  return f;
}
function rested(dt, k) {
  for (const m of alive()) m.fatigue = Math.max(0, m.fatigue - k * dt * 100 / (4 * 3600));
}
function wake() {
  const T = G.team;
  T.night = false; T.state = 'holding';
  if (T.path) { T.state = 'moving'; radio('Moving on.'); }
  else if (T.queue.length) next();
  else radio('Rested and ready. Awaiting orders.');
}
function step(dt) {
  if (G.over || !G.started) return;
  G.t += dt;
  const T = G.team, S = G.supplies;
  let a = alive();
  // food and water: a ration a day and two litres each a day; wounds, thirst and hunger
  const need = a.length * dt / 86400;
  S.food = Math.max(0, S.food - need); S.water = Math.max(0, S.water - 2 * need);
  const still = T.state === 'resting' || T.state === 'holding' || T.state === 'landed';
  for (const m of a) {
    if (m.bleeding) m.health -= dt / 300 * (still ? 0.6 : 1);          // (a point every 5 minutes; slower lying still)
    else if (m.health < 100 && S.water > 0 && S.food > 0) m.health = Math.min(100, m.health + dt / 1800);
    if (S.water <= 0) m.health -= dt / 1200;
    if (S.food <= 0) m.health -= dt / 3600;
    if (m.health <= 0) { m.health = 0; m.bleeding = false; radio(`${m.call}'s beacon has gone silent. ${m.call} is gone.`, 'team', 'bad'); }
  }
  a = alive();
  if (!a.length) { finish('lost'); return; }
  // a medic and a medkit: the bleeding stopped
  const medic = a.find(m => m.role === 'medic') || a[0], hurt = a.find(m => m.bleeding);
  if (hurt && S.medkits >= 1 && T.state !== 'treating' && T.state !== 'searching' && T.state !== 'photographing') {
    T.resume = T.state === 'resting' ? 'resting' : 'go'; T.state = 'treating'; T.timer = 10 * 60;
    radio(`${medic.call} is treating ${hurt.call}.`);
  }
  const dl = daylight(G.t);
  if (T.state === 'treating') {
    T.timer -= dt; rested(dt, 0.5);
    if (!hurt) T.state = T.path ? 'moving' : 'holding';
    else if (T.timer <= 0) {
      S.medkits -= 1; hurt.bleeding = false; hurt.health = Math.min(100, hurt.health + 20);
      radio(`${hurt.call} is stable. Bleeding stopped.`, 'team', 'ops');
      T.state = T.resume === 'resting' ? 'resting' : T.path ? 'moving' : 'holding';
    }
  } else if (T.state === 'moving' && T.path) {
    if (G.rules.camp && dl < 0.15 && !a.some(m => m.bleeding)) {       // (no camp with a wounded man to save)
      T.state = 'resting'; T.night = true;
      radio('Night is falling. Making camp until dawn.');
    } else {
      const c = Math.max(costAt(T.x, T.y), 1);
      T.s = Math.min(T.s + WALK_MS / c * teamFactor() * dt, T.path[T.path.length - 1].s);
      [T.x, T.y] = pointAt(T.path, T.s);
      const last = T.trail[T.trail.length - 1];
      if (Math.hypot(T.x - last[0], T.y - last[1]) > 15) { T.trail.push([T.x, T.y]); if (T.trail.length > 6000) T.trail.splice(0, 1000); }
      for (const m of a) m.fatigue = Math.min(100, m.fatigue + dt * c * (S.food <= 0 ? 1.5 : 1) * 100 / (7 * 3600));
      if (a.some(m => m.fatigue >= 95)) { T.state = 'resting'; T.night = false; radio('We are spent. Making camp, we go on once rested.', 'team', 'alert'); }
      else if (T.s >= T.path[T.path.length - 1].s - 0.01) arrive();
    }
  } else if (T.state === 'resting') {
    rested(dt, 1);
    if (T.night ? dl > 0.3 : a.every(m => m.fatigue <= 25)) { if (T.night) radio('Dawn. Breaking camp.'); wake(); }
  } else if (T.state === 'searching') {
    rested(dt, 0.2); T.timer -= dt;
    if (T.timer <= 0) searched();
  } else if (T.state === 'photographing') {
    rested(dt, 0.3); T.timer -= dt;
    if (T.timer <= 0) {
      const sh = T.shot;
      G.pending.push({ photo: sh.photo, by: sh.by, t: G.t, due: G.clock + PHOTO_SEND_S, t0: G.clock });
      radio(`${sh.by}: picture taken, sending it up. It takes a few minutes.`);
      T.state = sh.resume === 'moving' && T.path ? 'moving' : 'holding'; T.shot = null;
    }
  } else rested(dt, 0.4);
  missions();
}
function arrive() {
  const T = G.team, o = T.order;
  T.path = null;
  if (o && o.kind === 'search') {
    const p = PLACES[o.place];
    if (G.searched[p.id]) { radio('Already been through here. Nothing left.'); return next(); }
    if (p.kind === 'water') { radio(`At the ${WHAT[p.what] || p.what}. Seeing if it still gives water.`); T.timer = 10 * 60; }
    else { radio(`At the ${WHAT[p.what] || p.what}. ${STATE_SAYS[p.state] || STATE_SAYS['open ground']}`); T.timer = SEARCH_S[p.state] || SEARCH_S['open ground']; }
    T.state = 'searching';
  } else if (o && o.kind === 'take') {
    const c = G.caches[o.cache];
    if (!c || c.taken) radio('The cache is empty.');
    else {
      c.taken = true;
      for (const [k, v] of Object.entries(c.items)) G.supplies[k] = (G.supplies[k] || 0) + v;
      const txt = Object.entries(c.items).filter(([, v]) => v).map(([k, v]) => count(v, k)).join(', ');
      radio(`Cache opened${c.by !== 'you' ? ', left by ' + c.by : ''}: ${txt}.`, 'team', 'ops');
    }
    next();
  } else {
    radio(`At the point. Ground height ${Math.round(heightAt(T.x, T.y))} m.${T.queue.length ? '' : ' Awaiting orders.'}`);
    next();
  }
}
function searched() {
  const T = G.team, p = PLACES[T.order.place], a = alive();
  G.searched[p.id] = true;
  const r = hash01(Math.round(p.x * 10), Math.round(p.y * 10)), r2 = hash01(Math.round(p.y * 10), Math.round(p.x * 10) + 7);
  const [what, lo, hi] = LOOT[p.kind];
  const found = r < (p.kind === 'water' ? 0.7 : FIND_P[p.state] ?? 0.35);   // (a well or a pump: mostly still good)
  if (found) {
    const n = lo + Math.floor(r2 * (hi - lo + 1));
    G.supplies[what] += n;
    radio(p.kind === 'water' ? `It runs clear. Filled up: ${n} litres.` : `Found ${count(n, what)}.`, 'team', 'ops');
  } else radio(p.kind === 'water' ? 'Dry, or fouled. No water here.' : p.state === 'collapsed' ? 'Nothing we can reach under the rubble.' : 'Picked clean, or ruined. Nothing usable.', 'team', 'alert');
  const r3 = hash01(Math.round(p.x * 7) + 3, Math.round(p.y * 13) + 5);
  if (p.kind !== 'water' && r3 < (HURT_P[p.state] ?? 0.02)) {         // the ruins bite: the worse the roof, the likelier
    const v = a.filter(m => !m.bleeding)[Math.floor(r2 * a.length) % Math.max(a.filter(m => !m.bleeding).length, 1)];
    if (v) { v.bleeding = true; v.health = Math.max(5, v.health - 10); radio(`${v.call} is hurt: ${p.state === 'collapsed' ? 'a wall came down on the search' : 'a floor gave way'}. Bleeding.`, 'team', 'bad'); }
  }
  G.signs.push({ x: p.x, y: p.y, text: found ? 'Searched. We took what was left.' : 'Searched. Nothing left.', by: 'you' });
  T.state = 'holding';
  next();
}

// --- the chapter's missions ------------------------------------------------------------------------------------
function missions() {
  const M = G.mission, S = G.supplies, T = G.team;
  if (M.stage === 0 && !alive().some(m => m.bleeding) && G.t > DAY0 + 60) {
    M.stage = 1;
    radio(G.drop ? `The team is out of immediate danger. Next: stock up for the march, ${FOOD_GOAL} rations and ${WATER_GOAL} litres of water. The food shops and the water points of the old map.`
      : 'The team is out of danger. Explore the area freely: food, water and tools are still short.', 'ops', 'ops');
  }
  if (!G.drop) return;
  const d = Math.hypot(T.x - G.drop.x, T.y - G.drop.y);
  if (M.stage === 1 && ((S.food >= FOOD_GOAL && S.water >= WATER_GOAL) || d < 2000)) {
    M.stage = 2;
    radio(`${S.food >= FOOD_GOAL && S.water >= WATER_GOAL ? 'Stock is enough for the march. Next: go' : 'The drop zone is near. Go'} east to it, ${(d / 1000).toFixed(1)} km as the crow flies. A supply pod with a vehicle comes down when the team is within ${DROP_M} m.`, 'ops', 'ops');
  }
  if (d < DROP_M) finish('won');
}
function finish(how) {
  if (G.over) return;
  G.over = how;
  if (how === 'won') radio('The pod is down. Chapter complete.', 'ops', 'ops');
  else radio('All beacons are silent. The expedition is lost.', 'ops', 'bad');
  save();
  if (!UI.catching) ending();
}
function ending() {
  const n = alive().length, took = span(G.t - DAY0);
  if (G.over === 'won') overlay('The pod is down',
    `<p>The supply pod came down ${DROP_M} m from the team: food, water, medical supplies, and a vehicle for the roads that are left.</p>
     <p><b>${n} of ${G.members.length}</b> reached the drop zone, <b>${took}</b> after the landing, ${(G.dropKm).toFixed(1)} km east of it.</p>
     <p>Chapter 1 ends here. The road east goes on: the Mureș valley, the mountains, the sea.</p>`, 'New expedition', reset);
  else overlay('All beacons are silent',
    `<p>The last beacon went quiet ${took} after the landing. Nobody else will be sent down.</p>
     <p>What the team left behind stays on the ground: its trail, its signs, its caches.</p>`, 'New expedition', reset);
}

// --- the drop zone and the traces of an earlier expedition (pre-placed in the prototype) -----------------------
function setup() {
  if (MAP.kind !== 'tiles' || MAP.east - MAP.landing.x < 3000) return;   // (a single photo: no march)
  const L = MAP.landing;
  let path = null;
  for (const dy of [0, 300, -300, 700, -700, 1200, -1200]) {
    const c = nearestOpen(...cellOf(MAP.east - 500, Math.min(Math.max(L.y + dy, MAP.south + 300), MAP.north - 300)), 80);
    if (!c) continue;
    const [x, y] = centre(c[0], c[1]);
    path = findPath(L.x, L.y, x, y);
    if (path) { G.drop = { x, y }; break; }
  }
  if (!path) return;
  const P = withLengths(path), len = P[P.length - 1].s;
  G.dropKm = len / 1000;
  // expedition KEPLER came this way before: its trail over the first 60% of the way, two caches, three signs
  const trail = [];
  for (let s = 0; s <= 0.6 * len; s += 40) trail.push(pointAt(P, s).map(v => Math.round(v * 10) / 10));
  G.kepler = { trail };
  for (const [f, items] of [[0.3, { food: 3, water: 6, medkits: 1 }], [0.58, { food: 2, water: 8 }]]) {
    const [x, y] = pointAt(P, f * len);
    G.caches.push({ id: G.caches.length, x, y, items, by: 'KEPLER', taken: false });
  }
  const near = (list, x, y) => list.slice().sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y));
  const [qx, qy] = pointAt(P, 0.2 * len);
  const w = near(PLACES.filter(p => p.kind === 'water'), qx, qy)[0];
  if (w) G.signs.push({ x: w.x, y: w.y, text: 'Water here, still good.', by: 'KEPLER' });
  for (const p of near(PLACES.filter(p => p.kind === 'medical' && p.state === 'collapsed'), L.x, L.y).slice(0, 2)) {
    G.signs.push({ x: p.x, y: p.y, text: 'Nothing left under the rubble.', by: 'KEPLER' });
  }
}

// --- saving, and catching up after an absence -------------------------------------------------------------------
function save() {
  if (!G.started) return;
  const T = G.team;
  const doc = { ...G, savedAt: Date.now(), map: MAP.save(),
                team: { ...T, path: T.path ? T.path.map(p => [Math.round(p.x * 10) / 10, Math.round(p.y * 10) / 10]) : null, shot: null,
                        state: T.state === 'photographing' ? 'holding' : T.state } };
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(doc)); } catch (e) { /* (a browser without storage: no save) */ }
}
function load() {
  let doc = null;
  try { doc = JSON.parse(localStorage.getItem(SAVE_KEY) || 'null'); } catch (e) { doc = null; }
  if (!doc || doc.v !== 2 || !doc.started) return 0;
  G = doc;
  if (G.team.path) G.team.path = withLengths(G.team.path);
  MAP.restore(doc.map);
  MAP.route(G.team.path);
  return Math.max(0, (Date.now() - doc.savedAt) / 1000);
}
function catchUp(away) {                       // the seconds the player was away, lived through in steps
  UI.catching = true; UI.report = [];
  const total = Math.min(away, AWAY_MAX);
  for (let left = total; left > 0 && !G.over; left -= 5) {
    const d = Math.min(5, left);
    G.clock += d; step(d); MAP.tick(d, G.team); deliver();
  }
  UI.catching = false;
  for (const m of G.members) { m.x = G.team.x; m.y = G.team.y; }
  return total;
}
function deliver() {
  for (const q of G.pending.filter(q => G.clock >= q.due)) {
    G.pending.splice(G.pending.indexOf(q), 1); G.photos.push(q);
    radio(`Photograph from ${q.by} received: facing ${compass(q.photo.bearing)}, sector ${MAP.sectorOf(q.photo.x, q.photo.y)}.`, 'ops', 'ops');
    if (!UI.catching) { thumb(q); view(q); }
  }
}
function reset() {
  try { localStorage.removeItem(SAVE_KEY); } catch (e) { /* */ }
  location.href = location.pathname + (QS.get('area') ? '?area=' + encodeURIComponent(QS.get('area')) : '');
}
function overlay(title, html, button, then) {
  $('overlay-title').textContent = title; $('overlay-text').innerHTML = html; $('overlay-btn').textContent = button;
  $('overlay').hidden = false;
  $('overlay-btn').onclick = () => { $('overlay').hidden = true; if (then) then(); };
}

// --- drawing ---------------------------------------------------------------------------------------------------
const cv = $('map'), ctx = cv.getContext('2d');
const V = { s: 1, ox: 0, oy: 0, fit: 1 };
let hover = null;
const B = MAP.bounds, BW = B.X1 - B.X0, BH = B.Y1 - B.Y0;
const PAN_MARGIN = { left: 250, right: 320, top: 20, bottom: 190 };   // (the map's edges may come out from under the panels)
function resize() {
  const dpr = window.devicePixelRatio || 1;
  cv.width = innerWidth * dpr; cv.height = innerHeight * dpr;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  V.fit = MAP.kind === 'tiles' ? Math.min(innerWidth / BW, innerHeight / BH) : Math.max(innerWidth / BW, innerHeight / BH);
  if (V.s < V.fit) V.s = V.fit;
  clampView();
}
function clampView() {
  const W = BW * V.s, H = BH * V.s, M = PAN_MARGIN;
  const lo = innerWidth - W - M.right - B.X0 * V.s, hi = M.left - B.X0 * V.s;
  V.ox = lo > hi ? (lo + hi) / 2 : Math.min(hi, Math.max(lo, V.ox));
  const lo2 = innerHeight - H - M.bottom - B.Y0 * V.s, hi2 = M.top - B.Y0 * V.s;
  V.oy = lo2 > hi2 ? (lo2 + hi2) / 2 : Math.min(hi2, Math.max(lo2, V.oy));
}
const toScreen = p => [p[0] * V.s + V.ox, p[1] * V.s + V.oy];
const fromScreen = (x, y) => [(x - V.ox) / V.s, (y - V.oy) / V.s];
const scr = (x, y) => { const p = toPhoto(x, y); return p ? toScreen(p) : null; };
const onScreen = q => q && q[0] > -20 && q[1] > -20 && q[0] < innerWidth + 20 && q[1] < innerHeight + 20;
function centreOn(x, y) {
  const p = toPhoto(x, y); if (!p) return;
  V.ox = (innerWidth + PAN_MARGIN.left - PAN_MARGIN.right) / 2 - p[0] * V.s;
  V.oy = (innerHeight + PAN_MARGIN.top - PAN_MARGIN.bottom) / 2 - p[1] * V.s; clampView();
}
function line(pts, from = 0) {                 // a world polyline on the screen (pts: [x, y] or {x, y, s})
  let on = false;
  ctx.beginPath();
  for (const p of pts) {
    if (p.s !== undefined && p.s < from) continue;
    const q = scr(p.x !== undefined ? p.x : p[0], p.y !== undefined ? p.y : p[1]);
    if (!q) { on = false; continue; }
    on ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1]); on = true;
  }
  ctx.stroke();
}
function draw() {
  ctx.fillStyle = '#050807'; ctx.fillRect(0, 0, innerWidth, innerHeight);
  ctx.save(); ctx.translate(V.ox, V.oy); ctx.scale(V.s, V.s);
  MAP.drawBase(ctx, LAYERS.photo);
  if (LAYERS.old) MAP.drawOld(ctx);
  const dl = daylight(G.t);                    // the night over the map
  if (LAYERS.photo && dl < 1) { ctx.fillStyle = `rgba(4,10,30,${0.62 * (1 - dl)})`; ctx.fillRect(B.X0, B.Y0, BW, BH); }
  if (LAYERS.terrain) MAP.drawTerrain(ctx);
  ctx.restore();
  const T = G.team;
  // the old map's names
  ctx.textAlign = 'center';
  for (const nm of MAP.names) {
    const q = scr(nm.x, nm.y); if (!onScreen(q)) continue;
    const big = nm.kind === 'city' || nm.kind === 'town', mid = nm.kind === 'village';
    if (!big && !mid && V.s < V.fit * 2.2) continue;                       // (the quarters only from near)
    ctx.font = `${big ? 15 : mid ? 13 : 11}px Georgia, serif`;
    ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(5,8,7,0.85)'; ctx.strokeText(nm.name, q[0], q[1]);
    ctx.fillStyle = big ? '#f0e6c8' : '#d9cfae'; ctx.fillText(nm.name, q[0], q[1]);
  }
  ctx.textAlign = 'left';
  // the traces: the earlier expedition's trail, the caches, the signs
  if (LAYERS.traces) {
    if (G.kepler) { ctx.setLineDash([2, 6]); ctx.strokeStyle = 'rgba(255,190,90,0.85)'; ctx.lineWidth = 2; line(G.kepler.trail); ctx.setLineDash([]); }
    for (const c of G.caches) {
      const q = scr(c.x, c.y); if (!onScreen(q)) continue;
      const col = c.by === 'you' ? '#7fe0a8' : '#ffbe5a';
      ctx.lineWidth = 2; ctx.strokeStyle = col; ctx.fillStyle = c.taken ? 'rgba(10,15,13,0.7)' : col;
      ctx.fillRect(q[0] - 5, q[1] - 5, 10, 10); ctx.strokeRect(q[0] - 5, q[1] - 5, 10, 10);
      ctx.strokeStyle = 'rgba(0,0,0,0.6)'; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(q[0] - 5, q[1]); ctx.lineTo(q[0] + 5, q[1]); ctx.stroke();
    }
    for (const s of G.signs) {
      const q = scr(s.x, s.y); if (!onScreen(q)) continue;
      ctx.fillStyle = s.by === 'you' ? '#7fe0a8' : '#ffbe5a'; ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.lineWidth = 1;
      ctx.beginPath(); ctx.moveTo(q[0] + 7, q[1] - 14); ctx.lineTo(q[0] + 15, q[1] - 10); ctx.lineTo(q[0] + 7, q[1] - 6); ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(q[0] + 7, q[1] - 14); ctx.lineTo(q[0] + 7, q[1]); ctx.stroke();
    }
  }
  // the drop zone
  if (G.drop) {
    const q = scr(G.drop.x, G.drop.y);
    if (q) {
      const r = DROP_M * V.s * (MAP.kind === 'tiles' ? window.TILESET.W / MAP.S : 0.5), ph = (performance.now() / 1000) % 2 / 2;
      ctx.strokeStyle = 'rgba(255,207,90,0.9)'; ctx.lineWidth = 2; ctx.setLineDash([6, 6]);
      ctx.beginPath(); ctx.ellipse(q[0], q[1], r, r * 0.87, 0, 0, 7); ctx.stroke(); ctx.setLineDash([]);
      ctx.globalAlpha = 1 - ph; ctx.beginPath(); ctx.arc(q[0], q[1], 6 + 18 * ph, 0, 7); ctx.stroke(); ctx.globalAlpha = 1;
      ctx.fillStyle = '#ffcf5a'; ctx.font = '12px ui-monospace, Consolas, monospace'; ctx.fillText('DROP ZONE', q[0] + 10, q[1] - 10);
    }
  }
  // the route, the queued legs, the targets
  if (T.path) { ctx.setLineDash([6, 5]); ctx.strokeStyle = 'rgba(127,224,168,0.9)'; ctx.lineWidth = 2; line(T.path, T.s); ctx.setLineDash([]); }
  let from = T.order ? [T.order.x, T.order.y] : [T.x, T.y];
  for (const o of [T.order, ...T.queue].filter(Boolean)) {
    const q = scr(o.x, o.y); if (!q) continue;
    if (o !== T.order) { const f = scr(from[0], from[1]); if (f) { ctx.setLineDash([2, 5]); ctx.strokeStyle = 'rgba(127,224,168,0.55)'; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(f[0], f[1]); ctx.lineTo(q[0], q[1]); ctx.stroke(); ctx.setLineDash([]); } }
    ctx.strokeStyle = '#7fe0a8'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(q[0] - 8, q[1]); ctx.lineTo(q[0] + 8, q[1]); ctx.moveTo(q[0], q[1] - 8); ctx.lineTo(q[0], q[1] + 8); ctx.stroke();
    from = [o.x, o.y];
  }
  // the old map's places
  for (const pl of PLACES) {
    if (!LAYERS.places[pl.kind]) continue;
    const q = scr(pl.x, pl.y); if (!onScreen(q)) continue;
    ctx.beginPath(); ctx.arc(q[0], q[1], hover === pl ? 7 : 5, 0, 7);
    if (G.searched[pl.id]) { ctx.strokeStyle = COLOURS[pl.kind]; ctx.lineWidth = 2; ctx.stroke(); }
    else { ctx.fillStyle = COLOURS[pl.kind]; ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.lineWidth = 1; ctx.stroke(); }
  }
  if (UI.flash && performance.now() < UI.flash.until) {
    const q = scr(UI.flash.x, UI.flash.y);
    if (q) { ctx.strokeStyle = '#fff'; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(q[0], q[1], 12 + 6 * Math.sin(performance.now() / 150), 0, 7); ctx.stroke(); }
  }
  // the camera spots, the photographs taken (a wedge their way), the aim
  if (LAYERS.spots) for (const p of SPOTS) {
    const q = scr(p.x, p.y); if (!onScreen(q)) continue;
    ctx.fillStyle = 'rgba(10,15,13,0.8)'; ctx.fillRect(q[0] - 8, q[1] - 6, 16, 12);
    ctx.strokeStyle = '#e8f2ec'; ctx.lineWidth = 1.5; ctx.strokeRect(q[0] - 7, q[1] - 5, 14, 10);
    ctx.beginPath(); ctx.arc(q[0], q[1], 3, 0, 7); ctx.stroke();
  }
  const wedge = (x, y, b, h, r, fill, stroke) => {
    ctx.fillStyle = fill; ctx.beginPath(); ctx.moveTo(x, y);
    ctx.lineTo(x + r * Math.sin(b - h), y - r * Math.cos(b - h)); ctx.lineTo(x + r * Math.sin(b + h), y - r * Math.cos(b + h));
    ctx.closePath(); ctx.fill(); if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = 1.5; ctx.stroke(); }
  };
  for (const p of G.photos) { const q = scr(p.photo.x, p.photo.y); if (q) wedge(q[0], q[1], p.photo.bearing * Math.PI / 180, (p.photo.hfov || 60) * Math.PI / 360, 40, 'rgba(232,242,236,0.18)'); }
  if (UI.aim && UI.mouse) { const q = scr(T.x, T.y); if (q) wedge(q[0], q[1], Math.atan2(UI.mouse[0] - q[0], -(UI.mouse[1] - q[1])), Math.PI / 6, 120, 'rgba(255,207,90,0.18)', 'rgba(255,207,90,0.9)'); }
  // the trail and the beacons (always seen: they are radio beacons, not people in the photo)
  ctx.fillStyle = 'rgba(127,224,168,0.5)';
  for (const tp of T.trail) { const q = scr(tp[0], tp[1]); if (onScreen(q)) ctx.fillRect(q[0] - 1, q[1] - 1, 2, 2); }
  const pulse = (performance.now() / 1000) % 1.6 / 1.6, labels = [];
  ctx.font = '10px ui-monospace, Consolas, monospace';
  for (const m of G.members) {
    const q = scr(m.x, m.y); if (!q) continue;
    const [x, y] = q;
    let ly = y;                                // (the labels stacked where the beacons are close)
    while (labels.some(l => Math.abs(l[0] - x) < 70 && Math.abs(l[1] - ly) < 13)) ly += 13;
    labels.push([x, ly]);
    const col = m.health <= 0 ? '#777' : m.bleeding ? '#ff6b5a' : '#7fe0a8';
    if (m.health > 0) { ctx.strokeStyle = col; ctx.globalAlpha = 1 - pulse; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(x, y, 4 + 14 * pulse, 0, 7); ctx.stroke(); ctx.globalAlpha = 1; }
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
    const a = T.path[k - 1], b = T.path[k];
    t += (b.s - Math.max(a.s, T.s)) * Math.max(costAt(b.x, b.y), 1) / WALK_MS;
  }
  return t / teamFactor();
}
const groundName = c => c === 0 ? 'no way' : c < 1.3 ? 'road' : c < 2 ? 'open ground' : c < 3 ? 'rough: woods or slope' : 'very rough';
function panels() {
  const T = G.team, S = G.supplies, M = G.mission;
  $('clock').textContent = clock(G.t) + (daylight(G.t) < 0.3 ? '  night' : '');
  const tick = (done, now, text) => `<div class="${done ? 'done' : now ? 'now' : 'todo'}">${done ? '✓' : now ? '▸' : '·'} ${text}</div>`;
  const lind = G.members.find(m => m.call === 'LIND');
  let ms = tick(M.stage > 0, M.stage === 0, M.stage > 0 && lind.health <= 0 ? 'LIND was lost.' : 'Stop the bleeding: find a medkit.');
  if (G.drop) {
    const d = Math.hypot(T.x - G.drop.x, T.y - G.drop.y);
    ms += tick(M.stage > 1, M.stage === 1, `Stock up: ${Math.min(S.food, FOOD_GOAL).toFixed(0)}/${FOOD_GOAL} rations, ${Math.min(S.water, WATER_GOAL).toFixed(0)}/${WATER_GOAL} L of water.`);
    ms += tick(G.over === 'won', M.stage === 2, `March east to the drop zone: ${(d / 1000).toFixed(1)} km.`);
  } else ms += tick(false, M.stage === 1, 'Explore. Keep the team fed, watered and rested.');
  $('mission').innerHTML = ms;
  const bar = (v, col) => `<div class="bar"><i style="width:${Math.max(0, Math.min(100, v))}%;background:${col}"></i></div>`;
  $('team').innerHTML = G.members.map(m => `<div class="member"><div class="nm"><span>${m.call}</span><span class="st">${m.role}${m.bleeding ? ', bleeding' : ''}${m.health <= 0 ? ', lost' : ''}</span></div>
    ${bar(m.health, m.health > 50 ? '#7fe0a8' : m.health > 25 ? '#ffcf5a' : '#ff6b5a')}${bar(m.fatigue, '#5cc8ff')}</div>`).join('');
  const n = Math.max(alive().length, 1);
  $('supplies').innerHTML = `Food ${S.food.toFixed(1)} rations (${(S.food / n).toFixed(1)} days) · Water ${S.water.toFixed(1)} L (${(S.water / n / 2).toFixed(1)} days)<br>Medkits ${S.medkits} · Tools ${S.tools} · Fuel ${S.fuel} L`;
  let o = `Team: ${T.state === 'resting' && T.night ? 'night camp, until dawn' : STATE_TEXT[T.state] || T.state}`;
  if (T.state === 'searching' || T.state === 'treating' || T.state === 'photographing') o += `, ${Math.ceil(T.timer / 60)} min left`;
  const e = eta();
  if (T.path) o += `<br>${T.order ? describe(T.order) : 'route'}: ${((T.path[T.path.length - 1].s - T.s) / 1000).toFixed(2)} km to go, about ${span(e)}`;
  if (T.queue.length) o += `<br>Then: ${T.queue.map(describe).join('; then ')}`;
  for (const q of G.pending) o += `<br>Photograph on its way up: ${Math.min(99, Math.floor(100 * (G.clock - q.t0) / PHOTO_SEND_S))}%`;
  o += `<br>Ground ${Math.round(heightAt(T.x, T.y))} m · ${groundName(costAt(T.x, T.y))}`;
  const st = MAP.status();
  $('order').innerHTML = o + (st ? `<div class="mapstatus">${st}</div>` : '');
}
let findAt = 0;
function finder() {                            // the nearest places of a kind on the old map, not searched yet
  if (performance.now() < findAt) return;
  findAt = performance.now() + 2000;
  const kind = $('find-kind').value, T = G.team;
  const list = PLACES.filter(p => p.kind === kind && !G.searched[p.id]).map(p => ({ p, d: Math.hypot(p.x - T.x, p.y - T.y) }))
    .sort((a, b) => a.d - b.d).slice(0, 6);
  $('find-list').innerHTML = list.map(({ p, d }) => `<div class="find" data-id="${p.id}"><span title="Show it on the map">${p.name || WHAT[p.what] || p.what}<i> ${WHAT[p.what] || p.what} · ${d < 1000 ? Math.round(d) + ' m' : (d / 1000).toFixed(1) + ' km'}</i></span><button title="Send the team to search it">search</button></div>`).join('')
    || '<div class="sub">none left on the old map</div>';
}

// --- input -----------------------------------------------------------------------------------------------------
function thingAt(sx, sy) {                     // what the pointer is on: a place, a cache, a sign
  let best = null, bd = 10 * 10;
  const test = (x, y, v, dy = 0) => { const q = scr(x, y); if (!q) return; const d = (q[0] - sx) ** 2 + (q[1] + dy - sy) ** 2; if (d < bd) { bd = d; best = v; } };
  for (const pl of PLACES) if (LAYERS.places[pl.kind]) test(pl.x, pl.y, pl);
  if (LAYERS.traces) {
    for (const c of G.caches) test(c.x, c.y, { cache: c });
    for (const s of G.signs) test(s.x, s.y, { sign: s }, -9);
  }
  return best;
}
let drag = null;
cv.addEventListener('mousedown', e => { drag = { x: e.clientX, y: e.clientY, ox: V.ox, oy: V.oy, moved: false }; });
addEventListener('mouseup', e => {
  if (!drag) return;
  const was = drag; drag = null;
  if (was.moved || e.target !== cv || !G.started) return;
  if (UI.aim) {                                // the photograph's direction: from the team towards the click, on the ground
    const w = toWorld(...fromScreen(e.clientX, e.clientY));
    UI.aim = false; $('btn-photo').classList.remove('aim');
    if (w) shoot((Math.atan2(w[0] - G.team.x, w[1] - G.team.y) * 180 / Math.PI + 360) % 360);
    return;
  }
  const th = thingAt(e.clientX, e.clientY);
  if (th && th.cache) { if (!th.cache.taken) order({ kind: 'take', x: th.cache.x, y: th.cache.y, cache: th.cache.id }, e.shiftKey); return; }
  if (th && th.id !== undefined) { order({ kind: 'search', x: th.x, y: th.y, place: th.id }, e.shiftKey); return; }
  const w = toWorld(...fromScreen(e.clientX, e.clientY));
  if (w) order({ kind: 'move', x: w[0], y: w[1] }, e.shiftKey);
});
cv.addEventListener('mousemove', e => {
  UI.mouse = [e.clientX, e.clientY];
  if (drag) {
    if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 4) drag.moved = true;
    if (drag.moved) { V.ox = drag.ox + e.clientX - drag.x; V.oy = drag.oy + e.clientY - drag.y; clampView(); }
  }
  const th = thingAt(e.clientX, e.clientY), tip = $('tip');
  hover = th && th.id !== undefined ? th : null;
  let html = '';
  if (hover) html = `<b>${hover.name || (WHAT[hover.what] || hover.what)}</b><br>${WHAT[hover.what] || hover.what} · old map${G.searched[hover.id] ? '<br>searched' : ''}<br><span class="dim">click: send the team to search it</span>`;
  else if (th && th.cache) html = `<b>Cache</b> left by ${th.cache.by === 'you' ? 'your team' : 'expedition ' + th.cache.by}<br>${th.cache.taken ? 'empty' : '<span class="dim">click: send the team to take it</span>'}`;
  else if (th && th.sign) html = `<b>Sign</b> left by ${th.sign.by === 'you' ? 'your team' : 'expedition ' + th.sign.by}<br>"${th.sign.text}"`;
  tip.style.display = html ? 'block' : 'none';
  if (html) { tip.style.left = (e.clientX + 14) + 'px'; tip.style.top = (e.clientY + 10) + 'px'; tip.innerHTML = html; }
});
cv.addEventListener('wheel', e => {
  e.preventDefault();
  const [px, py] = fromScreen(e.clientX, e.clientY);
  V.s = Math.min(Math.max(V.s * Math.exp(-e.deltaY * 0.0015), V.fit), 8);
  V.ox = e.clientX - px * V.s; V.oy = e.clientY - py * V.s; clampView();
}, { passive: false });
cv.addEventListener('contextmenu', e => e.preventDefault());
document.querySelectorAll('#speed button').forEach(b => b.addEventListener('click', () => setSpeed(+b.dataset.speed)));
function setSpeed(s) {
  G.speed = s;
  document.querySelectorAll('#speed button').forEach(b => b.classList.toggle('on', +b.dataset.speed === s));
}
let lastSpeed = 1;
addEventListener('keydown', e => {
  if (e.code === 'Space' && e.target.tagName !== 'SELECT') { e.preventDefault(); if (G.speed) { lastSpeed = G.speed; setSpeed(0); } else setSpeed(lastSpeed); }
  if (e.code === 'Escape') { $('viewer').hidden = true; UI.aim = false; $('btn-photo').classList.remove('aim'); }
});
for (const [id, key] of [['lyr-photo', 'photo'], ['lyr-old', 'old'], ['lyr-terrain', 'terrain'], ['lyr-traces', 'traces'], ['lyr-spots', 'spots']]) {
  $(id).checked = LAYERS[key];
  $(id).addEventListener('change', e => { LAYERS[key] = e.target.checked; });
}
document.querySelectorAll('.lyr-place').forEach(c => { c.checked = LAYERS.places[c.value]; c.addEventListener('change', () => { LAYERS.places[c.value] = c.checked; }); });
$('rule-camp').addEventListener('change', e => { G.rules.camp = e.target.checked; });
$('btn-hold').addEventListener('click', hold);
$('btn-rest').addEventListener('click', rest);
$('btn-center').addEventListener('click', () => centreOn(G.team.x, G.team.y));
$('btn-photo').addEventListener('click', aim);
$('btn-cache').addEventListener('click', leaveCache);
$('btn-new').addEventListener('click', () => overlay('A new expedition?', '<p>This expedition, its trail, signs and caches are given up, and a new team lands.</p><p>(Close this page instead to keep it: the game goes on while you are away.)</p>', 'Start over', reset));
$('viewer').addEventListener('click', () => { $('viewer').hidden = true; });
$('find-kind').addEventListener('change', () => { findAt = 0; });
$('find-list').addEventListener('click', e => {
  const row = e.target.closest('.find'); if (!row) return;
  const p = PLACES[+row.dataset.id];
  if (e.target.tagName === 'BUTTON') order({ kind: 'search', x: p.x, y: p.y, place: p.id }, e.shiftKey);
  else { LAYERS.places[p.kind] = true; document.querySelectorAll('.lyr-place').forEach(c => { c.checked = LAYERS.places[c.value]; }); centreOn(p.x, p.y); UI.flash = { x: p.x, y: p.y, until: performance.now() + 4000 }; }
});
if (!PHOTOS.length) { $('lyr-spots').parentElement.hidden = true; $('btn-photo').hidden = true; }
addEventListener('resize', resize);
for (const a of window.AREAS) {               // the maps: another one reloads the page with it
  const o = document.createElement('option'); o.value = a.name; o.textContent = a.title; o.selected = a.name === MAP.name;
  $('area').append(o);
}
$('area').addEventListener('change', e => { location.search = '?area=' + encodeURIComponent(e.target.value); });
addEventListener('visibilitychange', () => { if (document.hidden) save(); });
addEventListener('pagehide', save);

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
let last = performance.now(), saveAt = 0;
function frame(now) {
  const real = Math.min((now - last) / 1000, 0.25); last = now;
  if (G.started && !G.over) {
    let gdt = real * G.speed;
    G.clock += gdt;                            // (the renders' and the photographs' clock: with the game's speed)
    const m = gdt;
    while (gdt > 0) { const d = Math.min(gdt, 5); step(d); gdt -= d; }
    MAP.tick(m, G.team); deliver();
    follow(real * Math.max(G.speed, 1));
    if (now > saveAt) { saveAt = now + 10000; save(); }
  }
  draw(); panels(); finder();
  requestAnimationFrame(frame);
}

// --- the start -------------------------------------------------------------------------------------------------
$('credit').textContent = MAP.credit + ' · Orbital photos: painted-map diorama' + (MAP.years ? ', ' + MAP.years + ' years after.' : ', the land as it is today.');
resize();
const away = load();
if (QS.get('speed')) G.speed = +QS.get('speed');
$('rule-camp').checked = G.rules.camp;
setSpeed(G.speed);
MAP.onReady(() => {
  V.s = MAP.kind === 'tiles' ? Math.max(V.fit, Math.min(innerWidth, innerHeight) / window.TILESET.W * 0.8) : V.fit * 1.6;   // (a tile and a bit)
  centreOn(G.team.x, G.team.y);
}, (text, cls = 'ops') => radio(text, 'ops', cls));
if (G.started) {                               // an expedition under way: its radio, its photographs, the time away
  for (const e of G.log.slice(-150)) radioLine(e);
  for (const p of G.photos) thumb(p);
  if (away > 20 && !G.over) {
    const total = catchUp(away);
    const lines = UI.report.map(e => `<div class="${e.cls}"><span class="t">${clock(e.t)}</span> ${e.text}</div>`).join('');
    for (const e of UI.report) radioLine(e);
    $('gallery').innerHTML = '';
    for (const p of G.photos) thumb(p);
    overlay(`While you were away: ${span(total)}`, `<p>The team kept to its orders. It is now <b>${STATE_TEXT[G.team.state] || G.team.state}</b>, ${alive().length} of ${G.members.length} beacons live.</p>
      <div class="report">${lines || '<div class="dim">Nothing to report.</div>'}</div>`, 'Back to the console', () => { if (G.over) ending(); });
    save();
  } else if (G.over) ending();
} else {
  setup();
  const km = G.drop ? G.dropKm.toFixed(0) : 0;
  overlay('Project Odyssey',
    `<p>${MAP.years ? MAP.years + ' years after the people left. ' : ''}You are the coordinator, in orbit. Your field team of four has just landed${G.drop ? ' at the edge of Arad' : ''}.</p>
     <p>You do not move them: they walk on their own, in real time. You read their beacons and their radio, and you guide them with the station's tools: the <b>orbital photos</b> (sector by sector, as they go), the <b>old map</b> from before the fall, <b>field photographs</b>.</p>
     <p>${G.drop ? `<b>Chapter 1.</b> LIND was hurt on landing. Stop the bleeding, stock up on food and water, then march <b>${km} km east</b> to the drop zone, where a supply pod with a vehicle will come down. Expedition KEPLER came this way before you: its trail, caches and signs are still there.` : 'LIND was hurt on landing: find medical supplies.'}</p>
     <p class="dim">Click the map: move there. Click a place or a cache: search it, take it. Shift+click: queue it after the current order. The game goes on while you are away.</p>`,
    'Begin', () => {
      G.started = true;
      radio('Touchdown. Team of four on the ground, all beacons live.');
      radio('LIND took a bad cut on landing, bleeding. We have no medkits. Orbit, where do we find some?', 'team', 'alert');
      save();
    });
}
requestAnimationFrame(frame);
