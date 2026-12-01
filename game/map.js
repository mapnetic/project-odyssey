// The map the game plays on, behind one interface (window.MAP), from either kind of data:
//   - an area (data/<name>/area.js, window.AREA: one perspective photo and its grids, tools/export_area.py);
//   - a block of tiles (data/<name>/tileset.js and t_<i>_<j>.js, window.TILESET and TILE_DATA, tools/export_tiles.py):
//     the seamless orthographic map (one camera for the country, looking north), each tile's photo shown only once
//     the station has "rendered" it: the start tile at the landing, the next ones as the team comes near them or its
//     route enters them (one at a time, RENDER_S real seconds each, as long as a render takes on a computer).
// MAP: name, credit, years, landing {x, y}, places [...], walk {x0, y1, cell, nx, ny, scale, cost}, heightAt(x, y),
// toPhoto(x, y) -> [X, Y] (the map's pixels) or null, toWorld(X, Y) -> [x, y] or null, bounds {X0, Y0, X1, Y1},
// drawBase(ctx, photos) (in the map's pixels), drawOld(ctx) (the old map over the photos), drawTerrain(ctx), names
// (the old map's localities), tick(dt, team) (dt: real seconds, also those passed while the player was away),
// route(path), status() (text), save() / restore(state) (which tiles have their photo), sectorOf(x, y).
'use strict';

function decode(s, Type) {
  const bin = atob(s);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new Type(bytes.buffer);
}
function costColour(c) {                         // the walking cost as the terrain layer's colours
  return c === 0 ? 'rgba(255,60,60,0.50)' : c < 1.3 ? 'rgba(90,255,200,0.55)' : c < 2 ? 'rgba(200,255,120,0.12)'
    : c < 3 ? 'rgba(255,200,80,0.40)' : 'rgba(255,120,60,0.50)';
}

// --- an area: one perspective photo ----------------------------------------------------------------------------
function areaMap(A) {
  const walk = { ...A.walk, cost: decode(A.walk.cost, Uint8Array) };
  const V = { ...A.view, u: decode(A.view.u, Int16Array), v: decode(A.view.v, Int16Array), h: decode(A.view.h, Int16Array) };
  const NONE = -32768;
  const photo = new Image();
  photo.src = 'data/' + A.name + '/' + A.photo.file;
  function toPhoto(x, y) {
    const fx = (x - V.x0) / V.cell, fy = (V.y1 - y) / V.cell;
    const j = Math.min(Math.max(Math.floor(fx), 0), V.nx - 2), i = Math.min(Math.max(Math.floor(fy), 0), V.ny - 2);
    const s = fx - j, t = fy - i, k = i * V.nx + j;
    const u00 = V.u[k], u01 = V.u[k + 1], u10 = V.u[k + V.nx], u11 = V.u[k + V.nx + 1];
    if (u00 === NONE || u01 === NONE || u10 === NONE || u11 === NONE) return null;
    const v00 = V.v[k], v01 = V.v[k + 1], v10 = V.v[k + V.nx], v11 = V.v[k + V.nx + 1];
    return [((u00 * (1 - s) + u01 * s) * (1 - t) + (u10 * (1 - s) + u11 * s) * t) / 4,
            ((v00 * (1 - s) + v01 * s) * (1 - t) + (v10 * (1 - s) + v11 * s) * t) / 4];
  }
  function heightAt(x, y) {
    const j = Math.min(Math.max(Math.round((x - V.x0) / V.cell), 0), V.nx - 1);
    const i = Math.min(Math.max(Math.round((V.y1 - y) / V.cell), 0), V.ny - 1);
    return V.h[i * V.nx + j];
  }
  function toWorld(px, py) {                     // the nearest node, then Newton steps on toPhoto
    let best = Infinity, bk = -1;
    for (let k = 0; k < V.u.length; k++) {
      if (V.u[k] === NONE) continue;
      const du = V.u[k] / 4 - px, dv = V.v[k] / 4 - py, d = du * du + dv * dv;
      if (d < best) { best = d; bk = k; }
    }
    if (bk < 0) return null;
    let x = V.x0 + (bk % V.nx) * V.cell, y = V.y1 - Math.floor(bk / V.nx) * V.cell;
    for (let it = 0; it < 5; it++) {
      const p = toPhoto(x, y), px1 = toPhoto(x + 1, y), py1 = toPhoto(x, y + 1);
      if (!p || !px1 || !py1) break;
      const a = px1[0] - p[0], b = py1[0] - p[0], c = px1[1] - p[1], d = py1[1] - p[1], det = a * d - b * c;
      if (Math.abs(det) < 1e-9) break;
      const ex = px - p[0], ey = py - p[1];
      x += (d * ex - b * ey) / det; y += (-c * ex + a * ey) / det;
    }
    return [x, y];
  }
  const costAt = (x, y) => {
    const i = Math.floor((walk.y1 - y) / walk.cell), j = Math.floor((x - walk.x0) / walk.cell);
    return i >= 0 && i < walk.ny && j >= 0 && j < walk.nx ? walk.cost[i * walk.nx + j] / walk.scale : 0;
  };
  let terrain = null;
  function buildTerrain() {
    const c = document.createElement('canvas'); c.width = A.photo.W; c.height = A.photo.H;
    const g = c.getContext('2d');
    for (let i = 0; i < V.ny - 1; i++) for (let j = 0; j < V.nx - 1; j++) {
      const k = i * V.nx + j, ks = [k, k + 1, k + V.nx + 1, k + V.nx];
      if (ks.some(q => V.u[q] === NONE)) continue;
      const x = V.x0 + (j + 0.5) * V.cell, y = V.y1 - (i + 0.5) * V.cell, q4 = V.cell / 4;
      const cs = [[-q4, -q4], [q4, -q4], [-q4, q4], [q4, q4]].map(([a, b]) => costAt(x + a, y + b));
      const open = cs.filter(v => v > 0);
      g.fillStyle = costColour(open.length < 2 ? 0 : Math.min(...open));
      g.beginPath();
      ks.forEach((q, n) => n ? g.lineTo(V.u[q] / 4, V.v[q] / 4) : g.moveTo(V.u[q] / 4, V.v[q] / 4));
      g.closePath(); g.fill();
    }
    return c;
  }
  return {
    kind: 'area', name: A.name, credit: A.credit, years: A.years, landing: A.landing, places: A.places, walk,
    heightAt, toPhoto, toWorld, bounds: { X0: 0, Y0: 0, X1: A.photo.W, Y1: A.photo.H }, photoReady: () => photo.complete,
    onReady(f) { photo.onload = f; if (photo.complete) f(); },
    drawBase(ctx, photos) {
      if (photos && photo.complete) ctx.drawImage(photo, 0, 0);
      else {
        ctx.strokeStyle = 'rgba(120,200,160,0.12)'; ctx.lineWidth = 1;
        for (let x = 0; x <= A.photo.W; x += 64) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, A.photo.H); ctx.stroke(); }
        for (let y = 0; y <= A.photo.H; y += 64) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(A.photo.W, y); ctx.stroke(); }
      }
    },
    drawTerrain(ctx) { terrain = terrain || buildTerrain(); ctx.drawImage(terrain, 0, 0); },
    drawOld() {}, names: [], tick() {}, route() {}, status: () => '', save: () => null, restore() {}, sectorOf: () => '',
  };
}

// --- a block of tiles: the seamless orthographic map, rendered where the team goes -------------------------------
const RENDER_S = +(new URLSearchParams(location.search).get('render') || 180);   // real seconds a tile's render takes
const NEAR_EDGE_M = 600;                         // the team this near a tile it has no photo of: that one next
function tileMap(T, D) {
  const S = T.S, W = T.W, H = T.H, sp = Math.sin(T.pitch * Math.PI / 180), cp = Math.cos(T.pitch * Math.PI / 180);
  const key = (i, j) => i + '_' + j;
  const tiles = {};
  for (const t of T.tiles) {
    const d = D[key(t.i, t.j)];
    if (d) tiles[key(t.i, t.j)] = { i: t.i, j: t.j, photo: t.photo, data: d, state: 'none', img: null, t0: 0, old: null, canvas: null };
  }
  const list = Object.values(tiles);
  const imin = Math.min(...list.map(t => t.i)), imax = Math.max(...list.map(t => t.i));
  const jmin = Math.min(...list.map(t => t.j)), jmax = Math.max(...list.map(t => t.j));
  const n = list[0].data.walk.n, m = list[0].data.h.n, cell = list[0].data.walk.cell, hcell = list[0].data.h.cell;
  // one walking grid, one grid of the old map's kinds and one height grid over the whole block (a tile without
  // data: no way through, height 0)
  const walk = { x0: imin * S, y1: (jmax + 1) * S, cell, nx: (imax - imin + 1) * n, ny: (jmax - jmin + 1) * n,
                 scale: list[0].data.walk.scale };
  walk.cost = new Uint8Array(walk.nx * walk.ny);
  const kindG = new Uint8Array(walk.nx * walk.ny);
  const HN = { x0: imin * S, y1: (jmax + 1) * S, cell: hcell, nx: (imax - imin + 1) * (m - 1) + 1, ny: (jmax - jmin + 1) * (m - 1) + 1 };
  HN.h = new Float32Array(HN.nx * HN.ny);
  const places = [], names = [];
  let zlo = Infinity, zhi = -Infinity;
  for (const t of list) {
    const c = decode(t.data.walk.cost, Uint8Array), r0 = (jmax - t.j) * n, c0 = (t.i - imin) * n;
    const kd = t.data.walk.kind ? decode(t.data.walk.kind, Uint8Array) : null;
    for (let r = 0; r < n; r++) {
      walk.cost.set(c.subarray(r * n, (r + 1) * n), (r0 + r) * walk.nx + c0);
      if (kd) kindG.set(kd.subarray(r * n, (r + 1) * n), (r0 + r) * walk.nx + c0);
    }
    const h = decode(t.data.h.h, Int16Array), hr0 = (jmax - t.j) * (m - 1), hc0 = (t.i - imin) * (m - 1);
    for (let r = 0; r < m; r++) for (let k = 0; k < m; k++) {
      HN.h[(hr0 + r) * HN.nx + hc0 + k] = h[r * m + k];
      if (h[r * m + k] < zlo) zlo = h[r * m + k];
      if (h[r * m + k] > zhi) zhi = h[r * m + k];
    }
    places.push(...t.data.places);
    names.push(...(t.data.names || []));
    t.data.walk.cost = t.data.walk.kind = t.data.h.h = null;   // (decoded: the strings let go)
  }
  function heightAt(x, y) {
    const fx = (x - HN.x0) / HN.cell, fy = (HN.y1 - y) / HN.cell;
    const j = Math.min(Math.max(Math.floor(fx), 0), HN.nx - 2), i = Math.min(Math.max(Math.floor(fy), 0), HN.ny - 2);
    const s = Math.min(Math.max(fx - j, 0), 1), t = Math.min(Math.max(fy - i, 0), 1), k = i * HN.nx + j, a = HN.h;
    return (a[k] * (1 - s) + a[k + 1] * s) * (1 - t) + (a[k + HN.nx] * (1 - s) + a[k + HN.nx + 1] * s) * t;
  }
  const toPhoto = (x, y) => [x / S * W, -(y * sp + heightAt(x, y) * cp) / (S * sp) * H];
  function toWorld(X, Y) {
    const x = X * S / W, v = -Y * S * sp / H;
    let y = v / sp;
    for (let it = 0; it < 8; it++) y = (v - heightAt(x, y) * cp) / sp;
    return [x, y];
  }
  const tileOf = (x, y) => tiles[key(Math.floor(x / S), Math.floor(y / S))];
  const at = (g, x, y) => {
    const i = Math.floor((walk.y1 - y) / walk.cell), j = Math.floor((x - walk.x0) / walk.cell);
    return i >= 0 && i < walk.ny && j >= 0 && j < walk.nx ? g[i * walk.nx + j] : 0;
  };
  // a tile's ground painted as the photo would place it: the old map (roads, water, buildings, woods) or the
  // walking cost (the terrain layer); made one tile a frame, when first drawn
  const K = T.kinds || {}, OLD_MAP = { [K.road]: '#c9b98c', [K.water]: '#2f6a8c', [K.building]: '#6e6258', [K.forest]: '#22492d',
                                       [K.scrub]: '#34492a', [K.rock]: '#5a5650' };
  const OLD_ORDER = [K.road, K.water, K.building, K.forest, K.scrub, K.rock];
  function paint(t, colour) {
    const X0 = t.i * W, Y0 = Math.floor(-((t.j + 1) * S * sp + (zhi + 50) * cp) / (S * sp) * H);
    const Y1 = Math.ceil(-(t.j * S * sp + (zlo - 50) * cp) / (S * sp) * H);
    const k = Math.min(1, 960 / W);              // (painted at 960 px a tile at most: its cells are 10 m)
    const c = document.createElement('canvas'); c.width = Math.ceil(W * k); c.height = Math.ceil((Y1 - Y0) * k);
    const g = c.getContext('2d');
    g.scale(k, k);
    const step = cell * 2, q4 = step / 4, offs = [[q4, q4], [3 * q4, q4], [q4, 3 * q4], [3 * q4, 3 * q4]];
    for (let y = t.j * S; y < (t.j + 1) * S; y += step) for (let x = t.i * S; x < (t.i + 1) * S; x += step) {
      const col = colour(offs.map(([a, b]) => [x + a, y + b]));
      if (!col) continue;
      g.fillStyle = col;
      const ps = [[x, y], [x + step, y], [x + step, y + step], [x, y + step]].map(([a, b]) => toPhoto(a, b));
      g.beginPath();
      ps.forEach(([a, b], k) => k ? g.lineTo(a - X0, b - Y0) : g.moveTo(a - X0, b - Y0));
      g.closePath(); g.fill();
    }
    return { c, X0, Y0, w: W, h: Y1 - Y0 };
  }
  const oldColour = pts => {
    const ks = pts.map(([x, y]) => at(kindG, x, y));
    const k = OLD_ORDER.find(o => ks.filter(v => v === o).length >= (o === K.road ? 1 : 2));
    return k === undefined ? null : OLD_MAP[k];
  };
  const costColour4 = pts => {
    const open = pts.map(([x, y]) => at(walk.cost, x, y) / walk.scale).filter(v => v > 0);
    return costColour(open.length < 2 ? 0 : Math.min(...open));
  };
  let built = 0;                                 // (a canvas a frame at most)
  const layer = (t, which) => {
    if (!t[which] && !built) { built = 1; t[which] = paint(t, which === 'old' ? oldColour : costColour4); }
    return t[which];
  };
  // the renders: the station asks for one tile at a time; its clock runs with the game's real seconds, also those
  // passed while the player was away (tick)
  const queue = [];
  let routeTiles = [], clk = 0, say = () => {};
  function request(t, why) {
    if (!t || t.state !== 'none') return;
    t.state = 'queued'; t.why = why; queue.push(t);
  }
  function load(t, done) {
    t.state = 'loading'; t.img = new Image();
    t.img.onload = () => { t.state = 'ready'; if (done) done(); };
    t.img.onerror = () => { t.state = 'failed'; if (done) done(); };
    t.img.src = `data/${T.name}/p_${key(t.i, t.j)}.jpg`;
  }
  function finish(t) {
    if (!t.photo) { t.state = 'failed'; say(`No usable photo of sector ${t.i}/${t.j} came back. The old map only, there.`, 'alert'); return; }
    load(t); say(`The orbital photo of sector ${t.i}/${t.j} is in.`);
  }
  return {
    kind: 'tiles', name: T.name, credit: T.credit, years: T.years, landing: T.landing, places, names, walk, heightAt, toPhoto,
    toWorld, tiles, S, east: (imax + 1) * S, west: imin * S, south: jmin * S, north: (jmax + 1) * S,
    sectorOf: (x, y) => `${Math.floor(x / S)}/${Math.floor(y / S)}`,
    bounds: { X0: imin * W, Y0: -(jmax + 1) * H - 40, X1: (imax + 1) * W, Y1: -jmin * H + 10 },
    onReady(f, radioSay) {
      say = radioSay || say;
      const st = tiles[key(T.start[0], T.start[1])];
      if (st && st.photo && st.state === 'none') load(st, f); else f();   // (the landing zone: photographed before the landing)
    },
    save: () => ({ ready: list.filter(t => t.state === 'ready' || t.state === 'loading').map(t => key(t.i, t.j)),
                   failed: list.filter(t => t.state === 'failed').map(t => key(t.i, t.j)), clk }),
    restore(st) {
      if (!st) return;
      clk = st.clk || 0;
      for (const k of st.ready || []) if (tiles[k] && tiles[k].photo) load(tiles[k]);
      for (const k of st.failed || []) if (tiles[k] && !tiles[k].photo) tiles[k].state = 'failed';   // (a photo that has come since: asked for again)
    },
    drawBase(ctx, photos) {
      built = 0;
      for (const t of list) { ctx.fillStyle = '#0a0f0d'; ctx.fillRect(t.i * W, -(t.j + 1) * H, W, H); }
      ctx.globalAlpha = 0.85;                    // the old map under all (the photos cover it where they are)
      for (const t of list) if (!(photos && t.state === 'ready')) { const o = layer(t, 'old'); if (o) ctx.drawImage(o.c, o.X0, o.Y0, o.w, o.h); }
      ctx.globalAlpha = 1;
      for (const t of list) {
        const x = t.i * W, y = -(t.j + 1) * H;
        if (photos && t.state === 'ready') { ctx.drawImage(t.img, x, y, W, H); continue; }
        ctx.strokeStyle = 'rgba(120,200,160,0.25)'; ctx.lineWidth = 1; ctx.strokeRect(x + 0.5, y + 0.5, W - 1, H - 1);
        ctx.fillStyle = 'rgba(160,220,190,0.75)'; ctx.font = '14px ui-monospace, Consolas, monospace';
        const label = t.state === 'rendering' ? `rendering ${Math.min(99, Math.floor(100 * (clk - t.t0) / RENDER_S))}%`
          : t.state === 'queued' ? 'photo requested' : t.state === 'failed' ? 'no photo' : t.state === 'loading' ? 'receiving'
          : photos ? 'no orbital photo' : '';
        ctx.fillText(`sector ${t.i}/${t.j}  ${label}`, x + 12, y + 22);
        if (t.state === 'rendering') {           // the scan line
          ctx.fillStyle = 'rgba(127,224,168,0.25)'; ctx.fillRect(x, y + (((clk - t.t0) / RENDER_S) % 1) * H, W, 3);
        }
      }
    },
    drawOld(ctx) {                               // the old map over the photos
      ctx.globalAlpha = 0.7;
      for (const t of list) if (t.state === 'ready') { const o = layer(t, 'old'); if (o) ctx.drawImage(o.c, o.X0, o.Y0, o.w, o.h); }
      ctx.globalAlpha = 1;
    },
    drawTerrain(ctx) { for (const t of list) { const o = layer(t, 'canvas'); if (o) ctx.drawImage(o.c, o.X0, o.Y0, o.w, o.h); } },
    route(path) {                                // the tiles the planned route enters, in its order
      routeTiles = [];
      for (const p of path || []) { const t = tileOf(p.x !== undefined ? p.x : p[0], p.y !== undefined ? p.y : p[1]); if (t && !routeTiles.includes(t)) routeTiles.push(t); }
    },
    tick(dt, team) {
      clk += dt;
      const here = tileOf(team.x, team.y);
      request(here, 'the team is in it');
      for (const t of routeTiles) request(t, 'on the route');
      if (here) for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) {
        const t = tiles[key(here.i + di, here.j + dj)];
        if (!t || t.state !== 'none') continue;
        const dx = Math.max(t.i * S - team.x, 0, team.x - (t.i + 1) * S), dy = Math.max(t.j * S - team.y, 0, team.y - (t.j + 1) * S);
        if (Math.hypot(dx, dy) < NEAR_EDGE_M) request(t, 'the team is near it');
      }
      for (const t of list) if (t.state === 'rendering' && clk - t.t0 >= RENDER_S) finish(t);
      if (!list.some(t => t.state === 'rendering') && queue.length) {
        const t = queue.shift();
        t.state = 'rendering'; t.t0 = clk;
        say(`Requesting an orbital photo of sector ${t.i}/${t.j} (${t.why}). The render takes about ${Math.max(1, Math.round(RENDER_S / 60))} min.`);
      }
    },
    status() {
      const r = list.find(t => t.state === 'rendering');
      return `Orbital photos: ${list.filter(t => t.state === 'ready').length} of ${list.length} sectors`
        + (r ? `<br>Rendering sector ${r.i}/${r.j}: ${Math.min(99, Math.floor(100 * (clk - r.t0) / RENDER_S))}%` : '')
        + (queue.length ? `, ${queue.length} waiting` : '');
    },
  };
}

window.MAP = window.TILESET ? tileMap(window.TILESET, window.TILE_DATA || {}) : areaMap(window.AREA);
