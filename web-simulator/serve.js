const http = require('http');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');

const PORT = Number(process.env.PORT) || 8765;
const ROOT = __dirname;
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png'
};

const NPA_META_URL = 'https://data.gov.tw/api/v2/rest/dataset/7320';
const NPA_FALLBACK_CSV_URL =
  'https://opdadm.moi.gov.tw/api/v1/no-auth/resource/api/dataset/EA5E6FCD-B82D-43B7-A5CF-E9893253187E/resource/C747D994-94B2-4529-982C-4B925334CE77/download';
const TDX_TOKEN_URL = 'https://tdx.transportdata.tw/auth/realms/TDXConnect/protocol/openid-connect/token';
const TDX_BASE = 'https://tdx.transportdata.tw/api/basic';

let npaCache = { fetchedAt: 0, payload: null };

function sendJSON(res, status, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*'
  });
  res.end(body);
}

function readRequestBody(req) {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (chunk) => {
      data += chunk;
      if (data.length > 1024 * 1024) reject(new Error('Body too large'));
    });
    req.on('end', () => resolve(data));
    req.on('error', reject);
  });
}

function parseCSVRow(row) {
  const out = [];
  let cur = '';
  let inQuotes = false;
  for (let i = 0; i < row.length; i++) {
    const ch = row[i];
    if (ch === '"') {
      if (inQuotes && row[i + 1] === '"') {
        cur += '"';
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (ch === ',' && !inQuotes) {
      out.push(cur);
      cur = '';
    } else {
      cur += ch;
    }
  }
  out.push(cur);
  return out;
}

function parseNPACSV(rawCSV) {
  const cleaned = rawCSV.replace(/^\uFEFF/, '');
  const lines = cleaned.split(/\r?\n/).filter((l) => l.trim().length > 0);
  const items = [];

  for (let i = 0; i < lines.length; i++) {
    const cols = parseCSVRow(lines[i]);
    if (cols.length < 9) continue;

    const city = cols[0].trim();
    const region = cols[1].trim();
    const address = cols[2].trim();
    const dept = cols[3].trim();
    let lon = Number(cols[5].trim());
    let lat = Number(cols[6].trim());
    const direction = cols[7].trim();
    const limitRaw = cols[8].trim();

    if (i < 2 || city === 'CityName' || city === '設置縣市') continue;
    if (!Number.isFinite(lat) || !Number.isFinite(lon)) continue;
    if (lat > 100 && lon < 40) [lat, lon] = [lon, lat];
    if (lat < 21 || lat > 27 || lon < 117.5 || lon > 123) continue;

    const digits = limitRaw.replace(/\D/g, '');
    const speedLimit = digits ? Number(digits) : 50;
    const badge = address.includes('區間')
      ? '區間測速'
      : address.includes('科技') || address.includes('闖紅燈')
        ? '科技執法'
        : '警政署固定測速';

    const locPrefix = [city, region].filter(Boolean).join('');
    items.push({
      id: `npa-7320-${i}`,
      name: address || `${locPrefix}測速照相`,
      subtitle: `${locPrefix} · ${direction || '方向依現場標示'} · ${dept}`,
      city,
      region,
      direction,
      category: 'speed_camera',
      lat,
      lon,
      speedLimit,
      badge
    });
  }
  return items;
}

async function handleNPACameras(res, forceRefresh) {
  const now = Date.now();
  if (!forceRefresh && npaCache.payload && now - npaCache.fetchedAt < 10 * 60 * 1000) {
    return sendJSON(res, 200, { ...npaCache.payload, cached: true });
  }

  try {
    let csvUrl = NPA_FALLBACK_CSV_URL;
    try {
      const metaResp = await fetch(NPA_META_URL, { signal: AbortSignal.timeout(8000) });
      if (metaResp.ok) {
        const meta = await metaResp.json();
        const dist = (meta?.result?.distribution || []).find(
          (d) => (d.resourceFormat || '').toUpperCase() === 'CSV' && d.resourceDownloadUrl
        );
        if (dist?.resourceDownloadUrl) csvUrl = dist.resourceDownloadUrl;
      }
    } catch (_) {
      // Fall back to direct MOI download URL
    }

    const csvResp = await fetch(csvUrl, { redirect: 'follow', signal: AbortSignal.timeout(12000) });
    if (!csvResp.ok) {
      throw new Error(`NPA CSV HTTP ${csvResp.status}`);
    }
    const csvText = await csvResp.text();
    const items = parseNPACSV(csvText);

    const payload = {
      ok: true,
      source: '內政部警政署 測速執法設置點 (data.gov.tw #7320)',
      sourceUrl: csvUrl,
      count: items.length,
      updatedAt: new Date().toISOString(),
      items
    };
    npaCache = { fetchedAt: now, payload };
    return sendJSON(res, 200, { ...payload, cached: false });
  } catch (err) {
    return sendJSON(res, 502, { ok: false, error: err.message });
  }
}

// MARK: - TDX OAuth2 & Normalization Helpers

function extractArray(json, keys) {
  if (Array.isArray(json)) return json;
  if (json && typeof json === 'object') {
    for (const k of keys) {
      if (Array.isArray(json[k])) return json[k];
    }
    for (const val of Object.values(json)) {
      if (Array.isArray(val)) return val;
    }
  }
  return [];
}

function zhText(v) {
  if (!v) return '';
  if (typeof v === 'string') return v.trim();
  if (typeof v === 'object') return (v.Zh_tw || v.Zh_TW || v.En || '').trim();
  return '';
}

function extractCoord(row) {
  const candidates = [
    row,
    row?.StationPosition,
    row?.CarParkPosition,
    row?.Position,
    row?.Location,
    row?.StartPosition
  ];
  for (const c of candidates) {
    if (!c || typeof c !== 'object') continue;
    const lat = Number(c.PositionLat ?? c.Lat);
    const lon = Number(c.PositionLon ?? c.Lon);
    if (Number.isFinite(lat) && Number.isFinite(lon) && lat >= 21 && lat <= 27 && lon >= 117.5 && lon <= 123) {
      return { lat, lon };
    }
  }
  return null;
}

async function tdxGet(apiPath, token) {
  try {
    const r = await fetch(`${TDX_BASE}${apiPath}`, {
      headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
      signal: AbortSignal.timeout(10000)
    });
    if (!r.ok) return { ok: false, status: r.status, data: null };
    const data = await r.json();
    return { ok: true, status: r.status, data };
  } catch (e) {
    return { ok: false, status: 0, error: e.message, data: null };
  }
}

async function handleTDXSync(req, res) {
  try {
    const raw = await readRequestBody(req);
    const body = raw ? JSON.parse(raw) : {};
    const clientId = (body.clientId || process.env.TDX_CLIENT_ID || '').trim();
    const clientSecret = (body.clientSecret || process.env.TDX_CLIENT_SECRET || '').trim();
    const city = (body.city || 'Taipei').trim();

    if (!clientId || !clientSecret) {
      return sendJSON(res, 400, { ok: false, error: '請輸入 TDX Client ID 與 Client Secret（可於 tdx.transportdata.tw 免費申請）' });
    }

    const tokenResp = await fetch(TDX_TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'client_credentials',
        client_id: clientId,
        client_secret: clientSecret
      }),
      signal: AbortSignal.timeout(10000)
    });

    if (!tokenResp.ok) {
      return sendJSON(res, 401, { ok: false, error: `TDX OAuth2 驗證失敗 (HTTP ${tokenResp.status})，請確認金鑰是否正確` });
    }
    const tokenData = await tokenResp.json();
    const token = tokenData.access_token;

    const [
      fwNews,
      cityNews,
      fwCMS,
      cityCMS,
      fwEV,
      cityEV,
      cityEVLive,
      cityParking
    ] = await Promise.all([
      tdxGet('/v2/Road/Traffic/Live/News/Freeway?%24top=50&%24format=JSON', token),
      tdxGet(`/v2/Road/Traffic/Live/News/City/${encodeURIComponent(city)}?%24top=50&%24format=JSON`, token),
      tdxGet('/v2/Road/Traffic/Live/CMS/Freeway?%24top=40&%24format=JSON', token),
      tdxGet(`/v2/Road/Traffic/Live/CMS/City/${encodeURIComponent(city)}?%24top=30&%24format=JSON`, token),
      tdxGet('/v1/EV/Station/Freeway?%24top=60&%24format=JSON', token),
      tdxGet(`/v1/EV/Station/City/${encodeURIComponent(city)}?%24top=80&%24format=JSON`, token),
      tdxGet(`/v1/EV/ConnectorLiveStatus/City/${encodeURIComponent(city)}?%24top=300&%24format=JSON`, token),
      tdxGet(`/v1/Parking/OffStreet/ParkingAvailability/City/${encodeURIComponent(city)}?%24top=80&%24format=JSON`, token)
    ]);

    const trafficIncidents = [];
    const pushNews = (resp, scope) => {
      if (!resp.ok) return;
      const rows = extractArray(resp.data, ['Newses', 'News', 'TrafficNewses', 'Events']);
      rows.forEach((row, idx) => {
        const coord = extractCoord(row);
        const title = zhText(row.Title) || zhText(row.EventTitle) || zhText(row.Description) || zhText(row.RoadName);
        if (!coord || !title) return;
        trafficIncidents.push({
          id: `tdx-news-${scope}-${row.NewsID || row.EventID || idx}`,
          name: title,
          subtitle: zhText(row.Description) || zhText(row.Comment) || scope,
          category: 'traffic_incident',
          lat: coord.lat,
          lon: coord.lon,
          badge: zhText(row.NewsCategory) || scope
        });
      });
    };
    const pushCMS = (resp, scope) => {
      if (!resp.ok) return;
      const rows = extractArray(resp.data, ['CMSLives', 'CMSs']);
      rows.forEach((row, idx) => {
        const coord = extractCoord(row);
        if (!coord) return;
        let msg = zhText(row.Message) || zhText(row.Description);
        if (!msg && Array.isArray(row.Messages)) {
          msg = row.Messages.map((m) => m.Text || '').join(' ').trim();
        }
        if (!msg) return;
        trafficIncidents.push({
          id: `tdx-cms-${scope}-${row.CMSID || idx}`,
          name: msg,
          subtitle: `${scope} 即時資訊看板 (${row.CMSID || idx})`,
          category: 'traffic_incident',
          lat: coord.lat,
          lon: coord.lon,
          badge: scope
        });
      });
    };

    pushNews(fwNews, '國道即時路況');
    pushNews(cityNews, `${city} 市區路況`);
    pushCMS(fwCMS, '國道 CMS');
    pushCMS(cityCMS, `${city} CMS`);

    // Aggregate EV live connector statuses by StationID
    const evLiveMap = new Map();
    if (cityEVLive.ok) {
      const liveRows = extractArray(cityEVLive.data, ['ConnectorLiveStatuses', 'LiveStatuses', 'Connectors']);
      liveRows.forEach((r) => {
        const sid = r.StationID || r.ChargingStationID;
        if (!sid) return;
        const cur = evLiveMap.get(sid) || { avail: 0, total: 0 };
        cur.total += 1;
        const st = Number(r.Status ?? r.ConnectorStatus ?? -1);
        if (st === 0 || st === 1) cur.avail += 1;
        evLiveMap.set(sid, cur);
      });
    }

    const evStations = [];
    const pushEV = (resp, badge) => {
      if (!resp.ok) return;
      const rows = extractArray(resp.data, ['EVStations', 'Stations', 'ChargingStations']);
      rows.forEach((row, idx) => {
        const coord = extractCoord(row);
        if (!coord) return;
        const sid = row.StationID || row.ChargingStationID || `${badge}-${idx}`;
        const live = evLiveMap.get(sid);
        evStations.push({
          id: `tdx-ev-${sid}`,
          name: zhText(row.StationName) || zhText(row.Name) || 'TDX 電動車充電站',
          subtitle: zhText(row.StationAddress) || zhText(row.Address) || badge,
          category: 'ev_charging',
          lat: coord.lat,
          lon: coord.lon,
          available: live ? live.avail : undefined,
          total: live ? live.total : undefined,
          rate: zhText(row.ChargingRate) || zhText(row.Description) || '依現場費率',
          badge
        });
      });
    };
    pushEV(fwEV, '國道服務區 TDX');
    pushEV(cityEV, `${city} 充電站 TDX`);

    const parkingLots = [];
    if (cityParking.ok) {
      const rows = extractArray(cityParking.data, ['ParkingAvailabilities', 'CarParks']);
      rows.forEach((row, idx) => {
        const coord = extractCoord(row);
        if (!coord) return;
        parkingLots.push({
          id: `tdx-pk-${city}-${row.CarParkID || idx}`,
          name: zhText(row.CarParkName) || 'TDX 停車場',
          subtitle: `${city} TDX 即時剩餘車位`,
          category: 'parking',
          lat: coord.lat,
          lon: coord.lon,
          available: typeof row.AvailableSpaces === 'number' ? row.AvailableSpaces : undefined,
          total: typeof row.TotalSpaces === 'number' ? row.TotalSpaces : undefined,
          rate: '依現場公告費率',
          badge: 'TDX 即時'
        });
      });
    }

    return sendJSON(res, 200, {
      ok: true,
      city,
      updatedAt: new Date().toISOString(),
      counts: {
        trafficIncidents: trafficIncidents.length,
        evStations: evStations.length,
        parkingLots: parkingLots.length
      },
      trafficIncidents,
      evStations,
      parkingLots
    });
  } catch (err) {
    return sendJSON(res, 500, { ok: false, error: err.message });
  }
}

async function handleRouteProxy(urlObj, res) {
  const fromLat = Number(urlObj.searchParams.get('fromLat'));
  const fromLon = Number(urlObj.searchParams.get('fromLon'));
  const toLat = Number(urlObj.searchParams.get('toLat'));
  const toLon = Number(urlObj.searchParams.get('toLon'));

  if (![fromLat, fromLon, toLat, toLon].every(Number.isFinite)) {
    return sendJSON(res, 400, { ok: false, error: 'Missing coordinates' });
  }

  try {
    const osrmUrl = `https://router.project-osrm.org/route/v1/driving/${fromLon},${fromLat};${toLon},${toLat}?overview=full&geometries=geojson&steps=true&alternatives=true`;
    const r = await fetch(osrmUrl, { signal: AbortSignal.timeout(7000) });
    if (!r.ok) throw new Error(`OSRM HTTP ${r.status}`);
    const data = await r.json();
    const rawRoutes = (data?.routes || []).filter((rt) => rt.geometry?.coordinates?.length >= 2).slice(0, 3);
    if (!rawRoutes.length) {
      throw new Error('No OSRM route found');
    }

    const mappedRoutes = rawRoutes.map((rt, idx) => ({
      id: `route-${idx}`,
      label: idx === 0 ? '最快路線' : `替代方案 ${idx + 1}`,
      distance: Math.round(rt.distance || 0),
      duration: Math.round(rt.duration || 0),
      coords: rt.geometry.coordinates.map(([lon, lat]) => [lat, lon]),
      steps: (rt.legs?.[0]?.steps || []).map((s) => ({
        name: s.name || '前方道路',
        distance: Math.round(s.distance || 0),
        duration: Math.round(s.duration || 0),
        type: s.maneuver?.type || 'continue',
        modifier: s.maneuver?.modifier || 'straight',
        location: s.maneuver?.location ? [s.maneuver.location[1], s.maneuver.location[0]] : null
      }))
    }));

    const primary = mappedRoutes[0];
    return sendJSON(res, 200, {
      ok: true,
      provider: 'OSRM',
      distance: primary.distance,
      duration: primary.duration,
      coords: primary.coords,
      steps: primary.steps,
      alternatives: mappedRoutes
    });
  } catch (err) {
    // Graceful fallback polyline if OSRM is unreachable
    const midLat = (fromLat + toLat) / 2 + 0.0012;
    const midLon = (fromLon + toLon) / 2;
    return sendJSON(res, 200, {
      ok: true,
      provider: 'fallback',
      distance: 1800,
      duration: 300,
      coords: [
        [fromLat, fromLon],
        [midLat, midLon],
        [toLat, toLon]
      ],
      steps: [
        { name: '前方主幹道', distance: 900, duration: 150, type: 'turn', modifier: 'right', location: [midLat, midLon] },
        { name: '目的地入口', distance: 900, duration: 150, type: 'arrive', modifier: 'straight', location: [toLat, toLon] }
      ]
    });
  }
}

async function handleGeocodeProxy(urlObj, res) {
  const rawQuery = (urlObj.searchParams.get('q') || '').trim();
  if (!rawQuery) return sendJSON(res, 200, { ok: true, items: [] });

  const queryNominatim = async (q) => {
    const u = `https://nominatim.openstreetmap.org/search?format=json&countrycodes=tw&accept-language=zh-TW&limit=8&addressdetails=1&q=${encodeURIComponent(q)}`;
    const r = await fetch(u, {
      headers: { 'User-Agent': 'DriveGuardTW-CarPlaySim/1.0' },
      signal: AbortSignal.timeout(7000)
    });
    if (!r.ok) return [];
    return await r.json();
  };

  try {
    let rows = await queryNominatim(rawQuery);

    // Smart Taiwan address expansion: e.g. "台北市忠孝東路559巷" (missing "四段") -> try 一段~六段 in parallel!
    if (!rows.length) {
      const norm = rawQuery.replace(/台/g, '臺').replace(/\d+號.*$/, '').replace(/\d+弄.*$/, '').trim();
      const missingSec = norm.match(/^(.+?[路街大道])(\d+巷.*)$/);
      if (missingSec && !/[一二三四五六七八九十\d]段/.test(missingSec[1])) {
        const prefix = missingSec[1];
        const suffix = missingSec[2];
        const segs = ['一段', '二段', '三段', '四段', '五段', '六段'];
        const batches = await Promise.all(segs.map((s) => queryNominatim(`${prefix}${s}${suffix}`).catch(() => [])));
        rows = batches.flat();
      }
      if (!rows.length && norm !== rawQuery) {
        rows = await queryNominatim(norm);
      }
      // Final fallback: strip lane (e.g. "台北市忠孝東路") so user still gets the target street instead of empty screen
      if (!rows.length) {
        const streetOnly = norm.replace(/\d+巷.*$/, '').trim();
        if (streetOnly && streetOnly !== norm) {
          rows = await queryNominatim(streetOnly);
        }
      }
    }

    const seen = new Set();
    const items = rows
      .map((row, idx) => {
        const lat = Number(row.lat);
        const lon = Number(row.lon);
        if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
        const dedupKey = `${row.place_id || idx}`;
        if (seen.has(dedupKey)) return null;
        seen.add(dedupKey);
        const addr = row.address || {};
        const primary =
          row.name ||
          addr.road ||
          addr.amenity ||
          addr.attraction ||
          (row.display_name || '').split(',')[0] ||
          rawQuery;
        const area = [addr.city || addr.county || addr.state, addr.suburb || addr.town || addr.city_district]
          .filter(Boolean)
          .join('');
        return {
          id: `geo-${row.place_id || idx}`,
          name: primary,
          subtitle: area ? `${area} · ${row.display_name}` : row.display_name,
          category: 'destination',
          lat,
          lon,
          badge: '全台地址'
        };
      })
      .filter(Boolean);

    return sendJSON(res, 200, { ok: true, query: rawQuery, count: items.length, items });
  } catch (err) {
    return sendJSON(res, 502, { ok: false, error: err.message, items: [] });
  }
}

const server = http.createServer(async (req, res) => {
  const urlObj = new URL(req.url || '/', `http://127.0.0.1:${PORT}`);
  const reqPath = urlObj.pathname;

  if (reqPath === '/api/npa-cameras' && req.method === 'GET') {
    return handleNPACameras(res, urlObj.searchParams.get('refresh') === '1');
  }
  if (reqPath === '/api/tdx/sync' && req.method === 'POST') {
    return handleTDXSync(req, res);
  }
  if (reqPath === '/api/route' && req.method === 'GET') {
    return handleRouteProxy(urlObj, res);
  }
  if (reqPath === '/api/geocode' && req.method === 'GET') {
    return handleGeocodeProxy(urlObj, res);
  }

  const safePath = path.normalize(reqPath === '/' ? '/index.html' : reqPath).replace(/^(\.\.[/\\])+/, '');
  const filePath = path.join(ROOT, safePath);

  if (filePath.startsWith(ROOT) && fs.existsSync(filePath) && fs.statSync(filePath).isFile()) {
    const ext = path.extname(filePath).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream' });
    fs.createReadStream(filePath).pipe(res);
  } else {
    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Not found');
  }
});

function openBrowserWindow(url, appMode) {
  if (process.platform === 'win32') {
    const candidates = [
      'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
      'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
      'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
      'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe'
    ];
    const exe = candidates.find((p) => fs.existsSync(p));
    if (exe && appMode) {
      const child = spawn(exe, [`--app=${url}`, '--start-maximized'], { detached: true, stdio: 'ignore' });
      child.unref();
      return;
    }
    const fallback = spawn('cmd', ['/c', 'start', '', url], { detached: true, stdio: 'ignore' });
    fallback.unref();
  } else if (process.platform === 'darwin') {
    const child = spawn('open', [url], { detached: true, stdio: 'ignore' });
    child.unref();
  } else {
    const child = spawn('xdg-open', [url], { detached: true, stdio: 'ignore' });
    child.unref();
  }
}

const args = process.argv.slice(2);
const wantFullscreen = args.includes('--fullscreen') || args.includes('-f');
const wantOpen = wantFullscreen || args.includes('--open') || args.includes('-o');
const targetUrl = `http://localhost:${PORT}/${wantFullscreen ? '?fullscreen=1' : ''}`;

server.on('error', (err) => {
  if (err.code === 'EADDRINUSE' && wantOpen) {
    console.log(`Server already running on port ${PORT}; opening ${targetUrl}`);
    openBrowserWindow(targetUrl, wantFullscreen);
    process.exit(0);
  } else {
    console.error(err);
    process.exit(1);
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`DriveGuard CarPlay Simulator + Taiwan Data Proxy running at http://localhost:${PORT}`);
  if (wantOpen) {
    console.log(`Launching standalone window: ${targetUrl}`);
    openBrowserWindow(targetUrl, wantFullscreen);
  }
});
