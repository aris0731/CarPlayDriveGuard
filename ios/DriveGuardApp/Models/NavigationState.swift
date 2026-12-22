import CoreLocation
import Foundation
import MapKit

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: - Location & Driving Telemetry
    @Published var currentLocation: CLLocation = CLLocation(latitude: 25.0445, longitude: 121.5335)
    @Published var currentSpeedKmh: Int = 0
    @Published var currentHeading: CLLocationDirection = 90
    @Published var isSimulatingDrive: Bool = false

    // MARK: - POI & Layers
    @Published var allPOIs: [POIItem] = []
    @Published var enabledCategories: Set<POICategory> = Set(POICategory.allCases)
    @Published var selectedCity: TaiwanCity = .taipei
    @Published var npaCameraCount: Int = 0
    @Published var tdxTrafficCount: Int = 0
    @Published var tdxEVCount: Int = 0
    @Published var lastSyncDescription: String = "內建台灣範例資料"

    // MARK: - Speed Camera & Traffic Alert
    @Published var activeAlert: ActiveRoadAlert?
    @Published var voiceAlertsEnabled: Bool = true
    @Published var alertDistanceMeters: Double = 450

    // MARK: - Navigation State
    @Published var selectedDestination: POIItem?
    @Published var activeRoute: MKRoute?
    @Published var isNavigating: Bool = false
    @Published var nextStepInstruction: String = ""
    @Published var secondaryStepInstruction: String = ""
    @Published var currentStepDistanceMeters: Double = 0
    @Published var remainingDistanceMeters: Double = 0
    @Published var remainingTimeSeconds: TimeInterval = 0
    @Published var routeProgressFraction: Double = 0
    @Published var lastRouteError: String?

    // MARK: - TDX API Settings (Optional Live Taiwan Open Data)
    @Published var tdxClientId: String = UserDefaults.standard.string(forKey: "tdx.clientId") ?? "" {
        didSet { UserDefaults.standard.set(tdxClientId, forKey: "tdx.clientId") }
    }
    @Published var tdxClientSecret: String = UserDefaults.standard.string(forKey: "tdx.clientSecret") ?? "" {
        didSet { UserDefaults.standard.set(tdxClientSecret, forKey: "tdx.clientSecret") }
    }

    var visiblePOIs: [POIItem] {
        allPOIs.filter { enabledCategories.contains($0.category) }
    }

    /// Returns nearby POIs within radiusMeters (keeps CarPlay MapKit smooth even with 1,900+ Taiwan-wide NPA speed cameras).
    func nearbyVisiblePOIs(radiusMeters: CLLocationDistance = 15000, maxCount: Int = 180) -> [POIItem] {
        let origin = currentLocation
        let latDelta = radiusMeters / 111_000.0
        let lonDelta = radiusMeters / 100_000.0
        let lat0 = origin.coordinate.latitude
        let lon0 = origin.coordinate.longitude

        return visiblePOIs
            .filter {
                abs($0.latitude - lat0) <= latDelta && abs($0.longitude - lon0) <= lonDelta
            }
            .sorted { $0.distance(from: origin) < $1.distance(from: origin) }
            .prefix(maxCount)
            .map { $0 }
    }

    func replacePOIs(for category: POICategory, with newItems: [POIItem]) {
        guard !newItems.isEmpty else { return }
        allPOIs.removeAll { $0.category == category }
        allPOIs.append(contentsOf: newItems)
    }

    func pois(for category: POICategory) -> [POIItem] {
        allPOIs
            .filter { $0.category == category }
            .sorted { $0.distance(from: currentLocation) < $1.distance(from: currentLocation) }
    }

    func toggleCategory(_ category: POICategory) {
        if enabledCategories.contains(category) {
            enabledCategories.remove(category)
        } else {
            enabledCategories.insert(category)
        }
    }

    func publishWidgetSnapshot() {
        let nearestCam = pois(for: .speedCamera).first
        let nearestParking = pois(for: .parking).first
        let nearestEV = pois(for: .evCharging).first

        let camDistance = nearestCam.map { Int($0.distance(from: currentLocation).rounded()) }
        let camLimit = nearestCam?.speedLimitKmh
        let overspeed = camLimit.map { currentSpeedKmh > $0 } ?? false

        let snapshot = DriveGuardSnapshot(
            updatedAt: Date(),
            currentSpeedKmh: currentSpeedKmh,
            nearestCameraName: nearestCam?.name ?? "附近無測速點",
            nearestCameraDistanceMeters: camDistance,
            nearestCameraLimitKmh: camLimit,
            isOverspeeding: overspeed,
            nearestParkingName: nearestParking?.name ?? "搜尋中",
            nearestParkingSpaces: nearestParking?.availableCount,
            nearestEVName: nearestEV?.name ?? "搜尋中",
            nearestEVAvailable: nearestEV?.availableCount,
            activeRouteDestination: isNavigating ? selectedDestination?.name : nil,
            remainingMinutes: isNavigating ? max(1, Int((remainingTimeSeconds / 60.0).rounded())) : nil
        )
        snapshot.saveToAppGroup()
    }
}
