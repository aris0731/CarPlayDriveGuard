import Foundation

/// Data snapshot shared between the main iOS/CarPlay app and the CarPlay WidgetKit extension.
public struct DriveGuardSnapshot: Codable, Sendable {
    public let updatedAt: Date
    public let currentSpeedKmh: Int
    public let nearestCameraName: String
    public let nearestCameraDistanceMeters: Int?
    public let nearestCameraLimitKmh: Int?
    public let isOverspeeding: Bool
    public let nearestParkingName: String
    public let nearestParkingSpaces: Int?
    public let nearestEVName: String
    public let nearestEVAvailable: Int?
    public let activeRouteDestination: String?
    public let remainingMinutes: Int?

    public static let appGroupID = "group.com.driveguard.carplay"
    public static let storageKey = "driveguard.latest.snapshot"

    public static let placeholder = DriveGuardSnapshot(
        updatedAt: Date(),
        currentSpeedKmh: 58,
        nearestCameraName: "市民大道四段 固定測速",
        nearestCameraDistanceMeters: 320,
        nearestCameraLimitKmh: 60,
        isOverspeeding: false,
        nearestParkingName: "信義廣場地下停車場",
        nearestParkingSpaces: 42,
        nearestEVName: "台北 101 超充站 (CCS2)",
        nearestEVAvailable: 6,
        activeRouteDestination: nil,
        remainingMinutes: nil
    )

    public func saveToAppGroup() {
        guard let defaults = UserDefaults(suiteName: Self.appGroupID),
              let data = try? JSONEncoder().encode(self) else {
            return
        }
        defaults.set(data, forKey: Self.storageKey)
    }

    public static func loadFromAppGroup() -> DriveGuardSnapshot {
        guard let defaults = UserDefaults(suiteName: Self.appGroupID),
              let data = defaults.data(forKey: Self.storageKey),
              let snapshot = try? JSONDecoder().decode(DriveGuardSnapshot.self, from: data) else {
            return .placeholder
        }
        return snapshot
    }
}
