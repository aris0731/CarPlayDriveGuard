# DriveGuard TW — Apple CarPlay 導航、測速預警與 POI 查詢 App

整合 **Apple CarPlay Navigation（`com.apple.developer.carplay-maps`）**、**iPhone SwiftUI 伴隨 App**、**iOS 26+ CarPlay WidgetKit 小工具** 與 **Windows 本機 CarPlay 互動模擬器** 的完整專案。

---

## 核心功能

1. **真實全台測速照相開放資料（警政署 `data.gov.tw #7320` CSV，免 API Key）**
   - `NPASpeedCameraService.swift`（iOS）與 `web-simulator/serve.js`（`/api/npa-cameras`）自動解析官方最新 CSV 下載連結並載入全台 **1,900+ 支真實固定式／區間測速／科技執法點**，支援本機快取與視野動態過濾。

2. **全台 TDX 國道／市區即時路況、充電站與停車場 API（OAuth2）**
   - `TDXService.swift`（iOS）與 `/api/tdx/sync`（模擬器）支援全台 **22 縣市 + 國道** 同步：
     - 國道與市區即時路況事件：`v2/Road/Traffic/Live/News/(Freeway|City/{City})`
     - 國道與市區 CMS 資訊看板：`v2/Road/Traffic/Live/CMS/(Freeway|City/{City})`
     - 國道服務區與縣市 EV 充電站 + 即時充電槍空位：`v1/EV/Station/(Freeway|City/{City})` + `v1/EV/ConnectorLiveStatus/City/{City}`
     - 縣市路外停車場即時剩餘車位：`v1/Parking/OffStreet/ParkingAvailability/City/{City}`
   - 支援在 iPhone 設定頁或模擬器下方直接輸入 [TDX](https://tdx.transportdata.tw/) `Client ID` / `Client Secret` 一鍵同步（本機執行模擬器也可設環境變數 `TDX_CLIENT_ID`、`TDX_CLIENT_SECRET`）。

3. **自訂導航、語音警示與 iOS 26+ CarPlay Widget**
   - 採用 `CPMapTemplate` 為根介面，搭配 `CPWindow` 上的 `MKMapView` 呈現自訂彩色圖釘與路線折線。
   - 點選任何停車場、充電站或加油站可進入 `showTripPreviews` 路線預覽並啟動 `CPNavigationSession` Turn-by-Turn 導航。
   - `SpeedAlertEngine` 持續監測前方測速照相與 TDX 路況事件，接近或超速時彈出 CarPlay 原生 `CPNavigationAlert` 橫幅並透過 `AVSpeechSynthesizer` 進行繁體中文語音播報。
   - 附贈 `ios/DriveGuardWidget/`（iOS 26+ CarPlay WidgetKit 小工具），即使尚未取得 CarPlay 審核權限也能先在車機儀表板顯示測速與空位資訊。

---

## 1. 在 Windows 立即預覽（CarPlay 互動模擬器）

直接用瀏覽器開啟或使用本地靜態伺服器啟動 `web-simulator/index.html`：

```powershell
cd C:\Users\chia.chang\.gemini\antigravity\scratch\DriveGuardCarPlay
node web-simulator/serve.js
```
或直接執行**獨立全視窗 App 模式**（自動以無網址列最大化視窗開啟）：
```powershell
node web-simulator/serve.js --fullscreen
```
亦可直接雙擊專案根目錄的 `DriveGuard-CarPlay-Fullscreen.bat`。

接著開啟 `http://localhost:8765`（或滿版網址 `http://localhost:8765/?fullscreen=1`），即可操作：
- 點擊 **▶ 啟動台北市民大道模擬行駛** 觀看車輛沿台北道路移動與即時測速播報
- 點擊 **🚨 模擬超速經過測速點** 或拖曳車速滑桿體驗紅牌超速警告 + 中文語音
- 點擊 **附近 POI** / **搜尋** 選擇停車場或充電站並啟動導航
- 點擊 **▦ 切換 CarPlay 分割儀表板** 預覽 iOS 26 CarPlay Widget

---

## 2. 在 Mac 上編譯與執行真實 Xcode CarPlay 模擬器

需要 macOS + Xcode 16+ 與 [XcodeGen](https://github.com/yonaskolb/XcodeGen)：

```bash
brew install xcodegen
cd DriveGuardCarPlay
xcodegen generate
open DriveGuardCarPlay.xcodeproj
```

1. 在 Xcode 選擇任一台 iPhone 模擬器並執行 (`Cmd + R`)。
2. 在模擬器上方選單點選 **`I/O` → `External Displays` → `CarPlay`**，即可跳出真實的 Apple CarPlay 車機模擬視窗！
3. 點擊 CarPlay 畫面左上角「模擬行駛」即可在室內測試測速照相提示與語音播報。

> **實機部署與上架提醒**：
> - 本機 Xcode CarPlay 模擬器可直接測試，不需等待 Apple 審核。
> - 要部署到實體 iPhone + 實車 CarPlay 或 TestFlight，必須登入 Apple Developer 帳號至 [Apple CarPlay Contact Form](https://developer.apple.com/contact/carplay/) 申請 **Navigation (`com.apple.developer.carplay-maps`)** 權限，核准後在 Provisioning Profile 勾選該 Entitlement 即可。
> - 本專案亦內建 `.github/workflows/ios-build.yml`，推送到 GitHub 後會自動在 `macos-15` 環境驗證 Swift 編譯。
