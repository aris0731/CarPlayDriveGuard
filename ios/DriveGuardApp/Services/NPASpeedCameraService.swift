import Foundation

/// Fetches and caches Taiwan-wide speed enforcement camera locations from the National Police Agency (data.gov.tw dataset 7320).
final class NPASpeedCameraService {
    static let shared = NPASpeedCameraService()

    private let datasetMetadataURL = URL(string: "https://data.gov.tw/api/v2/rest/dataset/7320")!
    private let fallbackCSVURL = URL(
        string: "https://opdadm.moi.gov.tw/api/v1/no-auth/resource/api/dataset/EA5E6FCD-B82D-43B7-A5CF-E9893253187E/resource/C747D994-94B2-4529-982C-4B925334CE77/download"
    )!

    private var cacheFileURL: URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("npa_speed_cameras_7320.json")
    }

    private init() {}

    /// Loads previously cached NPA cameras immediately for fast offline CarPlay boot.
    func loadCachedCameras() -> [POIItem] {
        guard let data = try? Data(contentsOf: cacheFileURL),
              let items = try? JSONDecoder().decode([POIItem].self, from: data) else {
            return []
        }
        return items
    }

    /// Resolves the latest official CSV download link from data.gov.tw dataset 7320 and parses all Taiwan speed cameras.
    func fetchTaiwanSpeedCameras() async throws -> [POIItem] {
        let csvURL = (try? await resolveLatestCSVURL()) ?? fallbackCSVURL
        let (data, response) = try await URLSession.shared.data(from: csvURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        guard let csvString = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else {
            throw URLError(.cannotDecodeContentData)
        }

        let cameras = parseNPACSV(csvString)
        if !cameras.isEmpty, let encoded = try? JSONEncoder().encode(cameras) {
            try? encoded.write(to: cacheFileURL, options: .atomic)
        }
        return cameras
    }

    private func resolveLatestCSVURL() async throws -> URL? {
        let (data, response) = try await URLSession.shared.data(from: datasetMetadataURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }
        let meta = try JSONDecoder().decode(DataGovMetadata.self, from: data)
        let csvDist = meta.result.distribution.first {
            ($0.resourceFormat ?? "").uppercased() == "CSV" && !($0.resourceDownloadUrl ?? "").isEmpty
        }
        return csvDist?.resourceDownloadUrl.flatMap { URL(string: $0) }
    }

    /// Parses NPA 7320 CSV format:
    /// Row 0: CityName,RegionName,Address,DeptNm,BranchNm,Longitude,Latitude,direct,limit
    /// Row 1: 設置縣市,設置市區鄉鎮,設置地址,管轄警局,管轄分局,經度,緯度,拍攝方向,速限
    func parseNPACSV(_ rawCSV: String) -> [POIItem] {
        let cleaned = rawCSV.replacingOccurrences(of: "\u{FEFF}", with: "")
        let lines = cleaned.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count > 2 else { return [] }

        var results: [POIItem] = []
        results.reserveCapacity(lines.count)

        for (index, line) in lines.enumerated() {
            let cols = parseCSVRow(line)
            guard cols.count >= 9 else { continue }

            let city = cols[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let region = cols[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let address = cols[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let dept = cols[3].trimmingCharacters(in: .whitespacesAndNewlines)
            let lonRaw = cols[5].trimmingCharacters(in: .whitespacesAndNewlines)
            let latRaw = cols[6].trimmingCharacters(in: .whitespacesAndNewlines)
            let direction = cols[7].trimmingCharacters(in: .whitespacesAndNewlines)
            let limitRaw = cols[8].trimmingCharacters(in: .whitespacesAndNewlines)

            // Skip English & Chinese header rows
            if index < 2 || city == "CityName" || city == "設置縣市" {
                continue
            }

            guard var lon = Double(lonRaw), var lat = Double(latRaw) else { continue }
            // Auto-correct rare swapped lat/lon entries in public datasets
            if lat > 100 && lon < 40 {
                swap(&lat, &lon)
            }
            guard (21.0...27.0).contains(lat), (117.5...123.0).contains(lon) else { continue }

            let digits = limitRaw.filter(\.isNumber)
            let speedLimit = Int(digits) ?? 50
            let isSection = address.contains("區間")
            let isTech = address.contains("科技") || address.contains("闖紅燈")
            let badge: String
            if isSection {
                badge = "區間測速"
            } else if isTech {
                badge = "科技執法"
            } else {
                badge = "警政署固定測速"
            }

            let locationPrefix = [city, region].filter { !$0.isEmpty }.joined()
            let displayName = address.isEmpty ? "\(locationPrefix)測速照相" : address
            let dirText = direction.isEmpty ? "方向依現場標示" : direction
            let subtitle = "\(locationPrefix) · \(dirText) · \(dept)"

            results.append(
                POIItem(
                    id: "npa-7320-\(index)",
                    name: displayName,
                    subtitle: subtitle,
                    category: .speedCamera,
                    latitude: lat,
                    longitude: lon,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: speedLimit,
                    badgeText: badge
                )
            )
        }
        return results
    }

    private func parseCSVRow(_ row: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        let chars = Array(row)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch == "\"" {
                if inQuotes, i + 1 < chars.count, chars[i + 1] == "\"" {
                    current.append("\"")
                    i += 1
                } else {
                    inQuotes.toggle()
                }
            } else if ch == "," && !inQuotes {
                fields.append(current)
                current = ""
            } else {
                current.append(ch)
            }
            i += 1
        }
        fields.append(current)
        return fields
    }
}

private struct DataGovMetadata: Decodable {
    struct Result: Decodable {
        struct Distribution: Decodable {
            let resourceFormat: String?
            let resourceDownloadUrl: String?
        }
        let distribution: [Distribution]
    }
    let result: Result
}
