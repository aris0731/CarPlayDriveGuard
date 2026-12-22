import CoreLocation
import Foundation
import MapKit

enum POICategory: String, CaseIterable, Codable, Identifiable {
    case parking = "parking"
    case evCharging = "ev_charging"
    case gasStation = "gas_station"
    case speedCamera = "speed_camera"
    case trafficIncident = "traffic_incident"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .parking: return "停車場"
        case .evCharging: return "充電站"
        case .gasStation: return "加油站"
        case .speedCamera: return "測速照相"
        case .trafficIncident: return "路況警示"
        }
    }

    var systemImageName: String {
        switch self {
        case .parking: return "parkingsign.circle.fill"
        case .evCharging: return "bolt.car.fill"
        case .gasStation: return "fuelpump.fill"
        case .speedCamera: return "camera.metering.spot"
        case .trafficIncident: return "exclamationmark.triangle.fill"
        }
    }
}

struct POIItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let category: POICategory
    let latitude: Double
    let longitude: Double

    /// Parking available spaces or EV available stalls
    let availableCount: Int?
    let totalCount: Int?
    /// Price summary (e.g. "$40/時" or "95無鉛 $30.5/L" or "$9.5/度")
    let rateInfo: String?
    /// Speed limit in km/h for speedCamera items
    let speedLimitKmh: Int?
    /// Additional badge (e.g. "固定式", "區間測速", "CCS2 360kW", "24H")
    let badgeText: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    func distance(from origin: CLLocation) -> CLLocationDistance {
        origin.distance(from: location)
    }

    func formattedDistance(from origin: CLLocation) -> String {
        let meters = distance(from: origin)
        if meters < 1000 {
            return "\(Int(meters.rounded())) 公尺"
        } else {
            return String(format: "%.1f 公里", meters / 1000.0)
        }
    }

    var availabilitySummary: String {
        switch category {
        case .parking:
            if let avail = availableCount, let total = totalCount {
                return "剩餘 \(avail)/\(total) 位"
            }
            return "即時車位"
        case .evCharging:
            if let avail = availableCount, let total = totalCount {
                return "空槍 \(avail)/\(total)"
            }
            return "快充站"
        case .gasStation:
            return rateInfo ?? "24小時營業"
        case .speedCamera:
            if let limit = speedLimitKmh {
                return "速限 \(limit) km/h"
            }
            return "測速偵測"
        case .trafficIncident:
            return badgeText ?? "前方注意"
        }
    }

    var detailLine: String {
        var parts: [String] = [availabilitySummary]
        if let rateInfo, category != .gasStation {
            parts.append(rateInfo)
        }
        if let badgeText, category != .trafficIncident {
            parts.append(badgeText)
        }
        return parts.joined(separator: " · ")
    }

    func toMKMapItem() -> MKMapItem {
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = name
        return mapItem
    }
}

struct ActiveRoadAlert: Identifiable, Equatable {
    let id: String
    let poi: POIItem
    let distanceMeters: Int
    let isOverspeeding: Bool

    var title: String {
        if poi.category == .speedCamera {
            let limit = poi.speedLimitKmh ?? 50
            return isOverspeeding ? "超速！限速 \(limit)" : "限速 \(limit)"
        }
        return poi.badgeText ?? "前方路況"
    }

    var subtitle: String {
        if poi.category == .speedCamera {
            return ""
        }
        return poi.name
    }
}
