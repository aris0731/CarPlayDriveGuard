import CoreLocation
import Foundation

/// Manages real GPS location updates and an optional simulated Taipei drive for testing CarPlay alerts indoors.
@MainActor
final class LocationManager: NSObject, ObservableObject {
    static let shared = LocationManager()

    private let clManager = CLLocationManager()
    private var simTimer: Timer?
    private var simProgress: Double = 0

    /// Demo driving corridor: Civic Blvd -> Guangfu S Rd -> Keelung Rd -> Xinyi Plaza
    private let demoWaypoints: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: 25.0445, longitude: 121.5415),
        CLLocationCoordinate2D(latitude: 25.0447, longitude: 121.5488), // Passes Civic/Dunhua speed cam (limit 50)
        CLLocationCoordinate2D(latitude: 25.0444, longitude: 121.5576), // Passes Civic/Guangfu speed cam (limit 60)
        CLLocationCoordinate2D(latitude: 25.0412, longitude: 121.5646), // Passes Zhongxiao/Keelung traffic alert
        CLLocationCoordinate2D(latitude: 25.0398, longitude: 121.5618), // Passes Keelung Tunnel section speed cam
        CLLocationCoordinate2D(latitude: 25.0341, longitude: 121.5665)  // Arrives at Xinyi Plaza Parking
    ]

    var onLocationUpdate: ((CLLocation, Int) -> Void)?

    private override init() {
        super.init()
        clManager.delegate = self
        clManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        clManager.distanceFilter = 5
        clManager.activityType = .automotiveNavigation
    }

    func requestPermissionAndStart() {
        clManager.requestWhenInUseAuthorization()
        clManager.startUpdatingLocation()
    }

    func startSimulatedDrive() {
        stopSimulatedDrive()
        AppState.shared.isSimulatingDrive = true
        simProgress = 0

        simTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceSimulationStep()
            }
        }
    }

    func stopSimulatedDrive() {
        simTimer?.invalidate()
        simTimer = nil
        AppState.shared.isSimulatingDrive = false
    }

    func toggleSimulatedDrive() {
        if AppState.shared.isSimulatingDrive {
            stopSimulatedDrive()
        } else {
            startSimulatedDrive()
        }
    }

    private func advanceSimulationStep() {
        let totalSegments = demoWaypoints.count - 1
        guard totalSegments > 0 else { return }

        simProgress += 0.045
        if simProgress >= Double(totalSegments) {
            simProgress = 0
        }

        let segIndex = min(Int(simProgress), totalSegments - 1)
        let t = simProgress - Double(segIndex)

        let start = demoWaypoints[segIndex]
        let end = demoWaypoints[segIndex + 1]

        let lat = start.latitude + (end.latitude - start.latitude) * t
        let lon = start.longitude + (end.longitude - start.longitude) * t

        // Vary speed realistically between 48 and 68 km/h to exercise both normal & overspeed warnings
        let simulatedSpeedKmh = Int((58.0 + 10.0 * sin(simProgress * 2.2)).rounded())
        let speedMetersPerSec = Double(simulatedSpeedKmh) / 3.6
        let bearing = Self.bearingDegrees(from: start, to: end)

        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            altitude: 15,
            horizontalAccuracy: 5,
            verticalAccuracy: 5,
            course: bearing,
            speed: speedMetersPerSec,
            timestamp: Date()
        )

        applyLocation(location, speedKmh: simulatedSpeedKmh, heading: bearing)
    }

    private func applyLocation(_ location: CLLocation, speedKmh: Int, heading: CLLocationDirection) {
        let state = AppState.shared
        state.currentLocation = location
        state.currentSpeedKmh = max(0, speedKmh)
        if heading >= 0 {
            state.currentHeading = heading
        }

        SpeedAlertEngine.shared.evaluate(location: location, speedKmh: state.currentSpeedKmh)
        RouteManager.shared.updateProgress(from: location)
        state.publishWidgetSnapshot()
        onLocationUpdate?(location, state.currentSpeedKmh)
    }

    private static func bearingDegrees(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let rad = atan2(y, x)
        return (rad * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            guard !AppState.shared.isSimulatingDrive else { return }
            let kmh = latest.speed >= 0 ? Int((latest.speed * 3.6).rounded()) : 0
            applyLocation(latest, speedKmh: kmh, heading: latest.course)
        }
    }
}
