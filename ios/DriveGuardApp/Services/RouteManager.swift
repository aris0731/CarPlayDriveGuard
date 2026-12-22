import CarPlay
import CoreLocation
import Foundation
import MapKit

/// Full traffic-aware routing engine backed by Apple MKDirections:
/// - Calculates up to 3 alternative traffic-aware routes honoring Avoid Highways / Avoid Tolls preferences
/// - Automatically reroutes (Auto-Reroute) if the driver deviates > 65m off the active route polyline
/// - Periodically re-evaluates live traffic every 3 minutes and suggests switching when a route saves >= 3 minutes
@MainActor
final class RouteManager {
    static let shared = RouteManager()

    var onRouteUpdated: ((MKRoute?, POIItem?) -> Void)?
    var onFasterRouteSuggested: ((FasterRouteSuggestion) -> Void)?

    private var consecutiveOffRouteTicks = 0
    private var lastRerouteAt: Date = .distantPast
    private var lastTrafficCheckAt: Date = .distantPast
    private var isCheckingTraffic = false

    private let offRouteThresholdMeters: CLLocationDistance = 65
    private let rerouteCooldownSeconds: TimeInterval = 15
    private let trafficCheckIntervalSeconds: TimeInterval = 180 // 3 minutes
    private let minSavedSecondsToSuggest: TimeInterval = 180    // 3 minutes faster

    private init() {}

    // MARK: - Multi-Route Calculation (Up to 3 Alternatives)

    func calculateRoutes(to destination: POIItem) async throws -> [MKRoute] {
        let state = AppState.shared
        state.lastRouteError = nil

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: state.currentLocation.coordinate))
        request.destination = destination.toMKMapItem()
        request.transportType = .automobile
        request.requestsAlternateRoutes = true
        request.highwayPreference = state.avoidHighways ? .avoid : .any
        request.tollPreference = state.avoidTolls ? .avoid : .any

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()
        let sorted = response.routes.sorted { $0.expectedTravelTime < $1.expectedTravelTime }
        let topRoutes = Array(sorted.prefix(3))
        guard let fastest = topRoutes.first else {
            throw NSError(domain: "BluebirdRoute", code: 404, userInfo: [NSLocalizedDescriptionKey: "找不到可行駛路線"])
        }

        state.selectedDestination = destination
        state.candidateRoutes = topRoutes
        state.selectedRouteIndex = 0
        state.activeRoute = fastest
        state.remainingDistanceMeters = fastest.distance
        state.remainingTimeSeconds = fastest.expectedTravelTime
        state.routeProgressFraction = 0
        syncStepInstructions(for: fastest, progressFraction: 0, destinationName: destination.name)
        onRouteUpdated?(fastest, destination)
        return topRoutes
    }

    func calculateRoute(to destination: POIItem) async throws -> MKRoute {
        let routes = try await calculateRoutes(to: destination)
        return routes[0]
    }

    func selectCandidateRoute(at index: Int) {
        let state = AppState.shared
        guard index >= 0, index < state.candidateRoutes.count, let dest = state.selectedDestination else { return }
        let chosen = state.candidateRoutes[index]
        state.selectedRouteIndex = index
        state.activeRoute = chosen
        state.remainingDistanceMeters = chosen.distance
        state.remainingTimeSeconds = chosen.expectedTravelTime
        syncStepInstructions(for: chosen, progressFraction: 0, destinationName: dest.name)
        onRouteUpdated?(chosen, dest)
    }

    // MARK: - Active Navigation Lifecycle

    func startNavigation(to destination: POIItem, route: MKRoute) {
        let state = AppState.shared
        state.selectedDestination = destination
        state.activeRoute = route
        state.isNavigating = true
        state.isRerouting = false
        state.fasterRouteSuggestion = nil
        state.remainingDistanceMeters = route.distance
        state.remainingTimeSeconds = route.expectedTravelTime
        state.routeProgressFraction = 0
        state.lastRouteError = nil
        consecutiveOffRouteTicks = 0
        lastRerouteAt = Date()
        lastTrafficCheckAt = Date()

        syncStepInstructions(for: route, progressFraction: 0, destinationName: destination.name)
        onRouteUpdated?(route, destination)

        if state.voiceAlertsEnabled {
            let mins = max(1, Int((route.expectedTravelTime / 60).rounded()))
            SpeedAlertEngine.shared.speak(text: "青鳥地圖開始導航，前往\(destination.name)，含即時路況預計 \(mins) 分鐘。")
        }
    }

    func acceptFasterRouteSuggestion() {
        let state = AppState.shared
        guard let suggestion = state.fasterRouteSuggestion, let dest = state.selectedDestination else { return }
        state.fasterRouteSuggestion = nil
        state.activeRoute = suggestion.route
        state.remainingDistanceMeters = suggestion.route.distance
        state.remainingTimeSeconds = suggestion.route.expectedTravelTime
        state.routeProgressFraction = 0
        consecutiveOffRouteTicks = 0
        lastTrafficCheckAt = Date()

        syncStepInstructions(for: suggestion.route, progressFraction: 0, destinationName: dest.name)
        onRouteUpdated?(suggestion.route, dest)

        if state.voiceAlertsEnabled {
            SpeedAlertEngine.shared.speak(text: "已為您切換至更省時路線，預計可節省 \(suggestion.savedMinutes) 分鐘。")
        }
    }

    func dismissFasterRouteSuggestion() {
        AppState.shared.fasterRouteSuggestion = nil
        lastTrafficCheckAt = Date()
    }

    func stopNavigation() {
        let state = AppState.shared
        state.isNavigating = false
        state.isRerouting = false
        state.fasterRouteSuggestion = nil
        state.candidateRoutes = []
        state.selectedRouteIndex = 0
        state.activeRoute = nil
        state.selectedDestination = nil
        state.nextStepInstruction = ""
        state.secondaryStepInstruction = ""
        state.currentStepDistanceMeters = 0
        state.remainingDistanceMeters = 0
        state.remainingTimeSeconds = 0
        state.routeProgressFraction = 0
        consecutiveOffRouteTicks = 0
        onRouteUpdated?(nil, nil)
    }

    // MARK: - Live Progress, Auto-Reroute & Periodic Traffic Avoidance

    func updateProgress(from location: CLLocation, simulatedFraction: Double? = nil) {
        let state = AppState.shared
        guard state.isNavigating, let dest = state.selectedDestination else { return }

        let totalDist = max(1.0, state.activeRoute?.distance ?? location.distance(from: dest.location))
        let directMeters = location.distance(from: dest.location)

        let fraction: Double
        if let simFrac = simulatedFraction {
            fraction = max(0, min(1, simFrac))
            state.remainingDistanceMeters = max(0, totalDist * (1.0 - fraction))
        } else {
            state.remainingDistanceMeters = directMeters
            fraction = max(0, min(1, 1.0 - (directMeters / totalDist)))
        }
        state.routeProgressFraction = fraction

        let speedMps = max(8.0, Double(max(state.currentSpeedKmh, 30)) / 3.6)
        state.remainingTimeSeconds = state.remainingDistanceMeters / speedMps

        if let route = state.activeRoute {
            syncStepInstructions(for: route, progressFraction: fraction, destinationName: dest.name)
        }

        if state.remainingDistanceMeters < 40 || directMeters < 40 {
            if state.voiceAlertsEnabled {
                SpeedAlertEngine.shared.speak(text: "已抵達目的地\(dest.name)，導航結束。")
            }
            stopNavigation()
            return
        }

        // 1. Auto-Reroute check during real driving (not simulated drive)
        if !state.isSimulatingDrive, state.autoRerouteEnabled, let route = state.activeRoute {
            let deviation = shortestDistanceMeters(from: location.coordinate, to: route.polyline)
            if deviation > offRouteThresholdMeters {
                consecutiveOffRouteTicks += 1
                if consecutiveOffRouteTicks >= 2,
                   !state.isRerouting,
                   Date().timeIntervalSince(lastRerouteAt) >= rerouteCooldownSeconds {
                    consecutiveOffRouteTicks = 0
                    Task { await performAutoReroute(to: dest) }
                }
            } else {
                consecutiveOffRouteTicks = 0
            }
        }

        // 2. Dynamic traffic avoidance check every 3 minutes when > 1.5 km from destination
        if state.dynamicTrafficCheckEnabled,
           !state.isRerouting,
           !isCheckingTraffic,
           state.remainingDistanceMeters > 1500,
           Date().timeIntervalSince(lastTrafficCheckAt) >= trafficCheckIntervalSeconds {
            lastTrafficCheckAt = Date()
            Task { await checkForFasterTrafficRoute(to: dest) }
        }
    }

    private func performAutoReroute(to destination: POIItem) async {
        let state = AppState.shared
        state.isRerouting = true
        lastRerouteAt = Date()
        defer { state.isRerouting = false }

        do {
            let routes = try await calculateRoutes(to: destination)
            guard let newBest = routes.first, state.isNavigating else { return }
            state.activeRoute = newBest
            state.fasterRouteSuggestion = nil
            state.remainingDistanceMeters = newBest.distance
            state.remainingTimeSeconds = newBest.expectedTravelTime
            state.routeProgressFraction = 0
            syncStepInstructions(for: newBest, progressFraction: 0, destinationName: destination.name)
            onRouteUpdated?(newBest, destination)

            if state.voiceAlertsEnabled {
                SpeedAlertEngine.shared.speak(text: "您已偏離路線，已為您重新規劃最佳路線。")
            }
        } catch {
            // Keep existing route if network temporarily drops
        }
    }

    private func checkForFasterTrafficRoute(to destination: POIItem) async {
        let state = AppState.shared
        isCheckingTraffic = true
        defer { isCheckingTraffic = false }

        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: state.currentLocation.coordinate))
        req.destination = destination.toMKMapItem()
        req.transportType = .automobile
        req.requestsAlternateRoutes = true
        req.highwayPreference = state.avoidHighways ? .avoid : .any
        req.tollPreference = state.avoidTolls ? .avoid : .any

        guard let response = try? await MKDirections(request: req).calculate(),
              let fastest = response.routes.min(by: { $0.expectedTravelTime < $1.expectedTravelTime }),
              state.isNavigating else {
            return
        }

        let timeSaved = state.remainingTimeSeconds - fastest.expectedTravelTime
        if timeSaved >= minSavedSecondsToSuggest {
            let savedMins = max(3, Int((timeSaved / 60.0).rounded()))
            let label = fastest.name.isEmpty ? "避塞更快路線" : "改走 \(fastest.name)"
            let suggestion = FasterRouteSuggestion(route: fastest, savedMinutes: savedMins, routeName: label)
            state.fasterRouteSuggestion = suggestion
            onFasterRouteSuggested?(suggestion)

            if state.voiceAlertsEnabled {
                SpeedAlertEngine.shared.speak(text: "前方路況變化，發現更省時路線，可節省約 \(savedMins) 分鐘，點擊即可切換。")
            }
        }
    }

    private func shortestDistanceMeters(from coord: CLLocationCoordinate2D, to polyline: MKPolyline) -> CLLocationDistance {
        let count = polyline.pointCount
        guard count > 0 else { return 0 }
        let pts = polyline.points()
        let target = MKMapPoint(coord)
        let strideStep = max(1, count / 180)
        var minMeters = CLLocationDistance.greatestFiniteMagnitude
        var i = 0
        while i < count {
            let d = target.distance(to: pts[i])
            if d < minMeters { minMeters = d }
            i += strideStep
        }
        let lastDist = target.distance(to: pts[count - 1])
        return min(minMeters, lastDist)
    }

    private func syncStepInstructions(for route: MKRoute, progressFraction: Double, destinationName: String) {
        let state = AppState.shared
        let steps = route.steps.filter { !$0.instructions.isEmpty }
        guard !steps.isEmpty else {
            state.nextStepInstruction = "沿路線前往 \(destinationName)"
            state.secondaryStepInstruction = "隨後抵達 \(destinationName)"
            state.currentStepDistanceMeters = state.remainingDistanceMeters
            return
        }

        let idx = min(steps.count - 1, Int(progressFraction * Double(steps.count)))
        let current = steps[idx]
        state.nextStepInstruction = current.instructions
        state.currentStepDistanceMeters = max(20, min(state.remainingDistanceMeters, current.distance))

        if idx + 1 < steps.count {
            state.secondaryStepInstruction = "隨後 \(steps[idx + 1].instructions)"
        } else {
            state.secondaryStepInstruction = "隨後抵達 \(destinationName)"
        }
    }

    // MARK: - CarPlay Multi-Route CPTrip Builder

    func makeCPTrip(for destination: POIItem, routes: [MKRoute]) -> CPTrip {
        let originItem = MKMapItem(placemark: MKPlacemark(coordinate: AppState.shared.currentLocation.coordinate))
        originItem.name = "目前位置"
        let destItem = destination.toMKMapItem()

        let choices: [CPRouteChoice] = routes.prefix(3).enumerated().map { idx, route in
            let minutes = max(1, Int((route.expectedTravelTime / 60.0).rounded()))
            let kmText = String(format: "%.1f 公里", route.distance / 1000.0)
            let tag = idx == 0 ? "最快路線" : "替代方案 \(idx + 1)"
            let roadName = route.name.isEmpty ? destination.detailLine : "經 \(route.name)"

            let choice = CPRouteChoice(
                summaryVariants: ["\(tag) · \(minutes) 分鐘 (\(kmText))", "\(minutes) 分 · \(kmText)"],
                additionalInformationVariants: [roadName],
                selectionSummaryVariants: [destination.name]
            )
            choice.userInfo = route
            return choice
        }

        let trip = CPTrip(origin: originItem, destination: destItem, routeChoices: choices)
        trip.userInfo = destination
        return trip
    }

    func makeCPTrip(for destination: POIItem, route: MKRoute) -> CPTrip {
        makeCPTrip(for: destination, routes: [route])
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
