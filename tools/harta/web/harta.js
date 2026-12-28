// The map tool's page: the area on the relief, two corners to drag, the grid of tiles the server works out (geo.py)
const $ = id => document.getElementById(id);
const DEM = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';
const ESRI = 'https://server.arcgisonline.com/ArcGIS/rest/services/';
let S = null, plan = null, timer = null, labels = [], fit = false;

const map = new maplibregl.Map({
  container: 'map',
  style: {
    version: 8,
    sources: {
      dem: { type: 'raster-dem', tiles: [DEM], encoding: 'terrarium', tileSize: 256, maxzoom: 14,
             attribution: 'Terrain Tiles (Mapzen / AWS Open Data)' },
      topo: { type: 'raster', tiles: [ESRI + 'World_Topo_Map/MapServer/tile/{z}/{y}/{x}'], tileSize: 256, maxzoom: 17,
              attribution: 'Esri, OpenStreetMap contributors' },
      sat: { type: 'raster', tiles: [ESRI + 'World_Imagery/MapServer/tile/{z}/{y}/{x}'], tileSize: 256, maxzoom: 17,
             attribution: 'Esri, Maxar, Earthstar Geographics' },
    },
    layers: [
      { id: 'bg', type: 'background', paint: { 'background-color': '#2b3138' } },
      { id: 'topo', type: 'raster', source: 'topo', layout: { visibility: 'none' } },
      { id: 'sat', type: 'raster', source: 'sat', layout: { visibility: 'none' }, paint: { 'raster-brightness-max': 0.85 } },
      { id: 'shade', type: 'hillshade', source: 'dem',
        paint: { 'hillshade-exaggeration': 0.75, 'hillshade-shadow-color': '#0d1014', 'hillshade-highlight-color': '#b9c4cc',
                 'hillshade-accent-color': '#3a434c', 'hillshade-illumination-direction': 300 } },
    ],
  },
  center: [25.41, 45.53], zoom: 9.6, attributionControl: { compact: true },
});
map.addControl(new maplibregl.NavigationControl({ showCompass: false }), 'bottom-right');

$('base').addEventListener('change', () => {
  const b = $('base').value;
  map.setLayoutProperty('topo', 'visibility', b === 'topo' ? 'visible' : 'none');
  map.setLayoutProperty('sat', 'visibility', b === 'sat' ? 'visible' : 'none');
  map.setPaintProperty('shade', 'hillshade-exaggeration', b === 'relief' ? 0.75 : 0.35);
});

// the two corners: south-west and north-east
const corner = () => { const d = document.createElement('div');
  d.style.cssText = 'width:14px;height:14px;border-radius:50%;background:#fff;border:2px solid #15181c;box-shadow:0 0 4px #000;cursor:grab';
  return d; };
const sw = new maplibregl.Marker({ element: corner(), draggable: true });
const ne = new maplibregl.Marker({ element: corner(), draggable: true });
for (const m of [sw, ne]) { m.on('drag', () => { drawRect(); later(); }); m.on('dragend', later); }

function rect() {
  const a = sw.getLngLat(), b = ne.getLngLat();
  return [Math.min(a.lat, b.lat), Math.min(a.lng, b.lng), Math.max(a.lat, b.lat), Math.max(a.lng, b.lng)];
}
const ringOf = ([s, w, n, e]) => [[w, s], [e, s], [e, n], [w, n], [w, s]];

function drawRect() {
  const src = map.getSource('rect');
  if (src) src.setData({ type: 'Feature', geometry: { type: 'LineString', coordinates: ringOf(rect()) } });
}

function settings() {
  return { name: $('name').value.trim() || 'Odyssey', rect: rect(), tile_m: +$('tile').value, mpp: +$('mpp').value,
           sun: $('sun').value, season: $('season').value };
}

function later() { clearTimeout(timer); timer = setTimeout(update, 350); $('saved').textContent = ''; }

async function update() {
  $('msg').textContent = 'Working out the grid…';
  const r = await fetch('/api/plan', { method: 'POST', body: JSON.stringify(settings()) }).then(r => r.json())
    .catch(e => ({ error: String(e) }));
  if (r.error) { $('msg').textContent = r.error.replace(/^ValueError: /, ''); return; }
  plan = r; $('msg').textContent = ''; show();
}

const km = t => t >= 1000 ? `${t / 1000} km` : `${t} m`;
const fmt = n => n.toLocaleString('en-GB');
function show() {
  if (+$('tile').value !== plan.tile_m) $('tile').value = plan.tile_m;   // (0.1 m: 100 m or 1 km tiles; 0.05 m: 100 m)
  const p = plan, [W, H] = p.tile_px, n = p.tiles.length;
  $('stats').innerHTML =
    `<b>${p.area_km.map(a => a < 1 ? a.toFixed(2) : a < 10 ? a.toFixed(1) : a.toFixed(0)).join(' × ')} km</b> (${fmt(+(p.area_km[0] * p.area_km[1]).toPrecision(3))} km²; ` +
    `the relief ${fmt(p.zmin + 20)} to ${fmt(p.zmax - 60)} m)<br>` +
    `<b>${n} tiles</b> of the fixed grid, ${km(p.tile_m)}: ${fmt(W)} × ${fmt(H)} px each (${p.mpp} m a pixel); ` +
    `rows ${p.row_range[0]}-${p.row_range[1]}, columns ${p.col_range[0]}-${p.col_range[1]}<br>` +
    `a layer: ${(p.pixels / 1e9).toFixed(2)} billion pixels, about ${p.disk_mb >= 1000 ? (p.disk_mb / 1000).toFixed(1) + ' GB' : p.disk_mb + ' MB'} ` +
    `as JPEG` + (p.mpp >= 0.5 ? '' : `<br><b>${p.mpp} m a pixel: a test</b>, a painted-map project of its own. ` +
      (p.mpp < 0.1 ? 'As fine as the car game\'s village: 100 m tiles only, four times the pixels of 0.1 m.'
        : p.tile_m < 1000 ? 'The ground is prepared once, then a few minutes a tile; ten by ten of them join into a 1 km tile.'
        : 'Hours a 1 km tile on a laptop: 100 m tiles show a place sooner.'));
  const nd = (p.done.radar || []).length;
  $('rprog').textContent = job && job.running ? $('rprog').textContent :
    nd === n ? `radar: all ${n} tiles rendered` : `radar: ${nd} of ${n} tiles rendered, ${n - nd} to go`;
  $('rview').href = `view.html?layer=radar&tile_m=${p.tile_m}&mpp=${p.mpp}`;
  const FL = $('fq').value, nf = (p.done[FL] || []).length, nfd = FL === 'final' ? (p.done.final_draft || []).length : 0;
  const QN = FL === 'final' ? 'final (full)' : 'final (light)';
  $('fprog').textContent = job && job.running ? $('fprog').textContent :
    !p.painted_map ? 'the final look is painted-map\'s Blender: show the tool its folder above' :
    nf === n ? `${QN}: all ${n} tiles rendered` :
    `${QN}: ${nf} of ${n} tiles rendered` + (nfd ? `, ${nfd} drafts` : '') + `, ${n - nf} to go`;
  $('pmpath').textContent = p.painted_map ? p.painted_map + (p.painted_map_version ? ` (${p.painted_map_version}; ` +
    'brought to the latest main before each render)' : '') : 'not found: write its folder below (the one studio.bat made)';
  $('pmask').style.display = p.painted_map ? 'none' : '';
  $('fview').href = `view.html?layer=${FL}&tile_m=${p.tile_m}&mpp=${p.mpp}`;
  map.getSource('tiles').setData({ type: 'FeatureCollection', features: p.tiles.map(t => ({
    type: 'Feature', properties: { k: t.id, r: t.r, c: t.c, done: (p.done.radar || []).includes(t.id) ? 1 : 0,
    final: (p.done[FL] || []).includes(t.id) ? 2 : FL === 'final' && (p.done.final_draft || []).includes(t.id) ? 1 : 0 }, geometry: { type: 'Polygon', coordinates: [t.ring] } })) });
  for (const m of labels) m.remove();
  labels = p.tiles.map(t => { const d = document.createElement('div'); d.className = 'tlabel';
    d.textContent = t.id;
    return new maplibregl.Marker({ element: d }).setLngLat(t.centre).addTo(map); });
  labelsShown();
  if (fit) { fit = false; const b = new maplibregl.LngLatBounds();
    for (const t of p.tiles) for (const q of t.ring) b.extend(q);
    map.fitBounds(b, { padding: { left: 380, right: 30, top: 30, bottom: 30 }, duration: 0, maxZoom: 17.2 }); }
}
function labelsShown() { for (const m of labels) m.getElement().style.display = map.getZoom() >= (plan && plan.tile_m < 1000 ? 14.2 : 9.3) ? '' : 'none'; }
map.on('zoom', labelsShown);

// the places' names (towns always, villages and hamlets closer in): read for the view, in cells of half a degree
const PLACE_ZOOM = { city: 7, town: 8.6, village: 10.2, hamlet: 11.6 }, CELL = 0.5;
const placeCells = new Set(), placeMarks = [];
function placesShown() {
  const z = map.getZoom(), on = $('nm').checked;
  for (const m of placeMarks) m.getElement().style.display = on && z >= PLACE_ZOOM[m._kind] ? '' : 'none';
}
let placesBusy = false, placesAgain = false;
async function loadPlaces() {
  if (placesBusy) { placesAgain = true; return; }
  placesBusy = true;
  try { do { placesAgain = false; await loadPlacesOnce(); } while (placesAgain); } finally { placesBusy = false; }
}
async function loadPlacesOnce() {
  if (!$('nm').checked || map.getZoom() < 7) return;
  const b = map.getBounds(), f = v => Math.floor(v / CELL) * CELL;
  for (let la = f(b.getSouth()); la < b.getNorth(); la += CELL)
    for (let lo = f(b.getWest()); lo < b.getEast(); lo += CELL) {
      const k = la.toFixed(1) + ',' + lo.toFixed(1);
      if (placeCells.has(k)) continue;
      placeCells.add(k);
      const r = await fetch(`/api/places?s=${la}&w=${lo}&n=${la + CELL}&e=${lo + CELL}`).then(r => r.json())
        .catch(() => ({ places: [], error: 'no answer' }));
      if (r.error) { placeCells.delete(k); continue; }
      for (const [c, nm, pop, x, y] of r.places) {
        if (!(c in PLACE_ZOOM)) continue;
        const d = document.createElement('div'); d.className = 'plabel ' + c; d.textContent = nm;
        const m = new maplibregl.Marker({ element: d, anchor: 'left', offset: [-3, 0] }).setLngLat([x, y]).addTo(map);
        m._kind = c; placeMarks.push(m);
      }
      placesShown();
    }
}
map.on('zoom', placesShown);
map.on('moveend', loadPlaces);
map.on('load', loadPlaces);
$('nm').addEventListener('change', () => { placesShown(); loadPlaces(); });

// a tile under the mouse
map.on('mousemove', 'tiles-fill', e => {
  const f = e.features[0]; if (!f) return;
  map.setFilter('tiles-hover', ['==', ['get', 'k'], f.properties.k]);
  const tip = $('tip'); tip.style.display = 'block';
  tip.style.left = (e.point.x + 14) + 'px'; tip.style.top = (e.point.y + 10) + 'px';
  tip.textContent = `tile ${f.properties.k} (row ${f.properties.r}, column ${f.properties.c}): always here` +
    (f.properties.final === 2 ? ' · final: rendered' : f.properties.final === 1 ? ' · final: a draft' : '');
});
map.on('mouseleave', 'tiles-fill', () => { map.setFilter('tiles-hover', ['==', ['get', 'k'], '']); $('tip').style.display = 'none'; });

// the render: started here, run by the server in the background
let job = null, lastDone = -1, wasRunning = false;
const PROG = { radar: 'rprog', final: 'fprog', final_light: 'fprog' };
$('fq').addEventListener('change', () => { try { localStorage.setItem('harta_fq', $('fq').value); } catch (e) {} if (plan) show(); });
try { const q_ = localStorage.getItem('harta_fq'); if (q_) $('fq').value = q_; } catch (e) {}
async function renderLayer(layer, again) {
  const r = await fetch('/api/render', { method: 'POST', body: JSON.stringify({ ...settings(), layer, again }) })
    .then(r => r.json());
  if (r.error) { $(PROG[layer]).textContent = r.error; return; }
  if (r.msg) { $(PROG[layer]).textContent = r.msg; return; }
  poll(); listMaps();                                  // (a map rendered is saved by itself)
}
const renderRadar = again => renderLayer('radar', again);
$('fdo').addEventListener('click', () => renderLayer($('fq').value, false));
$('fagain').addEventListener('click', () => {
  if (confirm("Make this map's final tiles again from the start? The ones made now are deleted (Blender's renders "
    + "stay in painted-map: the tiles they cover are cut out again in seconds).")) renderLayer($('fq').value, true);
});
$('pmpath').addEventListener('click', () => { $('pmask').style.display = ''; $('pmin').value = plan && plan.painted_map || ''; });
$('pmpath').title = 'Click to change it';
$('pmuse').addEventListener('click', async () => {
  const r = await fetch('/api/painted_map', { method: 'POST', body: JSON.stringify({ path: $('pmin').value }) })
    .then(r => r.json()).catch(e => ({ error: String(e) }));
  if (r.error) { $('fprog').textContent = r.error; return; }
  $('fprog').textContent = ''; update();
});
$('fstop').addEventListener('click', () => fetch('/api/stop', { method: 'POST', body: '{}' }));
$('rdo').addEventListener('click', () => renderRadar(false));
$('ragain').addEventListener('click', () => {
  if (confirm("Render this map's radar tiles again from the start? The ones rendered now are deleted.")) renderRadar(true);
});
$('pdo').addEventListener('click', async () => {
  $('pdo').disabled = true; $('pprog').textContent = 'the roads, railways, contours, water, forest, buildings and settlements (the first time ~300 MB and a few minutes)...';
  const r = await fetch('/api/product', { method: 'POST', body: JSON.stringify({ ...settings(), product: 'roads_rails' }) })
    .then(r => r.json()).catch(e => ({ error: String(e) }));
  $('pdo').disabled = false;
  $('pprog').textContent = r.error ? r.error : `ready: ${r.roads.lines} roads and railways (` +
    Object.entries(r.roads.kinds).map(([k, n]) => `${n} ${k}`).join(', ') + `), contours ` +
    (r.contours.error ? r.contours.error : `${r.contours.levels} levels (${r.contours.mb} MB)`) +
    `, water ${r.water.areas} lakes and ${r.water.lines} rivers and streams` +
    `, forest ${r.forest.tiles} tiles (${r.forest.made} made now)` +
    `, ${r.buildings.buildings} buildings (${r.buildings.hidden} behind ridges)` +
    `, settlements ${r.settlements.tiles} tiles (${r.settlements.made} made now) and ${r.settlements.places} names` +
    '. Start the game: its AI menu computes them.';
});
$('rstop').addEventListener('click', () => fetch('/api/stop', { method: 'POST', body: '{}' }));
async function poll() {
  job = await fetch('/api/status').then(r => r.json()).catch(() => null);
  if (!job) return;
  for (const id of ['rdo', 'ragain', 'fdo', 'fagain', 'ddel', 'dold', 'dall', 'dcache', 'dpdo']) $(id).disabled = job.running;
  if (!job.running && wasRunning) usage();
  wasRunning = job.running;
  $('rstop').disabled = !(job.running && job.layer === 'radar'); $('fstop').disabled = !(job.running && job.layer.startsWith('final'));
  if (job.running || job.total) {
    const left = job.per ? Math.round((job.total - job.done) * job.per / 60) : null;
    $(PROG[job.layer] || 'rprog').textContent = job.running
      ? `${job.layer}: ${job.done} of ${job.total} tiles` + (left !== null ? `, about ${left} min left` : '') + ` · ${job.msg}`
      : job.msg;
  }
  if (job.done !== lastDone) { lastDone = job.done; if (plan) update(); }
  if (job.running) setTimeout(poll, 1500);
}

// delete data: this map's tiles of a layer, the old versions' tiles, every tile, the downloads
const NAMES = { radar: 'radar', final_light: 'final (light)', final: 'final (full)' };
async function usage() {
  const u = await fetch('/api/usage').then(r => r.json()).catch(() => null);
  if (!u) return;
  const t = u.tiles, sum = k => Object.values(t).reduce((a, x) => a + x[k], 0);
  $('dusage').textContent = 'On disk: ' + (Object.entries(t).filter(([, x]) => x.now).map(([k, x]) => `${k} ${x.now.toFixed(0)} MB`).join(', ') || 'no tiles')
    + `; old versions ${sum('old').toFixed(0)} MB; downloads ${u.cache.toFixed(0)} MB.`;
  $('dold').textContent = `Old versions (${sum('old').toFixed(0)} MB)`;
  $('dall').textContent = `Every tile (${(sum('now') + sum('old') + u.products).toFixed(0)} MB)`;
  $('dcache').textContent = `Downloads (${u.cache.toFixed(0)} MB)`;
}
async function del(body, ask) {
  if (!confirm(ask)) return;
  $('dmsg').textContent = 'deleting...';
  const r = await fetch('/api/delete', { method: 'POST', body: JSON.stringify(body) }).then(r => r.json())
    .catch(e => ({ error: String(e) }));
  $('dmsg').textContent = r.error || r.msg;
  usage(); if (plan) update();
}
// a whole project: its plan, tiles and painted-map project; first asked what it is
$('dpdo').addEventListener('click', async () => {
  const key = $('dproj').value; if (!key) return;
  const post = b => fetch('/api/delete', { method: 'POST', body: JSON.stringify({ what: 'project', key, ...b }) })
    .then(r => r.json()).catch(e => ({ error: String(e) }));
  $('dmsg').textContent = 'looking at what it holds...';
  const d = await post({ dry: true });
  $('dmsg').textContent = d.error || '';
  if (d.error) return;
  const gone = [...(d.plan ? ['its plan'] : []), `${d.tiles} tiles`, ...d.folders.map(f => 'the folder ' + f)];
  if (!confirm(`Delete the project "${d.name}" from this computer (${d.mb.toFixed(0)} MB)?\n\n` + gone.map(x => '- ' + x).join('\n')
    + (d.kept ? `\n\n${d.kept} tiles stay: another map uses them.` : '') + '\n\nThis cannot be undone.')) return;
  $('dmsg').textContent = 'deleting...';
  const r = await post({});
  $('dmsg').textContent = r.error || r.msg;
  const open = slugOf($('name').value) === key;
  await listMaps(); usage();
  if (!r.error && open) apply(S.maps.length ? await fetch('/api/map/' + S.maps[0].slug).then(r => r.json()) : S.default);
  else if (plan) update();
});
const slugOf = n => n.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'map';
$('ddel').addEventListener('click', () => {
  const layers = $('dlayer').value.split(',');
  del({ ...settings(), what: 'map', layers }, `Delete the ${layers.map(l => NAMES[l]).join(', ')} tiles of the map "${$('name').value}"?`
    + ' At every tile size and metres a pixel; the plan stays. "Render" makes them anew.'
    + (layers.some(l => l.startsWith('final')) ? " (Blender's renders stay in painted-map: the tiles they cover are cut out again in seconds.)" : ''));
});
$('dold').addEventListener('click', () => del({ what: 'old' }, "Delete the tiles of the old versions (the ones the code no longer shows)?"));
$('dall').addEventListener('click', () => del({ what: 'all' }, 'Delete EVERY tile of every map, and the AI\'s data? The plans stay; everything is rendered anew.'));
$('dcache').addEventListener('click', () => del({ what: 'cache' }, 'Delete the downloads (relief, land cover, roads...)? They are fetched again when needed (some minutes, a few hundred MB).'));
usage();

$('save').addEventListener('click', async () => {
  const r = await fetch('/api/save', { method: 'POST', body: JSON.stringify(settings()) }).then(r => r.json());
  if (r.error) { $('msg').textContent = r.error; return; }
  plan = r; show(); $('saved').textContent = `saved (${r.slug})`; listMaps(r.slug);
});
$('open').addEventListener('change', async () => {
  const s = $('open').value; if (!s) return;
  apply(await fetch('/api/map/' + s).then(r => r.json())); $('open').value = '';
});
$('tile').addEventListener('change', () => { 
  const t = +$('tile').value, m = +$('mpp').value;                       // (100 m: at 0.1 or 0.05 m; 0.05 m: 100 m alone)
  if (t < 1000 && m >= 0.5 || t === 1000 && m < 0.1) $('mpp').value = 0.1;
  if (t > 1000 && m < 0.5) $('mpp').value = 0.5;
});
for (const id of ['mpp', 'tile', 'sun', 'season']) $(id).addEventListener('change', later);
// a test at 0.1 or 0.05 m a pixel in the middle of the view: a map of its own, named by its place, one 100 m tile or a few
for (const b of document.querySelectorAll('.fine')) b.addEventListener('click', () => {
  const c = map.unproject([(innerWidth + 380) / 2, innerHeight / 2]);     // (the view's middle, beside the panel)
  const la = 5 / 111132, lo = 5 / (111320 * Math.cos(c.lat * Math.PI / 180));
  apply({ ...settings(), name: `test ${c.lat.toFixed(4)} ${c.lng.toFixed(4)}`, mpp: +b.dataset.mpp, tile_m: 100,
          rect: [c.lat - la, c.lng - lo, c.lat + la, c.lng + lo] });
});
$('name').addEventListener('input', () => { $('saved').textContent = ''; });

function apply(p) {
  $('name').value = p.name; $('mpp').value = p.mpp; $('tile').value = p.tile_m; $('sun').value = p.sun; $('season').value = p.season;
  const [s, w, n, e] = p.rect;
  sw.setLngLat([w, s]); ne.setLngLat([e, n]); drawRect(); fit = true; update();
  map.fitBounds([[w, s], [e, n]], { padding: { left: 360, right: 40, top: 40, bottom: 40 }, duration: 0, maxZoom: 17.2 });
}

async function listMaps(sel) {
  S = await fetch('/api/maps').then(r => r.json());
  $('open').innerHTML = '<option value="">Open…</option>' + S.maps.map(m => `<option value="${m.slug}">${m.name}</option>`).join('');
  const ps = await fetch('/api/projects').then(r => r.json()).catch(() => []), was = $('dproj').value;
  $('dproj').innerHTML = '<option value="">A project…</option>';
  for (const p of ps) $('dproj').add(new Option(p.name, p.key));
  if (ps.some(p => p.key === was)) $('dproj').value = was;
  return S;
}

map.on('load', async () => {
  map.addSource('tiles', { type: 'geojson', data: { type: 'FeatureCollection', features: [] } });
  map.addSource('rect', { type: 'geojson', data: { type: 'FeatureCollection', features: [] } });
  map.addLayer({ id: 'tiles-fill', type: 'fill', source: 'tiles', paint: { 'fill-color': ['case', ['==', ['get', 'done'], 1], '#3ec46d', '#4aa3df'],
                                                                         'fill-opacity': ['case', ['==', ['get', 'done'], 1], 0.30, 0.04] } });
  map.addLayer({ id: 'tiles-hover', type: 'fill', source: 'tiles', filter: ['==', ['get', 'k'], ''],
                 paint: { 'fill-color': '#4aa3df', 'fill-opacity': 0.28 } });
  map.addLayer({ id: 'tiles-line', type: 'line', source: 'tiles', paint: { 'line-color': '#ffffff', 'line-opacity': 0.75, 'line-width': 1 } });
  // the final layer's tiles: a gold frame inside the tile (amber, dashed: a draft, cut from a coarser render)
  map.addLayer({ id: 'tiles-final', type: 'line', source: 'tiles', filter: ['==', ['get', 'final'], 2],
                 paint: { 'line-color': '#f2c14e', 'line-width': 3, 'line-offset': 2 } });
  map.addLayer({ id: 'tiles-draft', type: 'line', source: 'tiles', filter: ['==', ['get', 'final'], 1],
                 paint: { 'line-color': '#e08a2e', 'line-width': 2, 'line-offset': 2, 'line-dasharray': [2, 2] } });
  map.addLayer({ id: 'rect', type: 'line', source: 'rect', paint: { 'line-color': '#ffffff', 'line-width': 2, 'line-dasharray': [3, 2] } });
  S = await listMaps();
  $('mpp').innerHTML = S.mpp.map(m => `<option value="${m}">${m} m</option>`).join('');
  $('tile').innerHTML = S.tile_m.map(t => `<option value="${t}">${km(t)}</option>`).join('');
  const suns = []; for (let m = 6 * 60; m <= 19 * 60; m += 30) suns.push(`${String(m / 60 | 0).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`);
  $('sun').innerHTML = suns.map(h => `<option>${h}</option>`).join('');
  const first = S.maps.length ? await fetch('/api/map/' + S.maps[0].slug).then(r => r.json()) : S.default;
  const [s0, w0, n0, e0] = first.rect;
  sw.setLngLat([w0, s0]).addTo(map); ne.setLngLat([e0, n0]).addTo(map);
  apply(first);
  poll();
});
