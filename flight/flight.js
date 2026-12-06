// Flight test, step 1: a glider flying in real metres, drawn into a pre-rendered scene (a painted-map diorama) where it
// truly is. The scene is one picture with, for every pixel, the distance of what it shows, the ground's heights and the
// camera that rendered it (tools/export_flight.py -> data/<name>/scene.js): the glider is projected by that camera, goes
// faint where the picture's own ground is nearer than it (behind a crest), and lays its shadow where the sun's ray
// from it meets the ground. This step: no flight model yet, the glider is steered freely.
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
const P = { x: 0, y: 0, z: 0, hdg: 0, bank: 0, pitch: 0, v: 30, vz: 0 };
let start;
function reset() {
  const g = unproject(W * 0.46, H * 0.66) || { x: 0, y: 0, z: 1000 };   // over the valley before the wall
  start = { x: g.x, y: g.y, z: g.z + 700, hdg: ((S.cam.from_deg ?? 315) - 90) * RAD };   // along the picture, to the right
  Object.assign(P, start, { bank: 0, pitch: 0, vz: 0 });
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
let timeX = 1, follow = true, showHeights = false;
addEventListener('keydown', e => {
  if (e.key.startsWith('Arrow') || e.key === ' ') e.preventDefault();
  keys.add(e.key);
  if (e.key === 'f' || e.key === 'F') { follow = !follow; $('follow').checked = follow; }
  if (e.key === 'h' || e.key === 'H') { showHeights = !showHeights; $('heights').checked = showHeights; }
  if (e.key === 'r' || e.key === 'R') reset();
});
addEventListener('keyup', e => keys.delete(e.key));
addEventListener('blur', () => keys.clear());
$('follow').onchange = e => { follow = e.target.checked; };
$('heights').onchange = e => { showHeights = e.target.checked; };
$('reset').onclick = reset;
for (const b of document.querySelectorAll('[data-time]')) b.onclick = () => {
  timeX = +b.dataset.time;
  for (const o of document.querySelectorAll('[data-time]')) o.classList.toggle('on', o === b);
};

const BANK_MAX = 45 * RAD, BANK_RATE = 70 * RAD, CLIMB = 8, CLEAR_M = 4, GRAV = 9.81;
function step(dt) {                                   // this step: steered freely (no flight model yet)
  const want = (keys.has('ArrowRight') ? 1 : 0) - (keys.has('ArrowLeft') ? 1 : 0);
  const db = want * BANK_MAX - P.bank;
  P.bank += Math.sign(db) * Math.min(Math.abs(db), BANK_RATE * dt);
  P.v += ((keys.has('Shift') ? 60 : 30) - P.v) * Math.min(1, 2 * dt);
  P.hdg = (P.hdg + GRAV * Math.tan(P.bank) / P.v * dt + 2 * Math.PI) % (2 * Math.PI);
  const vz = ((keys.has('ArrowUp') ? 1 : 0) - (keys.has('ArrowDown') ? 1 : 0)) * CLIMB * (P.v / 30);
  P.vz += (vz - P.vz) * Math.min(1, 3 * dt);
  P.pitch = Math.atan2(P.vz, P.v);
  P.x += Math.sin(P.hdg) * P.v * dt; P.y += Math.cos(P.hdg) * P.v * dt; P.z += P.vz * dt;
  const g = groundAt(P.x, P.y);
  if (P.z < g + CLEAR_M) { P.z = g + CLEAR_M; P.vz = Math.max(P.vz, 0); }   // (it skims the ground; a crash comes with the flight model)
}

// --- the view: the picture fitted, zoomed and panned ---------------------------------------------------------------
const cv = $('view'), ctx = cv.getContext('2d');
const img = new Image();
img.src = 'data/' + S.name + '/scene.jpg';
const V = { s: 1, ox: 0, oy: 0, fit: 1 };             // screen px = picture px * s + o (device pixels)
const ZOOM_MAX = 1.6;                                 // screen px per picture px at most: the zoom ends at the render's pixels
let dpr = 1;
function resize() {
  dpr = window.devicePixelRatio || 1;
  cv.width = Math.round(innerWidth * dpr); cv.height = Math.round(innerHeight * dpr);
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
  const mx = e.clientX * dpr, my = e.clientY * dpr, k = Math.exp(-e.deltaY * 0.0015), s0 = V.s;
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
  const g = unproject((e.clientX * dpr - V.ox) / V.s, (e.clientY * dpr - V.oy) / V.s), tip = $('tip');   // the ground under the pointer
  if (g && !drag) {
    tip.style.display = 'block'; tip.style.left = e.clientX + 14 + 'px'; tip.style.top = e.clientY + 12 + 'px';
    tip.textContent = `ground ${Math.round(g.z)} m`;
  } else tip.style.display = 'none';
});
cv.addEventListener('pointerleave', () => { $('tip').style.display = 'none'; });
const toScreen = p => [p.u * V.s + V.ox, p.v * V.s + V.oy];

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
  const gp = project(P.x, P.y, gz), [gx, gy] = toScreen(gp), gHid = hidden(gp, 40);
  ctx.lineWidth = 1.5 * dpr; ctx.setLineDash([5 * dpr, 4 * dpr]);
  ctx.strokeStyle = 'rgba(255,255,255,0.75)'; ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(gx, gy); ctx.stroke();
  ctx.setLineDash([]);
  ctx.strokeStyle = gHid ? 'rgba(255,255,255,0.35)' : 'rgba(255,255,255,0.9)';
  ctx.beginPath(); ctx.ellipse(gx, gy, 6 * dpr, 3 * dpr, 0, 0, 7); ctx.stroke();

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
  const label = `${Math.round(P.z - gz)} m`;
  ctx.strokeText(label, sx, sy - 30 * dpr); ctx.fillText(label, sx, sy - 30 * dpr);
  if (sx < 0 || sy < 0 || sx > cv.width || sy > cv.height) {
    const ex = Math.max(18 * dpr, Math.min(cv.width - 18 * dpr, sx)), ey = Math.max(18 * dpr, Math.min(cv.height - 18 * dpr, sy));
    const an = Math.atan2(sy - ey, sx - ex);
    ctx.save(); ctx.translate(ex, ey); ctx.rotate(an); ctx.fillStyle = '#ffcf5a';
    ctx.beginPath(); ctx.moveTo(12 * dpr, 0); ctx.lineTo(-8 * dpr, 8 * dpr); ctx.lineTo(-8 * dpr, -8 * dpr); ctx.fill(); ctx.restore();
  }

  $('alt').textContent = `${Math.round(P.z)} m`;
  $('agl').textContent = `${Math.round(P.z - gz)} m`;
  $('spd').textContent = `${Math.round(P.v * 3.6)} km/h`;
  $('hdg').textContent = `${String(Math.round(P.hdg / RAD) % 360).padStart(3, '0')}°`;
  const part = all ? seen / all : 1;
  $('seen').textContent = part > 0.95 ? 'in view' : part < 0.05 ? 'behind the mountain' : 'half behind a crest';
  $('seen').className = part > 0.95 ? '' : 'hidden';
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
reset(); resize();
window.FLIGHT = { P, V, project, unproject, groundAt, sceneL, hidden, reset, step, draw };   // (for tests)
requestAnimationFrame(frame);
