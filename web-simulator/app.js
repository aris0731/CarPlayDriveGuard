// 水滴地圖 (Waterdrop 3D Map) — True WebGL 3D Extruded Buildings + Apple CarPlay Simulator
// Integrates MapLibre GL JS 3D Buildings, 5 Custom Vehicle Icons, LIVE Taiwan NPA Speed Cameras (#7320),
// TDX Freeway/City Traffic + EV + Parking APIs, and Taiwan-wide Address Geocoding + OSRM Street Routing.

const TAIWAN_CITIES = [
  { code: 'Taipei', name: '臺北市', lat: 25.0365, lon: 121.5645 },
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

  // EV Charging
  { id: 'ev-taipei101-sc', name: '台北 101 超充站', subtitle: '台北市信義區市府路 45 號 B3', category: 'ev_charging', lat: 25.0332, lon: 121.5639, available: 6, total: 12, rate: '$9.8/度', badge: 'CCS2 · 250kW' },
  { id: 'ev-u-power-neihu', name: 'U-POWER 內湖行忠超高速充電站', subtitle: '台北市內湖區行忠路 120 號', category: 'ev_charging', lat: 25.0628, lon: 121.5794, available: 5, total: 8, rate: '$9.5/度', badge: 'CCS1/CCS2 · 360kW' },
  { id: 'ev-evoasis-civic', name: 'EVOASUS 市民復興快充站', subtitle: '台北市大安區市民大道三段 198 號', category: 'ev_charging', lat: 25.0446, lon: 121.5428, available: 2, total: 4, rate: '$9.2/度', badge: 'CCS1/CCS2 · 180kW' },
  { id: 'ev-hukou-service', name: '國道1號 湖口服務區快充站', subtitle: '新竹縣湖口鄉國道1號 86K', category: 'ev_charging', lat: 24.8726, lon: 121.0289, available: 4, total: 8, rate: '$9.5/度', badge: '國道服務區 · 360kW' },
  { id: 'ev-qingshui-service', name: '國道3號 清水服務區超充站', subtitle: '台中市清水區吳厝二街 89 號', category: 'ev_charging', lat: 24.2981, lon: 120.6054, available: 7, total: 12, rate: '$9.5/度', badge: '國道服務區 · 360kW' },

  // Gas Stations
  { id: 'gas-cpc-guangfu', name: '台灣中油 光復南路站', subtitle: '台北市大安區光復南路 102 號', category: 'gas_station', lat: 25.0422, lon: 121.5572, rate: '95無鉛 $30.5/L', badge: '自助加油 · 24H' },
  { id: 'gas-cpc-jianguo', name: '台灣中油 建國北路站', subtitle: '台北市中山區建國北路一段 90 號', category: 'gas_station', lat: 25.0504, lon: 121.5369, rate: '95無鉛 $30.5/L', badge: '直營 · 洗車' },
  { id: 'gas-formosa-xinyi', name: '全國加油站 信義永吉站', subtitle: '台北市信義區永吉路 225 號', category: 'gas_station', lat: 25.0454, lon: 121.5731, rate: '95無鉛 $30.4/L', badge: '自助折價 · 24H' },

  // Baseline Traffic Incident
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
  traffic_incident: { label: '路況警示', emoji: '⚠️' },
  destination: { label: '全台地址/地標', emoji: '💧' }
};

// 6 Handcrafted Overhead 3D Navigation Vehicle SVGs
const VEHICLE_ICON_SVGS = {
  xc60: `
    <svg viewBox="0 0 68 88" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="headBeam" x1="0" y1="1" x2="0" y2="0">
          <stop offset="0%" stop-color="#8beeff" stop-opacity="0.72"/>
          <stop offset="100%" stop-color="#8beeff" stop-opacity="0"/>
        </linearGradient>
        <linearGradient id="xcBody" x1="0" y1="0" x2="1" y2="0.8">
          <stop offset="0%" stop-color="#ffffff"/>
          <stop offset="48%" stop-color="#dce5f0"/>
          <stop offset="100%" stop-color="#9aa8bc"/>
        </linearGradient>
      </defs>
      <!-- Thor's Hammer Headlight Beams -->
      <polygon points="20,24 6,0 30,0 28,24" fill="url(#headBeam)"/>
      <polygon points="40,24 38,0 62,0 48,24" fill="url(#headBeam)"/>
      <!-- Side Mirrors -->
      <path d="M16 36 L9 39 L11 43 L16 42 Z" fill="#dbe4f0" stroke="#fff" stroke-width="1"/>
      <path d="M52 36 L59 39 L57 43 L52 42 Z" fill="#dbe4f0" stroke="#fff" stroke-width="1"/>
      <!-- Volvo XC60 Sculpted SUV Body -->
      <path d="M21 19 Q34 14 47 19 Q53 23 53 33 L53 71 Q53 80 44 81 L24 81 Q15 80 15 71 L15 33 Q15 23 21 19 Z" fill="url(#xcBody)" stroke="#ffffff" stroke-width="1.8"/>
      <!-- Hood Creases -->
      <path d="M24 21 L23 32 M44 21 L45 32" stroke="#ffffff" stroke-opacity="0.6" stroke-width="1.2"/>
      <!-- Windshield + Panoramic Sunroof + Rear Glass -->
      <path d="M20 35 Q34 29 48 35 L46 47 Q34 45 22 47 Z" fill="#162336"/>
      <rect x="22" y="48" width="24" height="19" rx="4" fill="#0f1826" stroke="#627894" stroke-width="1"/>
      <path d="M22 69 L46 69 L44 75 Q34 77 24 75 Z" fill="#162336"/>
      <!-- Roof Rails -->
      <line x1="19" y1="44" x2="19" y2="70" stroke="#f0f5fc" stroke-width="1.6" stroke-linecap="round"/>
      <line x1="49" y1="44" x2="49" y2="70" stroke="#f0f5fc" stroke-width="1.6" stroke-linecap="round"/>
      <!-- Thor's Hammer LED DRLs -->
      <path d="M18 23 H26 M22 23 V26" stroke="#5ce8ff" stroke-width="2.2" stroke-linecap="round"/>
      <path d="M42 23 H50 M46 23 V26" stroke="#5ce8ff" stroke-width="2.2" stroke-linecap="round"/>
      <!-- Volvo Vertical L-Shaped Taillights -->
      <path d="M17 72 V78 H24" stroke="#ff3b30" stroke-width="2.6" fill="none" stroke-linecap="round"/>
      <path d="M51 72 V78 H44" stroke="#ff3b30" stroke-width="2.6" fill="none" stroke-linecap="round"/>
    </svg>`,
  bluebird: `
    <svg viewBox="0 0 80 84" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="birdWingL" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#60f0ff"/>
          <stop offset="50%" stop-color="#0ea5e9"/>
          <stop offset="100%" stop-color="#0369a1"/>
        </linearGradient>
        <linearGradient id="birdBody" x1="0.5" y1="0" x2="0.5" y2="1">
          <stop offset="0%" stop-color="#e0f9ff"/>
          <stop offset="40%" stop-color="#38bdf8"/>
          <stop offset="100%" stop-color="#0284c7"/>
        </linearGradient>
        <radialGradient id="birdAura" cx="50%" cy="48%" r="48%">
          <stop offset="0%" stop-color="#38bdf8" stop-opacity="0.45"/>
          <stop offset="100%" stop-color="#38bdf8" stop-opacity="0"/>
        </radialGradient>
      </defs>
      <circle cx="40" cy="42" r="34" fill="url(#birdAura)"/>
      <!-- Left & Right Graceful Curved Feathered Wings -->
      <path d="M36 30 C24 22 10 24 4 36 C12 37 16 40 8 44 C17 45 22 47 16 51 C26 51 33 47 37 44 Z" fill="url(#birdWingL)" stroke="#e0f7ff" stroke-width="1.6" stroke-linejoin="round"/>
      <path d="M44 30 C56 22 70 24 76 36 C68 37 64 40 72 44 C63 45 58 47 64 51 C54 51 47 47 43 44 Z" fill="url(#birdWingL)" stroke="#e0f7ff" stroke-width="1.6" stroke-linejoin="round"/>
      <!-- Fanned Bluebird Tail Feathers -->
      <path d="M36 52 L29 74 L36 69 L40 77 L44 69 L51 74 L44 52 Z" fill="#0284c7" stroke="#bae6fd" stroke-width="1.4" stroke-linejoin="round"/>
      <!-- Sleek Songbird Torso & Head -->
      <path d="M40 12 C44 17 46 25 45 36 C45 46 43 54 40 58 C37 54 35 46 35 36 C34 25 36 17 40 12 Z" fill="url(#birdBody)" stroke="#ffffff" stroke-width="1.6"/>
      <!-- Pointed Beak -->
      <polygon points="40,5 42.8,14 37.2,14" fill="#fbbf24" stroke="#fff" stroke-width="0.8"/>
      <!-- Subtle Wing Highlights -->
      <path d="M33 34 C24 30 16 32 12 36 M47 34 C56 30 64 32 68 36" stroke="#ffffff" stroke-opacity="0.7" stroke-width="1.4" fill="none" stroke-linecap="round"/>
    </svg>`,
  shinchan: `
    <div class="shinchan-cloud-wrap">
      <div class="shinchan-cloud-beam"></div>
      <img src="shinchan-cloud-3d.png" class="shinchan-cloud-img" alt="3D 雲朵小新" />
      <div class="shinchan-cloud-shadow"></div>
    </div>`,
  waterdrop: `
    <svg viewBox="0 0 64 82" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="dropGrad" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#8ff3ff"/>
          <stop offset="45%" stop-color="#19b5ff"/>
          <stop offset="100%" stop-color="#0052d4"/>
        </linearGradient>
        <radialGradient id="dropGlow" cx="50%" cy="55%" r="50%">
          <stop offset="0%" stop-color="#32d2ff" stop-opacity="0.55"/>
          <stop offset="100%" stop-color="#32d2ff" stop-opacity="0"/>
        </radialGradient>
      </defs>
      <circle cx="32" cy="46" r="28" fill="url(#dropGlow)"/>
      <path d="M32 8 C32 8 52 34 52 50 C52 62 43 72 32 72 C21 72 12 62 12 50 C12 34 32 8 32 8 Z" fill="url(#dropGrad)" stroke="#ffffff" stroke-width="2.6"/>
      <ellipse cx="25" cy="44" rx="4.5" ry="9" transform="rotate(-18 25 44)" fill="#ffffff" fill-opacity="0.65"/>
      <polygon points="32,27 40,47 32,42 24,47" fill="#ffffff"/>
    </svg>`,
  sport: `
    <svg viewBox="0 0 64 82" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="sportBody" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#ff4d5a"/>
          <stop offset="55%" stop-color="#d90429"/>
          <stop offset="100%" stop-color="#6b0014"/>
        </linearGradient>
      </defs>
      <path d="M20 14 Q32 6 44 14 L49 32 L48 68 Q32 76 16 68 L15 32 Z" fill="url(#sportBody)" stroke="#fff" stroke-width="2"/>
      <path d="M22 31 Q32 25 42 31 L40 50 Q32 54 24 50 Z" fill="#101826"/>
      <rect x="29" y="14" width="6" height="58" fill="#ffffff" fill-opacity="0.22"/>
      <line x1="18" y1="20" x2="24" y2="17" stroke="#7ce4ff" stroke-width="2.5" stroke-linecap="round"/>
      <line x1="46" y1="20" x2="40" y2="17" stroke="#7ce4ff" stroke-width="2.5" stroke-linecap="round"/>
      <rect x="19" y="68" width="26" height="4" rx="2" fill="#111" stroke="#ff6b6b" stroke-width="1"/>
    </svg>`,
  arrow: `
    <svg viewBox="0 0 64 82" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="arrGrad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="#47d7ff"/>
          <stop offset="100%" stop-color="#0066ff"/>
        </linearGradient>
      </defs>
      <circle cx="32" cy="46" r="24" fill="#0a84ff" fill-opacity="0.26"/>
      <polygon points="32,10 54,66 32,54 10,66" fill="url(#arrGrad)" stroke="#ffffff" stroke-width="3" stroke-linejoin="round"/>
      <polygon points="32,14 32,52 14,62" fill="#ffffff" fill-opacity="0.24"/>
    </svg>`,
  cyber: `
    <svg viewBox="0 0 64 82" xmlns="http://www.w3.org/2000/svg">
      <circle cx="32" cy="42" r="26" fill="none" stroke="#00f5a0" stroke-width="2.5" stroke-dasharray="6 4"/>
      <circle cx="32" cy="42" r="18" fill="#091d2b" stroke="#32d2ff" stroke-width="3"/>
      <polygon points="32,20 43,49 32,43 21,49" fill="#00f5a0"/>
    </svg>`
};

const STYLE_DARK = 'https://tiles.openfreemap.org/styles/dark';
const STYLE_DAY = 'https://tiles.openfreemap.org/styles/liberty';

let POIS = [...DEFAULT_POIS];

function loadStoredJSON(key, fallback) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch (_) {
    return fallback;
  }
}

const VOICE_PACKS = {
  amap_classic: {
    label: '🗺️ 高德經典女聲',
    prefersMale: false,
    rate: 1.05,
    pitch: 1.04,
    preview: '青鳥地圖為您領航，前方 200 公尺右轉進入忠孝東路，前方有測速拍照，請依速限行駛。',
    startNav: (name, mins, firstSuffix) =>
      `青鳥地圖開始 3D 導航，前往${name}，全程約 ${mins} 分鐘。${firstSuffix || ''}`,
    turnFar: (m, act) => `前方 ${m} 公尺，請準備${act}。`,
    turnMid: (m, act) => `前方 ${m} 公尺，${act}。`,
    turnNow: (act, nextAct) => `即將${act}${nextAct ? `，轉彎後隨即${nextAct}` : ''}。`,
    arriveSoon: (m, act) => `前方 ${m} 公尺即將${act}。`,
    speedCam: (limit, over) =>
      over ? `前方測速，限速 ${limit} 公里，您已超速，請減速慢行。` : `前方測速，限速 ${limit} 公里。`
  },
  calm_male: {
    label: '🎙️ 沉穩男聲領航',
    prefersMale: true,
    rate: 0.96,
    pitch: 0.78,
    preview: '出發囉，放心交給我領航。前方 200 公尺右轉進入忠孝東路，前方有測速照相，注意車速。',
    startNav: (name, mins, firstSuffix) =>
      `出發囉，目的地${name}，預計 ${mins} 分鐘抵達，請放心交給我領航。${firstSuffix || ''}`,
    turnFar: (m, act) => `前方 ${m} 公尺，準備${act}，可提前變換車道。`,
    turnMid: (m, act) => `前方 ${m} 公尺，${act}，留意左右來車。`,
    turnNow: (act, nextAct) => `現在路口${act}${nextAct ? `，轉彎後隨即${nextAct}` : ''}。`,
    arriveSoon: (m, act) => `前方 ${m} 公尺就快要${act}了，可留意停車位置。`,
    speedCam: (limit, over) =>
      over ? `注意，前方有測速，限速 ${limit} 公里，目前超速了，請收油門減速。` : `前方有測速照相，限速 ${limit} 公里。`
  },
  custom_audio: {
    label: '🎵 自訂原聲語音包（MP3）',
    prefersMale: false,
    rate: 1.04,
    pitch: 1.04,
    preview: '請點「匯入原聲 MP3」載入您的小新或角色音檔，就能直接播放真實原聲。',
    startNav: (name, mins, firstSuffix) =>
      `青鳥地圖開始 3D 導航，前往${name}，全程約 ${mins} 分鐘。${firstSuffix || ''}`,
    turnFar: (m, act) => `前方 ${m} 公尺，請準備${act}。`,
    turnMid: (m, act) => `前方 ${m} 公尺，${act}。`,
    turnNow: (act, nextAct) => `即將${act}${nextAct ? `，轉彎後隨即${nextAct}` : ''}。`,
    arriveSoon: (m, act) => `前方 ${m} 公尺即將${act}。`,
    speedCam: (limit, over) =>
      over ? `前方測速，限速 ${limit} 公里，您已超速，請減速慢行。` : `前方測速，限速 ${limit} 公里。`
  },
  cartoon_shinchan: {
    label: '🖍️ 調皮小新（動感卡通）',
    prefersMale: false,
    rate: 0.94,
    pitch: 1.24,
    preview: '喔呼呼～動感光波發射！前面 200 公尺右轉去買巧克比喔，小心前面有測速照相，被拍到美冴會生氣的啦！',
    startNav: (name, mins, firstSuffix) =>
      `喔呼呼～出發兜風囉！帶小白一起去${name}，大概 ${mins} 分鐘就到，動感光波全開！${firstSuffix || ''}`,
    turnFar: (m, act) => `ㄟ～前面 ${m} 公尺要準備${act}喔，順便看看路邊有沒有漂亮大姊姊～`,
    turnMid: (m, act) => `喔呼呼～前面 ${m} 公尺要${act}囉，方向燈給它打下去！`,
    turnNow: (act, nextAct) => `動感光波！就是現在，給它${act}${nextAct ? `，轉過去馬上又要${nextAct}喔` : ''}！不理不理～`,
    arriveSoon: (m, act) => `哇呼～前面 ${m} 公尺就要${act}囉，有巧克比吃嗎？`,
    speedCam: (limit, over) =>
      over
        ? `哇呀超速了啦！前面限速 ${limit}，快踩煞車，被開罰單就沒錢買動感超人玩具了啦！`
        : `噓～前面有照相機在偷拍喔，限速 ${limit} 公里，乖乖開不要被美冴罵啦！`
  },
  cartoon_robotcat: {
    label: '🤖 哆啦萬能機器貓',
    prefersMale: false,
    rate: 1.09,
    pitch: 1.38,
    preview: '哆啦領航出動！從百寶袋拿出任意門路線囉，前方 200 公尺右轉，小心前面有測速照相喔！',
    startNav: (name, mins, firstSuffix) =>
      `哆啦領航出動！目標${name}，用竹蜻蜓路線預計 ${mins} 分鐘就到囉！${firstSuffix || ''}`,
    turnFar: (m, act) => `叮咚！前面 ${m} 公尺要準備${act}囉，早點靠過去比較安心喔！`,
    turnMid: (m, act) => `前方 ${m} 公尺，記得${act}喔，不要走過頭啦！`,
    turnNow: (act, nextAct) => `就是現在！${act}${nextAct ? `，轉完馬上接著${nextAct}喔` : ''}！`,
    arriveSoon: (m, act) => `哇！前面 ${m} 公尺就要${act}囉！`,
    speedCam: (limit, over) =>
      over
        ? `嗚哇超速了啦！前面測速限速 ${limit}，快踩煞車不然荷包要哭哭囉！`
        : `小心喔，前面有測速相機，限速 ${limit} 公里！`
  },
  cartoon_pixie: {
    label: '⚡ 萌系元氣小精靈',
    prefersMale: false,
    rate: 1.13,
    pitch: 1.56,
    preview: '元氣滿滿出發啾！前方 200 公尺要右轉囉，主人開得超棒的，前面有測速別超速捏！',
    startNav: (name, mins, firstSuffix) =>
      `元氣滿滿出發啾！帶你去${name}，預計 ${mins} 分鐘，一起開心兜風吧！${firstSuffix || ''}`,
    turnFar: (m, act) => `主人注意喔，前面 ${m} 公尺準備${act}捏，慢慢換車道就好！`,
    turnMid: (m, act) => `前面 ${m} 公尺要${act}囉，開得超穩的！`,
    turnNow: (act, nextAct) => `到路口囉，快快${act}${nextAct ? `，轉過去馬上要${nextAct}捏` : ''}啾！`,
    arriveSoon: (m, act) => `耶！前面 ${m} 公尺就${act}啦，辛苦主人囉！`,
    speedCam: (limit, over) =>
      over
        ? `呀！超速了超速了！前面限速 ${limit} 公里，主人快減速不要被拍醜照捏！`
        : `前面有照相機在看喔，限速 ${limit} 公里捏！`
  },
  cartoon_pirate: {
    label: '🏴‍☠️ 熱血海賊船長',
    prefersMale: true,
    rate: 1.15,
    pitch: 1.12,
    preview: '全速前進！朝著目的地出航啦！前方 200 公尺右轉，前方有測速埋伏，收一下油門！',
    startNav: (name, mins, firstSuffix) =>
      `全速前進！航向${name}出航啦，預計 ${mins} 分鐘抵達寶藏終點！${firstSuffix || ''}`,
    turnFar: (m, act) => `瞭望注意！前方 ${m} 公尺準備${act}，抓穩舵盤！`,
    turnMid: (m, act) => `前方 ${m} 公尺，準備轉舵，${act}！`,
    turnNow: (act, nextAct) => `滿舵！立刻${act}${nextAct ? `，轉完立刻接著${nextAct}` : ''}！`,
    arriveSoon: (m, act) => `發現終點！前方 ${m} 公尺${act}！`,
    speedCam: (limit, over) =>
      over ? `警告！前方有測速埋伏，限速 ${limit}，快降帆減速！` : `前方發現測速點，限速 ${limit} 公里，保持警戒！`
  },
  taiwan_uncle: {
    label: '😎 台味熱情大叔',
    prefersMale: true,
    rate: 1.0,
    pitch: 0.84,
    preview: '少年仔出發囉！免緊張，前面 200 公尺給它右轉進去，卡緊減速喔，前面有照相機在顧啦！',
    startNav: (name, mins, firstSuffix) =>
      `少年仔出發囉！要去${name}對吧，大概 ${mins} 分鐘就到，順順開免緊張！${firstSuffix || ''}`,
    turnFar: (m, act) => `頭家，前面 ${m} 公尺差不多要準備${act}囉，先打方向燈嘿！`,
    turnMid: (m, act) => `前面 ${m} 公尺就到路口了，準備給它${act}！`,
    turnNow: (act, nextAct) => `到了到了，這條給它${act}${nextAct ? `，轉過去馬上擱要${nextAct}喔` : ''}！`,
    arriveSoon: (m, act) => `快到囉！前面 ${m} 公尺就要${act}，慢慢靠邊找車位嘿！`,
    speedCam: (limit, over) =>
      over
        ? `哎唷喂呀開太快了！前面限速 ${limit}，卡緊放油門，別跟政府繳學費啦！`
        : `前面有照相機喔，限速 ${limit} 公里，顧好油門嘿！`
  }
};

const state = {
  vehicle: { lat: 25.0365, lon: 121.5645, heading: 25 },
  selectedCity: 'Taipei',
  carIcon: localStorage.getItem('waterdrop.carIcon') || 'xc60',
  voicePack: localStorage.getItem('bluebird.voicePack') || 'amap_classic',
  guidanceMode: localStorage.getItem('bluebird.guidanceMode') || 'detailed', // 'detailed' | 'alerts_only' | 'muted'
  audioVolume: localStorage.getItem('bluebird.audioVolume') || 'louder',     // 'softer' | 'normal' | 'louder'
  audioRoute: localStorage.getItem('bluebird.audioRoute') || 'car_duck',
  chimeEnabled: localStorage.getItem('bluebird.chimeEnabled') !== '0',
  mapTheme: localStorage.getItem('waterdrop.mapTheme') || 'dark',
  is3DEnabled: true,
  speedKmh: 58,
  voiceEnabled: (localStorage.getItem('bluebird.guidanceMode') || 'detailed') !== 'muted',
  simRunning: false,
  simProgress: 0,
  simTimer: null,
  showCameras: true,
  dashboardMode: false,
  overviewMode: false,
  previewPOI: null,
  navDestination: null,
  activeRoute: null,
  routeIndexedSteps: [],
  routeCumulativeMeters: [],
  activeStepIdx: 0,
  announcedTurnStages: {},
  lastSpokenAt: {},
  templateStack: [],
  npaCount: 0,
  homePlace: loadStoredJSON('bluebird.home', null),
  workPlace: loadStoredJSON('bluebird.work', null),
  favorites: loadStoredJSON('bluebird.favorites', []),
  searchPickMode: null // null | 'home' | 'work' | 'favorite'
};

let map, vehicleMarker, vehicleEl;
let poiMarkers = [];
let mapReady = false;

function init() {
  updateClock();
  setInterval(updateClock, 15000);
  populateCitySelect();
  restorePreferences();

  map = new maplibregl.Map({
    container: 'map',
    style: state.mapTheme === 'day' ? STYLE_DAY : STYLE_DARK,
    center: [state.vehicle.lon, state.vehicle.lat],
    zoom: 15.6,
    pitch: 58,
    bearing: state.vehicle.heading,
    antialias: true
  });

  vehicleEl = document.createElement('div');
  vehicleEl.className = 'vehicle-avatar';
  vehicleEl.innerHTML = VEHICLE_ICON_SVGS[state.carIcon] || VEHICLE_ICON_SVGS.xc60;

  vehicleMarker = new maplibregl.Marker({
    element: vehicleEl,
    rotationAlignment: state.carIcon === 'shinchan' ? 'viewport' : 'map',
    pitchAlignment: state.carIcon === 'shinchan' ? 'viewport' : 'map'
  })
    .setLngLat([state.vehicle.lon, state.vehicle.lat])
    .setRotation(state.carIcon === 'shinchan' ? 0 : state.vehicle.heading)
    .addTo(map);

  map.on('style.load', () => {
    mapReady = true;
    installWaterdrop3DBuildings();
    localizeLabelsToChinese();
    if (state.activeRoute) {
      drawAmapTrafficRoute(state.activeRoute, false);
    }
    renderPOIMarkers();
  });

  map.on('moveend', () => renderPOIMarkers());

  bindEvents();
  refreshTelemetry();
  logEvent('Waterdrop 3D Engine', 'MapLibre GL JS WebGL 3D buildings initialized (pitch 58°)');

  const params = new URLSearchParams(window.location.search);
  if (params.get('fullscreen') === '1' || params.get('mode') === 'full') {
    setFullWindowMode(true);
  } else if (params.get('mode') === 'xc60' || params.get('sensus') === '1') {
    setVolvoSensusMode(true);
  }

  loadNPASpeedCameras(false);
  locateUserCurrentPosition(true);
}

function locateUserCurrentPosition(silent = false) {
  if (!('geolocation' in navigator)) return;
  navigator.geolocation.getCurrentPosition(
    (pos) => {
      if (state.simRunning) return;
      const lat = pos.coords.latitude;
      const lon = pos.coords.longitude;
      // Only jump if within Taiwan region bounds so VPNs outside Taiwan don't pull map away
      if (lat >= 21.5 && lat <= 26.5 && lon >= 118.0 && lon <= 122.5) {
        state.vehicle.lat = lat;
        state.vehicle.lon = lon;
        vehicleMarker.setLngLat([lon, lat]);
        map.flyTo({
          center: [lon, lat],
          zoom: 16,
          pitch: state.is3DEnabled ? 60 : 0,
          duration: 700
        });
        logEvent('Geolocation', `Centered at your current location (${lat.toFixed(4)}, ${lon.toFixed(4)})`);
        setTimeout(() => {
          renderPOIMarkers();
          refreshTelemetry();
        }, 350);
      }
    },
    (err) => {
      if (!silent) logEvent('Geolocation', `Unable to get browser location: ${err.message}`);
    },
    { enableHighAccuracy: true, timeout: 6000, maximumAge: 30000 }
  );
}

function installWaterdrop3DBuildings() {
  if (!map.getSource('openmaptiles')) return;

  // Find first symbol layer so 3D buildings render crisply UNDER street/place labels
  const layers = map.getStyle().layers || [];
  let labelLayerId;
  for (const layer of layers) {
    if (layer.type === 'symbol' && layer.layout && layer.layout['text-field']) {
      labelLayerId = layer.id;
      break;
    }
  }

  // In Dark mode, add sleek glowing obsidian-to-ice-cyan crystal 3D extruded skyscrapers!
  if (state.mapTheme === 'dark') {
    if (map.getLayer('waterdrop-3d-buildings')) {
      map.removeLayer('waterdrop-3d-buildings');
    }
    map.addLayer(
      {
        id: 'waterdrop-3d-buildings',
        source: 'openmaptiles',
        'source-layer': 'building',
        type: 'fill-extrusion',
        minzoom: 13.5,
        filter: ['!', ['has', 'hide_3d']],
        paint: {
          'fill-extrusion-color': [
            'interpolate',
            ['linear'],
            ['coalesce', ['get', 'render_height'], 12],
            0, '#16253b',
            30, '#1d3658',
            90, '#1d4d73',
            200, '#186f99',
            400, '#28a9d6'
          ],
          'fill-extrusion-height': ['coalesce', ['get', 'render_height'], 12],
          'fill-extrusion-base': ['coalesce', ['get', 'render_min_height'], 0],
          'fill-extrusion-opacity': 0.86
        }
      },
      labelLayerId
    );
  } else {
    // Liberty style already includes 'building-3d'; tint subtly with waterdrop polish
    if (map.getLayer('building-3d')) {
      map.setPaintProperty('building-3d', 'fill-extrusion-opacity', 0.85);
    }
  }

  // Add subtle atmospheric light for crisp 3D building faces
  try {
    map.setLight({
      anchor: 'viewport',
      color: state.mapTheme === 'dark' ? '#9be8ff' : '#ffffff',
      intensity: state.mapTheme === 'dark' ? 0.45 : 0.35
    });
  } catch (_) {}
}

function localizeLabelsToChinese() {
  const layers = map.getStyle().layers || [];
  for (const layer of layers) {
    if (layer.type === 'symbol' && layer.layout && layer.layout['text-field']) {
      try {
        map.setLayoutProperty(layer.id, 'text-field', [
          'coalesce',
          ['get', 'name:zh-Hant'],
          ['get', 'name:zh'],
          ['get', 'name']
        ]);
      } catch (_) {}
    }
  }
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

function restorePreferences() {
  document.getElementById('tdxClientId').value = localStorage.getItem('driveguard.tdx.id') || '';
  document.getElementById('tdxClientSecret').value = localStorage.getItem('driveguard.tdx.secret') || '';
  document.getElementById('carIconSelect').value = state.carIcon;
  const vpSel = document.getElementById('voicePackSelect');
  if (vpSel) vpSel.value = VOICE_PACKS[state.voicePack] ? state.voicePack : 'amap_classic';
  const volSel = document.getElementById('audioVolumeSelect');
  if (volSel) volSel.value = state.audioVolume;
  const rtSel = document.getElementById('audioRouteSelect');
  if (rtSel) rtSel.value = state.audioRoute;
  updateGuidanceModeButton();
  updateChimeButton();
  document.getElementById('btnMapTheme').textContent = state.mapTheme === 'day' ? '☀️ 日間 3D' : '🌙 夜視 3D';
}

function updateGuidanceModeButton() {
  const btn = document.getElementById('btnVoiceToggle');
  if (!btn) return;
  if (state.guidanceMode === 'detailed') btn.textContent = '🔊 詳細';
  else if (state.guidanceMode === 'alerts_only') btn.textContent = '🔔 僅警示';
  else btn.textContent = '🔇 靜音';
}

function updateChimeButton() {
  const btn = document.getElementById('btnChimeToggle');
  if (btn) btn.textContent = state.chimeEnabled ? '🔔 叮咚開' : '🔕 叮咚關';
}

let sharedAudioCtx = null;
function playNavAlertChime() {
  if (!state.chimeEnabled) return;
  try {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return;
    if (!sharedAudioCtx) sharedAudioCtx = new AudioCtx();
    if (sharedAudioCtx.state === 'suspended') sharedAudioCtx.resume();
    const now = sharedAudioCtx.currentTime;
    const vol = state.audioVolume === 'softer' ? 0.08 : state.audioVolume === 'normal' ? 0.14 : 0.2;
    [880, 1174.66].forEach((freq, idx) => {
      const osc = sharedAudioCtx.createOscillator();
      const gain = sharedAudioCtx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + idx * 0.09);
      gain.gain.setValueAtTime(0.001, now + idx * 0.09);
      gain.gain.exponentialRampToValueAtTime(vol, now + idx * 0.09 + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.09 + 0.14);
      osc.connect(gain);
      gain.connect(sharedAudioCtx.destination);
      osc.start(now + idx * 0.09);
      osc.stop(now + idx * 0.09 + 0.15);
    });
  } catch (_) {}
}

function getActiveVoicePack() {
  return VOICE_PACKS[state.voicePack] || VOICE_PACKS.amap_classic;
}

function setVoicePack(packKey, speakPreview = true) {
  state.voicePack = VOICE_PACKS[packKey] ? packKey : 'amap_classic';
  localStorage.setItem('bluebird.voicePack', state.voicePack);
  const sel = document.getElementById('voicePackSelect');
  if (sel) sel.value = state.voicePack;
  const pack = getActiveVoicePack();
  logEvent('VoicePack', `Switched voice mode -> ${pack.label} (pitch ${pack.pitch}, rate ${pack.rate})`);
  if (speakPreview) {
    speakZH(pack.preview, state.voicePack, true);
  }
}

function setCarIconStyle(iconKey) {
  state.carIcon = VEHICLE_ICON_SVGS[iconKey] ? iconKey : 'xc60';
  localStorage.setItem('waterdrop.carIcon', state.carIcon);
  if (vehicleEl) {
    vehicleEl.innerHTML = VEHICLE_ICON_SVGS[state.carIcon];
  }
  if (vehicleMarker) {
    const isUpright3D = state.carIcon === 'shinchan';
    vehicleMarker.setPitchAlignment(isUpright3D ? 'viewport' : 'map');
    vehicleMarker.setRotationAlignment(isUpright3D ? 'viewport' : 'map');
    vehicleMarker.setRotation(isUpright3D ? 0 : state.vehicle.heading);
  }
  const sel = document.getElementById('carIconSelect');
  if (sel) sel.value = state.carIcon;
  logEvent('Waterdrop Vehicle', `Switched navigation car icon -> ${state.carIcon}`);
}

function toggleMapTheme() {
  state.mapTheme = state.mapTheme === 'dark' ? 'day' : 'dark';
  localStorage.setItem('waterdrop.mapTheme', state.mapTheme);
  document.getElementById('btnMapTheme').textContent = state.mapTheme === 'day' ? '☀️ 日間 3D' : '🌙 夜視 3D';
  map.setStyle(state.mapTheme === 'day' ? STYLE_DAY : STYLE_DARK);
  logEvent('Waterdrop 3D Map', `Switched 3D style -> ${state.mapTheme === 'day' ? 'Daytime 3D Liberty' : 'Night Crystal 3D'}`);
}

async function loadNPASpeedCameras(forceRefresh = false) {
  const badge = document.getElementById('npaBadge');
  badge.textContent = '⏳ 正在同步警政署全台測速...';
  try {
    const resp = await fetch(`/api/npa-cameras${forceRefresh ? '?refresh=1' : ''}`);
    const data = await resp.json();
    if (!resp.ok || !data.ok) throw new Error(data.error || `HTTP ${resp.status}`);

    POIS = POIS.filter((p) => p.category !== 'speed_camera').concat(data.items);
    state.npaCount = data.count;
    badge.textContent = `✅ 警政署測速：${data.count.toLocaleString()} 支`;
    logEvent('NPASpeedCameraService', `Loaded ${data.count} real Taiwan speed cameras (data.gov.tw #7320)`);
    renderPOIMarkers();
    refreshTelemetry();
  } catch (err) {
    badge.textContent = '⚠️ 測速連線失敗';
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
    badge.textContent = '⚠️ 請填 TDX Key';
    logEvent('TDXService', 'Missing TDX credentials (register free at tdx.transportdata.tw)');
    return;
  }

  badge.textContent = `⏳ 同步 TDX ${city}...`;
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
    badge.textContent = `✅ TDX：路況 ${c.trafficIncidents} · 充電 ${c.evStations}`;
    logEvent('TDXService', `Synced ${city} + Freeway -> traffic:${c.trafficIncidents}, ev:${c.evStations}, parking:${c.parkingLots}`);
    renderPOIMarkers();
    refreshTelemetry();
  } catch (err) {
    badge.textContent = '⚠️ TDX 失敗';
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
    const availText =
      typeof poi.available === 'number' && typeof poi.total === 'number'
        ? `剩餘 ${poi.available}/${poi.total} 位`
        : '即時車位';
    return `${availText} · ${poi.rate || ''}`;
  }
  if (poi.category === 'ev_charging') {
    const availText =
      typeof poi.available === 'number' && typeof poi.total === 'number'
        ? `空槍 ${poi.available}/${poi.total}`
        : '充電站';
    return `${availText} · ${poi.badge || ''}`;
  }
  if (poi.category === 'gas_station') return `${poi.rate || ''} · ${poi.badge || ''}`;
  if (poi.category === 'speed_camera') return `速限 ${poi.speedLimit} km/h · ${poi.badge} · ${poi.subtitle}`;
  if (poi.category === 'destination') return `${poi.subtitle}`;
  return `${poi.badge || '路況'} · ${poi.subtitle}`;
}

function renderPOIMarkers() {
  if (!map) return;
  poiMarkers.forEach((m) => m.remove());
  poiMarkers = [];

  const bounds = map.getBounds();
  const center = map.getCenter();
  const inView = POIS.filter((poi) => {
    if (!state.showCameras && (poi.category === 'speed_camera' || poi.category === 'traffic_incident')) {
      return false;
    }
    return bounds.contains([poi.lon, poi.lat]);
  });

  inView.sort(
    (a, b) =>
      haversineMeters(center.lat, center.lng, a.lat, a.lon) -
      haversineMeters(center.lat, center.lng, b.lat, b.lon)
  );

  inView.slice(0, 75).forEach((poi) => {
    let label = CATEGORY_META[poi.category]?.emoji || '💧';
    if (poi.category === 'parking') label = typeof poi.available === 'number' ? `P ${poi.available}` : 'P';
    if (poi.category === 'speed_camera') label = `📷 ${poi.speedLimit}`;
    if (poi.category === 'ev_charging') label = typeof poi.available === 'number' ? `⚡ ${poi.available}` : '⚡';

    const el = document.createElement('div');
    el.className = `poi-pin ${poi.category}`;
    el.textContent = label;
    el.title = poi.name;
    el.onclick = (e) => {
      e.stopPropagation();
      handleSelectPOI(poi);
    };

    const marker = new maplibregl.Marker({ element: el, anchor: 'bottom' })
      .setLngLat([poi.lon, poi.lat])
      .addTo(map);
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

function pickBrowserChineseVoice(prefersMale) {
  const voices = window.speechSynthesis?.getVoices?.() || [];
  const twVoices = voices.filter((v) => /zh[-_]tw/i.test(v.lang));
  const zhVoices = twVoices.length ? twVoices : voices.filter((v) => /^zh/i.test(v.lang));
  if (!zhVoices.length) return { voice: null, matchedMale: false };

  const maleRegex = /(yunjhe|yunxi|yunyang|zhiwei|male|男|danny|kangkang|li-?mu)/i;
  const femaleRegex = /(hsiaoyu|hsiaochen|meijia|xiaoxiao|hanhan|female|女|tingting|yating)/i;

  if (prefersMale) {
    const male = zhVoices.find((v) => maleRegex.test(v.name));
    if (male) return { voice: male, matchedMale: true };
  } else {
    const female = zhVoices.find((v) => femaleRegex.test(v.name));
    if (female) return { voice: female, matchedMale: false };
  }
  return { voice: zhVoices[0], matchedMale: false };
}

let customAudioObjectUrl = null;
let activeCustomAudioEl = null;
let isPreviewSpeaking = false;

function updatePreviewButtonUI() {
  const btn = document.getElementById('btnPreviewVoice');
  if (btn) btn.textContent = isPreviewSpeaking ? '⏹ 停止試聽' : '🔊 試聽';
}

function stopAllSpeech() {
  if ('speechSynthesis' in window) {
    window.speechSynthesis.cancel();
  }
  if (activeCustomAudioEl) {
    activeCustomAudioEl.pause();
    activeCustomAudioEl.currentTime = 0;
    activeCustomAudioEl = null;
  }
  isPreviewSpeaking = false;
  updatePreviewButtonUI();
}

function speakZH(text, overridePackKey = null, forceEvenIfMuted = false, category = 'road_alert', withChime = false) {
  const packKey = overridePackKey || state.voicePack;
  if (!forceEvenIfMuted) {
    if (state.guidanceMode === 'muted') return;
    if (category === 'turn' && state.guidanceMode !== 'detailed') return;
  }

  // If user imported a real local MP3/WAV/M4A file under custom_audio, play it!
  if (packKey === 'custom_audio' && customAudioObjectUrl) {
    stopAllSpeech();
    if (withChime) playNavAlertChime();
    const audio = new Audio(customAudioObjectUrl);
    audio.volume = state.audioVolume === 'softer' ? 0.58 : state.audioVolume === 'normal' ? 0.84 : 1.0;
    activeCustomAudioEl = audio;
    if (category === 'preview') {
      isPreviewSpeaking = true;
      updatePreviewButtonUI();
    }
    audio.onended = () => {
      activeCustomAudioEl = null;
      isPreviewSpeaking = false;
      updatePreviewButtonUI();
    };
    audio.play().catch(() => {});
    return;
  }

  if (!('speechSynthesis' in window)) return;
  const pack = VOICE_PACKS[packKey] || VOICE_PACKS.amap_classic;
  const { voice, matchedMale } = pickBrowserChineseVoice(pack.prefersMale);
  if (withChime) playNavAlertChime();
  stopAllSpeech();
  const u = new SpeechSynthesisUtterance(text);
  u.lang = voice?.lang || 'zh-TW';
  if (voice) u.voice = voice;
  u.rate = pack.rate;
  u.volume = state.audioVolume === 'softer' ? 0.58 : state.audioVolume === 'normal' ? 0.84 : 1.0;
  // If browser already picked a native male voice, keep pitch closer to natural range
  u.pitch = pack.prefersMale && matchedMale ? Math.min(1.15, pack.pitch + 0.14) : pack.pitch;
  if (category === 'preview') {
    isPreviewSpeaking = true;
    updatePreviewButtonUI();
  }
  u.onend = () => {
    isPreviewSpeaking = false;
    updatePreviewButtonUI();
  };
  u.onerror = () => {
    isPreviewSpeaking = false;
    updatePreviewButtonUI();
  };
  if (withChime) {
    setTimeout(() => window.speechSynthesis.speak(u), 150);
  } else {
    window.speechSynthesis.speak(u);
  }
}

// MARK: - Templates (CPGridTemplate / CPListTemplate / CPSearchTemplate)

function openGridTemplate() {
  state.templateStack = [{ type: 'grid' }];
  renderTemplateStack();
  logEvent('CPInterfaceController', 'pushTemplate(CPGridTemplate: 水滴地圖快捷選單)');
}

function openListTemplate(category) {
  state.templateStack.push({ type: 'list', category });
  renderTemplateStack();
  logEvent('CPInterfaceController', `pushTemplate(CPListTemplate: ${CATEGORY_META[category].label})`);
}

function openSearchTemplate(pickMode = null) {
  state.searchPickMode = pickMode;
  state.templateStack = [{ type: 'search', query: '' }];
  renderTemplateStack();
  logEvent('CPInterfaceController', `pushTemplate(CPSearchTemplate${pickMode ? ` mode=${pickMode}` : ''})`);
}

function openFavoritesTemplate() {
  state.searchPickMode = null;
  state.templateStack = [{ type: 'favorites' }];
  renderTemplateStack();
  logEvent('CPInterfaceController', 'pushTemplate(CPListTemplate: 家・公司・最愛地點)');
}

function saveHomePlace(poi) {
  state.homePlace = { ...poi, savedLabel: '家' };
  localStorage.setItem('bluebird.home', JSON.stringify(state.homePlace));
  updatePreviewSaveButtons();
  logEvent('SavedPlaces', `Set Home (家) -> ${poi.name}`);
}

function saveWorkPlace(poi) {
  state.workPlace = { ...poi, savedLabel: '公司' };
  localStorage.setItem('bluebird.work', JSON.stringify(state.workPlace));
  updatePreviewSaveButtons();
  logEvent('SavedPlaces', `Set Work (公司) -> ${poi.name}`);
}

function isFavorited(poi) {
  if (!poi) return false;
  return state.favorites.some((f) => f.id === poi.id || (f.name === poi.name && Math.abs(f.lat - poi.lat) < 0.0002));
}

function toggleFavoritePlace(poi) {
  if (!poi) return;
  if (isFavorited(poi)) {
    state.favorites = state.favorites.filter((f) => !(f.id === poi.id || (f.name === poi.name && Math.abs(f.lat - poi.lat) < 0.0002)));
    logEvent('SavedPlaces', `Removed Favorite -> ${poi.name}`);
  } else {
    state.favorites.unshift({ ...poi });
    logEvent('SavedPlaces', `Added Favorite -> ${poi.name}`);
  }
  localStorage.setItem('bluebird.favorites', JSON.stringify(state.favorites));
  updatePreviewSaveButtons();
}

function updatePreviewSaveButtons() {
  const poi = state.previewPOI;
  const homeBtn = document.getElementById('btnSaveAsHome');
  const workBtn = document.getElementById('btnSaveAsWork');
  const favBtn = document.getElementById('btnToggleFavorite');
  if (!poi || !homeBtn || !workBtn || !favBtn) return;

  const isHome = state.homePlace && state.homePlace.name === poi.name;
  const isWork = state.workPlace && state.workPlace.name === poi.name;
  const fav = isFavorited(poi);

  homeBtn.classList.toggle('saved', Boolean(isHome));
  homeBtn.textContent = isHome ? '🏠 已設為家' : '🏠 設為家';
  workBtn.classList.toggle('saved', Boolean(isWork));
  workBtn.textContent = isWork ? '🏢 已設公司' : '🏢 設為公司';
  favBtn.classList.toggle('saved', fav);
  favBtn.textContent = fav ? '★ 已收藏' : '⭐ 收藏';
}

function triggerQuickHomeOrWork(kind) {
  const saved = kind === 'home' ? state.homePlace : state.workPlace;
  if (saved) {
    handleSelectPOI(saved);
  } else {
    openSearchTemplate(kind);
  }
}

function closeTemplates() {
  state.templateStack = [];
  state.searchPickMode = null;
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
    titleEl.innerHTML = '<img src="bluebird-icon.png" class="inline-bird-icon" alt="" /> 青鳥地圖 快捷選單';
    const grid = document.createElement('div');
    grid.className = 'cp-grid';
    const items = [
      { key: 'home', emoji: '🏠', label: state.homePlace ? `回家 (${state.homePlace.name.slice(0, 6)})` : '設定家' },
      { key: 'work', emoji: '🏢', label: state.workPlace ? `去公司 (${state.workPlace.name.slice(0, 6)})` : '設定公司' },
      { key: 'favorites', emoji: '⭐', label: `最愛地點 (${state.favorites.length})` },
      { key: 'parking', emoji: '🅿️', label: '附近停車場' },
      { key: 'ev_charging', emoji: '⚡', label: 'EV 充電站' },
      { key: 'gas_station', emoji: '⛽', label: '加油站' },
      { key: 'speed_camera', emoji: '📷', label: '測速與路況' },
      { key: 'caricon', emoji: '🚙', label: '切換導航車標' },
      { key: 'sim', emoji: state.simRunning ? '⏹️' : '🚗', label: state.simRunning ? '停止模擬行駛' : '3D 模擬行駛' }
    ];
    items.forEach((it) => {
      const btn = document.createElement('button');
      btn.className = 'cp-grid-btn';
      btn.innerHTML = `<span class="cp-grid-icon">${it.emoji}</span><span class="cp-grid-label">${it.label}</span>`;
      btn.onclick = () => {
        if (it.key === 'home') {
          triggerQuickHomeOrWork('home');
        } else if (it.key === 'work') {
          triggerQuickHomeOrWork('work');
        } else if (it.key === 'favorites') {
          state.templateStack.push({ type: 'favorites' });
          renderTemplateStack();
        } else if (it.key === 'sim') {
          toggleSimDrive();
          closeTemplates();
        } else if (it.key === 'caricon') {
          state.templateStack.push({ type: 'caricon' });
          renderTemplateStack();
        } else {
          openListTemplate(it.key);
        }
      };
      grid.appendChild(btn);
    });
    body.appendChild(grid);
  } else if (top.type === 'favorites') {
    titleEl.textContent = '⭐ 家・公司・最愛地點';
    const wrap = document.createElement('div');

    // Home & Work fixed shortcuts
    const hwHeader = document.createElement('div');
    hwHeader.className = 'fav-section-title';
    hwHeader.textContent = '常用地點（一鍵導航）';
    wrap.appendChild(hwHeader);

    const hwList = document.createElement('div');
    hwList.className = 'cp-list';

    const makeSpecialRow = (kind, emoji, label, place) => {
      const row = document.createElement('div');
      row.className = 'cp-list-row';
      row.innerHTML = `
        <div class="cp-list-left">
          <span class="cp-list-emoji">${emoji}</span>
          <div>
            <div class="cp-list-title">${label}：${place ? place.name : '尚未設定'}</div>
            <div class="cp-list-sub">${place ? `${formatDistance(haversineMeters(state.vehicle.lat, state.vehicle.lon, place.lat, place.lon))} · ${place.subtitle || ''}` : '點右側按鈕搜尋全台地址即可儲存'}</div>
          </div>
        </div>
        <div class="fav-row-actions">
          <button class="fav-mini-btn" data-act="edit">${place ? '更改' : '設定'}</button>
        </div>
      `;
      row.onclick = (e) => {
        if (e.target.dataset.act === 'edit') {
          e.stopPropagation();
          openSearchTemplate(kind);
          return;
        }
        triggerQuickHomeOrWork(kind);
      };
      return row;
    };

    hwList.appendChild(makeSpecialRow('home', '🏠', '家', state.homePlace));
    hwList.appendChild(makeSpecialRow('work', '🏢', '公司', state.workPlace));
    wrap.appendChild(hwList);

    // Custom Favorites list
    const favHeader = document.createElement('div');
    favHeader.className = 'fav-section-title';
    favHeader.innerHTML = `<span>我的最愛地點 (${state.favorites.length})</span>`;
    const addFavBtn = document.createElement('button');
    addFavBtn.className = 'fav-mini-btn';
    addFavBtn.textContent = '➕ 新增最愛';
    addFavBtn.onclick = () => openSearchTemplate('favorite');
    favHeader.appendChild(addFavBtn);
    wrap.appendChild(favHeader);

    if (!state.favorites.length) {
      const empty = document.createElement('div');
      empty.className = 'search-empty';
      empty.textContent = '尚未收藏最愛地點。點右上角「➕ 新增最愛」，或在任一地點的路線預覽卡按「⭐ 收藏」！';
      wrap.appendChild(empty);
    } else {
      const favList = document.createElement('div');
      favList.className = 'cp-list';
      state.favorites.forEach((poi) => {
        const dist = formatDistance(haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon));
        const row = document.createElement('div');
        row.className = 'cp-list-row';
        row.innerHTML = `
          <div class="cp-list-left">
            <span class="cp-list-emoji">⭐</span>
            <div>
              <div class="cp-list-title">${poi.name}</div>
              <div class="cp-list-sub">${dist} · ${poi.subtitle || formatDetail(poi)}</div>
            </div>
          </div>
          <div class="fav-row-actions">
            <button class="fav-mini-btn danger" data-act="del">移除</button>
          </div>
        `;
        row.onclick = (e) => {
          if (e.target.dataset.act === 'del') {
            e.stopPropagation();
            toggleFavoritePlace(poi);
            renderTemplateStack();
            return;
          }
          handleSelectPOI(poi);
        };
        favList.appendChild(row);
      });
      wrap.appendChild(favList);
    }
    body.appendChild(wrap);
  } else if (top.type === 'caricon') {
    titleEl.textContent = '選擇導航車標圖示';
    const grid = document.createElement('div');
    grid.className = 'cp-grid';
    const options = [
      { key: 'xc60', emoji: '🚙', label: 'Volvo XC60 休旅車' },
      { key: 'bluebird', emoji: '🐦', label: '飛翔青鳥車標' },
      { key: 'waterdrop', emoji: '💧', label: '晶瑩水滴車標' },
      { key: 'sport', emoji: '🏎️', label: '性能超跑' },
      { key: 'arrow', emoji: '🧭', label: '經典 3D 箭頭' },
      { key: 'cyber', emoji: '🛸', label: '科技光環' }
    ];
    options.forEach((opt) => {
      const btn = document.createElement('button');
      btn.className = 'cp-grid-btn';
      if (state.carIcon === opt.key) btn.style.borderColor = '#32d2ff';
      btn.innerHTML = `<span class="cp-grid-icon">${opt.emoji}</span><span class="cp-grid-label">${opt.label}</span>`;
      btn.onclick = () => {
        setCarIconStyle(opt.key);
        closeTemplates();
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
    titleEl.textContent =
      state.searchPickMode === 'home'
        ? '🏠 搜尋並設定「家」的地址'
        : state.searchPickMode === 'work'
          ? '🏢 搜尋並設定「公司」的地址'
          : state.searchPickMode === 'favorite'
            ? '⭐ 搜尋並加入「最愛地點」'
            : '搜尋全台地址、地標與測速點';
    const form = document.createElement('form');
    form.className = 'search-form';

    const input = document.createElement('input');
    input.className = 'search-box';
    input.placeholder = '輸入全台地址或地標（如：台北市忠孝東路四段553巷、台中高鐵、高雄巨蛋）按 Enter 搜尋';
    input.value = top.query || '';

    const submitBtn = document.createElement('button');
    submitBtn.type = 'submit';
    submitBtn.className = 'search-submit-btn';
    submitBtn.textContent = '🔍 搜尋';

    const statusLine = document.createElement('div');
    statusLine.className = 'search-status';
    const listWrap = document.createElement('div');

    let debounceTimer = null;
    let searchSeq = 0;

    const getLocalMatches = (kw) =>
      POIS.filter(
        (p) =>
          !kw ||
          p.name.toLowerCase().includes(kw) ||
          (p.subtitle || '').toLowerCase().includes(kw) ||
          (p.badge || '').toLowerCase().includes(kw) ||
          (CATEGORY_META[p.category]?.label || '').includes(kw)
      )
        .sort(
          (a, b) =>
            haversineMeters(state.vehicle.lat, state.vehicle.lon, a.lat, a.lon) -
            haversineMeters(state.vehicle.lat, state.vehicle.lon, b.lat, b.lon)
        )
        .slice(0, 15);

    const renderMerged = (items) => {
      listWrap.innerHTML = '';
      if (!items.length) {
        const empty = document.createElement('div');
        empty.className = 'search-empty';
        empty.textContent = '查無相符地址或地點，可嘗試輸入縣市＋路名（例如：台北市忠孝東路四段553巷）';
        listWrap.appendChild(empty);
        return;
      }
      listWrap.appendChild(buildPOIListElement(items));
    };

    const runSearch = async (rawQuery, triggerGeocode = true) => {
      const q = rawQuery.trim();
      const kw = q.toLowerCase();
      const localMatches = getLocalMatches(kw);

      if (!q) {
        statusLine.textContent = '輸入全台地址或地標並按 Enter 即可規劃 3D 導航';
        renderMerged(localMatches);
        return;
      }

      renderMerged(localMatches);
      if (!triggerGeocode || q.length < 2) return;

      const mySeq = ++searchSeq;
      statusLine.textContent = `🔍 正在搜尋全台地址「${q}」...`;
      try {
        const resp = await fetch(`/api/geocode?q=${encodeURIComponent(q)}`);
        const data = await resp.json();
        if (mySeq !== searchSeq) return;
        const geoItems = Array.isArray(data.items) ? data.items : [];
        const merged = [...geoItems, ...localMatches];
        statusLine.textContent = geoItems.length
          ? `✅ 找到 ${geoItems.length} 筆全台地址／地標（點選直接開始 3D 導航）`
          : localMatches.length
            ? `顯示 ${localMatches.length} 筆本機地點`
            : '查無全台門牌結果';
        renderMerged(merged);
        logEvent('CPSearchTemplate', `Geocode "${q}" -> ${geoItems.length} Taiwan results`);
      } catch (err) {
        if (mySeq !== searchSeq) return;
        statusLine.textContent = `⚠️ 線上地址搜尋暫時失敗（顯示本機 ${localMatches.length} 筆）`;
      }
    };

    form.onsubmit = (e) => {
      e.preventDefault();
      clearTimeout(debounceTimer);
      input.blur();
      top.query = input.value;
      runSearch(top.query, true);
    };

    input.oninput = (e) => {
      top.query = e.target.value;
      clearTimeout(debounceTimer);
      const q = top.query.trim();
      renderMerged(getLocalMatches(q.toLowerCase()));
      if (q.length >= 2) {
        statusLine.textContent = '按 Enter 立即搜尋，或稍候自動查詢全台地址...';
        debounceTimer = setTimeout(() => runSearch(top.query, true), 450);
      } else {
        statusLine.textContent = '';
      }
    };

    form.appendChild(input);
    form.appendChild(submitBtn);
    body.appendChild(form);
    body.appendChild(statusLine);
    body.appendChild(listWrap);
    runSearch(top.query, Boolean(top.query));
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
        <span class="cp-list-emoji">${CATEGORY_META[poi.category]?.emoji || '💧'}</span>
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

// MARK: - True 3D Route Rendering & Turn-by-Turn Navigation

function clearRouteLayers() {
  if (!map || !mapReady) return;
  ['route-seg-3', 'route-seg-2', 'route-seg-1', 'route-seg-0', 'route-casing'].forEach((id) => {
    if (map.getLayer(id)) map.removeLayer(id);
    if (map.getSource(id)) map.removeSource(id);
  });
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
  vehicleMarker.setRotation(state.carIcon === 'shinchan' ? 0 : deg);
}

function turnSymbolAndText(step, fallbackName) {
  if (!step) return { arrow: '↑', action: `沿路線前往 ${fallbackName}`, lanePattern: [0, 1, 1, 0], isTurn: false };
  const type = (step.type || '').toLowerCase();
  const mod = (step.modifier || '').toLowerCase();
  const road = step.name && step.name !== '前方道路' ? step.name : fallbackName;
  if (type === 'arrive') return { arrow: '🏁', action: `抵達 ${fallbackName}`, lanePattern: [0, 0, 1, 1], isTurn: false, isArrive: true };
  if (type === 'roundabout' || type === 'rotary') return { arrow: '↻', action: `進入圓環並駛向 ${road}`, lanePattern: [0, 1, 1, 0], isTurn: true };
  if (mod.includes('uturn')) return { arrow: '↶', action: `迴轉進入 ${road}`, lanePattern: [1, 0, 0, 0], isTurn: true };
  if (type === 'off ramp' || type === 'on ramp') {
    const dir = mod.includes('left') ? '靠左' : '靠右';
    return { arrow: mod.includes('left') ? '↖' : '↗', action: `${dir}駛入匝道前往 ${road}`, lanePattern: mod.includes('left') ? [1, 1, 0, 0] : [0, 0, 1, 1], isTurn: true, isRamp: true };
  }
  if (mod.includes('slight left')) return { arrow: '↖', action: `微左靠進入 ${road}`, lanePattern: [1, 1, 0, 0], isTurn: true };
  if (mod.includes('slight right')) return { arrow: '↗', action: `微右靠進入 ${road}`, lanePattern: [0, 0, 1, 1], isTurn: true };
  if (mod.includes('left')) return { arrow: '↰', action: `左轉進入 ${road}`, lanePattern: [1, 1, 0, 0], isTurn: true };
  if (mod.includes('right')) return { arrow: '↱', action: `右轉進入 ${road}`, lanePattern: [0, 0, 1, 1], isTurn: true };
  if (type === 'merge') return { arrow: '↗', action: `併入 ${road}`, lanePattern: [0, 0, 1, 1], isTurn: true, isRamp: true };
  return { arrow: '↑', action: `直行 ${road}`, lanePattern: [0, 1, 1, 0], isTurn: false };
}

function roundMetersForTurnSpeech(m) {
  if (m >= 430) return 500;
  if (m >= 340) return 400;
  if (m >= 250) return 300;
  if (m >= 170) return 200;
  if (m >= 120) return 150;
  if (m >= 75) return 100;
  return 50;
}

function indexActiveRouteSteps(routeObj, fallbackName) {
  state.routeCumulativeMeters = [];
  state.routeIndexedSteps = [];
  state.activeStepIdx = 0;
  state.announcedTurnStages = {};
  if (!routeObj || !Array.isArray(routeObj.coords) || routeObj.coords.length < 2) return;

  const coords = routeObj.coords;
  const cum = [0];
  for (let i = 1; i < coords.length; i++) {
    cum.push(cum[i - 1] + haversineMeters(coords[i - 1][0], coords[i - 1][1], coords[i][0], coords[i][1]));
  }
  state.routeCumulativeMeters = cum;
  const totalLen = Math.max(cum[cum.length - 1], routeObj.totalDistance || 0);

  const rawSteps = Array.isArray(routeObj.steps) ? routeObj.steps : [];
  let cursor = 0;
  let prevDist = 0;
  const indexed = [];

  for (let sIdx = 0; sIdx < rawSteps.length; sIdx++) {
    const s = rawSteps[sIdx];
    const info = turnSymbolAndText(s, fallbackName);
    let routeDist = prevDist;
    if (Array.isArray(s.location) && s.location.length === 2) {
      let bestI = cursor;
      let bestD = Infinity;
      for (let i = cursor; i < coords.length; i++) {
        const d = haversineMeters(coords[i][0], coords[i][1], s.location[0], s.location[1]);
        if (d < bestD) {
          bestD = d;
          bestI = i;
          if (d < 8) break;
        }
      }
      cursor = bestI;
      routeDist = cum[bestI];
    } else if (sIdx > 0) {
      routeDist = Math.min(totalLen, prevDist + (rawSteps[sIdx - 1]?.distance || 150));
    }

    const approach = Math.max(0, routeDist - prevDist);
    prevDist = routeDist;

    // Skip trivial 0m depart step when subsequent real turns exist
    if (sIdx === 0 && (s.type === 'depart' || routeDist < 15) && rawSteps.length > 1) {
      continue;
    }

    indexed.push({
      index: indexed.length,
      step: s,
      info,
      routeDist,
      approachDist: approach,
      location: s.location || coords[cursor]
    });
  }

  if (!indexed.length || (!indexed[indexed.length - 1].info.isArrive && totalLen - indexed[indexed.length - 1].routeDist > 40)) {
    const lastDist = indexed.length ? indexed[indexed.length - 1].routeDist : 0;
    indexed.push({
      index: indexed.length,
      step: { name: fallbackName, type: 'arrive', modifier: 'straight', distance: 0 },
      info: turnSymbolAndText({ type: 'arrive', name: fallbackName }, fallbackName),
      routeDist: totalLen,
      approachDist: Math.max(0, totalLen - lastDist),
      location: coords[coords.length - 1]
    });
  }

  state.routeIndexedSteps = indexed;
}

function evaluateWebTurnPreAnnouncement(curNode, nextNode, distToTurn) {
  if (!state.voiceEnabled || !curNode) return;
  const pack = getActiveVoicePack();
  const spoken = (state.announcedTurnStages[curNode.index] = state.announcedTurnStages[curNode.index] || {});

  if (curNode.info.isArrive) {
    if (distToTurn <= 160 && distToTurn >= 50 && !spoken.arrive150) {
      spoken.arrive150 = true;
      const d = roundMetersForTurnSpeech(distToTurn);
      const msg = pack.arriveSoon(d, curNode.info.action);
      logEvent('TurnPreAlert', `[150m 抵達預報 · ${pack.label}] ${msg}`);
      speakZH(msg);
    }
    return;
  }

  if (!curNode.info.isTurn) return;

  // Stage 3: Imminent (~50m) + chain immediate next turn if <= 160m away
  if (distToTurn <= 68 && distToTurn >= 8) {
    if (!spoken.now50) {
      spoken.far500 = true;
      spoken.mid200 = true;
      spoken.now50 = true;
      const nextAct =
        nextNode && !nextNode.info.isArrive && nextNode.info.isTurn && nextNode.routeDist - curNode.routeDist <= 160
          ? nextNode.info.action
          : null;
      const msg = pack.turnNow(curNode.info.action, nextAct);
      logEvent('TurnPreAlert', `[50m 臨近轉彎 · ${pack.label}] ${msg}`);
      speakZH(msg, null, false, 'turn', true);
    }
    return;
  }

  // Stage 2: Lane Prep (~200m)
  if (distToTurn <= 220 && distToTurn > 68) {
    if (!spoken.mid200) {
      spoken.far500 = true;
      spoken.mid200 = true;
      const d = roundMetersForTurnSpeech(distToTurn);
      const msg = pack.turnMid(d, curNode.info.action);
      logEvent('TurnPreAlert', `[200m 變道預報 · ${pack.label}] ${msg}`);
      speakZH(msg, null, false, 'turn', false);
    }
    return;
  }

  // Stage 1: Early Warning (~500m)
  if (distToTurn <= 530 && distToTurn > 260) {
    const shouldFar = curNode.approachDist >= 340 || state.speedKmh >= 48 || curNode.info.isRamp;
    if (shouldFar && !spoken.far500) {
      spoken.far500 = true;
      const d = roundMetersForTurnSpeech(distToTurn);
      const msg = pack.turnFar(d, curNode.info.action);
      logEvent('TurnPreAlert', `[500m 提前預報 · ${pack.label}] ${msg}`);
      speakZH(msg, null, false, 'turn', false);
    }
  }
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
      const alts = Array.isArray(data.alternatives) && data.alternatives.length
        ? data.alternatives.map((a, idx) => ({
            label: a.label || (idx === 0 ? '最快路線' : `替代方案 ${idx + 1}`),
            coords: a.coords,
            steps: a.steps || [],
            totalDistance: a.distance || 0,
            totalDuration: a.duration || 300,
            provider: data.provider
          }))
        : [
            {
              label: '最快路線',
              coords: data.coords,
              steps: data.steps || [],
              totalDistance: data.distance || haversineMeters(state.vehicle.lat, state.vehicle.lon, poi.lat, poi.lon),
              totalDuration: data.duration || 300,
              provider: data.provider
            }
          ];
      return { ...alts[0], alternatives: alts };
    }
  } catch (_) {}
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
  if (!mapReady) return;
  clearRouteLayers();
  const coords = routeObj.coords;
  if (!coords || coords.length < 2) return;

  const lngLats = coords.map(([lat, lon]) => [lon, lat]);
  const beforeLayer = map.getLayer('waterdrop-3d-buildings')
    ? 'waterdrop-3d-buildings'
    : map.getLayer('building-3d')
      ? 'building-3d'
      : undefined;

  map.addSource('route-casing', {
    type: 'geojson',
    data: { type: 'Feature', geometry: { type: 'LineString', coordinates: lngLats } }
  });
  map.addLayer(
    {
      id: 'route-casing',
      type: 'line',
      source: 'route-casing',
      layout: { 'line-join': 'round', 'line-cap': 'round' },
      paint: { 'line-color': '#041c13', 'line-width': 13, 'line-opacity': 0.9 }
    },
    beforeLayer
  );

  const n = lngLats.length;
  const splits = [
    [0, 0.42, '#00d26a'],
    [0.40, 0.65, '#ffb300'],
    [0.63, 0.80, '#ff3b30'],
    [0.78, 1.0, '#00d26a']
  ];
  splits.forEach(([sR, eR, color], idx) => {
    const sIdx = Math.max(0, Math.min(n - 2, Math.floor((n - 1) * sR)));
    const eIdx = Math.max(sIdx + 1, Math.min(n - 1, Math.ceil((n - 1) * eR)));
    const slice = lngLats.slice(sIdx, eIdx + 1);
    if (slice.length >= 2) {
      const id = `route-seg-${idx}`;
      map.addSource(id, {
        type: 'geojson',
        data: { type: 'Feature', geometry: { type: 'LineString', coordinates: slice } }
      });
      map.addLayer(
        {
          id,
          type: 'line',
          source: id,
          layout: { 'line-join': 'round', 'line-cap': 'round' },
          paint: { 'line-color': color, 'line-width': 8, 'line-opacity': 0.96 }
        },
        beforeLayer
      );
    }
  });

  if (fitBounds) {
    const bounds = new maplibregl.LngLatBounds();
    lngLats.forEach((p) => bounds.extend(p));
    map.fitBounds(bounds, { padding: 70, pitch: 45, duration: 700 });
  }
}

async function handleSelectPOI(poi) {
  if (state.searchPickMode === 'home') {
    saveHomePlace(poi);
    state.searchPickMode = null;
    openFavoritesTemplate();
    return;
  }
  if (state.searchPickMode === 'work') {
    saveWorkPlace(poi);
    state.searchPickMode = null;
    openFavoritesTemplate();
    return;
  }
  if (state.searchPickMode === 'favorite') {
    if (!isFavorited(poi)) toggleFavoritePlace(poi);
    state.searchPickMode = null;
    openFavoritesTemplate();
    return;
  }

  closeTemplates();
  map.flyTo({ center: [poi.lon, poi.lat], zoom: 16, pitch: state.is3DEnabled ? 58 : 0, duration: 650 });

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
  document.getElementById('tripBadge').textContent = `青鳥 3D 路線 · ${CATEGORY_META[poi.category]?.label || '目的地'}`;
  document.getElementById('tripTitle').textContent = poi.name;
  document.getElementById('tripMeta').textContent = `${formatDetail(poi)} · 約 ${mins} 分鐘 (${formatDistance(routeObj.totalDistance)})`;
  renderAlternativeRoutePills(poi, routeObj);
  updatePreviewSaveButtons();
  document.getElementById('tripPreviewCard').classList.remove('hidden');

  logEvent('CPMapTemplate', `showTripPreviews([CPTrip -> ${poi.name} (${(routeObj.alternatives || [routeObj]).length} routes via ${routeObj.provider})])`);
}

function renderAlternativeRoutePills(poi, routeObj) {
  const wrap = document.getElementById('tripAltRoutes');
  if (!wrap) return;
  const alts = routeObj.alternatives || [];
  if (alts.length <= 1) {
    wrap.classList.add('hidden');
    wrap.innerHTML = '';
    return;
  }
  wrap.classList.remove('hidden');
  wrap.innerHTML = '';
  alts.forEach((alt, idx) => {
    const mins = Math.max(1, Math.round(alt.totalDuration / 60));
    const km = (alt.totalDistance / 1000).toFixed(1);
    const btn = document.createElement('button');
    btn.className = `alt-route-pill ${idx === 0 ? 'active' : ''}`;
    btn.textContent = `${idx === 0 ? '最快' : `方案${idx + 1}`} ${mins}分 (${km}km)`;
    btn.onclick = () => {
      state.activeRoute = { ...alt, alternatives: alts };
      drawAmapTrafficRoute(state.activeRoute, true);
      document.getElementById('tripMeta').textContent = `${formatDetail(poi)} · 約 ${mins} 分鐘 (${formatDistance(alt.totalDistance)})`;
      wrap.querySelectorAll('.alt-route-pill').forEach((b, bi) => b.classList.toggle('active', bi === idx));
      logEvent('CPMapTemplate', `Selected route option ${idx + 1} (${mins} min / ${km} km)`);
    };
    wrap.appendChild(btn);
  });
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
    indexActiveRouteSteps(state.activeRoute, poi.name);
    drawAmapTrafficRoute(state.activeRoute, false);
    if (state.activeRoute.coords.length >= 2) {
      const [p0, p1] = state.activeRoute.coords;
      updateCarHeadingVisual(bearingDeg(p0[0], p0[1], p1[0], p1[1]));
    }
  }
  map.flyTo({
    center: [state.vehicle.lon, state.vehicle.lat],
    zoom: 16.8,
    pitch: 64,
    bearing: state.vehicle.heading,
    duration: 700
  });
  updateNavigationHUD(false);
  logEvent('CPNavigationSession', `Bluebird 3D Navigation started -> ${poi.name} (${state.routeIndexedSteps.length} turn nodes)`);
  const mins = Math.max(1, Math.round((state.activeRoute?.totalDuration || 240) / 60));
  const pack = getActiveVoicePack();
  const firstNode = state.routeIndexedSteps[0];
  let firstSuffix = '';
  if (firstNode && firstNode.info.isTurn && firstNode.routeDist >= 40 && firstNode.routeDist <= 800) {
    firstSuffix = pack.turnMid(roundMetersForTurnSpeech(firstNode.routeDist), firstNode.info.action);
  }
  speakZH(pack.startNav(poi.name, mins, firstSuffix), null, false, 'turn', false);
}

function stopSimDriveOnly() {
  if (state.simTimer) {
    clearInterval(state.simTimer);
    state.simTimer = null;
  }
  state.simRunning = false;
  state.simProgress = 0;
  const btn = document.getElementById('btnToggleSim');
  const scBtn = document.getElementById('scSimDrive');
  if (btn) {
    btn.textContent = '模擬行駛';
    btn.classList.remove('running');
  }
  if (scBtn) {
    scBtn.textContent = '▶ 啟動 3D 模擬行駛';
  }
}

function stopNavigation() {
  stopAllSpeech();
  stopSimDriveOnly();
  state.navDestination = null;
  state.activeRoute = null;
  state.routeIndexedSteps = [];
  state.routeCumulativeMeters = [];
  state.activeStepIdx = 0;
  state.announcedTurnStages = {};
  state.overviewMode = false;
  clearRouteLayers();
  document.getElementById('maneuverCard').classList.add('hidden');
  document.getElementById('amapLightbar').classList.add('hidden');
  document.getElementById('amapBottomBar').classList.add('hidden');
  const stage = document.getElementById('mapStage');
  stage.classList.remove('nav-active', 'amap-3d');
  map.easeTo({ pitch: state.is3DEnabled ? 55 : 0, zoom: 15.4, duration: 500 });
  updateNavigationHUD(false);
  logEvent('CPNavigationSession', 'cancelTrip() + stopped simulated drive');
}

function toggleOverviewMode() {
  if (!state.navDestination || !state.activeRoute) return;
  state.overviewMode = !state.overviewMode;
  const stage = document.getElementById('mapStage');
  const btn = document.getElementById('btnToggleOverview');
  stage.classList.toggle('amap-3d', !state.overviewMode);
  btn.classList.toggle('active', state.overviewMode);
  btn.textContent = state.overviewMode ? '🧭 3D跟車' : '🗺️ 全覽';

  if (state.overviewMode) {
    const bounds = new maplibregl.LngLatBounds();
    state.activeRoute.coords.forEach(([lat, lon]) => bounds.extend([lon, lat]));
    map.fitBounds(bounds, { padding: 75, pitch: 0, bearing: 0, duration: 600 });
    logEvent('Waterdrop 3D Map', 'Switched to 2D Route Overview (全覽)');
  } else {
    map.flyTo({
      center: [state.vehicle.lon, state.vehicle.lat],
      zoom: 16.8,
      pitch: 64,
      bearing: state.vehicle.heading,
      duration: 550
    });
    logEvent('Waterdrop 3D Map', 'Switched to 3D Heading-Up View');
  }
}

function updateNavigationHUD(allowTurnSpeech = true) {
  const dashRouteName = document.getElementById('dashRouteName');
  const dashRouteSub = document.getElementById('dashRouteSub');
  const dashState = document.getElementById('dashDriveState');

  if (!state.navDestination) {
    dashRouteName.textContent = '尚未設定導航目的地';
    dashRouteSub.textContent = '點選地圖圖釘或「搜尋」規劃全台 3D 路線';
    dashState.textContent = state.simRunning ? '3D 模擬中' : '待機中';
    return;
  }

  const coords = state.activeRoute?.coords || [];
  const cum = state.routeCumulativeMeters || [];
  const directDist = haversineMeters(state.vehicle.lat, state.vehicle.lon, state.navDestination.lat, state.navDestination.lon);
  const polyTotal = cum.length ? cum[cum.length - 1] : 0;
  const totalDist = Math.max(1, polyTotal || state.activeRoute?.totalDistance || directDist);

  let traveledMeters = 0;
  if (coords.length >= 2 && cum.length === coords.length && state.simRunning) {
    const segIdx = Math.min(coords.length - 2, Math.max(0, Math.floor(state.simProgress)));
    const segT = Math.max(0, Math.min(1, state.simProgress - segIdx));
    traveledMeters = cum[segIdx] + (cum[segIdx + 1] - cum[segIdx]) * segT;
  } else if (coords.length >= 2 && cum.length === coords.length) {
    let bestI = 0;
    let bestD = Infinity;
    for (let i = 0; i < coords.length; i++) {
      const d = haversineMeters(state.vehicle.lat, state.vehicle.lon, coords[i][0], coords[i][1]);
      if (d < bestD) {
        bestD = d;
        bestI = i;
      }
    }
    traveledMeters = cum[bestI];
  } else {
    traveledMeters = Math.max(0, totalDist - directDist);
  }

  const remDist = Math.max(0, Math.round(totalDist - traveledMeters));
  const progressFrac = Math.max(0, Math.min(1, traveledMeters / totalDist));
  const mins = Math.max(1, Math.round(remDist / Math.max(320, (Math.max(state.speedKmh, 28) * 1000) / 60)));
  const etaDate = new Date(Date.now() + mins * 60000);
  const etaStr = etaDate.toLocaleTimeString('zh-TW', { hour: '2-digit', minute: '2-digit', hour12: false });

  // Advance geometric turn node index as vehicle passes each maneuver intersection
  const indexed = state.routeIndexedSteps || [];
  while (state.activeStepIdx < indexed.length - 1) {
    const node = indexed[state.activeStepIdx];
    if (node.routeDist - traveledMeters < -12) {
      state.activeStepIdx += 1;
    } else {
      break;
    }
  }

  const curNode = indexed[state.activeStepIdx];
  const nextNode = indexed[state.activeStepIdx + 1];
  const primary = curNode ? curNode.info : turnSymbolAndText(null, state.navDestination.name);
  const secondary = nextNode ? nextNode.info : null;
  const stepDist = curNode ? Math.max(10, Math.round(curNode.routeDist - traveledMeters)) : remDist;

  document.getElementById('maneuverArrow').textContent = primary.arrow;
  document.getElementById('maneuverDist').textContent = formatDistance(stepDist);
  document.getElementById('maneuverText').textContent = primary.action;
  document.getElementById('amapNextTurn').textContent = secondary
    ? `隨後 ${secondary.arrow} ${secondary.action}`
    : `隨後 🏁 抵達 ${state.navDestination.name}`;
  renderAmapLanes(primary.lanePattern);

  if (allowTurnSpeech && curNode) {
    evaluateWebTurnPreAnnouncement(curNode, nextNode, stepDist);
  }

  document.getElementById('amapRemTime').textContent = `${mins} 分鐘`;
  document.getElementById('amapRemDist').textContent = formatDistance(remDist);
  document.getElementById('amapEtaClock').textContent = `預計 ${etaStr} 抵達`;

  const dot = document.getElementById('lightbarCarDot');
  if (dot) {
    const px = 4 + progressFrac * 136;
    dot.style.bottom = `${Math.round(px)}px`;
  }

  dashRouteName.textContent = state.navDestination.name;
  dashRouteSub.textContent = `剩餘 ${formatDistance(remDist)} · ${mins} 分鐘 (${etaStr} 抵達)`;
  dashState.textContent = '3D 導航中';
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
  const signEl = document.getElementById('alertSign');
  const limitPill = document.getElementById('limitPill');
  const speedHud = document.getElementById('speedHud');

  banner.classList.remove('hidden');
  banner.classList.toggle('overspeed', isOverspeeding);
  speedHud.classList.toggle('overspeed', isOverspeeding);

  if (poi.category === 'speed_camera') {
    const limit = poi.speedLimit || 50;
    signEl.classList.remove('traffic');
    signEl.textContent = String(limit);
    titleEl.textContent = isOverspeeding ? `超速！限速 ${limit}` : `限速 ${limit}`;
    limitPill.textContent = `限速 ${limit}`;
    limitPill.classList.remove('hidden');
  } else {
    signEl.classList.add('traffic');
    signEl.textContent = '⚠️';
    titleEl.textContent = poi.badge || '前方路況';
    limitPill.classList.add('hidden');
  }

  const now = Date.now();
  const last = state.lastSpokenAt[poi.id] || 0;
  if (forceSpeak || now - last > 18000) {
    state.lastSpokenAt[poi.id] = now;
    logEvent('CPMapTemplate', `present(SpeedLimit: ${titleEl.textContent} / ${distanceMeters}m)`);
    if (poi.category === 'speed_camera') {
      const limit = poi.speedLimit || 50;
      const pack = getActiveVoicePack();
      speakZH(pack.speedCam(limit, isOverspeeding), null, false, 'road_alert', true);
    } else {
      speakZH(`前方路況提醒，${poi.name}`, null, false, 'road_alert', true);
    }
  }
}

// MARK: - 3D Simulated Drive Loop (Heading-Up Smooth Camera)

function toggleSimDrive() {
  if (state.simRunning) {
    stopSimDriveOnly();
    stopAllSpeech();
    logEvent('LocationManager', 'stopSimulatedDrive()');
  } else {
    if (state.simTimer) clearInterval(state.simTimer);
    state.simRunning = true;
    const btn = document.getElementById('btnToggleSim');
    const scBtn = document.getElementById('scSimDrive');
    btn.textContent = '停止模擬';
    btn.classList.add('running');
    scBtn.textContent = '⏹ 停止 3D 模擬行駛';
    logEvent('LocationManager', 'Started 3D heading-up simulated drive');
    state.simTimer = setInterval(stepSimulation, 600);
  }
  refreshTelemetry();
}

function stepSimulation() {
  const activePts =
    state.navDestination && state.activeRoute?.coords?.length >= 2
      ? state.activeRoute.coords
      : DEMO_WAYPOINTS;
  const segs = activePts.length - 1;
  const stepSize = activePts === DEMO_WAYPOINTS ? 0.055 : Math.max(0.18, segs / 45);
  state.simProgress += stepSize;
  if (state.simProgress >= segs) {
    if (state.navDestination) {
      const arrivedName = state.navDestination.name;
      stopNavigation();
      speakZH(`已抵達目的地${arrivedName}，導航結束。`, null, false, 'road_alert', false);
      return;
    }
    state.simProgress = 0;
    state.activeStepIdx = 0;
    state.announcedTurnStages = {};
  }

  const idx = Math.min(Math.floor(state.simProgress), segs - 1);
  const t = state.simProgress - idx;
  const [lat1, lon1] = activePts[idx];
  const [lat2, lon2] = activePts[idx + 1];

  state.vehicle.lat = lat1 + (lat2 - lat1) * t;
  state.vehicle.lon = lon1 + (lon2 - lon1) * t;
  const deg = bearingDeg(lat1, lon1, lat2, lon2);

  vehicleMarker.setLngLat([state.vehicle.lon, state.vehicle.lat]);
  updateCarHeadingVisual(deg);

  if (!state.overviewMode) {
    map.easeTo({
      center: [state.vehicle.lon, state.vehicle.lat],
      bearing: deg,
      pitch: state.is3DEnabled ? 64 : 0,
      duration: 550
    });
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
  setTimeout(() => map.resize(), 120);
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
    map.resize();
    renderPOIMarkers();
  }, 150);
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
      map.resize();
      renderPOIMarkers();
    }, 160);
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
    'WaterdropCarPlayFullscreen',
    `popup=yes,width=${w},height=${h},left=${left},top=${top},menubar=no,toolbar=no,location=no,status=no,resizable=yes`
  );
  if (popup) {
    popup.focus();
  } else {
    setFullWindowMode(true);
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
  document.getElementById('btnOpenSearch').onclick = () => openSearchTemplate(null);
  document.getElementById('btnQuickHome').onclick = () => triggerQuickHomeOrWork('home');
  document.getElementById('btnQuickWork').onclick = () => triggerQuickHomeOrWork('work');
  document.getElementById('btnOpenFavorites').onclick = openFavoritesTemplate;
  document.getElementById('btnSaveAsHome').onclick = () => {
    if (state.previewPOI) saveHomePlace(state.previewPOI);
  };
  document.getElementById('btnSaveAsWork').onclick = () => {
    if (state.previewPOI) saveWorkPlace(state.previewPOI);
  };
  document.getElementById('btnToggleFavorite').onclick = () => {
    if (state.previewPOI) toggleFavoritePlace(state.previewPOI);
  };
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
    stopAllSpeech();
    state.previewPOI = null;
    document.getElementById('tripPreviewCard').classList.add('hidden');
    if (!state.navDestination) {
      clearRouteLayers();
      state.activeRoute = null;
    }
  };
  document.getElementById('btnStopNav').onclick = () => {
    stopAllSpeech();
    stopNavigation();
  };
  document.getElementById('btnToggleOverview').onclick = toggleOverviewMode;
  document.getElementById('btnAlongParking').onclick = () => {
    state.templateStack = [{ type: 'grid' }];
    openListTemplate('parking');
  };
  document.getElementById('btnAlongEV').onclick = () => {
    state.templateStack = [{ type: 'grid' }];
    openListTemplate('ev_charging');
  };

  document.getElementById('navAlertBanner').onclick = () => {
    document.getElementById('navAlertBanner').classList.add('hidden');
  };
  document.getElementById('btnVoiceToggle').onclick = toggleVoice;

  document.getElementById('btnRecenter').onclick = () => {
    locateUserCurrentPosition(false);
    map.flyTo({
      center: [state.vehicle.lon, state.vehicle.lat],
      zoom: 16.2,
      pitch: state.is3DEnabled ? 60 : 0,
      bearing: state.vehicle.heading,
      duration: 500
    });
  };
  document.getElementById('btnToggle3DPitch').onclick = () => {
    state.is3DEnabled = !state.is3DEnabled;
    document.getElementById('btnToggle3DPitch').textContent = state.is3DEnabled ? '3D' : '2D';
    map.easeTo({ pitch: state.is3DEnabled ? 60 : 0, duration: 500 });
    logEvent('Waterdrop 3D Map', state.is3DEnabled ? '3D Buildings Pitch ON (60°)' : '2D Top-Down View (0°)');
  };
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

  document.getElementById('carIconSelect').onchange = (e) => setCarIconStyle(e.target.value);
  document.getElementById('voicePackSelect').onchange = (e) => setVoicePack(e.target.value, true);
  document.getElementById('audioVolumeSelect').onchange = (e) => {
    state.audioVolume = e.target.value;
    localStorage.setItem('bluebird.audioVolume', state.audioVolume);
    logEvent('AudioMode', `Guidance volume -> ${state.audioVolume}`);
    speakZH(getActiveVoicePack().preview, state.voicePack, true, 'preview', state.chimeEnabled);
  };
  document.getElementById('audioRouteSelect').onchange = (e) => {
    state.audioRoute = e.target.value;
    localStorage.setItem('bluebird.audioRoute', state.audioRoute);
    const label = e.target.options[e.target.selectedIndex]?.text || state.audioRoute;
    logEvent('AVAudioSession', `Output/Mixing route -> ${label}`);
  };
  document.getElementById('btnChimeToggle').onclick = () => {
    state.chimeEnabled = !state.chimeEnabled;
    localStorage.setItem('bluebird.chimeEnabled', state.chimeEnabled ? '1' : '0');
    updateChimeButton();
    if (state.chimeEnabled) playNavAlertChime();
    logEvent('AudioMode', `Pre-alert chime = ${state.chimeEnabled}`);
  };
  document.getElementById('btnPreviewVoice').onclick = () => {
    if (isPreviewSpeaking) {
      stopAllSpeech();
      return;
    }
    const pack = getActiveVoicePack();
    logEvent('VoicePack', `Preview -> ${pack.label}`);
    speakZH(pack.preview, state.voicePack, true, 'preview', state.chimeEnabled);
  };
  document.getElementById('btnImportCustomVoice').onclick = () => {
    document.getElementById('customAudioFileInput').click();
  };
  document.getElementById('customAudioFileInput').onchange = (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (customAudioObjectUrl) URL.revokeObjectURL(customAudioObjectUrl);
    customAudioObjectUrl = URL.createObjectURL(file);
    setVoicePack('custom_audio', false);
    logEvent('CustomVoicePack', `Imported local audio file: ${file.name}`);
    speakZH('', 'custom_audio', true, 'preview', false);
  };
  document.getElementById('btnMapTheme').onclick = toggleMapTheme;

  document.getElementById('citySelect').onchange = (e) => {
    const code = e.target.value;
    state.selectedCity = code;
    const city = TAIWAN_CITIES.find((c) => c.code === code);
    if (city) {
      state.vehicle.lat = city.lat;
      state.vehicle.lon = city.lon;
      vehicleMarker.setLngLat([city.lon, city.lat]);
      map.flyTo({ center: [city.lon, city.lat], zoom: 15.2, pitch: state.is3DEnabled ? 58 : 0, duration: 750 });
      logEvent('TaiwanCity', `Switched region -> ${city.name} (${city.code})`);
      setTimeout(() => {
        renderPOIMarkers();
        refreshTelemetry();
      }, 350);
    }
  };

  document.getElementById('btnRefreshNPA').onclick = () => loadNPASpeedCameras(true);
  document.getElementById('btnSyncTDX').onclick = syncTDXLive;

  document.getElementById('scTriggerOverspeed').onclick = () => {
    const nearest = findNearestCamera();
    if (!nearest) return;
    const cam = nearest.poi;
    state.vehicle.lat = cam.lat - 0.0014;
    state.vehicle.lon = cam.lon - 0.0008;
    state.speedKmh = Math.min(120, (cam.speedLimit || 50) + 22);
    vehicleMarker.setLngLat([state.vehicle.lon, state.vehicle.lat]);
    map.flyTo({ center: [state.vehicle.lon, state.vehicle.lat], zoom: 16.5, pitch: state.is3DEnabled ? 62 : 0, duration: 500 });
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
    setTimeout(() => map.resize(), 80);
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
  const order = ['detailed', 'alerts_only', 'muted'];
  const nextIdx = (order.indexOf(state.guidanceMode) + 1) % order.length;
  state.guidanceMode = order[nextIdx];
  state.voiceEnabled = state.guidanceMode !== 'muted';
  localStorage.setItem('bluebird.guidanceMode', state.guidanceMode);
  updateGuidanceModeButton();
  const modeName =
    state.guidanceMode === 'detailed'
      ? '完整詳細播報（轉彎＋測速＋路況）'
      : state.guidanceMode === 'alerts_only'
        ? '僅警示模式（只報測速與路況）'
        : '完全靜音';
  logEvent('SpeedAlertEngine', `guidanceVerbosityMode = ${state.guidanceMode} (${modeName})`);
  if (state.guidanceMode !== 'muted') {
    speakZH(`已切換為${modeName}`, null, true, 'preview', false);
  }
}

window.addEventListener('DOMContentLoaded', init);
