import CarPlay
import CoreLocation
import Foundation
import MapKit

/// Calculates driving routes with MKDirections and keeps both iPhone & CarPlay map views synchronized.
@MainActor
final class RouteManager {
    static let shared = RouteManager()

    var onRouteUpdated: ((MKRoute?, POIItem?) -> Void)?

    private init() {}

    func calculateRoute(to destination: POIItem) async throws -> MKRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: AppState.shared.currentLocation.coordinate))
        request.destination = destination.toMKMapItem()
        request.transportType = .automobile
        request.requestsAlternateRoutes = false

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()
        guard let route = response.routes.first else {
            throw NSError(domain: "DriveGuardRoute", code: 404, userInfo: [NSLocalizedDescriptionKey: "找不到可行駛路線"])
        }

        let state = AppState.shared
        state.selectedDestination = destination
        state.activeRoute = route
        state.remainingDistanceMeters = route.distance
        state.remainingTimeSeconds = route.expectedTravelTime
        state.nextStepInstruction = route.steps.first(where: { !$0.instructions.isEmpty })?.instructions ?? "沿路線前往 \(destination.name)"
        onRouteUpdated?(route, destination)
        return route
    }

    func startNavigation(to destination: POIItem, route: MKRoute) {
        let state = AppState.shared
        state.selectedDestination = destination
        state.activeRoute = route
        state.isNavigating = true
        state.remainingDistanceMeters = route.distance
        state.remainingTimeSeconds = route.expectedTravelTime
        state.nextStepInstruction = route.steps.first(where: { !$0.instructions.isEmpty })?.instructions ?? "開始導航至 \(destination.name)"
        onRouteUpdated?(route, destination)

        if state.voiceAlertsEnabled {
            let mins = max(1, Int((route.expectedTravelTime / 60).rounded()))
            SpeedAlertEngine.shared.speak(text: "開始導航前往\(destination.name)，預計行車時間 \(mins) 分鐘。")
        }
    }

    func stopNavigation() {
        let state = AppState.shared
        state.isNavigating = false
        state.activeRoute = nil
        state.selectedDestination = nil
        state.nextStepInstruction = ""
        state.remainingDistanceMeters = 0
        state.remainingTimeSeconds = 0
        onRouteUpdated?(nil, nil)
    }

    func updateProgress(from location: CLLocation) {
        let state = AppState.shared
        guard state.isNavigating, let dest = state.selectedDestination else { return }

        let directMeters = location.distance(from: dest.location)
        state.remainingDistanceMeters = directMeters
        let speedMps = max(8.0, Double(max(state.currentSpeedKmh, 30)) / 3.6)
        state.remainingTimeSeconds = directMeters / speedMps

        if directMeters < 45 {
            if state.voiceAlertsEnabled {
                SpeedAlertEngine.shared.speak(text: "已抵達目的地\(dest.name)。")
            }
            stopNavigation()
        }
    }

    func makeCPTrip(for destination: POIItem, route: MKRoute) -> CPTrip {
        let originItem = MKMapItem(placemark: MKPlacemark(coordinate: AppState.shared.currentLocation.coordinate))
        originItem.name = "目前位置"
        let destItem = destination.toMKMapItem()

        let minutes = max(1, Int((route.expectedTravelTime / 60.0).rounded()))
        let kmText = String(format: "%.1f 公里", route.distance / 1000.0)

        let choice = CPRouteChoice(
            summaryVariants: ["最快路線 · \(minutes) 分鐘 (\(kmText))"],
            additionalInformationVariants: [destination.detailLine],
            selectionSummaryVariants: [destination.name]
        )
        choice.userInfo = route

        let trip = CPTrip(origin: originItem, destination: destItem, routeChoices: [choice])
        trip.userInfo = destination
        return trip
    }

    func makeTravelEstimates(distanceMeters: Double, timeRemaining: TimeInterval) -> CPTravelEstimates {
        let measurement: Measurement<UnitLength>
        if distanceMeters >= 1000 {
            measurement = Measurement(value: (distanceMeters / 1000.0 * 10).rounded() / 10, unit: .kilometers)
        } else {
            measurement = Measurement(value: distanceMeters.rounded(), unit: .meters)
        }
        return CPTravelEstimates(distanceRemaining: measurement, timeRemaining: max(30, timeRemaining))
    }
}
