// Flight test: a motor glider flying in real metres, drawn into a pre-rendered scene (a painted-map view) where it truly
// is. The scene is one picture with, for every pixel, the distance of what it shows, the ground's heights and the
// camera that drew it (tools/export_flight.py -> data/<name>/scene.js): the glider is projected by that camera, goes
// faint where the picture's own ground is nearer than it (behind a crest), and lays its shadow where the sun's ray
// from it meets the ground.
// Step 2: the flight model (a speed is set with the nose; the sink comes from the glider's polar, more in a turn, more
// with the airbrakes), the engine and its fuel, take-off from the grass strip and landing (on the strip or on any
// ground flat enough).
// Step 3: the air moves (the scene's 'air', made by the exporter from the ground, the sun, what covers the ground and
// the wind): thermals over the warmest ground, the wind rising on the slopes it meets and falling behind them, the air
// between the thermals coming down. Their map is drawn into the picture: rings up each thermal, colour on the slopes.
'use strict';
const S = window.SCENE, C = S.cam, W = S.W, H = S.H, D = S.depth, G = S.ground;
const $ = id => document.getElementById(id);
const RAD = Math.PI / 180;

function u16(b64) {                                   // base64 of little-endian uint16
  const s = atob(b64), n = s.length >> 1, a = new Uint16Array(n);
  for (let i = 0; i < n; i++) a[i] = s.charCodeAt(2 * i) | (s.charCodeAt(2 * i + 1) << 8);
  return a;
}
const DEPTH = u16(D.data), GROUND = u16(G.data);
const SUN = { x: Math.sin(S.sun.az * RAD) * Math.cos(S.sun.alt * RAD), y: Math.cos(S.sun.az * RAD) * Math.cos(S.sun.alt * RAD),
  z: Math.sin(S.sun.alt * RAD) };                     // towards the sun

// --- the scene's geometry ---------------------------------------------------------------------------------------
function groundAt(x, y) {                             // the ground's height (m), between the grid's points
  const gj = Math.max(0, Math.min(G.nx - 1.001, (x - G.x0) / G.cell)), gi = Math.max(0, Math.min(G.ny - 1.001, (G.y1 - y) / G.cell));
  const j = gj | 0, i = gi | 0, fx = gj - j, fy = gi - i, k = i * G.nx + j;
  return ((GROUND[k] * (1 - fx) + GROUND[k + 1] * fx) * (1 - fy) + (GROUND[k + G.nx] * (1 - fx) + GROUND[k + G.nx + 1] * fx) * fy) * G.unit;
}
function project(x, y, z) {                           // a point in metres -> the picture's pixel, its distance
  const px = x - C.x, py = y - C.y, d = px * C.fx + py * C.fy, zc = z - (px * px + py * py) / (2 * C.R);
  return { u: W / 2 + C.f * (px * C.rx + py * C.ry) / d, v: H * (0.5 + C.shift) + C.f * ((C.z - zc) / d - C.tanT),
    L: Math.hypot(px, py, C.z - zc) };
}
function sceneL(u, v) {                               // how far what the picture shows at (u, v) is; the sky: Infinity
  const j = Math.floor(u / D.step), i = Math.floor(v / D.step);
  if (j < 0 || i < 0 || j >= D.nx || i >= D.ny) return Infinity;
  const q = DEPTH[i * D.nx + j];
  return q === 65535 ? Infinity : q * D.unit;
}
function unproject(u, v) {                            // the ground the picture shows at (u, v), or null (the sky)
  const L = sceneL(u, v);
  if (!isFinite(L)) return null;
  const a = (u - W / 2) / C.f, b = (v - H * (0.5 + C.shift)) / C.f + C.tanT, d = L / Math.sqrt(1 + a * a + b * b);
  const x = C.x + d * (C.fx + C.rx * a), y = C.y + d * (C.fy + C.ry * a);
  return { x, y, z: groundAt(x, y) };
}
const HIDE_M = 40;                                    // m: the picture's ground this much nearer than a point hides it
const hidden = (p, more = 0) => p.L > sceneL(p.u, p.v) + HIDE_M + more;

// --- the glider ---------------------------------------------------------------------------------------------------
// its shape in its own axes (m): a forward, b to the right, c up; 18 m of wing
const SPAN = 18, WING_PX = 52;                       // m; px: its wing on the screen at least this wide
const MODEL = [   // (the wing's and the tail's chord drawn fuller than a real glider's: a few pixels must read as a glider)
  { c: '#f6f7f3', top: 1, p: [[0.9, 0, 0.3], [0.45, 9, 0.75], [-0.25, 9, 0.75], [-0.7, 0, 0.3], [-0.25, -9, 0.75], [0.45, -9, 0.75]] },         // the wing
  { c: '#e0432c', p: [[0.45, 9, 0.76], [0.52, 7.4, 0.69], [-0.33, 7.4, 0.69], [-0.25, 9, 0.76]] },                                              // its red tips
  { c: '#e0432c', p: [[0.45, -9, 0.76], [0.52, -7.4, 0.69], [-0.33, -7.4, 0.69], [-0.25, -9, 0.76]] },
  { c: '#eceee9', top: 1, p: [[3.6, 0, 0], [2.3, 0.45, 0.1], [-0.5, 0.36, 0.1], [-4.3, 0.14, 0.25], [-4.3, -0.14, 0.25], [-0.5, -0.36, 0.1], [2.3, -0.45, 0.1]] },   // the body, from above
  { c: '#e2e5e0', p: [[3.6, 0, 0], [2.4, 0, 0.5], [0.5, 0, 0.55], [-4.3, 0, 0.32], [-4.3, 0, 0.12], [0, 0, -0.4], [2.4, 0, -0.35]] },            // and from the side
  { c: '#f6f7f3', top: 1, p: [[-3.5, 0, 1.3], [-3.75, 1.7, 1.3], [-4.35, 1.7, 1.3], [-4.5, 0, 1.3], [-4.35, -1.7, 1.3], [-3.75, -1.7, 1.3]] },                    // the tailplane
  { c: '#e0432c', p: [[-3.1, 0, 0.3], [-3.7, 0, 1.35], [-4.5, 0, 1.35], [-4.4, 0, 0.25]] },                                                       // the fin
];
// --- the flight model -------------------------------------------------------------------------------------------
const GRAV = 9.81, KMH = 3.6;
const POLAR_A = 1.543e-5, POLAR_B = 11.22;            // the sink (m/s) in still air: A v^3 + n^2 B / v, n the turn's load
//                                                       (best glide 1:38 at 105 km/h, least sink 0.67 m/s at 80 km/h)
const V_STALL = 18, V_NE = 61, V_LIFT = 21.5;         // m/s: it stalls under 65 km/h, never over 220, leaves the ground at 77
const BRAKE_A = 6.5;                                  // the airbrakes out: this many times the form drag (1:12 at 95 km/h)
const ENG_CLIMB = 3.4;                                // m/s: the engine at full throttle, as a climb (about 2.7 net)
const FUEL_L = 20, FUEL_FULL_MIN = 14;                // litres in the tank; minutes of full throttle they last
const ENG_ACC = 2.3, ROLL_DRAG = 0.35, WHEEL_BRAKE = 2.8, ROUGH_DRAG = 0.7;   // m/s2 on the ground (rough: off the strip)
const BANK_MAX = 50 * RAD, BANK_RATE = 45 * RAD;
const GEAR_M = 0.7;                                   // m: the glider above the ground when it stands on its wheel
const LAND = { sink: 3.5, bank: 15 * RAD, v: 40, slope: 9, roll: 14 };   // a touchdown holds within these: m/s onto the
//                                                       ground, the bank, m/s of speed, the ground's slope (degrees); rolling
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const sinkAt = (v, n = 1, brake = false) => POLAR_A * v * v * v * (brake ? BRAKE_A : 1) + n * n * POLAR_B / v;

// --- the air: its own rise and fall at a place (m/s) -------------------------------------------------------------
const AIR = S.air || null, RIDGE = AIR ? u16(AIR.ridge.data) : null;
const TH = AIR ? AIR.thermals.map(([x, y, z, w, r, top]) => ({ x, y, z, w, r, top })) : [];   // a foot, the core's rise, a radius, a top
const TH_FOOT = 150, TH_CAP = 300;                    // m: a thermal gathers over its first 150 m, fades over its last 300
function ridgeAt(x, y) {                              // the wind's rise at the ground: up the slope it meets, down in its lee
  const A = AIR.ridge, gj = clamp((x - A.x0) / A.cell, 0, A.nx - 1.001), gi = clamp((A.y1 - y) / A.cell, 0, A.ny - 1.001);
  const j = gj | 0, i = gi | 0, fx = gj - j, fy = gi - i, k = i * A.nx + j;
  return ((RIDGE[k] * (1 - fx) + RIDGE[k + 1] * fx) * (1 - fy) + (RIDGE[k + A.nx] * (1 - fx) + RIDGE[k + A.nx + 1] * fx) * fy - A.zero) * A.unit;
}
function airParts(x, y, z) {                          // the thermals', the wind's and the sinking air's share, and their sum
  if (!AIR) return { thermal: 0, ridge: 0, sink: 0, w: 0 };
  const agl = Math.max(0, z - groundAt(x, y)), low = clamp(agl / TH_FOOT, 0, 1);
  let thermal = 0;
  for (const t of TH) {
    const d2 = (x - t.x) * (x - t.x) + (y - t.y) * (y - t.y);
    if (d2 < 9 * t.r * t.r && z < t.top) thermal += t.w * Math.exp(-d2 / (t.r * t.r)) * low * clamp((t.top - z) / TH_CAP, 0, 1);
  }
  const ridge = ridgeAt(x, y) * Math.exp(-agl / AIR.ridge.scale);
  const sink = z < AIR.base ? -AIR.sink * low * clamp(1 - thermal / (2 * AIR.sink), 0, 1) : 0;   // (none inside a thermal)
  return { thermal, ridge, sink, w: thermal + ridge + sink };
}
const airAt = (x, y, z) => airParts(x, y, z).w;
function slopeAt(x, y) {                              // the ground's gradient (east, north) and its slope in degrees
  const e = 15, gx = (groundAt(x + e, y) - groundAt(x - e, y)) / (2 * e), gy = (groundAt(x, y + e) - groundAt(x, y - e)) / (2 * e);
  return { gx, gy, deg: Math.atan(Math.hypot(gx, gy)) / RAD };
}
const ST = S.strip || null;                           // the grass strip: its middle, its axis, its length
function onStrip(x, y, pad = 0) {
  if (!ST) return false;
  const h = ST.heading * RAD, dx = x - ST.x, dy = y - ST.y, along = dx * Math.sin(h) + dy * Math.cos(h), across = dx * Math.cos(h) - dy * Math.sin(h);
  return Math.abs(along) <= ST.length / 2 + pad && Math.abs(across) <= ST.width / 2 + pad;
}

const P = { x: 0, y: 0, z: 0, hdg: 0, bank: 0, pitch: 0, v: 0, vz: 0, vset: 29, throttle: 0, fuel: FUEL_L, brake: false,
  state: 'ground', why: '', t: 0, air: 0, top: 0, dist: 0, flights: 0, wair: { thermal: 0, ridge: 0, sink: 0, w: 0 } };
let banner = { text: '', until: 0, keep: false }, roll = { key: 0, stop: false };
function say(text, keep = false) { banner = { text, until: performance.now() + 6000, keep }; }
function reset(inAir = false) {
  Object.assign(P, { bank: 0, pitch: 0, vz: 0, throttle: 0, fuel: FUEL_L, brake: false, why: '', t: 0, air: 0, top: 0, dist: 0, flights: 0 });
  if (ST && !inAir) {                                 // on the strip's end, facing down it
    const h = ST.heading * RAD, k = ST.length / 2 - 60;
    Object.assign(P, { x: ST.x + k * Math.sin(h), y: ST.y + k * Math.cos(h), hdg: (h + Math.PI) % (2 * Math.PI), v: 0, state: 'ground' });
    P.z = groundAt(P.x, P.y) + GEAR_M;
    say('On the strip. Hold W: the throttle up; it lifts off by itself at 77 km/h.');
  } else {                                            // in the air before the wall, the engine off
    const g = unproject(W * 0.46, H * 0.66) || { x: 0, y: 0, z: 1000 };
    Object.assign(P, { x: g.x, y: g.y, z: g.z + 700, hdg: ((C.from_deg ?? 315) - 90) * RAD, v: 29, vset: 29, state: 'air', flights: 1 });
    say('In the air before the wall, the engine off. ← → bank it: it stays banked; the other arrow levels it.');
  }
  P.top = P.z;
  if (V.fit) { V.s = Math.max(V.fit, ZOOM_MAX * 0.5); follow = true; $('follow').checked = true; centre(); }
}
function crash(why) {
  P.state = 'crashed'; P.why = why; P.v = 0; P.vz = 0; P.throttle = 0;
  say('Crashed: ' + why + '. R: back to the strip.', true);
}
function axes() {                                     // the glider's forward, right and up in the world
  const sh = Math.sin(P.hdg), ch = Math.cos(P.hdg), sp = Math.sin(P.pitch), cp = Math.cos(P.pitch);
  const F = [sh * cp, ch * cp, sp], R0 = [ch, -sh, 0];
  const U0 = [R0[1] * F[2] - R0[2] * F[1], R0[2] * F[0] - R0[0] * F[2], R0[0] * F[1] - R0[1] * F[0]];
  const sb = Math.sin(P.bank), cb = Math.cos(P.bank);
  return { F, R: [R0[0] * cb - U0[0] * sb, R0[1] * cb - U0[1] * sb, R0[2] * cb - U0[2] * sb],
    U: [U0[0] * cb + R0[0] * sb, U0[1] * cb + R0[1] * sb, U0[2] * cb + R0[2] * sb] };
}

// --- the keys and the clock ---------------------------------------------------------------------------------------
const keys = new Set();
const key = (...ks) => ks.some(k => keys.has(k));
let timeX = 1, follow = true, showHeights = false, showAir = !!AIR;
addEventListener('keydown', e => {
  if (e.key.startsWith('Arrow') || e.key === ' ') e.preventDefault();
  keys.add(e.key.length === 1 ? e.key.toLowerCase() : e.key);
  const k = e.key.toLowerCase();
  if (k === 'f') { follow = !follow; $('follow').checked = follow; }
  if (k === 'h') { showHeights = !showHeights; $('heights').checked = showHeights; }
  if (k === 't' && AIR) { showAir = !showAir; $('air').checked = showAir; }
  if (k === 'r') reset();
  if (k === 'a') reset(true);
  if (k === 'x') P.throttle = 0;
});
addEventListener('keyup', e => keys.delete(e.key.length === 1 ? e.key.toLowerCase() : e.key));
addEventListener('blur', () => keys.clear());
$('follow').onchange = e => { follow = e.target.checked; };
$('heights').onchange = e => { showHeights = e.target.checked; };
$('air').checked = showAir; $('air').disabled = !AIR;
$('air').onchange = e => { showAir = e.target.checked; };
$('reset').onclick = () => reset();
$('airstart').onclick = () => reset(true);
addEventListener('click', e => { if (e.target.closest && e.target.closest('button, input')) e.target.blur(); });   // (Space is the airbrakes, not the button last clicked)
for (const b of document.querySelectorAll('[data-time]')) b.onclick = () => {
  timeX = +b.dataset.time;
  for (const o of document.querySelectorAll('[data-time]')) o.classList.toggle('on', o === b);
};

function step(dt) {
  if (P.state === 'crashed') return;
  P.throttle = clamp(P.throttle + ((key('w') ? 1 : 0) - (key('s') ? 1 : 0)) * dt / 1.2, 0, 1);
  const had = P.fuel > 0, power = had ? P.throttle : 0;
  P.fuel = Math.max(0, P.fuel - power * FUEL_L / (FUEL_FULL_MIN * 60) * dt);
  if (had && P.fuel <= 0) say('The tank is empty: from here on it is a glider.');
  P.brake = key(' ');
  const turn = (key('ArrowRight') ? 1 : 0) - (key('ArrowLeft') ? 1 : 0);
  P.t += dt;
  if (P.state === 'ground') {
    // rolling: the engine's push against the wheel's drag, the brake, the slope under it; steered with the rudder
    const sl = slopeAt(P.x, P.y), up = sl.gx * Math.sin(P.hdg) + sl.gy * Math.cos(P.hdg), strip = onStrip(P.x, P.y, 5);
    let a = power * ENG_ACC - GRAV * up - 0.0009 * P.v * P.v;
    if (P.v > 0.05 || a > ROLL_DRAG) a -= ROLL_DRAG + (P.brake ? WHEEL_BRAKE : 0) + (strip ? 0 : ROUGH_DRAG);
    else a = 0;
    const was = P.v;
    P.v = Math.max(0, P.v + a * dt);
    P.hdg = (P.hdg + turn * 16 * RAD * clamp(P.v / 6, 0, 1) * dt + 2 * Math.PI) % (2 * Math.PI);
    P.x += Math.sin(P.hdg) * P.v * dt; P.y += Math.cos(P.hdg) * P.v * dt;
    P.z = groundAt(P.x, P.y) + GEAR_M; P.vz = 0; P.bank = 0; P.pitch = Math.atan(up); P.wair = airParts(P.x, P.y, P.z);
    if (sl.deg > LAND.roll && P.v > 8) return crash('the ground is too steep to roll on');
    if (was > 0.5 && P.v <= 0.5 && power < 0.05 && P.flights) {
      const d = ST ? Math.hypot(P.x - ST.x, P.y - ST.y) : 0;
      say(`${strip ? 'Landed on the strip' : `Landed out, ${(d / 1000).toFixed(1)} km from the strip`}: ${fmtTime(P.air)} in the air, ` +
        `the highest ${Math.round(P.top)} m, ${(P.dist / 1000).toFixed(1)} km flown, ${(FUEL_L - P.fuel).toFixed(1)} L of fuel used.`, true);
    }
    if (P.v >= V_LIFT && power > 0.3) {                // it flies (and holds the speed it left the ground at: its best climb)
      P.state = 'air'; P.vset = P.v; P.flights++;
      say('Airborne. ← → bank it: it stays banked and circles; the other arrow levels it. X cuts the engine.');
    }
    return;
  }
  // in the air: the bank stays where it is left (a circle is flown hands off); an arrow rolls it, and on the way
  // across it stops level: let the arrow go and press again to roll on
  if (turn) {
    if (turn !== roll.key) roll = { key: turn, stop: false };
    if (!roll.stop) {
      const was = P.bank;
      P.bank = clamp(P.bank + turn * BANK_RATE * dt, -BANK_MAX, BANK_MAX);
      if (was * turn < 0 && P.bank * turn >= 0) { P.bank = 0; roll.stop = true; }
    }
  } else {
    roll = { key: 0, stop: false };
    if (Math.abs(P.bank) < 4 * RAD) P.bank = 0;
  }
  const n = 1 / Math.cos(P.bank), vmin = V_STALL * Math.sqrt(n) * 1.04;
  // the nose sets a speed; the glider goes to it, trading height for speed and back (its energy is kept)
  P.vset = clamp(P.vset + ((key('ArrowDown') ? 1 : 0) - (key('ArrowUp') ? 1 : 0)) * 9 * dt, V_STALL * 1.06, V_NE);
  const acc = clamp((Math.max(P.vset, vmin) - P.v) / 1.8, -3.5, 3.5);
  P.wair = airParts(P.x, P.y, P.z);
  const energy = -sinkAt(P.v, n, P.brake) + power * ENG_CLIMB + P.wair.w;   // m/s of height, were the speed held
  P.vz = energy - P.v * acc / GRAV;
  P.v += acc * dt;
  P.hdg = (P.hdg + GRAV * Math.tan(P.bank) / P.v * dt + 2 * Math.PI) % (2 * Math.PI);
  const vh = Math.sqrt(Math.max(P.v * P.v - P.vz * P.vz, 0.25 * P.v * P.v));
  P.x += Math.sin(P.hdg) * vh * dt; P.y += Math.cos(P.hdg) * vh * dt; P.z += P.vz * dt;
  P.pitch += (Math.atan2(P.vz, vh) + 0.09 * clamp((30 - P.v) / 12, -0.5, 1) - P.pitch) * Math.min(1, 4 * dt);
  P.air += dt; P.dist += vh * dt; P.top = Math.max(P.top, P.z);
  const g = groundAt(P.x, P.y);
  if (P.z > g + GEAR_M) return;
  // it meets the ground: a landing when gentle, level, slow and on ground flat enough
  const sl = slopeAt(P.x, P.y), onto = -(P.vz - (sl.gx * Math.sin(P.hdg) + sl.gy * Math.cos(P.hdg)) * vh);
  P.z = g + GEAR_M;
  if (onto > LAND.sink) return crash(`it met the ground at ${onto.toFixed(0)} m/s`);
  if (Math.abs(P.bank) > LAND.bank) return crash('a wing touched the ground first');
  if (P.v > LAND.v) return crash(`too fast to land (${Math.round(P.v * KMH)} km/h)`);
  if (sl.deg > LAND.slope) return crash(`the slope is too steep to land on (${sl.deg.toFixed(0)} degrees)`);
  P.state = 'ground'; P.vz = 0; P.bank = 0; P.v = vh;
  say(`Touchdown at ${Math.round(P.v * KMH)} km/h${onStrip(P.x, P.y, 5) ? ', on the strip' : ''}. Space: the wheel brake.`);
}
function fmtTime(t) { const m = Math.floor(t / 60), s = Math.floor(t % 60); return m ? `${m} min ${String(s).padStart(2, '0')} s` : `${s} s`; }

// --- the view: the picture fitted, zoomed and panned ---------------------------------------------------------------
const cv = $('view'), ctx = cv.getContext('2d');
const img = new Image();
img.src = 'data/' + S.name + '/scene.jpg';
const V = { s: 1, ox: 0, oy: 0, fit: 1 };             // screen px = picture px * s + o (device pixels)
const ZOOM_MAX = 1.6;                                 // screen px per picture px at most: the zoom ends at the render's pixels
let dpr = 1;
function resize() {
  dpr = window.devicePixelRatio || 1;
  cv.width = Math.round(cv.clientWidth * dpr); cv.height = Math.round(cv.clientHeight * dpr);   // (the window beside the panel)
  const was = V.fit;
  V.fit = Math.max(cv.width / W, cv.height / H);     // the picture fills the window
  V.s = V.s === was || V.s < V.fit ? V.fit : V.s;
  clampView();
}
function clampView() {
  V.s = Math.max(V.fit, Math.min(V.s, Math.max(V.fit, ZOOM_MAX)));
  V.ox = Math.min(0, Math.max(cv.width - W * V.s, V.ox));
  V.oy = Math.min(0, Math.max(cv.height - H * V.s, V.oy));
}
addEventListener('resize', resize);
cv.addEventListener('wheel', e => {
  e.preventDefault();
  const mx = e.offsetX * dpr, my = e.offsetY * dpr, k = Math.exp(-e.deltaY * 0.0015), s0 = V.s;
  V.s = Math.max(V.fit, Math.min(V.s * k, Math.max(V.fit, ZOOM_MAX)));
  V.ox = mx - (mx - V.ox) * V.s / s0; V.oy = my - (my - V.oy) * V.s / s0;
  clampView();
}, { passive: false });
let drag = null;
cv.addEventListener('pointerdown', e => { drag = { x: e.clientX, y: e.clientY, ox: V.ox, oy: V.oy }; cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointerup', () => { drag = null; });
cv.addEventListener('pointermove', e => {
  if (drag) {
    V.ox = drag.ox + (e.clientX - drag.x) * dpr; V.oy = drag.oy + (e.clientY - drag.y) * dpr;
    if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 4 && follow) { follow = false; $('follow').checked = false; }
    clampView();
  }
  const g = unproject((e.offsetX * dpr - V.ox) / V.s, (e.offsetY * dpr - V.oy) / V.s), tip = $('tip');   // the ground under the pointer
  if (g && !drag) {
    tip.style.display = 'block'; tip.style.left = e.clientX + 14 + 'px'; tip.style.top = e.clientY + 12 + 'px';
    tip.textContent = `ground ${Math.round(g.z)} m`;
  } else tip.style.display = 'none';
});
cv.addEventListener('pointerleave', () => { $('tip').style.display = 'none'; });
const toScreen = p => [p.u * V.s + V.ox, p.v * V.s + V.oy];
function centre() {                                    // the view's middle on the glider
  const m = project(P.x, P.y, P.z);
  V.ox = cv.width / 2 - m.u * V.s; V.oy = cv.height / 2 - m.v * V.s;
  clampView();
}

// --- the heights' map: the ground's height the picture shows, in colours, a line every 100 m ---------------------
let heightsCv = null;
const RAMP = [[400, [70, 120, 90]], [800, [120, 160, 90]], [1100, [190, 190, 100]], [1400, [215, 160, 80]], [1700, [200, 110, 70]],
  [2000, [160, 90, 110]], [2300, [235, 235, 245]]];
function smoothL(u, v) {                              // the picture's distance between the depth's samples (not across a crest)
  const gj = u / D.step - 0.5, gi = v / D.step - 0.5, j = Math.max(0, Math.min(D.nx - 2, Math.floor(gj))), i = Math.max(0, Math.min(D.ny - 2, Math.floor(gi)));
  const k = i * D.nx + j, a = DEPTH[k], b = DEPTH[k + 1], c = DEPTH[k + D.nx], d = DEPTH[k + D.nx + 1];
  const lo = Math.min(a, b, c, d), hi = Math.max(a, b, c, d);
  if (hi === 65535 || hi - lo > 150 / D.unit) return sceneL(u, v);
  const fx = Math.max(0, Math.min(1, gj - j)), fy = Math.max(0, Math.min(1, gi - i));
  return ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy) * D.unit;
}
function makeHeights() {
  const nx = D.nx * 2, ny = D.ny * 2, st = D.step / 2, zs = new Float32Array(nx * ny);
  for (let i = 0; i < ny; i++) for (let j = 0; j < nx; j++) {
    const u = (j + 0.5) * st, v = (i + 0.5) * st, L = smoothL(u, v);
    if (!isFinite(L)) { zs[i * nx + j] = -1; continue; }
    const a = (u - W / 2) / C.f, b = (v - H * (0.5 + C.shift)) / C.f + C.tanT, d = L / Math.sqrt(1 + a * a + b * b);
    zs[i * nx + j] = groundAt(C.x + d * (C.fx + C.rx * a), C.y + d * (C.fy + C.ry * a));
  }
  heightsCv = document.createElement('canvas'); heightsCv.width = nx; heightsCv.height = ny;
  const c = heightsCv.getContext('2d'), im = c.createImageData(nx, ny), px = im.data;
  for (let i = 0; i < ny; i++) for (let j = 0; j < nx; j++) {
    const z = zs[i * nx + j], k = 4 * (i * nx + j);
    if (z < 0) continue;
    let n = 0; while (n < RAMP.length - 2 && z > RAMP[n + 1][0]) n++;
    const t = Math.max(0, Math.min(1, (z - RAMP[n][0]) / (RAMP[n + 1][0] - RAMP[n][0])));
    const zr = j + 1 < nx ? zs[i * nx + j + 1] : z, zd = i + 1 < ny ? zs[(i + 1) * nx + j] : z;   // a line where the 100 m band changes
    const b1 = Math.floor(z / 100), cut = (zr >= 0 && Math.floor(zr / 100) !== b1) || (zd >= 0 && Math.floor(zd / 100) !== b1);
    const five = cut && ((zr >= 0 && Math.floor(zr / 500) !== Math.floor(z / 500)) || (zd >= 0 && Math.floor(zd / 500) !== Math.floor(z / 500)));
    const line = five ? 0.3 : cut ? 0.6 : 1;
    for (let q = 0; q < 3; q++) px[k + q] = (RAMP[n][1][q] * (1 - t) + RAMP[n + 1][1][q] * t) * line;
    px[k + 3] = cut ? 215 : 150;
  }
  c.putImageData(im, 0, 0);
}

// --- the air's map: the wind's rise and fall on the slopes in colours, rings up each thermal ----------------------
let airCv = null;
const AIR_MAP_AGL = 150;                              // m over the ground: the wind's rise shown at this height
function makeAirMap() {
  const nx = D.nx, ny = D.ny, k = Math.exp(-AIR_MAP_AGL / AIR.ridge.scale);
  airCv = document.createElement('canvas'); airCv.width = nx; airCv.height = ny;
  const c = airCv.getContext('2d'), im = c.createImageData(nx, ny), px = im.data;
  for (let i = 0; i < ny; i++) for (let j = 0; j < nx; j++) {
    const g = unproject((j + 0.5) * D.step, (i + 0.5) * D.step);
    if (!g) continue;
    const w = ridgeAt(g.x, g.y) * k, a = clamp((Math.abs(w) - 0.25) / 2.2, 0, 1), q = 4 * (i * nx + j);
    if (w > 0) { px[q] = 255; px[q + 1] = 132; px[q + 2] = 38; } else { px[q] = 52; px[q + 1] = 120; px[q + 2] = 255; }
    px[q + 3] = 150 * Math.sqrt(a);
  }
  c.putImageData(im, 0, 0);
}
const TH_RGB = '255,232,130';                         // the thermals' yellow (the wind's rise on the slopes is orange)
function ring(t, z, r) {                              // a circle round a thermal's axis at a height, as the picture shows it
  ctx.beginPath();
  for (let n = 0; n < 24; n++) {
    const a = n / 24 * 2 * Math.PI, q = toScreen(project(t.x + r * Math.cos(a), t.y + r * Math.sin(a), z));
    n ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1]);
  }
  ctx.closePath();
}
function drawThermals() {
  const far = TH.map(t => ({ t, p: project(t.x, t.y, t.z) })).sort((a, b) => b.p.L - a.p.L);   // the far ones first
  ctx.textAlign = 'center'; ctx.font = `${Math.round(10 * dpr)}px ui-monospace, Consolas, monospace`;
  for (const { t, p } of far) {
    const [fx, fy] = toScreen(p), top = project(t.x, t.y, t.top), [tx, ty] = toScreen(top);
    if (fx < -200 || fx > cv.width + 200 || ty > cv.height + 100 || fy < -100) continue;
    const strong = clamp((t.w - 1.2) / 3, 0, 1), behind = hidden(p, 60);
    if (!behind) {                                    // its foot, laid on the ground
      ctx.beginPath();
      for (let n = 0; n < 24; n++) {
        const a = n / 24 * 2 * Math.PI, x = t.x + t.r * Math.cos(a), y = t.y + t.r * Math.sin(a), q = toScreen(project(x, y, groundAt(x, y)));
        n ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1]);
      }
      ctx.closePath(); ctx.fillStyle = `rgba(${TH_RGB},${(0.16 + 0.14 * strong).toFixed(2)})`; ctx.fill();
    }
    // its two sides (upright in the picture, as all that is upright), and a faint ring every 500 m
    ctx.lineWidth = (1 + strong) * dpr; ctx.strokeStyle = `rgba(${TH_RGB},${(0.4 + 0.3 * strong).toFixed(2)})`;
    for (const e of [-1, 1]) {
      const a = toScreen(project(t.x + e * t.r * C.rx, t.y + e * t.r * C.ry, t.z + (behind ? TH_FOOT : 0)));
      const b = toScreen(project(t.x + e * t.r * C.rx, t.y + e * t.r * C.ry, t.top));
      ctx.beginPath(); ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.stroke();
    }
    ctx.lineWidth = dpr;
    for (let z = t.z + 500; z < t.top - 200; z += 500) {
      ctx.strokeStyle = `rgba(${TH_RGB},${hidden(project(t.x, t.y, z), 60) ? 0.1 : 0.3})`;
      ring(t, z, t.r); ctx.stroke();
    }
    if (!hidden(top, 60)) {                           // its top, and the rise in its core
      ctx.lineWidth = (1 + strong) * dpr; ctx.strokeStyle = `rgba(${TH_RGB},0.9)`; ring(t, t.top, t.r); ctx.stroke();
      ctx.lineWidth = 3 * dpr; ctx.strokeStyle = 'rgba(0,0,0,0.65)'; ctx.fillStyle = `rgb(${TH_RGB})`;
      const label = `+${t.w.toFixed(1)}`;
      ctx.strokeText(label, tx, ty + 3.5 * dpr); ctx.fillText(label, tx, ty + 3.5 * dpr);
    }
  }
  // the thermals near the glider, at its own height: inside the white ring it rises
  if (P.state === 'air') for (const t of TH) {
    if (P.z <= t.z || P.z >= t.top || Math.hypot(P.x - t.x, P.y - t.y) > 2500) continue;
    ctx.lineWidth = 2 * dpr; ctx.strokeStyle = 'rgba(255,255,255,0.85)';
    ring(t, P.z, t.r); ctx.stroke();
  }
  // the wind, as it lies on the picture's ground
  const g = unproject(W / 2, H * 0.6) || { x: 0, y: 0, z: 1000 }, a = AIR.wind.frm * RAD;
  const q0 = toScreen(project(g.x, g.y, g.z)), q1 = toScreen(project(g.x - Math.sin(a) * 800, g.y - Math.cos(a) * 800, g.z));
  const an = Math.atan2(q1[1] - q0[1], q1[0] - q0[0]), ax = cv.width - 64 * dpr, ay = 52 * dpr, L = 22 * dpr;
  ctx.save(); ctx.translate(ax, ay); ctx.rotate(an);
  ctx.strokeStyle = 'rgba(0,0,0,0.55)'; ctx.fillStyle = '#fff';
  for (const pass of [0, 1]) {
    ctx.lineWidth = (pass ? 2 : 5) * dpr; if (pass) ctx.strokeStyle = '#fff';
    ctx.beginPath(); ctx.moveTo(-L, 0); ctx.lineTo(L, 0); ctx.moveTo(L - 9 * dpr, -6 * dpr); ctx.lineTo(L, 0); ctx.lineTo(L - 9 * dpr, 6 * dpr); ctx.stroke();
  }
  ctx.restore();
  ctx.font = `${Math.round(11 * dpr)}px ui-monospace, Consolas, monospace`; ctx.lineWidth = 3 * dpr; ctx.strokeStyle = 'rgba(0,0,0,0.6)'; ctx.fillStyle = '#fff';
  const text = `wind ${Math.round(AIR.wind.speed * KMH)} km/h`;
  ctx.strokeText(text, ax, ay + 30 * dpr); ctx.fillText(text, ax, ay + 30 * dpr);
}

// --- drawing ------------------------------------------------------------------------------------------------------
const spr = document.createElement('canvas'), sctx = spr.getContext('2d', { willReadFrequently: true });
function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  return `rgb(${Math.round((n >> 16) * k)},${Math.round((n >> 8 & 255) * k)},${Math.round((n & 255) * k)})`;
}
function shadowHit() {                                // where the sun's ray through the glider meets the ground
  let t0 = 0;
  for (let t = 15; t < 9000; t += 15) {
    if (P.z - SUN.z * t <= groundAt(P.x - SUN.x * t, P.y - SUN.y * t)) {
      let a = t0, b = t;
      for (let n = 0; n < 8; n++) { const m = (a + b) / 2; if (P.z - SUN.z * m <= groundAt(P.x - SUN.x * m, P.y - SUN.y * m)) b = m; else a = m; }
      return { x: P.x - SUN.x * b, y: P.y - SUN.y * b, t: b };
    }
    t0 = t;
  }
  return null;
}
function drawStrip() {                                // the grass strip, laid on the ground: mown grass, white ends
  const h = ST.heading * RAD, sh = Math.sin(h), ch = Math.cos(h), mid = project(ST.x, ST.y, ST.z);
  if (hidden(mid, 60)) return;
  const half = Math.max(ST.width / 2, 3 * dpr / (C.f / mid.L * V.s));     // (a few pixels wide at least)
  const at = (al, ac) => { const x = ST.x + al * sh + ac * ch, y = ST.y + al * ch - ac * sh; return toScreen(project(x, y, groundAt(x, y))); };
  const poly = (pts, fill) => { ctx.beginPath(); pts.forEach((q, n) => n ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1])); ctx.closePath(); ctx.fillStyle = fill; ctx.fill(); };
  const L = ST.length / 2, edge = [];
  for (let al = -L; al <= L; al += 50) edge.push(at(al, half));
  for (let al = L; al >= -L; al -= 50) edge.push(at(al, -half));
  poly(edge, 'rgba(206, 222, 150, 0.78)');
  for (const e of [-1, 1]) poly([at(e * L, half), at(e * L, -half), at(e * (L - 14), -half), at(e * (L - 14), half)], 'rgba(255,255,255,0.9)');
  if (V.s < V.fit * 1.6) {                            // its name while the picture is seen whole
    ctx.font = `${Math.round(11 * dpr)}px ui-monospace, Consolas, monospace`; ctx.textAlign = 'center';
    ctx.lineWidth = 3 * dpr; ctx.strokeStyle = 'rgba(0,0,0,0.55)'; ctx.fillStyle = '#fff';
    const q = toScreen(mid);
    ctx.strokeText('airstrip', q[0], q[1] + 18 * dpr); ctx.fillText('airstrip', q[0], q[1] + 18 * dpr);
  }
}
function draw() {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.fillStyle = '#0a0d0f'; ctx.fillRect(0, 0, cv.width, cv.height);
  const me = project(P.x, P.y, P.z);
  if (follow && V.s > V.fit * 1.02) {                 // the view kept on the glider when zoomed in
    V.ox += (cv.width / 2 - (me.u * V.s + V.ox)) * 0.08; V.oy += (cv.height / 2 - (me.v * V.s + V.oy)) * 0.08;
    clampView();
  }
  ctx.imageSmoothingQuality = 'high';
  if (img.complete && img.naturalWidth) ctx.drawImage(img, V.ox, V.oy, W * V.s, H * V.s);
  if (showHeights) { if (!heightsCv) makeHeights(); ctx.drawImage(heightsCv, V.ox, V.oy, W * V.s, H * V.s); }
  if (showAir && AIR) { if (!airCv) makeAirMap(); ctx.drawImage(airCv, V.ox, V.oy, W * V.s, H * V.s); }

  if (ST) drawStrip();
  if (showAir && AIR) drawThermals();
  // the glider's size on the screen: at least WING_PX of wing, its true size when that is larger
  const pxm = C.f / me.L * V.s, K = Math.max(1, WING_PX * dpr / (SPAN * pxm));
  const { F, R, U } = axes(), [sx, sy] = toScreen(me);
  const at = (o, a, b, c) => [o[0] + K * (a * F[0] + b * R[0] + c * U[0]), o[1] + K * (a * F[1] + b * R[1] + c * U[1]), o[2] + K * (a * F[2] + b * R[2] + c * U[2])];

  // its shadow, laid on the ground where the sun's ray from it lands
  const hit = shadowHit(), gz = groundAt(P.x, P.y);
  if (hit) {
    const hp = project(hit.x, hit.y, groundAt(hit.x, hit.y));
    if (!hidden(hp, 40)) {
      const sh = Math.sin(P.hdg), ch = Math.cos(P.hdg);
      ctx.fillStyle = `rgba(0,0,0,${(0.5 * Math.max(0.35, 1 - hit.t / 4000)).toFixed(3)})`;
      for (const m of MODEL) if (m.top) {
        ctx.beginPath();
        m.p.forEach(([a, b], n) => {
          const x = hit.x + K * (a * sh + b * ch), y = hit.y + K * (a * ch - b * sh), q = toScreen(project(x, y, groundAt(x, y)));
          n ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1]);
        });
        ctx.fill();
      }
    }
  }
  // the plumb line: straight down to the ground under it (upright in the picture: the camera's picture plane is)
  const agl = Math.max(0, P.z - gz - GEAR_M);
  if (agl > 3) {
    const gp = project(P.x, P.y, gz), [gx, gy] = toScreen(gp), gHid = hidden(gp, 40);
    ctx.lineWidth = 1.5 * dpr; ctx.setLineDash([5 * dpr, 4 * dpr]);
    ctx.strokeStyle = 'rgba(255,255,255,0.75)'; ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(gx, gy); ctx.stroke();
    ctx.setLineDash([]);
    ctx.strokeStyle = gHid ? 'rgba(255,255,255,0.35)' : 'rgba(255,255,255,0.9)';
    ctx.beginPath(); ctx.ellipse(gx, gy, 6 * dpr, 3 * dpr, 0, 0, 7); ctx.stroke();
  }

  // the glider itself, on its own small canvas: the pixels behind the picture's ground left faint
  const N = Math.ceil(Math.max(96 * dpr, SPAN * K * pxm * 1.5)) | 1;
  if (spr.width !== N) { spr.width = spr.height = N; }
  sctx.setTransform(1, 0, 0, 1, 0, 0); sctx.clearRect(0, 0, N, N);
  const o = [P.x, P.y, P.z];
  const polys = MODEL.map(m => {
    const w = m.p.map(([a, b, c]) => at(o, a, b, c)), pr = w.map(q => project(q[0], q[1], q[2]));
    const e1 = [w[1][0] - w[0][0], w[1][1] - w[0][1], w[1][2] - w[0][2]], e2 = [w[2][0] - w[0][0], w[2][1] - w[0][1], w[2][2] - w[0][2]];
    const nx = e1[1] * e2[2] - e1[2] * e2[1], ny = e1[2] * e2[0] - e1[0] * e2[2], nz = e1[0] * e2[1] - e1[1] * e2[0], nl = Math.hypot(nx, ny, nz) || 1;
    return { m, pr, L: pr.reduce((s, q) => s + q.L, 0) / pr.length, lit: Math.abs(nx * SUN.x + ny * SUN.y + nz * SUN.z) / nl };
  }).sort((a, b) => b.L - a.L);
  const path = q => {
    sctx.beginPath();
    q.pr.forEach((p, n) => { const [x, y] = toScreen(p); n ? sctx.lineTo(x - sx + N / 2, y - sy + N / 2) : sctx.moveTo(x - sx + N / 2, y - sy + N / 2); });
    sctx.closePath();
  };
  sctx.lineJoin = 'round'; sctx.lineWidth = 3 * dpr; sctx.strokeStyle = 'rgba(14,20,28,0.9)';
  for (const q of polys) { path(q); sctx.stroke(); }             // a dark rim under it all: white on a white wall still reads
  for (const q of polys) { path(q); sctx.fillStyle = shade(q.m.c, 0.72 + 0.28 * q.lit); sctx.fill(); }
  const id = sctx.getImageData(0, 0, N, N), px = id.data, x0 = Math.round(sx - N / 2), y0 = Math.round(sy - N / 2);
  let seen = 0, all = 0;
  for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) {
    const k = 4 * (i * N + j) + 3;
    if (!px[k]) continue;
    all++;
    if (me.L > sceneL((x0 + j + 0.5 - V.ox) / V.s, (y0 + i + 0.5 - V.oy) / V.s) + HIDE_M) px[k] = Math.round(px[k] * 0.22); else seen++;
  }
  sctx.putImageData(id, 0, 0);
  ctx.drawImage(spr, x0, y0);

  // its height above the ground beside it; an arrow at the window's edge when it is outside
  ctx.font = `${Math.round(11 * dpr)}px ui-monospace, Consolas, monospace`; ctx.textAlign = 'center';
  ctx.lineWidth = 3 * dpr; ctx.strokeStyle = 'rgba(0,0,0,0.6)'; ctx.fillStyle = '#fff';
  if (agl > 3) { const label = `${Math.round(agl)} m`; ctx.strokeText(label, sx, sy - 30 * dpr); ctx.fillText(label, sx, sy - 30 * dpr); }
  if (sx < 0 || sy < 0 || sx > cv.width || sy > cv.height) {
    const ex = clamp(sx, 18 * dpr, cv.width - 18 * dpr), ey = clamp(sy, 18 * dpr, cv.height - 18 * dpr);
    const an = Math.atan2(sy - ey, sx - ex);
    ctx.save(); ctx.translate(ex, ey); ctx.rotate(an); ctx.fillStyle = '#ffcf5a';
    ctx.beginPath(); ctx.moveTo(12 * dpr, 0); ctx.lineTo(-8 * dpr, 8 * dpr); ctx.lineTo(-8 * dpr, -8 * dpr); ctx.fill(); ctx.restore();
  }

  // the instruments
  const flying = P.state === 'air', power = P.fuel > 0 ? P.throttle : 0;
  $('spd').textContent = `${Math.round(P.v * KMH)} km/h`;
  $('vset').textContent = flying ? `set ${Math.round(P.vset * KMH)}` : '';
  $('vario').textContent = `${P.vz >= 0 ? '+' : '−'}${Math.abs(P.vz).toFixed(1)} m/s`;
  $('vario').className = P.vz > 0.05 ? 'up' : P.vz < -0.05 ? 'down' : '';
  $('variobar').style.cssText = `left:${P.vz >= 0 ? 50 : 50 - Math.min(50, -P.vz * 10)}%;width:${Math.min(50, Math.abs(P.vz) * 10)}%;background:${P.vz >= 0 ? '#7fe0a8' : '#ff8a6a'}`;
  const wa = P.wair, what = Math.abs(wa.w) < 0.15 ? 'still' : wa.thermal > Math.max(Math.abs(wa.ridge), 0.3) ? 'thermal'
    : Math.abs(wa.ridge) > 0.2 ? (wa.ridge > 0 ? 'slope wind' : 'lee') : 'sink';
  $('airw').textContent = what === 'still' ? 'still' : `${what} ${wa.w >= 0 ? '+' : '−'}${Math.abs(wa.w).toFixed(1)} m/s`;
  $('airw').className = wa.w > 0.15 ? 'up' : wa.w < -0.15 ? 'down' : '';
  $('alt').textContent = `${Math.round(P.z)} m`;
  $('agl').textContent = `${Math.round(agl)} m`;
  $('glide').textContent = flying && P.vz < -0.05 ? `1:${Math.min(99, Math.round(Math.sqrt(Math.max(P.v * P.v - P.vz * P.vz, 0)) / -P.vz))}` : '–';
  $('hdg').textContent = `${String(Math.round(P.hdg / RAD) % 360).padStart(3, '0')}°`;
  const bk = Math.round(Math.abs(P.bank) / RAD);
  $('bank').textContent = bk ? `${bk}° ${P.bank > 0 ? 'right' : 'left'}` : 'level';
  $('thr').textContent = `${Math.round(P.throttle * 100)}%${P.brake ? (flying ? ' · airbrakes' : ' · brake') : ''}`;
  $('thrbar').style.width = `${P.throttle * 100}%`;
  const left = power > 0.02 ? P.fuel / (power * FUEL_L / FUEL_FULL_MIN) : Infinity;
  $('fuel').textContent = `${P.fuel.toFixed(1)} L` + (isFinite(left) ? ` · ${left < 1 ? Math.round(left * 60) + ' s' : Math.round(left) + ' min'}` : '');
  $('fuelbar').style.width = `${P.fuel / FUEL_L * 100}%`;
  $('fuelbar').style.background = P.fuel / FUEL_L < 0.2 ? '#ff8a6a' : '#9ad8ff';
  const part = all ? seen / all : 1;
  const slowest = flying && P.v < V_STALL * Math.sqrt(1 / Math.cos(P.bank)) * 1.06;   // (it flies no slower: more in a turn)
  $('seen').textContent = P.state === 'crashed' ? 'crashed' : !flying ? (P.v > 0.5 ? 'rolling' : 'on the ground')
    : part < 0.05 ? 'behind the mountain' : part <= 0.95 ? 'half behind a crest' : slowest ? 'at its slowest' : 'in the air';
  $('seen').className = P.state === 'crashed' || (flying && part <= 0.95) ? 'hidden' : '';
  const b = $('banner'), show = banner.text && (banner.keep || performance.now() < banner.until);
  if (show) b.textContent = banner.text;
  b.style.display = show ? 'block' : 'none';
}

// --- the loop -----------------------------------------------------------------------------------------------------
let last = performance.now();
function frame(now) {
  let dt = Math.min(0.1, (now - last) / 1000) * timeX; last = now;
  for (; dt > 0; dt -= 0.02) step(Math.min(dt, 0.02));
  draw();
  requestAnimationFrame(frame);
}
$('title').textContent = '· ' + S.title;
$('credit').textContent = S.credit;
if (ST) ST.width = ST.width || 30;
resize(); reset();
window.FLIGHT = { P, V, keys, project, unproject, groundAt, sceneL, hidden, reset, step, draw, sinkAt, onStrip, airAt, airParts, TH, AIR };   // (for tests)
requestAnimationFrame(frame);
