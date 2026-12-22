import CoreLocation
import Foundation

/// Provides built-in realistic Taiwan POI & speed camera datasets plus optional TDX live sync.
final class POIRepository {
    static let shared = POIRepository()

    private init() {}

    func loadDefaultTaiwanData() -> [POIItem] {
        [
            // MARK: - 停車場 (Parking)
            POIItem(
                id: "pk-xinyi-plaza",
                name: "信義廣場地下停車場",
                subtitle: "台北市信義區松智路 15 號",
                category: .parking,
                latitude: 25.0341,
                longitude: 121.5665,
                availableCount: 46,
                totalCount: 380,
                rateInfo: "$40/時",
                speedLimitKmh: nil,
                badgeText: "即時剩位"
            ),
            POIItem(
                id: "pk-taipei101",
                name: "台北 101 地下停車場",
                subtitle: "台北市信義區市府路 45 號",
                category: .parking,
                latitude: 25.0337,
                longitude: 121.5645,
                availableCount: 112,
                totalCount: 900,
                rateInfo: "$100/時",
                speedLimitKmh: nil,
                badgeText: "室內平面"
            ),
            POIItem(
                id: "pk-civic-fuxing",
                name: "市民大道復敦段地下停車場",
                subtitle: "台北市松山區市民大道四段",
                category: .parking,
                latitude: 25.0448,
                longitude: 121.5462,
                availableCount: 28,
                totalCount: 240,
                rateInfo: "$30/時",
                speedLimitKmh: nil,
                badgeText: "24H"
            ),
            POIItem(
                id: "pk-daan-park",
                name: "大安森林公園地下停車場",
                subtitle: "台北市大安區建國南路二段 2 號",
                category: .parking,
                latitude: 25.0309,
                longitude: 121.5364,
                availableCount: 9,
                totalCount: 1470,
                rateInfo: "$30/時",
                speedLimitKmh: nil,
                badgeText: "車位吃緊"
            ),
            POIItem(
                id: "pk-songyan",
                name: "松山文創園區地下停車場",
                subtitle: "台北市信義區菸廠路 88 號",
                category: .parking,
                latitude: 25.0439,
                longitude: 121.5612,
                availableCount: 64,
                totalCount: 410,
                rateInfo: "$50/時",
                speedLimitKmh: nil,
                badgeText: "即時剩位"
            ),

            // MARK: - 電動車充電站 (EV Charging)
            POIItem(
                id: "ev-taipei101-sc",
                name: "台北 101 超充站",
                subtitle: "台北市信義區市府路 45 號 B3",
                category: .evCharging,
                latitude: 25.0332,
                longitude: 121.5639,
                availableCount: 6,
                totalCount: 12,
                rateInfo: "$9.8/度",
                speedLimitKmh: nil,
                badgeText: "CCS2 · 250kW"
            ),
            POIItem(
                id: "ev-u-power-neihu",
                name: "U-POWER 內湖行忠超高速充電站",
                subtitle: "台北市內湖區行忠路 120 號",
                category: .evCharging,
                latitude: 25.0628,
                longitude: 121.5794,
                availableCount: 5,
                totalCount: 8,
                rateInfo: "$9.5/度",
                speedLimitKmh: nil,
                badgeText: "CCS1/CCS2 · 360kW"
            ),
            POIItem(
                id: "ev-evoasis-civic",
                name: "EVOASUS 市民復興快充站",
                subtitle: "台北市大安區市民大道三段 198 號",
                category: .evCharging,
                latitude: 25.0446,
                longitude: 121.5428,
                availableCount: 2,
                totalCount: 4,
                rateInfo: "$9.2/度",
                speedLimitKmh: nil,
                badgeText: "CCS1/CCS2 · 180kW"
            ),
            POIItem(
                id: "ev-noodoe-xinyi",
                name: "微風南山 EV 充電區",
                subtitle: "台北市信義區松智路 17 號 B3",
                category: .evCharging,
                latitude: 25.0345,
                longitude: 121.5661,
                availableCount: 4,
                totalCount: 10,
                rateInfo: "$8.5/度",
                speedLimitKmh: nil,
                badgeText: "J1772 / Type2"
            ),

            // MARK: - 加油站 (Gas Stations)
            POIItem(
                id: "gas-cpc-guangfu",
                name: "台灣中油 光復南路站",
                subtitle: "台北市大安區光復南路 102 號",
                category: .gasStation,
                latitude: 25.0422,
                longitude: 121.5572,
                availableCount: nil,
                totalCount: nil,
                rateInfo: "95無鉛 $30.5/L",
                speedLimitKmh: nil,
                badgeText: "自助加油 · 24H"
            ),
            POIItem(
                id: "gas-cpc-jianguo",
                name: "台灣中油 建國北路站",
                subtitle: "台北市中山區建國北路一段 90 號",
                category: .gasStation,
                latitude: 25.0504,
                longitude: 121.5369,
                availableCount: nil,
                totalCount: nil,
                rateInfo: "95無鉛 $30.5/L",
                speedLimitKmh: nil,
                badgeText: "直營 · 洗車"
            ),
            POIItem(
                id: "gas-formosa-xinyi",
                name: "全國加油站 信義永吉站",
                subtitle: "台北市信義區永吉路 225 號",
                category: .gasStation,
                latitude: 25.0454,
                longitude: 121.5731,
                availableCount: nil,
                totalCount: nil,
                rateInfo: "95無鉛 $30.4/L",
                speedLimitKmh: nil,
                badgeText: "自助折價 · 24H"
            ),

            // MARK: - 測速照相 (Speed Cameras)
            POIItem(
                id: "cam-civic-dunhua",
                name: "市民大道四段 敦化南路口",
                subtitle: "往東向 · 固定式測速照相",
                category: .speedCamera,
                latitude: 25.0447,
                longitude: 121.5488,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: 50,
                badgeText: "固定式測速"
            ),
            POIItem(
                id: "cam-civic-guangfu",
                name: "市民大道高架 光復南路出口前",
                subtitle: "高架往東 · 固定式測速照相",
                category: .speedCamera,
                latitude: 25.0444,
                longitude: 121.5576,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: 60,
                badgeText: "高架測速"
            ),
            POIItem(
                id: "cam-keelung-tunnel",
                name: "基隆路車行地下道 區間測速",
                subtitle: "往信義區方向 · 區間平均速率",
                category: .speedCamera,
                latitude: 25.0398,
                longitude: 121.5618,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: 50,
                badgeText: "區間測速"
            ),
            POIItem(
                id: "cam-xinyi-rapid",
                name: "信義快速道路 文山隧道出口",
                subtitle: "雙向偵測 · 科技執法與測速",
                category: .speedCamera,
                latitude: 25.0258,
                longitude: 121.5692,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: 70,
                badgeText: "區間測速"
            ),

            // MARK: - 路況警示 (Traffic Incidents)
            POIItem(
                id: "trf-keelung-zhongxiao",
                name: "忠孝東路與基隆路口 施工縮減車道",
                subtitle: "外側車道管制，建議提前變換車道",
                category: .trafficIncident,
                latitude: 25.0412,
                longitude: 121.5646,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: nil,
                badgeText: "道路施工"
            )
        ]
    }

    /// Optional: Fetches live Taipei off-street parking availability from Taiwan TDX API
    /// when valid TDX OAuth2 credentials are provided in Settings.
    func fetchTDXLiveParking(clientId: String, clientSecret: String) async throws -> [POIItem] {
        guard !clientId.isEmpty, !clientSecret.isEmpty else {
            return []
        }

        // Step 1: Acquire OAuth2 access token from TDX
        let tokenURL = URL(string: "https://tdx.transportdata.tw/auth/realms/TDXConnect/protocol/openid-connect/token")!
        var tokenRequest = URLRequest(url: tokenURL)
        tokenRequest.httpMethod = "POST"
        tokenRequest.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let encodedId = clientId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? clientId
        let encodedSecret = clientSecret.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? clientSecret
        tokenRequest.httpBody = "grant_type=client_credentials&client_id=\(encodedId)&client_secret=\(encodedSecret)".data(using: .utf8)

        let (tokenData, tokenResp) = try await URLSession.shared.data(for: tokenRequest)
        guard let httpResp = tokenResp as? HTTPURLResponse, (200...299).contains(httpResp.statusCode) else {
            throw URLError(.userAuthenticationRequired)
        }

        let tokenObj = try JSONDecoder().decode(TDXTokenResponse.self, from: tokenData)

        // Step 2: Query Taipei off-street parking availability
        let apiURL = URL(string: "https://tdx.transportdata.tw/api/basic/v1/Parking/OffStreet/ParkingAvailability/City/Taipei?$top=20&$format=JSON")!
        var apiRequest = URLRequest(url: apiURL)
        apiRequest.setValue("Bearer \(tokenObj.access_token)", forHTTPHeaderField: "Authorization")

        let (data, resp) = try await URLSession.shared.data(for: apiRequest)
        guard let apiHttp = resp as? HTTPURLResponse, (200...299).contains(apiHttp.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(TDXParkingEnvelope.self, from: data)
        return decoded.ParkingAvailabilities.compactMap { item in
            guard let lat = item.CarParkPosition?.PositionLat,
                  let lon = item.CarParkPosition?.PositionLon else {
                return nil
            }
            return POIItem(
                id: "tdx-\(item.CarParkID)",
                name: item.CarParkName.Zh_tw,
                subtitle: "TDX 即時更新",
                category: .parking,
                latitude: lat,
                longitude: lon,
                availableCount: item.AvailableSpaces,
                totalCount: item.TotalSpaces,
                rateInfo: "即時費率依現場公告",
                speedLimitKmh: nil,
                badgeText: "TDX 即時"
            )
        }
    }
}

private struct TDXTokenResponse: Decodable {
    let access_token: String
}

private struct TDXParkingEnvelope: Decodable {
    let ParkingAvailabilities: [TDXParkingAvailability]
}

private struct TDXParkingAvailability: Decodable {
    struct Name: Decodable { let Zh_tw: String }
    struct Position: Decodable { let PositionLat: Double; let PositionLon: Double }

    let CarParkID: String
    let CarParkName: Name
    let TotalSpaces: Int?
    let AvailableSpaces: Int?
    let CarParkPosition: Position?
}
