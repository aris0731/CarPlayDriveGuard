import CoreLocation
import Foundation
import MapKit

/// Manages real GPS location updates and an optional simulated drive (follows active MKRoute if navigating!).
@MainActor
final class LocationManager: NSObject, ObservableObject {
    static let shared = LocationManager()

    private let clManager = CLLocationManager()
    private var simTimer: Timer?
    private var simProgress: Double = 0
    private var activeSimWaypoints: [CLLocationCoordinate2D] = []

    /// Default demo driving corridor: Civic Blvd -> Guangfu S Rd -> Keelung Rd -> Xinyi Plaza
    private let demoWaypoints: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: 25.0445, longitude: 121.5415),
        CLLocationCoordinate2D(latitude: 25.0447, longitude: 121.5488),
        CLLocationCoordinate2D(latitude: 25.0444, longitude: 121.5576),
        CLLocationCoordinate2D(latitude: 25.0412, longitude: 121.5646),
        CLLocationCoordinate2D(latitude: 25.0398, longitude: 121.5618),
        CLLocationCoordinate2D(latitude: 25.0341, longitude: 121.5665)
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
        clManager.startUpdatingHeading()
        clManager.requestLocation()
    }

    func requestImmediateGPSFix() {
        clManager.startUpdatingLocation()
        clManager.requestLocation()
    }

    func startSimulatedDrive() {
        stopSimulatedDrive()
        AppState.shared.isSimulatingDrive = true
        simProgress = 0
        activeSimWaypoints = extractActiveRouteWaypoints() ?? demoWaypoints

        simTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceSimulationStep()
            }
        }
    }

    func stopSimulatedDrive(preserveSpeech: Bool = false) {
        simTimer?.invalidate()
        simTimer = nil
        simProgress = 0
        activeSimWaypoints = []
        AppState.shared.isSimulatingDrive = false
        if !preserveSpeech {
            SpeedAlertEngine.shared.stopSpeaking()
        }
        clManager.requestLocation()
    }

    func toggleSimulatedDrive() {
        if AppState.shared.isSimulatingDrive {
            stopSimulatedDrive()
        } else {
            startSimulatedDrive()
        }
    }

    private func extractActiveRouteWaypoints() -> [CLLocationCoordinate2D]? {
        guard AppState.shared.isNavigating, let poly = AppState.shared.activeRoute?.polyline, poly.pointCount >= 2 else {
            return nil
        }
        let count = poly.pointCount
        let pts = poly.points()
        let strideStep = max(1, count / 40)
        var coords: [CLLocationCoordinate2D] = []
        var i = 0
        while i < count {
            coords.append(pts[i].coordinate)
            i += strideStep
        }
        if let last = coords.last,
           abs(last.latitude - pts[count - 1].coordinate.latitude) > 0.00001 ||
           abs(last.longitude - pts[count - 1].coordinate.longitude) > 0.00001 {
            coords.append(pts[count - 1].coordinate)
        }
        return coords.count >= 2 ? coords : nil
    }

    private func advanceSimulationStep() {
        guard AppState.shared.isSimulatingDrive else { return }

        // Refresh waypoints if navigation started after sim began
        if AppState.shared.isNavigating, activeSimWaypoints.count == demoWaypoints.count,
           let routePts = extractActiveRouteWaypoints() {
            activeSimWaypoints = routePts
            simProgress = 0
        }

        let waypoints = activeSimWaypoints.isEmpty ? demoWaypoints : activeSimWaypoints
        let totalSegments = waypoints.count - 1
        guard totalSegments > 0 else { return }

        let stepInc = max(0.06, Double(totalSegments) / 60.0)
        simProgress += stepInc
        if simProgress >= Double(totalSegments) {
            if AppState.shared.isNavigating {
                simProgress = Double(totalSegments) - 0.001
            } else {
                simProgress = 0
            }
        }

        let segIndex = min(Int(simProgress), totalSegments - 1)
        let t = simProgress - Double(segIndex)

        let start = waypoints[segIndex]
        let end = waypoints[segIndex + 1]

        let lat = start.latitude + (end.latitude - start.latitude) * t
        let lon = start.longitude + (end.longitude - start.longitude) * t

        let simulatedSpeedKmh = Int((58.0 + 10.0 * sin(simProgress * 1.8)).rounded())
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

        let frac = AppState.shared.isNavigating ? (simProgress / Double(totalSegments)) : nil
        applyLocation(location, speedKmh: simulatedSpeedKmh, heading: bearing, simulatedFraction: frac)
    }

    private func applyLocation(
        _ location: CLLocation,
        speedKmh: Int,
        heading: CLLocationDirection,
        simulatedFraction: Double? = nil
    ) {
        let state = AppState.shared
        state.currentLocation = location
        state.currentSpeedKmh = max(0, speedKmh)
        if heading >= 0 {
            state.currentHeading = heading
        }

        SpeedAlertEngine.shared.evaluate(location: location, speedKmh: state.currentSpeedKmh)
        RouteManager.shared.updateProgress(from: location, simulatedFraction: simulatedFraction)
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
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
            manager.requestLocation()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            guard !AppState.shared.isSimulatingDrive else { return }
            AppState.shared.hasRealGPSFix = true
            let kmh = latest.speed >= 0 ? Int((latest.speed * 3.6).rounded()) : 0
            applyLocation(latest, speedKmh: kmh, heading: latest.course >= 0 ? latest.course : AppState.shared.currentHeading)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Ignore transient CoreLocation lookup failures while waiting for GPS fix
    }
}
