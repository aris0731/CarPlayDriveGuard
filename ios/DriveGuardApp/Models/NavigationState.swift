import CoreLocation
import Foundation
import MapKit

enum VehicleIconStyle: String, CaseIterable, Identifiable, Codable {
    case xc60 = "xc60"
    case bluebird = "bluebird"
    case waterdrop = "waterdrop"
    case sport = "sport"
    case arrow = "arrow"
    case cyber = "cyber"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .xc60: return "🚙 Volvo XC60 休旅車"
        case .bluebird: return "🐦 飛翔青鳥車標"
        case .waterdrop: return "💧 晶瑩水滴車標"
        case .sport: return "🏎️ 性能超跑"
        case .arrow: return "🧭 經典 3D 箭頭"
        case .cyber: return "🛸 科技光環"
        }
    }

    var systemSymbolName: String {
        switch self {
        case .xc60: return "suv.side.fill"
        case .bluebird: return "bird.fill"
        case .waterdrop: return "drop.fill"
        case .sport: return "car.fill"
        case .arrow: return "location.north.fill"
        case .cyber: return "sparkles"
        }
    }
}

struct FasterRouteSuggestion: Equatable {
    let route: MKRoute
    let savedMinutes: Int
    let routeName: String

    static func == (lhs: FasterRouteSuggestion, rhs: FasterRouteSuggestion) -> Bool {
        lhs.savedMinutes == rhs.savedMinutes && lhs.routeName == rhs.routeName
    }
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: - Location & Driving Telemetry
    @Published var currentLocation: CLLocation = CLLocation(latitude: 25.0365, longitude: 121.5645)
    @Published var hasRealGPSFix: Bool = false
    @Published var currentSpeedKmh: Int = 0
    @Published var currentHeading: CLLocationDirection = 0
    @Published var isSimulatingDrive: Bool = false
    @Published var vehicleIconStyle: VehicleIconStyle = VehicleIconStyle(
        rawValue: UserDefaults.standard.string(forKey: "waterdrop.vehicleIcon") ?? "xc60"
    ) ?? .xc60 {
        didSet { UserDefaults.standard.set(vehicleIconStyle.rawValue, forKey: "waterdrop.vehicleIcon") }
    }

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
    @Published var turnVoiceAlertsEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.voice.turnPreAlert") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(turnVoiceAlertsEnabled, forKey: "bluebird.voice.turnPreAlert") }
    }
    @Published var alertDistanceMeters: Double = 450

    // MARK: - Navigation State
    @Published var selectedDestination: POIItem?
    @Published var candidateRoutes: [MKRoute] = []
    @Published var selectedRouteIndex: Int = 0
    @Published var activeRoute: MKRoute?
    @Published var isNavigating: Bool = false
    @Published var isRerouting: Bool = false
    @Published var fasterRouteSuggestion: FasterRouteSuggestion?
    @Published var nextStepInstruction: String = ""
    @Published var secondaryStepInstruction: String = ""
    @Published var currentStepDistanceMeters: Double = 0
    @Published var remainingDistanceMeters: Double = 0
    @Published var remainingTimeSeconds: TimeInterval = 0
    @Published var routeProgressFraction: Double = 0
    @Published var lastRouteError: String?

    // MARK: - Route Preferences (Persisted)
    @Published var avoidHighways: Bool = UserDefaults.standard.bool(forKey: "bluebird.route.avoidHighways") {
        didSet { UserDefaults.standard.set(avoidHighways, forKey: "bluebird.route.avoidHighways") }
    }
    @Published var avoidTolls: Bool = UserDefaults.standard.bool(forKey: "bluebird.route.avoidTolls") {
        didSet { UserDefaults.standard.set(avoidTolls, forKey: "bluebird.route.avoidTolls") }
    }
    @Published var autoRerouteEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.route.autoReroute") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(autoRerouteEnabled, forKey: "bluebird.route.autoReroute") }
    }
    @Published var dynamicTrafficCheckEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.route.dynamicTraffic") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(dynamicTrafficCheckEnabled, forKey: "bluebird.route.dynamicTraffic") }
    }

    // MARK: - Saved Places (Home, Work, Favorites)
    @Published var homePlace: POIItem? = AppState.loadSavedPOI(forKey: "bluebird.saved.home") {
        didSet { AppState.savePOI(homePlace, forKey: "bluebird.saved.home") }
    }
    @Published var workPlace: POIItem? = AppState.loadSavedPOI(forKey: "bluebird.saved.work") {
        didSet { AppState.savePOI(workPlace, forKey: "bluebird.saved.work") }
    }
    @Published var favoritePlaces: [POIItem] = AppState.loadSavedPOIs(forKey: "bluebird.saved.favorites") {
        didSet { AppState.savePOIs(favoritePlaces, forKey: "bluebird.saved.favorites") }
    }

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

    func isFavorite(_ poi: POIItem) -> Bool {
        favoritePlaces.contains { $0.id == poi.id || ($0.name == poi.name && abs($0.latitude - poi.latitude) < 0.0002) }
    }

    func toggleFavorite(_ poi: POIItem) {
        if isFavorite(poi) {
            favoritePlaces.removeAll { $0.id == poi.id || ($0.name == poi.name && abs($0.latitude - poi.latitude) < 0.0002) }
        } else {
            favoritePlaces.insert(poi, at: 0)
        }
    }

    private static func savePOI(_ poi: POIItem?, forKey key: String) {
        if let poi, let data = try? JSONEncoder().encode(poi) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private static func loadSavedPOI(forKey key: String) -> POIItem? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(POIItem.self, from: data)
    }

    private static func savePOIs(_ pois: [POIItem], forKey key: String) {
        if let data = try? JSONEncoder().encode(pois) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func loadSavedPOIs(forKey key: String) -> [POIItem] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([POIItem].self, from: data)) ?? []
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
