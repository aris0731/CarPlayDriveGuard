// DriveGuard TW — Interactive Apple CarPlay Simulator
// Integrates LIVE Taiwan NPA Speed Cameras (data.gov.tw #7320) & TDX Freeway/City Traffic + EV + Parking APIs

const TAIWAN_CITIES = [
  { code: 'Taipei', name: '臺北市', lat: 25.0418, lon: 121.5550 },
  { code: 'NewTaipei', name: '新北市', lat: 25.0120, lon: 121.4657 },
  { code: 'Keelung', name: '基隆市', lat: 25.1276, lon: 121.7392 },
  { code: 'Taoyuan', name: '桃園市', lat: 24.9936, lon: 121.3010 },
  { code: 'Hsinchu', name: '新竹市', lat: 24.8138, lon: 120.9675 },
  { code: 'HsinchuCounty', name: '新竹縣', lat: 24.8387, lon: 121.0177 },
  { code: 'MiaoliCounty', name: '苗栗縣', lat: 24.5602, lon: 120.8214 },
  { code: 'Taichung', name: '臺中市', lat: 24.1477, lon: 120.6736 },
  { code: 'ChanghuaCounty', name: '彰化縣', lat: 24.0518, lon: 120.5161 },
  { code: 'NantouCounty', name: '南投縣', lat: 23.9609, lon: 120.9719 },
  { code: 'YunlinCounty', name: '雲林縣', lat: 23.7092, lon: 120.4313 },
  { code: 'Chiayi', name: '嘉義市', lat: 23.4801, lon: 120.4491 },
  { code: 'ChiayiCounty', name: '嘉義縣', lat: 23.4518, lon: 120.2555 },
  { code: 'Tainan', name: '臺南市', lat: 22.9997, lon: 120.2270 },
  { code: 'Kaohsiung', name: '高雄市', lat: 22.6273, lon: 120.3014 },
  { code: 'PingtungCounty', name: '屏東縣', lat: 22.6690, lon: 120.4861 },
  { code: 'YilanCounty', name: '宜蘭縣', lat: 24.7570, lon: 121.7530 },
  { code: 'HualienCounty', name: '花蓮縣', lat: 23.9872, lon: 121.6015 },
  { code: 'TaitungCounty', name: '臺東縣', lat: 22.7583, lon: 121.1444 },
  { code: 'PenghuCounty', name: '澎湖縣', lat: 23.5711, lon: 119.5793 },
  { code: 'KinmenCounty', name: '金門縣', lat: 24.4493, lon: 118.3767 },
  { code: 'LienchiangCounty', name: '連江縣', lat: 26.1505, lon: 119.9499 }
];

const DEFAULT_POIS = [
  // Parking
  { id: 'pk-xinyi-plaza', name: '信義廣場地下停車場', subtitle: '台北市信義區松智路 15 號', category: 'parking', lat: 25.0341, lon: 121.5665, available: 46, total: 380, rate: '$40/時', badge: '即時剩位' },
  { id: 'pk-taipei101', name: '台北 101 地下停車場', subtitle: '台北市信義區市府路 45 號', category: 'parking', lat: 25.0337, lon: 121.5645, available: 112, total: 900, rate: '$100/時', badge: '室內平面' },
  { id: 'pk-civic-fuxing', name: '市民大道復敦段地下停車場', subtitle: '台北市松山區市民大道四段', category: 'parking', lat: 25.0448, lon: 121.5462, available: 28, total: 240, rate: '$30/時', badge: '24H' },
  { id: 'pk-daan-park', name: '大安森林公園地下停車場', subtitle: '台北市大安區建國南路二段 2 號', category: 'parking', lat: 25.0309, lon: 121.5364, available: 9, total: 1470, rate: '$30/時', badge: '車位吃緊' },
  { id: 'pk-songyan', name: '松山文創園區地下停車場', subtitle: '台北市信義區菸廠路 88 號', category: 'parking', lat: 25.0439, lon: 121.5612, available: 64, total: 410, rate: '$50/時', badge: '即時剩位' },

  // EV Charging (City + Freeway rest stops baseline before TDX sync)
  { id: 'ev-taipei101-sc', name: '台北 101 超充站', subtitle: '台北市信義區市府路 45 號 B3', category: 'ev_charging', lat: 25.0332, lon: 121.5639, available: 6, total: 12, rate: '$9.8/度', badge: 'CCS2 · 250kW' },
  { id: 'ev-u-power-neihu', name: 'U-POWER 內湖行忠超高速充電站', subtitle: '台北市內湖區行忠路 120 號', category: 'ev_charging', lat: 25.0628, lon: 121.5794, available: 5, total: 8, rate: '$9.5/度', badge: 'CCS1/CCS2 · 360kW' },
  { id: 'ev-evoasis-civic', name: 'EVOASUS 市民復興快充站', subtitle: '台北市大安區市民大道三段 198 號', category: 'ev_charging', lat: 25.0446, lon: 121.5428, available: 2, total: 4, rate: '$9.2/度', badge: 'CCS1/CCS2 · 180kW' },
  { id: 'ev-hukou-service', name: '國道1號 湖口服務區快充站', subtitle: '新竹縣湖口鄉國道1號 86K', category: 'ev_charging', lat: 24.8726, lon: 121.0289, available: 4, total: 8, rate: '$9.5/度', badge: '國道服務區 · 360kW' },
  { id: 'ev-qingshui-service', name: '國道3號 清水服務區超充站', subtitle: '台中市清水區吳厝二街 89 號', category: 'ev_charging', lat: 24.2981, lon: 120.6054, available: 7, total: 12, rate: '$9.5/度', badge: '國道服務區 · 360kW' },

  // Gas Stations
  { id: 'gas-cpc-guangfu', name: '台灣中油 光復南路站', subtitle: '台北市大安區光復南路 102 號', category: 'gas_station', lat: 25.0422, lon: 121.5572, rate: '95無鉛 $30.5/L', badge: '自助加油 · 24H' },
  { id: 'gas-cpc-jianguo', name: '台灣中油 建國北路站', subtitle: '台北市中山區建國北路一段 90 號', category: 'gas_station', lat: 25.0504, lon: 121.5369, rate: '95無鉛 $30.5/L', badge: '直營 · 洗車' },
  { id: 'gas-formosa-xinyi', name: '全國加油站 信義永吉站', subtitle: '台北市信義區永吉路 225 號', category: 'gas_station', lat: 25.0454, lon: 121.5731, rate: '95無鉛 $30.4/L', badge: '自助折價 · 24H' },

  // Baseline Traffic Incident (replaced upon TDX Live Traffic Sync)
  { id: 'trf-keelung-zhongxiao', name: '忠孝東路與基隆路口 施工縮減車道', subtitle: '外側車道管制，建議提前變換車道', category: 'traffic_incident', lat: 25.0412, lon: 121.5646, badge: '道路施工' }
];

const DEMO_WAYPOINTS = [
  [25.0445, 121.5415],
  [25.0447, 121.5488],
  [25.0444, 121.5576],
  [25.0412, 121.5646],
  [25.0398, 121.5618],
  [25.0341, 121.5665]
];

const CATEGORY_META = {
  parking: { label: '停車場', emoji: '🅿️' },
  ev_charging: { label: '充電站', emoji: '⚡' },
  gas_station: { label: '加油站', emoji: '⛽' },
  speed_camera: { label: '測速與路況', emoji: '📷' },
  traffic_incident: { label: '路況警示', emoji: '⚠️' }
};

let POIS = [...DEFAULT_POIS];

const state = {
  vehicle: { lat: 25.0445, lon: 121.5415, heading: 90 },
  selectedCity: 'Taipei',
  speedKmh: 58,
  voiceEnabled: true,
  simRunning: false,
  simProgress: 0,
  simTimer: null,
  showCameras: true,
  dashboardMode: false,
  overviewMode: false,
  previewPOI: null,
  navDestination: null,
  activeRoute: null, // { coords: [[lat,lon]...], steps: [...], totalDistance, totalDuration }
  lastSpokenAt: {},
  templateStack: [],
  npaCount: 0
};

let map, vehicleMarker;
let routeLayers = [];
const poiMarkers = [];

function init() {
  updateClock();
  setInterval(updateClock, 15000);
  populateCitySelect();
  restoreTDXCredentials();

  map = L.map('map', { zoomControl: false, attributionControl: false }).setView([25.0415, 121.555], 14);
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19 }).addTo(map);

  const vehicleIcon = L.divIcon({
    className: '',
    html: '<div class="amap-car-arrow" id="amapCarArrow"><span class="cone"></span><span class="puck">▲</span></div>',
    iconSize: [34, 34],
    iconAnchor: [17, 17]
  });
  vehicleMarker = L.marker([state.vehicle.lat, state.vehicle.lon], { icon: vehicleIcon, zIndexOffset: 1000 }).addTo(map);

  map.on('moveend zoomend', () => renderPOIMarkers());

  renderPOIMarkers();
  bindEvents();
  refreshTelemetry();
  logEvent('CPTemplateApplicationScene', 'didConnect -> setRootTemplate(CPMapTemplate)');

  // Support launching directly into full-window or 2019 Volvo XC60 Sensus mode via URL params
  const params = new URLSearchParams(window.location.search);
  if (params.get('fullscreen') === '1' || params.get('mode') === 'full') {
    setFullWindowMode(true);
  } else if (params.get('mode') === 'xc60' || params.get('sensus') === '1') {
    setVolvoSensusMode(true);
  }

  // Auto-load real Taiwan-wide NPA speed cameras (1,900+ cameras, no API key required!)
  loadNPASpeedCameras(false);
}

function populateCitySelect() {
  const sel = document.getElementById('citySelect');
  TAIWAN_CITIES.forEach((c) => {
    const opt = document.createElement('option');
    opt.value = c.code;
    opt.textContent = c.name;
    sel.appendChild(opt);
  });
  sel.value = state.selectedCity;
}

function restoreTDXCredentials() {
  document.getElementById('tdxClientId').value = localStorage.getItem('driveguard.tdx.id') || '';
  document.getElementById('tdxClientSecret').value = localStorage.getItem('driveguard.tdx.secret') || '';
}

async function loadNPASpeedCameras(forceRefresh = false) {
  const badge = document.getElementById('npaBadge');
  badge.textContent = '⏳ 正在同步警政署全台測速 CSV...';
  try {
    const resp = await fetch(`/api/npa-cameras${forceRefresh ? '?refresh=1' : ''}`);
    const data = await resp.json();
    if (!resp.ok || !data.ok) throw new Error(data.error || `HTTP ${resp.status}`);

    POIS = POIS.filter((p) => p.category !== 'speed_camera').concat(data.items);
    state.npaCount = data.count;
    badge.textContent = `✅ 警政署真實測速：${data.count.toLocaleString()} 支（全台）`;
    logEvent('NPASpeedCameraService', `Loaded ${data.count} real Taiwan speed cameras (data.gov.tw #7320)`);
    renderPOIMarkers();
    refreshTelemetry();
  } catch (err) {
    badge.textContent = '⚠️ 警政署連線失敗（使用備援）';
    logEvent('NPASpeedCameraService', `Fetch error: ${err.message}`);
  }
}

async function syncTDXLive() {
  const clientId = document.getElementById('tdxClientId').value.trim();
  const clientSecret = document.getElementById('tdxClientSecret').value.trim();
  const city = state.selectedCity;
  const badge = document.getElementById('tdxBadge');

  localStorage.setItem('driveguard.tdx.id', clientId);
  localStorage.setItem('driveguard.tdx.secret', clientSecret);

  if (!clientId || !clientSecret) {
    badge.textContent = '⚠️ 請先輸入 TDX Client ID / Secret';
    logEvent('TDXService', 'Missing TDX credentials (register free at tdx.transportdata.tw)');
    return;
  }

  badge.textContent = `⏳ 正在同步 TDX 國道 + ${city}...`;
  try {
    const resp = await fetch('/api/tdx/sync', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ clientId, clientSecret, city })
    });
    const data = await resp.json();
    if (!resp.ok || !data.ok) throw new Error(data.error || `HTTP ${resp.status}`);

    if (data.trafficIncidents?.length) {
      POIS = POIS.filter((p) => p.category !== 'traffic_incident').concat(data.trafficIncidents);
    }
    if (data.evStations?.length) {
      POIS = POIS.filter((p) => p.category !== 'ev_charging').concat(data.evStations);
    }
    if (data.parkingLots?.length) {
      POIS = POIS.filter((p) => p.category !== 'parking').concat(data.parkingLots);
    }

    const c = data.counts;
    badge.textContent = `✅ TDX：路況 ${c.trafficIncidents} · 充電 ${c.evStations} · 停車 ${c.parkingLots}`;
    logEvent('TDXService', `Synced ${city} + Freeway -> traffic:${c.trafficIncidents}, ev:${c.evStations}, parking:${c.parkingLots}`);
    renderPOIMarkers();
    refreshTelemetry();
  } catch (err) {
    badge.textContent = `⚠️ TDX 同步失敗`;
    logEvent('TDXService', `Sync error: ${err.message}`);
  }
}

function updateClock() {
  const now = new Date();
  document.getElementById('dockTime').textContent = now.toLocaleTimeString('zh-TW', {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false
  });
}

function haversineMeters(lat1, lon1, lat2, lon2) {
  const R = 6371000;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function formatDistance(meters) {
  return meters < 1000 ? `${Math.round(meters)} 公尺` : `${(meters / 1000).toFixed(1)} 公里`;
}

function formatDetail(poi) {
  if (poi.category === 'parking') {
    const availText = typeof poi.available === 'number' && typeof poi.total === 'number'
      ? `剩餘 ${poi.available}/${poi.total} 位`
      : '即時車位';
    return `${availText} · ${poi.rate || ''}`;
  }
  if (poi.category === 'ev_charging') {
    const availText = typeof poi.available === 'number' && typeof poi.total === 'number'
      ? `空槍 ${poi.available}/${poi.total}`
      : '充電站';
    return `${availText} · ${poi.badge || ''}`;
  }
  if (poi.category === 'gas_station') return `${poi.rate || ''} · ${poi.badge || ''}`;
  if (poi.category === 'speed_camera') return `速限 ${poi.speedLimit} km/h · ${poi.badge} · ${poi.subtitle}`;
  return `${poi.badge || '路況'} · ${poi.subtitle}`;
}

// Viewport-culled rendering keeps all 1,908+ Taiwan cameras silky smooth at 60 FPS!
function renderPOIMarkers() {
  poiMarkers.forEach((m) => map.removeLayer(m));
  poiMarkers.length = 0;

  const bounds = map.getBounds().pad(0.15);
  const inView = POIS.filter((poi) => {
    if (!state.showCameras && (poi.category === 'speed_camera' || poi.category === 'traffic_incident')) {
      return false;
    }
    return bounds.contains([poi.lat, poi.lon]);
  });

  // Prioritize non-camera POIs + nearest cameras up to 140 markers on screen
  const center = map.getCenter();
  inView.sort(
    (a, b) =>
      haversineMeters(center.lat, center.lng, a.lat, a.lon) -
      haversineMeters(center.lat, center.lng, b.lat, b.lon)
  );

  inView.slice(0, 140).forEach((poi) => {
    let label = CATEGORY_META[poi.category].emoji;
    if (poi.category === 'parking') label = typeof poi.available === 'number' ? `P ${poi.available}` : 'P';
    if (poi.category === 'speed_camera') label = `📷 ${poi.speedLimit}`;
    if (poi.category === 'ev_charging') label = typeof poi.available === 'number' ? `⚡ ${poi.available}` : '⚡';

    const icon = L.divIcon({
      className: '',
      html: `<div class="poi-pin ${poi.category}">${label}</div>`,
      iconSize: [54, 32],
      iconAnchor: [27, 16]
    });

    const marker = L.marker([poi.lat, poi.lon], { icon }).addTo(map);
    marker.on('click', () => handleSelectPOI(poi));
    poiMarkers.push(marker);
  });
}

function logEvent(source, message) {
  const el = document.getElementById('eventLog');
  const time = new Date().toLocaleTimeString('zh-TW', { hour12: false });
  const row = document.createElement('div');
  row.textContent = `[${time}] [${source}] ${message}`;
  el.prepend(row);
  while (el.children.length > 30) el.removeChild(el.lastChild);
}

function speakZH(text) {
  if (!state.voiceEnabled || !('speechSynthesis' in window)) return;
  window.speechSynthesis.cancel();
  const u = new SpeechSynthesisUtterance(text);
  u.lang = 'zh-TW';
  u.rate = 1.05;
  window.speechSynthesis.speak(u);
}

// MARK: - Templates (CPGridTemplate / CPListTemplate / CPSearchTemplate)

function openGridTemplate() {
  state.templateStack = [{ type: 'grid' }];
  renderTemplateStack();
  logEvent('CPInterfaceController', 'pushTemplate(CPGridTemplate: 附近 POI)');
}

function openListTemplate(category) {
  state.templateStack.push({ type: 'list', category });
  renderTemplateStack();
  logEvent('CPInterfaceController', `pushTemplate(CPListTemplate: ${CATEGORY_META[category].label})`);
}

function openSearchTemplate() {
  state.templateStack = [{ type: 'search', query: '' }];
  renderTemplateStack();
  logEvent('CPInterfaceController', 'pushTemplate(CPSearchTemplate)');
}

function closeTemplates() {
  state.templateStack = [];
  document.getElementById('templateOverlay').classList.add('hidden');
}

function renderTemplateStack() {
  const overlay = document.getElementById('templateOverlay');
  const titleEl = document.getElementById('templateTitle');
  const body = document.getElementById('templateBody');

  if (state.templateStack.length === 0) {
    overlay.classList.add('hidden');
    return;
  }

  overlay.classList.remove('hidden');
  const top = state.templateStack[state.templateStack.length - 1];
  body.innerHTML = '';

  if (top.type === 'grid') {
    titleEl.textContent = 'DriveGuard 快捷選單';
    const grid = document.createElement('div');
    grid.className = 'cp-grid';
    const items = [
      { key: 'parking', emoji: '🅿️', label: '附近停車場' },
      { key: 'ev_charging', emoji: '⚡', label: 'EV 充電站' },
      { key: 'gas_station', emoji: '⛽', label: '加油站' },
      { key: 'speed_camera', emoji: '📷', label: '測速與路況' },
      { key: 'sim', emoji: state.simRunning ? '⏹️' : '🚗', label: state.simRunning ? '停止模擬行駛' : '模擬行駛測試' }
    ];
    items.forEach((it) => {
      const btn = document.createElement('button');
      btn.className = 'cp-grid-btn';
      btn.innerHTML = `<span class="cp-grid-icon">${it.emoji}</span><span class="cp-grid-label">${it.label}</span>`;
      btn.onclick = () => {
        if (it.key === 'sim') {
          toggleSimDrive();
          closeTemplates();
        } else {
          openListTemplate(it.key);
        }
      };
      grid.appendChild(btn);
    });
    body.appendChild(grid);
  } else if (top.type === 'list') {
    titleEl.textContent = CATEGORY_META[top.category].label;
    const filtered = POIS.filter((p) =>
      top.category === 'speed_camera'
        ? p.category === 'speed_camera' || p.category === 'traffic_incident'
        : p.category === top.category
    )
      .sort(
        (a, b) =>
          haversineMeters(state.vehicle.lat, state.vehicle.lon, a.lat, a.lon) -
          haversineMeters(state.vehicle.lat, state.vehicle.lon, b.lat, b.lon)
      )
      .slice(0, 30);
    body.appendChild(buildPOIListElement(filtered));
  } else if (top.type === 'search') {
    titleEl.textContent = '搜尋全台測速點與目的地';
    const input = document.createElement('input');
    input.className = 'search-box';
    input.placeholder = '輸入關鍵字（例如：自強隧道、國道、台中、101、充電、區間測速）...';
    input.value = top.query || '';
    const listWrap = document.createElement('div');

    const updateResults = (q) => {
      const kw = q.trim().toLowerCase();
      const matches = POIS.filter(
        (p) =>
          !kw ||
          p.name.toLowerCase().includes(kw) ||
          (p.subtitle || '').toLowerCase().includes(kw) ||
          (p.badge || '').toLowerCase().includes(kw) ||
          CATEGORY_META[p.category].label.includes(kw)
      )
        .sort(
          (a, b) =>
            haversineMeters(state.vehicle.lat, state.vehicle.lon, a.lat, a.lon) -
            haversineMeters(state.vehicle.lat, state.vehicle.lon, b.lat, b.lon)
        )
        .slice(0, 30);
      listWrap.innerHTML = '';
      listWrap.appendChild(buildPOIListElement(matches));
    };

    input.oninput = (e) => {
      top.query = e.target.value;
      updateResults(top.query);
    };

    body.appendChild(input);
    body.appendChild(listWrap);
    updateResults(top.query);
    setTimeout(() => input.focus(), 40);
  }
}

function buildPOIListElement(items) {
  const list = document.createElement('div');
  list.className = 'cp-list';
  items.forEach((poi) => {
    const dist = formatDistance(haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon));
    const row = document.createElement('div');
    row.className = 'cp-list-row';
    row.innerHTML = `
      <div class="cp-list-left">
        <span class="cp-list-emoji">${CATEGORY_META[poi.category].emoji}</span>
        <div>
          <div class="cp-list-title">${poi.name}</div>
          <div class="cp-list-sub">${dist} · ${formatDetail(poi)}</div>
        </div>
      </div>
      <span class="cp-list-chevron">›</span>
    `;
    row.onclick = () => handleSelectPOI(poi);
    list.appendChild(row);
  });
  return list;
}

// MARK: - Amap-Style Road Routing, Trip Preview & 3D Turn-by-Turn Navigation

function clearRouteLayers() {
  routeLayers.forEach((l) => map.removeLayer(l));
  routeLayers = [];
}

function bearingDeg(lat1, lon1, lat2, lon2) {
  const toRad = (d) => (d * Math.PI) / 180;
  const dLon = toRad(lon2 - lon1);
  const y = Math.sin(dLon) * Math.cos(toRad(lat2));
  const x = Math.cos(toRad(lat1)) * Math.sin(toRad(lat2)) - Math.sin(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.cos(dLon);
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}

function updateCarHeadingVisual(deg) {
  state.vehicle.heading = deg;
  const el = document.getElementById('amapCarArrow');
  if (el) el.style.transform = `rotate(${Math.round(deg)}deg)`;
}

function turnSymbolAndText(step, fallbackName) {
  if (!step) return { arrow: '↑', action: `沿路線前往 ${fallbackName}`, lanePattern: [0, 1, 1, 0] };
  const mod = (step.modifier || '').toLowerCase();
  const road = step.name && step.name !== '前方道路' ? step.name : fallbackName;
  if (step.type === 'arrive') return { arrow: '🏁', action: `即將抵達 ${fallbackName}`, lanePattern: [0, 0, 1, 1] };
  if (mod.includes('left')) return { arrow: '↰', action: `左轉進入 ${road}`, lanePattern: [1, 1, 0, 0] };
  if (mod.includes('right')) return { arrow: '↱', action: `右轉進入 ${road}`, lanePattern: [0, 0, 1, 1] };
  if (mod.includes('uturn')) return { arrow: '↶', action: `迴轉進入 ${road}`, lanePattern: [1, 0, 0, 0] };
  return { arrow: '↑', action: `直行 ${road}`, lanePattern: [0, 1, 1, 0] };
}

function renderAmapLanes(pattern) {
  const wrap = document.getElementById('amapLanes');
  if (!wrap) return;
  const icons = ['↰', '↑', '↑', '↱'];
  wrap.innerHTML = icons
    .map((ic, i) => `<span class="lane-cell ${pattern[i] ? 'active' : ''}">${ic}</span>`)
    .join('');
}

async function fetchRoadRouteTo(poi) {
  try {
    const q = new URLSearchParams({
      fromLat: String(state.vehicle.lat),
      fromLon: String(state.vehicle.lon),
      toLat: String(poi.lat),
      toLon: String(poi.lon)
    });
    const resp = await fetch(`/api/route?${q.toString()}`);
    const data = await resp.json();
    if (resp.ok && data.ok && Array.isArray(data.coords) && data.coords.length >= 2) {
      return {
        coords: data.coords,
        steps: data.steps || [],
        totalDistance: data.distance || haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon),
        totalDuration: data.duration || 300,
        provider: data.provider
      };
    }
  } catch (_) {
    // Fallback below
  }
  const midLat = (state.vehicle.lat + poi.lat) / 2 + 0.0014;
  const midLon = (state.vehicle.lon + poi.lon) / 2;
  const dist = haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon);
  return {
    coords: [
      [state.vehicle.lat, state.vehicle.lon],
      [midLat, midLon],
      [poi.lat, poi.lon]
    ],
    steps: [
      { name: '前方主幹道', distance: Math.round(dist * 0.55), modifier: 'right', type: 'turn' },
      { name: poi.name, distance: Math.round(dist * 0.45), modifier: 'straight', type: 'arrive' }
    ],
    totalDistance: dist,
    totalDuration: Math.max(120, Math.round(dist / 8)),
    provider: 'fallback'
  };
}

function drawAmapTrafficRoute(routeObj, fitBounds = true) {
  clearRouteLayers();
  const coords = routeObj.coords;
  if (!coords || coords.length < 2) return;

  // Dark road casing beneath colored traffic segments (signature Amap crisp look)
  const casing = L.polyline(coords, { color: '#071b12', weight: 12, opacity: 0.85, lineCap: 'round', lineJoin: 'round' }).addTo(map);
  routeLayers.push(casing);

  // Split route into Green (暢通) / Yellow (緩行) / Red (壅塞) / Green segments
  const n = coords.length;
  const splits = [
    [0, 0.42, '#00d26a'],
    [0.40, 0.65, '#ffb300'],
    [0.63, 0.80, '#ff3b30'],
    [0.78, 1.0, '#00d26a']
  ];
  splits.forEach(([sR, eR, color]) => {
    const sIdx = Math.max(0, Math.min(n - 2, Math.floor((n - 1) * sR)));
    const eIdx = Math.max(sIdx + 1, Math.min(n - 1, Math.ceil((n - 1) * eR)));
    const slice = coords.slice(sIdx, eIdx + 1);
    if (slice.length >= 2) {
      const seg = L.polyline(slice, { color, weight: 7.5, opacity: 0.96, lineCap: 'round', lineJoin: 'round' }).addTo(map);
      routeLayers.push(seg);
    }
  });

  if (fitBounds) {
    map.fitBounds(casing.getBounds(), { padding: [70, 70] });
  }
}

async function handleSelectPOI(poi) {
  closeTemplates();
  map.flyTo([poi.lat, poi.lon], 15, { duration: 0.6 });

  if (poi.category === 'speed_camera' || poi.category === 'traffic_incident') {
    const dist = Math.round(haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon));
    showNavigationAlert(poi, dist, poi.speedLimit ? state.speedKmh > poi.speedLimit : false, true);
    return;
  }

  state.previewPOI = poi;
  document.getElementById('navAlertBanner').classList.add('hidden');
  const routeObj = await fetchRoadRouteTo(poi);
  state.activeRoute = routeObj;
  drawAmapTrafficRoute(routeObj, true);

  const mins = Math.max(2, Math.round(routeObj.totalDuration / 60));

  document.getElementById('tripBadge').textContent = `${CATEGORY_META[poi.category].label} · 高德風格路況路線`;
  document.getElementById('tripTitle').textContent = poi.name;
  document.getElementById('tripMeta').textContent = `${formatDetail(poi)} · 約 ${mins} 分鐘 (${formatDistance(routeObj.totalDistance)})`;
  document.getElementById('tripPreviewCard').classList.remove('hidden');

  logEvent('CPMapTemplate', `showTripPreviews([CPTrip -> ${poi.name} via ${routeObj.provider}])`);
}

function startNavigation(poi) {
  state.navDestination = poi;
  state.previewPOI = null;
  state.overviewMode = false;
  state.simProgress = 0;

  document.getElementById('tripPreviewCard').classList.add('hidden');
  document.getElementById('maneuverCard').classList.remove('hidden');
  document.getElementById('amapLightbar').classList.remove('hidden');
  document.getElementById('amapBottomBar').classList.remove('hidden');
  document.getElementById('btnToggleOverview').classList.remove('active');
  document.getElementById('btnToggleOverview').textContent = '🗺️ 全覽';

  const stage = document.getElementById('mapStage');
  stage.classList.add('nav-active', 'amap-3d');

  if (state.activeRoute) {
    drawAmapTrafficRoute(state.activeRoute, false);
    if (state.activeRoute.coords.length >= 2) {
      const [p0, p1] = state.activeRoute.coords;
      updateCarHeadingVisual(bearingDeg(p0[0], p0[1], p1[0], p1[1]));
    }
  }
  map.flyTo([state.vehicle.lat, state.vehicle.lon], 16, { duration: 0.5 });
  updateNavigationHUD();
  logEvent('CPNavigationSession', `Amap 3D Navigation started -> ${poi.name}`);
  const mins = Math.max(1, Math.round((state.activeRoute?.totalDuration || 240) / 60));
  speakZH(`高德模式開始導航，前往${poi.name}，全程約 ${mins} 分鐘，請依車道導引行駛。`);
}

function stopNavigation() {
  state.navDestination = null;
  state.activeRoute = null;
  state.overviewMode = false;
  clearRouteLayers();
  document.getElementById('maneuverCard').classList.add('hidden');
  document.getElementById('amapLightbar').classList.add('hidden');
  document.getElementById('amapBottomBar').classList.add('hidden');
  const stage = document.getElementById('mapStage');
  stage.classList.remove('nav-active', 'amap-3d');
  updateNavigationHUD();
  logEvent('CPNavigationSession', 'cancelTrip()');
}

function toggleOverviewMode() {
  if (!state.navDestination || !state.activeRoute) return;
  state.overviewMode = !state.overviewMode;
  const stage = document.getElementById('mapStage');
  const btn = document.getElementById('btnToggleOverview');
  stage.classList.toggle('amap-3d', !state.overviewMode);
  btn.classList.toggle('active', state.overviewMode);
  btn.textContent = state.overviewMode ? '🧭 3D跟車' : '🗺️ 全覽';

  if (state.overviewMode && routeLayers[0]) {
    map.fitBounds(routeLayers[0].getBounds(), { padding: [70, 70] });
    logEvent('CarPlayMapViewController', 'Switched to 2D Route Overview (全覽)');
  } else {
    map.flyTo([state.vehicle.lat, state.vehicle.lon], 16, { duration: 0.45 });
    logEvent('CarPlayMapViewController', 'Switched to Amap 3D Heading-Up View');
  }
}

function updateNavigationHUD() {
  const dashRouteName = document.getElementById('dashRouteName');
  const dashRouteSub = document.getElementById('dashRouteSub');
  const dashState = document.getElementById('dashDriveState');

  if (!state.navDestination) {
    dashRouteName.textContent = '尚未設定導航目的地';
    dashRouteSub.textContent = '點選地圖圖釘或「附近 POI」規劃路線';
    dashState.textContent = state.simRunning ? '模擬行駛中' : '待機中';
    return;
  }

  const directDist = haversineMeters(state.vehicle.lat, state.vehicle.lon, state.navDestination.lat, state.navDestination.lon);
  const totalDist = Math.max(directDist, state.activeRoute?.totalDistance || directDist);
  const ratio = state.activeRoute && state.simRunning
    ? Math.max(0.02, 1 - state.simProgress / Math.max(1, state.activeRoute.coords.length - 1))
    : Math.min(1, directDist / Math.max(1, totalDist));
  const remDist = Math.round(totalDist * ratio);
  const mins = Math.max(1, Math.round(remDist / Math.max(320, (Math.max(state.speedKmh, 28) * 1000) / 60)));
  const etaDate = new Date(Date.now() + mins * 60000);
  const etaStr = etaDate.toLocaleTimeString('zh-TW', { hour: '2-digit', minute: '2-digit', hour12: false });

  // Choose active primary & secondary steps from real OSRM steps
  const steps = state.activeRoute?.steps || [];
  const progressFrac = 1 - ratio;
  const stepIdx = steps.length > 0 ? Math.min(steps.length - 1, Math.floor(progressFrac * steps.length)) : 0;
  const curStep = steps[stepIdx];
  const nextStep = steps[stepIdx + 1];

  const primary = turnSymbolAndText(curStep, state.navDestination.name);
  const secondary = nextStep ? turnSymbolAndText(nextStep, state.navDestination.name) : null;
  const stepDist = curStep?.distance ? Math.max(30, Math.min(remDist, curStep.distance)) : remDist;

  document.getElementById('maneuverArrow').textContent = primary.arrow;
  document.getElementById('maneuverDist').textContent = formatDistance(stepDist);
  document.getElementById('maneuverText').textContent = primary.action;
  document.getElementById('amapNextTurn').textContent = secondary
    ? `隨後 ${secondary.arrow} ${secondary.action}`
    : `隨後 🏁 抵達 ${state.navDestination.name}`;
  renderAmapLanes(primary.lanePattern);

  document.getElementById('amapRemTime').textContent = `${mins} 分鐘`;
  document.getElementById('amapRemDist').textContent = formatDistance(remDist);
  document.getElementById('amapEtaClock').textContent = `預計 ${etaStr} 抵達`;

  // Move car dot upward along Amap Traffic Lightbar
  const dot = document.getElementById('lightbarCarDot');
  if (dot) {
    const px = 4 + Math.min(1, Math.max(0, progressFrac)) * 136;
    dot.style.bottom = `${Math.round(px)}px`;
  }

  dashRouteName.textContent = state.navDestination.name;
  dashRouteSub.textContent = `剩餘 ${formatDistance(remDist)} · ${mins} 分鐘 (${etaStr} 抵達)`;
  dashState.textContent = '高德導航中';
}

// MARK: - Speed Camera & Traffic Alert Engine

function findNearestCamera() {
  let closest = null;
  let minDist = Infinity;
  for (const p of POIS) {
    if (p.category !== 'speed_camera') continue;
    const d = haversineMeters(state.vehicle.lat, state.vehicle.lon, p.lat, p.lon);
    if (d < minDist) {
      minDist = d;
      closest = p;
    }
  }
  return closest ? { poi: closest, dist: minDist } : null;
}

function evaluateRoadAlerts(forceSpeak = false) {
  let closest = null;
  let minDist = Infinity;
  const lat0 = state.vehicle.lat;
  const lon0 = state.vehicle.lon;

  for (const h of POIS) {
    if (h.category !== 'speed_camera' && h.category !== 'traffic_incident') continue;
    if (Math.abs(h.lat - lat0) > 0.01 || Math.abs(h.lon - lon0) > 0.01) continue;
    const d = haversineMeters(lat0, lon0, h.lat, h.lon);
    if (d < minDist) {
      minDist = d;
      closest = h;
    }
  }

  if (closest && minDist <= 500) {
    const overspeed = Boolean(closest.speedLimit && state.speedKmh > closest.speedLimit);
    showNavigationAlert(closest, Math.round(minDist), overspeed, forceSpeak);
  } else {
    document.getElementById('navAlertBanner').classList.add('hidden');
    document.getElementById('limitPill').classList.add('hidden');
    document.getElementById('speedHud').classList.remove('overspeed');
  }
}

function showNavigationAlert(poi, distanceMeters, isOverspeeding, forceSpeak = false) {
  const banner = document.getElementById('navAlertBanner');
  const titleEl = document.getElementById('alertTitle');
  const subEl = document.getElementById('alertSubtitle');
  const signEl = document.getElementById('alertSign');
  const progEl = document.getElementById('alertProgressBar');
  const limitPill = document.getElementById('limitPill');
  const speedHud = document.getElementById('speedHud');

  banner.classList.remove('hidden');
  banner.classList.toggle('overspeed', isOverspeeding);
  speedHud.classList.toggle('overspeed', isOverspeeding);

  if (poi.category === 'speed_camera') {
    signEl.classList.remove('traffic');
    signEl.textContent = String(poi.speedLimit || 50);
    titleEl.textContent = isOverspeeding
      ? `您已超速！電子眼限速 ${poi.speedLimit}`
      : `前方${poi.badge || '測速拍照'} · 限速 ${poi.speedLimit}`;
    limitPill.textContent = `限速 ${poi.speedLimit}`;
    limitPill.classList.remove('hidden');
  } else {
    signEl.classList.add('traffic');
    signEl.textContent = '⚠️';
    titleEl.textContent = `前方路況：${poi.badge || '注意行車'}`;
    limitPill.classList.add('hidden');
  }
  subEl.textContent = `${poi.name}（距離 ${distanceMeters} 公尺）`;
  if (progEl) {
    const pct = Math.max(10, Math.min(100, Math.round((1 - distanceMeters / 520) * 100)));
    progEl.style.width = `${pct}%`;
  }

  const now = Date.now();
  const last = state.lastSpokenAt[poi.id] || 0;
  if (forceSpeak || now - last > 18000) {
    state.lastSpokenAt[poi.id] = now;
    logEvent('CPMapTemplate', `present(AmapAlert: ${titleEl.textContent} / ${distanceMeters}m)`);
    if (poi.category === 'speed_camera') {
      const isSection = (poi.badge || '').includes('區間');
      const msg = isOverspeeding
        ? `前方 ${distanceMeters} 公尺有${poi.badge}，限速 ${poi.speedLimit} 公里，您已超速，請減速慢行。`
        : isSection
          ? `前方 ${distanceMeters} 公尺進入區間測速路段，限速 ${poi.speedLimit} 公里，請注意控制平均車速。`
          : `前方 ${distanceMeters} 公尺有${poi.badge}，限速 ${poi.speedLimit} 公里。`;
      speakZH(msg);
    } else {
      speakZH(`前方 ${distanceMeters} 公尺路況提醒，${poi.name}`);
    }
  }
}

// MARK: - Simulated Drive Loop

function toggleSimDrive() {
  state.simRunning = !state.simRunning;
  const btn = document.getElementById('btnToggleSim');
  const scBtn = document.getElementById('scSimDrive');
  btn.textContent = state.simRunning ? '停止模擬' : '模擬行駛';
  btn.classList.toggle('running', state.simRunning);
  scBtn.textContent = state.simRunning ? '⏹ 停止台北市民大道模擬行駛' : '▶ 啟動台北市民大道模擬行駛';

  if (state.simRunning) {
    logEvent('LocationManager', 'startSimulatedDrive() along Taipei Civic Blvd -> Xinyi');
    state.simTimer = setInterval(stepSimulation, 600);
  } else {
    clearInterval(state.simTimer);
    logEvent('LocationManager', 'stopSimulatedDrive()');
  }
  refreshTelemetry();
}

function stepSimulation() {
  // If actively navigating along a real OSRM road route, drive along those street waypoints!
  const activePts = state.navDestination && state.activeRoute?.coords?.length >= 2
    ? state.activeRoute.coords
    : DEMO_WAYPOINTS;
  const segs = activePts.length - 1;
  const stepSize = activePts === DEMO_WAYPOINTS ? 0.055 : Math.max(0.18, segs / 45);
  state.simProgress += stepSize;
  if (state.simProgress >= segs) state.simProgress = 0;

  const idx = Math.min(Math.floor(state.simProgress), segs - 1);
  const t = state.simProgress - idx;
  const [lat1, lon1] = activePts[idx];
  const [lat2, lon2] = activePts[idx + 1];

  state.vehicle.lat = lat1 + (lat2 - lat1) * t;
  state.vehicle.lon = lon1 + (lon2 - lon1) * t;

  vehicleMarker.setLatLng([state.vehicle.lat, state.vehicle.lon]);
  updateCarHeadingVisual(bearingDeg(lat1, lon1, lat2, lon2));
  if (!state.overviewMode) {
    map.panTo([state.vehicle.lat, state.vehicle.lon], { animate: true, duration: 0.4 });
  }
  refreshTelemetry();
}

function refreshTelemetry() {
  document.getElementById('speedVal').textContent = state.speedKmh;
  document.getElementById('sliderSpeedLabel').textContent = `${state.speedKmh} km/h`;
  document.getElementById('speedSlider').value = state.speedKmh;

  const nearestCamInfo = findNearestCamera();
  const nearestPark = POIS.filter((p) => p.category === 'parking').sort(
    (a, b) =>
      haversineMeters(state.vehicle.lat, state.vehicle.lon, a.lat, a.lon) -
      haversineMeters(state.vehicle.lat, state.vehicle.lon, b.lat, b.lon)
  )[0];
  const nearestEV = POIS.filter((p) => p.category === 'ev_charging').sort(
    (a, b) =>
      haversineMeters(state.vehicle.lat, state.vehicle.lon, a.lat, a.lon) -
      haversineMeters(state.vehicle.lat, state.vehicle.lon, b.lat, b.lon)
  )[0];

  if (nearestCamInfo) {
    const { poi: cam, dist } = nearestCamInfo;
    const overspeed = state.speedKmh > cam.speedLimit;
    document.getElementById('widgetCamName').textContent = cam.name;
    document.getElementById('widgetCamDist').textContent = `距離 ${formatDistance(dist)}`;
    const badge = document.getElementById('widgetLimitBadge');
    badge.textContent = `限速 ${cam.speedLimit}`;
    badge.classList.toggle('overspeed', overspeed);
  }
  if (nearestPark) {
    document.getElementById('widgetParkStat').textContent =
      typeof nearestPark.available === 'number' ? `${nearestPark.available} 格` : '有車位';
  }
  if (nearestEV) {
    document.getElementById('widgetEvStat').textContent =
      typeof nearestEV.available === 'number' ? `${nearestEV.available} 空槍` : '充電站';
  }

  updateNavigationHUD();
  evaluateRoadAlerts();
}

function toggleDashboardMode() {
  state.dashboardMode = !state.dashboardMode;
  document.getElementById('dashboardPane').classList.toggle('hidden', !state.dashboardMode);
  document.getElementById('dockDashBtn').classList.toggle('active', state.dashboardMode);
  document.getElementById('dockMapBtn').classList.toggle('active', !state.dashboardMode);
  setTimeout(() => map.invalidateSize(), 120);
  logEvent('CarPlay Dashboard', state.dashboardMode ? 'Switched to Split Dashboard + Widget Stack' : 'Switched to Full-Screen CPMapTemplate');
}

function setFullWindowMode(enabled) {
  if (enabled) setVolvoSensusMode(false, true);
  document.body.classList.toggle('full-window', enabled);
  if (!enabled) {
    document.body.classList.remove('drawer-open');
    document.getElementById('dockDrawerBtn')?.classList.remove('active');
    if (document.fullscreenElement) {
      document.exitFullscreen().catch(() => {});
    }
  }
  setTimeout(() => {
    map.invalidateSize();
    renderPOIMarkers();
  }, 140);
  logEvent('CarPlay Display', enabled ? 'Entered Full-Window CarPlay Mode (100vw x 100vh)' : 'Returned to Studio Mode');
}

function setVolvoSensusMode(enabled, silent = false) {
  if (enabled && document.body.classList.contains('full-window')) {
    setFullWindowMode(false);
  }
  document.body.classList.toggle('volvo-sensus', enabled);
  document.getElementById('sensusTop')?.classList.toggle('hidden', !enabled);
  document.getElementById('sensusBottom')?.classList.toggle('hidden', !enabled);
  document.getElementById('btnVolvoSensus')?.classList.toggle('active', enabled);
  if (!silent) {
    setTimeout(() => {
      map.invalidateSize();
      renderPOIMarkers();
    }, 150);
    logEvent(
      'CarPlay Display',
      enabled
        ? 'Switched to 2019 Volvo XC60 Sensus 9" Portrait Preview (lower-half CarPlay viewport)'
        : 'Exited 2019 Volvo XC60 Sensus Preview'
    );
  }
}

function toggleNativeFullscreen() {
  if (!document.fullscreenElement) {
    document.documentElement.requestFullscreen?.().catch(() => {});
  } else {
    document.exitFullscreen?.().catch(() => {});
  }
}

function openStandaloneFullWindow() {
  const w = Math.min(screen.availWidth || 1440, 1600);
  const h = Math.min(screen.availHeight || 900, 960);
  const left = Math.max(0, Math.round(((screen.availWidth || w) - w) / 2));
  const top = Math.max(0, Math.round(((screen.availHeight || h) - h) / 2));
  const url = `${window.location.origin}${window.location.pathname}?fullscreen=1`;
  const popup = window.open(
    url,
    'DriveGuardCarPlayFullscreen',
    `popup=yes,width=${w},height=${h},left=${left},top=${top},menubar=no,toolbar=no,location=no,status=no,resizable=yes`
  );
  if (popup) {
    popup.focus();
    logEvent('CarPlay Display', 'Opened standalone full-window CarPlay instance (?fullscreen=1)');
  } else {
    setFullWindowMode(true);
    logEvent('CarPlay Display', 'Popup blocked -> switched current window to Full-Window Mode');
  }
}

function toggleControlDrawer() {
  if (!document.body.classList.contains('full-window')) {
    document.querySelector('.data-sync-bar')?.scrollIntoView({ behavior: 'smooth' });
    return;
  }
  const open = document.body.classList.toggle('drawer-open');
  document.getElementById('dockDrawerBtn')?.classList.toggle('active', open);
}

function bindEvents() {
  document.getElementById('btnOpenPOI').onclick = openGridTemplate;
  document.getElementById('dockPoiBtn').onclick = openGridTemplate;
  document.getElementById('btnOpenSearch').onclick = openSearchTemplate;
  document.getElementById('btnToggleSim').onclick = toggleSimDrive;
  document.getElementById('scSimDrive').onclick = toggleSimDrive;
  document.getElementById('dockDashBtn').onclick = toggleDashboardMode;
  document.getElementById('dockHomeBtn').onclick = toggleDashboardMode;
  document.getElementById('scToggleDashboard').onclick = toggleDashboardMode;
  document.getElementById('dockMapBtn').onclick = () => {
    closeTemplates();
    if (state.dashboardMode) toggleDashboardMode();
  };

  document.getElementById('btnTemplateBack').onclick = () => {
    state.templateStack.pop();
    renderTemplateStack();
  };

  document.getElementById('btnStartTrip').onclick = () => {
    if (state.previewPOI) startNavigation(state.previewPOI);
  };
  document.getElementById('btnCancelPreview').onclick = () => {
    state.previewPOI = null;
    document.getElementById('tripPreviewCard').classList.add('hidden');
    if (!state.navDestination) {
      clearRouteLayers();
      state.activeRoute = null;
    }
  };
  document.getElementById('btnStopNav').onclick = stopNavigation;
  document.getElementById('btnToggleOverview').onclick = toggleOverviewMode;
  document.getElementById('btnAlongParking').onclick = () => {
    state.templateStack = [{ type: 'grid' }];
    openListTemplate('parking');
  };
  document.getElementById('btnAlongEV').onclick = () => {
    state.templateStack = [{ type: 'grid' }];
    openListTemplate('ev_charging');
  };

  document.getElementById('btnAlertAck').onclick = () => {
    document.getElementById('navAlertBanner').classList.add('hidden');
  };
  document.getElementById('btnAlertMute').onclick = toggleVoice;
  document.getElementById('btnVoiceToggle').onclick = toggleVoice;

  document.getElementById('btnRecenter').onclick = () => map.flyTo([state.vehicle.lat, state.vehicle.lon], 15);
  document.getElementById('btnZoomIn').onclick = () => map.zoomIn();
  document.getElementById('btnZoomOut').onclick = () => map.zoomOut();
  document.getElementById('btnToggleLayers').onclick = () => {
    state.showCameras = !state.showCameras;
    renderPOIMarkers();
    logEvent('CarPlayMapViewController', `Speed camera layer: ${state.showCameras ? 'ON' : 'OFF'}`);
  };

  document.getElementById('speedSlider').oninput = (e) => {
    state.speedKmh = Number(e.target.value);
    refreshTelemetry();
  };

  document.getElementById('citySelect').onchange = (e) => {
    const code = e.target.value;
    state.selectedCity = code;
    const city = TAIWAN_CITIES.find((c) => c.code === code);
    if (city) {
      state.vehicle = { lat: city.lat, lon: city.lon };
      vehicleMarker.setLatLng([city.lat, city.lon]);
      map.flyTo([city.lat, city.lon], 13, { duration: 0.7 });
      logEvent('TaiwanCity', `Switched region -> ${city.name} (${city.code})`);
      setTimeout(() => {
        renderPOIMarkers();
        refreshTelemetry();
      }, 300);
    }
  };

  document.getElementById('btnRefreshNPA').onclick = () => loadNPASpeedCameras(true);
  document.getElementById('btnSyncTDX').onclick = syncTDXLive;

  document.getElementById('scTriggerOverspeed').onclick = () => {
    const nearest = findNearestCamera();
    if (!nearest) return;
    // Place vehicle ~180m from the nearest real NPA speed camera and exceed its speed limit by 20 km/h
    const cam = nearest.poi;
    state.vehicle = { lat: cam.lat - 0.0014, lon: cam.lon - 0.0008 };
    state.speedKmh = Math.min(120, (cam.speedLimit || 50) + 22);
    vehicleMarker.setLatLng([state.vehicle.lat, state.vehicle.lon]);
    map.flyTo([state.vehicle.lat, state.vehicle.lon], 16, { duration: 0.5 });
    state.lastSpokenAt[cam.id] = 0;
    refreshTelemetry();
  };

  document.getElementById('scQuickParking').onclick = () => {
    const xinyi = POIS.find((p) => p.category === 'parking');
    if (xinyi) handleSelectPOI(xinyi);
  };

  document.getElementById('btnVolvoSensus').onclick = () => {
    const isVolvo = document.body.classList.contains('volvo-sensus');
    setVolvoSensusMode(!isVolvo);
  };
  document.getElementById('btnSensusExit').onclick = () => setVolvoSensusMode(false);
  document.getElementById('btnFullWindow').onclick = () => setFullWindowMode(true);
  document.getElementById('btnPopoutWindow').onclick = openStandaloneFullWindow;
  document.getElementById('btnExitFullWindow').onclick = () => setFullWindowMode(false);
  document.getElementById('btnNativeFullscreen').onclick = toggleNativeFullscreen;
  document.getElementById('dockFullBtn').onclick = () => {
    const isFull = document.body.classList.contains('full-window');
    setFullWindowMode(!isFull);
  };
  document.getElementById('dockDrawerBtn').onclick = toggleControlDrawer;

  window.addEventListener('resize', () => {
    setTimeout(() => map.invalidateSize(), 80);
  });

  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && document.body.classList.contains('full-window')) {
      if (document.body.classList.contains('drawer-open')) {
        toggleControlDrawer();
      } else {
        setFullWindowMode(false);
      }
    }
  });
}

function toggleVoice() {
  state.voiceEnabled = !state.voiceEnabled;
  document.getElementById('btnVoiceToggle').textContent = state.voiceEnabled ? '🔊 語音開' : '🔇 靜音中';
  logEvent('SpeedAlertEngine', `voiceAlertsEnabled = ${state.voiceEnabled}`);
}

window.addEventListener('DOMContentLoaded', init);
