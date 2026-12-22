import CoreLocation
import Foundation

struct TDXSyncSummary {
    let trafficIncidents: [POIItem]
    let evStations: [POIItem]
    let parkingLots: [POIItem]
}

/// Official Taiwan TDX (Transport Data eXchange) OAuth2 client supporting:
/// - Freeway & City live traffic news / CMS / congestion (`v2/Road/Traffic/Live/...`)
/// - Freeway & City EV charging stations + live connector availability (`v1/EV/...`)
/// - City off-street parking availability (`v1/Parking/OffStreet/ParkingAvailability/...`)
actor TDXService {
    static let shared = TDXService()

    private let tokenEndpoint = URL(string: "https://tdx.transportdata.tw/auth/realms/TDXConnect/protocol/openid-connect/token")!
    private let baseURL = "https://tdx.transportdata.tw/api/basic"

    private var cachedToken: String?
    private var tokenExpiresAt: Date = .distantPast
    private var cachedClientId: String = ""

    private init() {}

    // MARK: - OAuth2 Token Management

    private func accessToken(clientId: String, clientSecret: String) async throws -> String {
        guard !clientId.isEmpty, !clientSecret.isEmpty else {
            throw NSError(domain: "TDXService", code: 401, userInfo: [NSLocalizedDescriptionKey: "請先填入 TDX Client ID 與 Client Secret"])
        }

        if let token = cachedToken, cachedClientId == clientId, Date() < tokenExpiresAt.addingTimeInterval(-60) {
            return token
        }

        var req = URLRequest(url: tokenEndpoint)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "grant_type=client_credentials&client_id=\(urlEncode(clientId))&client_secret=\(urlEncode(clientSecret))"
        req.httpBody = body.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "TDXService", code: 401, userInfo: [NSLocalizedDescriptionKey: "TDX OAuth2 驗證失敗，請檢查金鑰是否正確"])
        }

        let decoded = try JSONDecoder().decode(TokenResponse.self, from: data)
        cachedToken = decoded.access_token
        cachedClientId = clientId
        tokenExpiresAt = Date().addingTimeInterval(TimeInterval(decoded.expires_in ?? 3600))
        return decoded.access_token
    }

    private func fetchJSON(path: String, token: String) async throws -> Any {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONSerialization.jsonObject(with: data)
    }

    // MARK: - Unified Sync (Freeway + Selected City)

    func syncAll(city: TaiwanCity, clientId: String, clientSecret: String) async throws -> TDXSyncSummary {
        let token = try await accessToken(clientId: clientId, clientSecret: clientSecret)

        async let freewayNews = fetchTrafficNews(path: "/v2/Road/Traffic/Live/News/Freeway?%24top=50&%24format=JSON", scopeLabel: "國道即時路況", token: token)
        async let cityNews = fetchTrafficNews(path: "/v2/Road/Traffic/Live/News/City/\(city.rawValue)?%24top=50&%24format=JSON", scopeLabel: "\(city.displayName)市區路況", token: token)
        async let freewayCMS = fetchCMSAlerts(path: "/v2/Road/Traffic/Live/CMS/Freeway?%24top=40&%24format=JSON", scopeLabel: "國道 CMS", token: token)
        async let cityCMS = fetchCMSAlerts(path: "/v2/Road/Traffic/Live/CMS/City/\(city.rawValue)?%24top=30&%24format=JSON", scopeLabel: "\(city.displayName) CMS", token: token)
        async let evStations = fetchEVStations(city: city, token: token)
        async let parkingLots = fetchParkingAvailability(city: city, token: token)

        let incidents = await (freewayNews + cityNews + freewayCMS + cityCMS)
        let ev = await evStations
        let parking = await parkingLots

        return TDXSyncSummary(
            trafficIncidents: deduplicate(incidents),
            evStations: deduplicate(ev),
            parkingLots: deduplicate(parking)
        )
    }

    // MARK: - Live Traffic News & CMS

    private func fetchTrafficNews(path: String, scopeLabel: String, token: String) async -> [POIItem] {
        guard let json = try? await fetchJSON(path: path, token: token) else { return [] }
        let rows = extractArray(from: json, keys: ["Newses", "News", "TrafficNewses", "Events"])
        var items: [POIItem] = []

        for (idx, row) in rows.enumerated() {
            guard let title = firstString(in: row, keys: ["Title", "EventTitle", "Description", "RoadName"]),
                  let coord = extractCoordinate(from: row) else {
                continue
            }
            let desc = firstString(in: row, keys: ["Description", "Comment", "RoadDirection"]) ?? scopeLabel
            let categoryTag = firstString(in: row, keys: ["NewsCategory", "EventType"]) ?? scopeLabel
            let id = firstString(in: row, keys: ["NewsID", "EventID"]) ?? "tdx-news-\(scopeLabel)-\(idx)"

            items.append(
                POIItem(
                    id: "tdx-trf-\(id)",
                    name: title,
                    subtitle: desc,
                    category: .trafficIncident,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: nil,
                    badgeText: categoryTag
                )
            )
        }
        return items
    }

    private func fetchCMSAlerts(path: String, scopeLabel: String, token: String) async -> [POIItem] {
        guard let json = try? await fetchJSON(path: path, token: token) else { return [] }
        let rows = extractArray(from: json, keys: ["CMSLives", "CMSs"])
        var items: [POIItem] = []

        for (idx, row) in rows.enumerated() {
            guard let coord = extractCoordinate(from: row) else { continue }
            var messageText = firstString(in: row, keys: ["Message", "Description"]) ?? ""
            if messageText.isEmpty, let messages = row["Messages"] as? [[String: Any]] {
                messageText = messages.compactMap { $0["Text"] as? String }.joined(separator: " ")
            }
            let trimmed = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let cmsId = firstString(in: row, keys: ["CMSID"]) ?? "\(idx)"
            items.append(
                POIItem(
                    id: "tdx-cms-\(scopeLabel)-\(cmsId)",
                    name: trimmed,
                    subtitle: "\(scopeLabel) 即時資訊看板 (\(cmsId))",
                    category: .trafficIncident,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: nil,
                    badgeText: scopeLabel
                )
            )
        }
        return items
    }

    // MARK: - EV Charging Stations + Live Connector Status

    private func fetchEVStations(city: TaiwanCity, token: String) async -> [POIItem] {
        async let cityRaw = try? fetchJSON(path: "/v1/EV/Station/City/\(city.rawValue)?%24top=80&%24format=JSON", token: token)
        async let freewayRaw = try? fetchJSON(path: "/v1/EV/Station/Freeway?%24top=60&%24format=JSON", token: token)
        async let liveRaw = try? fetchJSON(path: "/v1/EV/ConnectorLiveStatus/City/\(city.rawValue)?%24top=300&%24format=JSON", token: token)

        // Aggregate live available/total connectors by StationID
        var connectorStats: [String: (avail: Int, total: Int)] = [:]
        if let live = await liveRaw {
            let liveRows = extractArray(from: live, keys: ["ConnectorLiveStatuses", "LiveStatuses", "Connectors"])
            for row in liveRows {
                guard let stationId = firstString(in: row, keys: ["StationID", "ChargingStationID"]) else { continue }
                let status = (row["Status"] as? Int) ?? (row["ConnectorStatus"] as? Int) ?? -1
                var current = connectorStats[stationId] ?? (0, 0)
                current.total += 1
                // TDX EV Connector Status: 0 or 1 typically represents idle/available depending on operator schema
                if status == 0 || status == 1 {
                    current.avail += 1
                }
                connectorStats[stationId] = current
            }
        }

        let cityStations = parseEVStationRows(await cityRaw, badgePrefix: "\(city.displayName) TDX", liveStats: connectorStats)
        let freewayStations = parseEVStationRows(await freewayRaw, badgePrefix: "國道服務區 TDX", liveStats: connectorStats)
        return freewayStations + cityStations
    }

    private func parseEVStationRows(
        _ json: Any?,
        badgePrefix: String,
        liveStats: [String: (avail: Int, total: Int)]
    ) -> [POIItem] {
        guard let json else { return [] }
        let rows = extractArray(from: json, keys: ["EVStations", "Stations", "ChargingStations"])
        var items: [POIItem] = []

        for (idx, row) in rows.enumerated() {
            guard let coord = extractCoordinate(from: row) else { continue }
            let stationId = firstString(in: row, keys: ["StationID", "ChargingStationID"]) ?? "ev-\(idx)"
            let name = extractZhTw(row["StationName"]) ?? firstString(in: row, keys: ["StationName", "Name"]) ?? "TDX 充電站"
            let address = extractZhTw(row["StationAddress"]) ?? firstString(in: row, keys: ["StationAddress", "Address", "Description"]) ?? badgePrefix
            let rate = firstString(in: row, keys: ["ChargingRate", "Description"]) ?? "依現場費率"
            let stats = liveStats[stationId]

            items.append(
                POIItem(
                    id: "tdx-ev-\(stationId)",
                    name: name,
                    subtitle: address,
                    category: .evCharging,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    availableCount: stats?.avail,
                    totalCount: stats?.total,
                    rateInfo: rate,
                    speedLimitKmh: nil,
                    badgeText: badgePrefix
                )
            )
        }
        return items
    }

    // MARK: - Off-Street Parking Availability

    private func fetchParkingAvailability(city: TaiwanCity, token: String) async -> [POIItem] {
        guard let json = try? await fetchJSON(
            path: "/v1/Parking/OffStreet/ParkingAvailability/City/\(city.rawValue)?%24top=80&%24format=JSON",
            token: token
        ) else {
            return []
        }

        let rows = extractArray(from: json, keys: ["ParkingAvailabilities", "CarParks"])
        var items: [POIItem] = []

        for (idx, row) in rows.enumerated() {
            guard let coord = extractCoordinate(from: row) else { continue }
            let id = firstString(in: row, keys: ["CarParkID"]) ?? "\(idx)"
            let name = extractZhTw(row["CarParkName"]) ?? firstString(in: row, keys: ["CarParkName"]) ?? "TDX 停車場"
            let avail = row["AvailableSpaces"] as? Int
            let total = row["TotalSpaces"] as? Int

            items.append(
                POIItem(
                    id: "tdx-pk-\(city.rawValue)-\(id)",
                    name: name,
                    subtitle: "\(city.displayName) TDX 即時剩餘車位",
                    category: .parking,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    availableCount: avail,
                    totalCount: total,
                    rateInfo: "依現場費率",
                    speedLimitKmh: nil,
                    badgeText: "TDX 即時"
                )
            )
        }
        return items
    }

    // MARK: - Defensive JSON Helpers

    private func extractArray(from json: Any, keys: [String]) -> [[String: Any]] {
        if let arr = json as? [[String: Any]] {
            return arr
        }
        if let dict = json as? [String: Any] {
            for key in keys {
                if let arr = dict[key] as? [[String: Any]] {
                    return arr
                }
            }
            for (_, val) in dict {
                if let arr = val as? [[String: Any]] {
                    return arr
                }
            }
        }
        return []
    }

    private func extractCoordinate(from row: [String: Any]) -> CLLocationCoordinate2D? {
        if let lat = doubleVal(row["PositionLat"]), let lon = doubleVal(row["PositionLon"]), isValidTaiwanCoord(lat, lon) {
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        for key in ["StationPosition", "CarParkPosition", "Position", "Location", "StartPosition"] {
            if let nested = row[key] as? [String: Any],
               let lat = doubleVal(nested["PositionLat"] ?? nested["Lat"]),
               let lon = doubleVal(nested["PositionLon"] ?? nested["Lon"]),
               isValidTaiwanCoord(lat, lon) {
                return CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
        }
        return nil
    }

    private func isValidTaiwanCoord(_ lat: Double, _ lon: Double) -> Bool {
        (21.0...27.0).contains(lat) && (117.5...123.0).contains(lon)
    }

    private func doubleVal(_ raw: Any?) -> Double? {
        if let d = raw as? Double { return d }
        if let n = raw as? NSNumber { return n.doubleValue }
        if let s = raw as? String { return Double(s) }
        return nil
    }

    private func extractZhTw(_ raw: Any?) -> String? {
        if let s = raw as? String, !s.isEmpty { return s }
        if let dict = raw as? [String: Any] {
            return (dict["Zh_tw"] as? String) ?? (dict["Zh_TW"] as? String) ?? (dict["En"] as? String)
        }
        return nil
    }

    private func firstString(in dict: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let s = extractZhTw(dict[key]), !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return s
            }
        }
        return nil
    }

    private func deduplicate(_ items: [POIItem]) -> [POIItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    private func urlEncode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }
}

private struct TokenResponse: Decodable {
    let access_token: String
    let expires_in: Int?
}
