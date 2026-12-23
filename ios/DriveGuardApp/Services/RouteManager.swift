import CarPlay
import CoreLocation
import Foundation
import MapKit
import UIKit

/// Normalized turn maneuver classification for dynamic icons, CarPlay CPLaneGuidance, and TTS.
enum TurnDirectionKind: Equatable {
    case straight
    case slightLeft
    case left
    case slightRight
    case right
    case uTurn
    case roundabout
    case ramp
    case arrive

    var sfSymbolName: String {
        switch self {
        case .straight: return "arrow.up"
        case .slightLeft: return "arrow.up.left"
        case .left: return "arrow.turn.up.left"
        case .slightRight: return "arrow.up.right"
        case .right: return "arrow.turn.up.right"
        case .uTurn: return "arrow.uturn.left"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .ramp: return "arrow.merge"
        case .arrive: return "flag.checkered"
        }
    }

    static func infer(from instruction: String) -> TurnDirectionKind {
        let lower = instruction.lowercased()
        if instruction.contains("抵達") || lower.contains("arrive") || lower.contains("destination") {
            return .arrive
        }
        if instruction.contains("迴轉") || instruction.contains("掉頭") || lower.contains("u-turn") || lower.contains("uturn") {
            return .uTurn
        }
        if instruction.contains("圓環") || lower.contains("roundabout") {
            return .roundabout
        }
        if instruction.contains("微左") || instruction.contains("靠左") || instruction.contains("偏左")
            || lower.contains("slight left") || lower.contains("keep left") {
            return .slightLeft
        }
        if instruction.contains("微右") || instruction.contains("靠右") || instruction.contains("偏右")
            || lower.contains("slight right") || lower.contains("keep right") {
            return .slightRight
        }
        if instruction.contains("左") || lower.contains("left") {
            return .left
        }
        if instruction.contains("右") || lower.contains("right") {
            return .right
        }
        if instruction.contains("匝道") || instruction.contains("交流道") || instruction.contains("併入")
            || lower.contains("ramp") || lower.contains("merge") || lower.contains("exit") {
            return .ramp
        }
        return .straight
    }
}

/// Indexed upcoming turn maneuver positioned along the active route polyline.
struct IndexedRouteStep: Equatable {
    let index: Int
    let instruction: String
    let direction: TurnDirectionKind
    let coordinate: CLLocationCoordinate2D
    let maneuverRouteMeters: CLLocationDistance
    let approachDistanceMeters: CLLocationDistance

    static func == (lhs: IndexedRouteStep, rhs: IndexedRouteStep) -> Bool {
        lhs.index == rhs.index && lhs.instruction == rhs.instruction
    }
}

private enum TurnAnnouncementStage: Hashable {
    case far500
    case mid200
    case now50
    case arrive150
}

/// Full traffic-aware routing engine backed by Apple MKDirections:
/// - Calculates up to 3 alternative traffic-aware routes honoring Avoid Highways / Avoid Tolls preferences
/// - Tracks exact GPS progress along route polyline & triggers 3-stage turn voice pre-announcements (500m / 200m / 50m)
/// - Automatically reroutes (Auto-Reroute) if the driver deviates > 65m off the active route polyline
/// - Periodically re-evaluates live traffic every 3 minutes and suggests switching when a route saves >= 3 minutes
@MainActor
final class RouteManager {
    static let shared = RouteManager()

    var onRouteUpdated: ((MKRoute?, POIItem?) -> Void)?
    var onFasterRouteSuggested: ((FasterRouteSuggestion) -> Void)?
    var onActiveStepChanged: ((IndexedRouteStep, IndexedRouteStep?, CLLocationDistance) -> Void)?

    private var consecutiveOffRouteTicks = 0
    private var lastRerouteAt: Date = .distantPast
    private var lastTrafficCheckAt: Date = .distantPast
    private var isCheckingTraffic = false

    // Polyline geometry & step tracking for real GPS turn-by-turn announcements
    private var routeMapPoints: [MKMapPoint] = []
    private var routeCumulativeMeters: [CLLocationDistance] = []
    private var totalRouteMeters: CLLocationDistance = 0
    private var indexedSteps: [IndexedRouteStep] = []
    private var activeStepIndex: Int = 0
    private var lastNotifiedStepIndex: Int = -1
    private var lastMatchedPolylineIndex: Int = 0
    private var announcedStagesByStep: [Int: Set<TurnAnnouncementStage>] = [:]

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
        prepareRouteGeometry(for: fastest, destinationName: destination.name)
        publishCurrentStepToState(traveledMeters: 0, location: state.currentLocation, destinationName: destination.name, allowSpeech: false)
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
        prepareRouteGeometry(for: chosen, destinationName: dest.name)
        publishCurrentStepToState(traveledMeters: 0, location: state.currentLocation, destinationName: dest.name, allowSpeech: false)
        onRouteUpdated?(chosen, dest)
    }

    // MARK: - Active Navigation Lifecycle

    func startNavigation(to destination: POIItem, route: MKRoute) {
        let state = AppState.shared
        state.selectedDestination = destination
        state.activeRoute = route
        state.isNavigating = true
        UIApplication.shared.isIdleTimerDisabled = true
        state.isRerouting = false
        state.fasterRouteSuggestion = nil
        state.remainingDistanceMeters = route.distance
        state.remainingTimeSeconds = route.expectedTravelTime
        state.routeProgressFraction = 0
        state.lastRouteError = nil
        consecutiveOffRouteTicks = 0
        lastRerouteAt = Date()
        lastTrafficCheckAt = Date()

        prepareRouteGeometry(for: route, destinationName: destination.name)
        publishCurrentStepToState(traveledMeters: 0, location: state.currentLocation, destinationName: destination.name, allowSpeech: false)
        onRouteUpdated?(route, destination)

        if state.voiceAlertsEnabled {
            let mins = max(1, Int((route.expectedTravelTime / 60).rounded()))
            let pack = state.voicePackStyle
            var firstSuffix: String? = nil
            if state.turnVoiceAlertsEnabled, let firstTurn = indexedSteps.first, firstTurn.direction != .arrive {
                let d = Int(firstTurn.maneuverRouteMeters.rounded())
                if d >= 50 && d <= 800 {
                    firstSuffix = pack.turnMidScript(
                        meters: roundMetersForSpeech(Double(d)),
                        instruction: cleanSpokenInstruction(firstTurn.instruction)
                    )
                }
            }
            let startSpeech = pack.startNavigationScript(
                destination: destination.name,
                minutes: mins,
                firstTurnSuffix: firstSuffix
            )
            SpeedAlertEngine.shared.speak(text: startSpeech, interrupt: true, category: .turnGuidance, customCueSlot: .start)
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

        prepareRouteGeometry(for: suggestion.route, destinationName: dest.name)
        publishCurrentStepToState(traveledMeters: 0, location: state.currentLocation, destinationName: dest.name, allowSpeech: false)
        onRouteUpdated?(suggestion.route, dest)

        if state.voiceAlertsEnabled {
            SpeedAlertEngine.shared.speak(text: "已為您切換至更省時路線，預計可節省 \(suggestion.savedMinutes) 分鐘。", interrupt: true)
        }
    }

    func dismissFasterRouteSuggestion() {
        AppState.shared.fasterRouteSuggestion = nil
        lastTrafficCheckAt = Date()
    }

    func stopNavigation() {
        stopNavigationWithoutStoppingArrivalSpeech(preserveSpeech: false)
        SpeedAlertEngine.shared.stopSpeaking()
    }

    private func stopNavigationWithoutStoppingArrivalSpeech(preserveSpeech: Bool = true) {
        let state = AppState.shared
        if state.isSimulatingDrive {
            LocationManager.shared.stopSimulatedDrive(preserveSpeech: preserveSpeech)
        }
        UIApplication.shared.isIdleTimerDisabled = false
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
        resetStepTracking()
        onRouteUpdated?(nil, nil)
    }

    // MARK: - Live Progress, GPS Turn Pre-Announcements, Auto-Reroute & Traffic Avoidance

    func updateProgress(from location: CLLocation, simulatedFraction: Double? = nil) {
        let state = AppState.shared
        guard state.isNavigating, let dest = state.selectedDestination else { return }

        if routeMapPoints.isEmpty, let active = state.activeRoute {
            prepareRouteGeometry(for: active, destinationName: dest.name)
        }

        let effectiveTotal = max(1.0, totalRouteMeters > 1 ? totalRouteMeters : (state.activeRoute?.distance ?? location.distance(from: dest.location)))
        let directMeters = location.distance(from: dest.location)

        let traveledMeters: CLLocationDistance
        if let simFrac = simulatedFraction {
            let clamped = max(0, min(1, simFrac))
            traveledMeters = effectiveTotal * clamped
            state.routeProgressFraction = clamped
            state.remainingDistanceMeters = max(0, effectiveTotal - traveledMeters)
        } else if !routeMapPoints.isEmpty {
            let matched = projectAlongRoute(coordinate: location.coordinate)
            traveledMeters = matched.traveledMeters
            let rem = max(0, effectiveTotal - traveledMeters)
            state.remainingDistanceMeters = rem
            state.routeProgressFraction = max(0, min(1, traveledMeters / effectiveTotal))
        } else {
            state.remainingDistanceMeters = directMeters
            let frac = max(0, min(1, 1.0 - (directMeters / effectiveTotal)))
            state.routeProgressFraction = frac
            traveledMeters = effectiveTotal * frac
        }

        let speedMps = max(8.0, Double(max(state.currentSpeedKmh, 30)) / 3.6)
        state.remainingTimeSeconds = state.remainingDistanceMeters / speedMps

        publishCurrentStepToState(
            traveledMeters: traveledMeters,
            location: location,
            destinationName: dest.name,
            allowSpeech: true
        )

        if state.remainingDistanceMeters < 38 || directMeters < 38 {
            if state.voiceAlertsEnabled {
                let msg = state.voicePackStyle.arrivedScript(destination: dest.name)
                SpeedAlertEngine.shared.speak(text: msg, interrupt: true, category: .roadAlert, customCueSlot: .arrived)
            }
            stopNavigationWithoutStoppingArrivalSpeech()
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

    // MARK: - Geometric Step Indexing & 3-Stage Turn Pre-Announcements

    private func resetStepTracking() {
        routeMapPoints = []
        routeCumulativeMeters = []
        totalRouteMeters = 0
        indexedSteps = []
        activeStepIndex = 0
        lastNotifiedStepIndex = -1
        lastMatchedPolylineIndex = 0
        announcedStagesByStep = [:]
    }

    private func prepareRouteGeometry(for route: MKRoute, destinationName: String) {
        resetStepTracking()

        let poly = route.polyline
        let count = poly.pointCount
        guard count >= 2 else {
            totalRouteMeters = route.distance
            return
        }

        let ptr = poly.points()
        var pts: [MKMapPoint] = []
        pts.reserveCapacity(count)
        var cum: [CLLocationDistance] = []
        cum.reserveCapacity(count)

        var running: CLLocationDistance = 0
        for i in 0..<count {
            let p = ptr[i]
            pts.append(p)
            if i > 0 {
                running += pts[i - 1].distance(to: p)
            }
            cum.append(running)
        }

        self.routeMapPoints = pts
        self.routeCumulativeMeters = cum
        self.totalRouteMeters = max(route.distance, running)

        // Map each MKRoute.Step maneuver coordinate forward along the route polyline
        var rawNodes: [IndexedRouteStep] = []
        var searchCursor = 0
        var prevManeuverDist: CLLocationDistance = 0

        for step in route.steps {
            let text = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            let stepPt: MKMapPoint
            if step.polyline.pointCount > 0 {
                stepPt = step.polyline.points()[0]
            } else {
                stepPt = pts[min(searchCursor, pts.count - 1)]
            }

            let matchedIdx = findNearestPointIndex(to: stepPt, startingAt: searchCursor)
            searchCursor = matchedIdx
            let routeMeters = cum[matchedIdx]
            let approach = max(0, routeMeters - prevManeuverDist)
            prevManeuverDist = routeMeters

            rawNodes.append(
                IndexedRouteStep(
                    index: rawNodes.count,
                    instruction: text,
                    direction: TurnDirectionKind.infer(from: text),
                    coordinate: stepPt.coordinate,
                    maneuverRouteMeters: routeMeters,
                    approachDistanceMeters: approach
                )
            )
        }

        // Skip trivial 0m departure step when subsequent real turns exist so HUD counts down to first intersection
        if rawNodes.count > 1, rawNodes[0].maneuverRouteMeters < 18, rawNodes[0].direction == .straight {
            rawNodes.removeFirst()
        }

        // Ensure a final arrival marker exists at route end
        if let lastCoord = pts.last?.coordinate {
            let needsArrival = rawNodes.last.map { $0.direction != .arrive && (totalRouteMeters - $0.maneuverRouteMeters) > 35 } ?? true
            if needsArrival {
                let prevDist = rawNodes.last?.maneuverRouteMeters ?? 0
                rawNodes.append(
                    IndexedRouteStep(
                        index: rawNodes.count,
                        instruction: "抵達目的地 \(destinationName)",
                        direction: .arrive,
                        coordinate: lastCoord,
                        maneuverRouteMeters: totalRouteMeters,
                        approachDistanceMeters: max(0, totalRouteMeters - prevDist)
                    )
                )
            }
        }

        // Re-index cleanly
        self.indexedSteps = rawNodes.enumerated().map { idx, n in
            IndexedRouteStep(
                index: idx,
                instruction: n.instruction,
                direction: n.direction,
                coordinate: n.coordinate,
                maneuverRouteMeters: n.maneuverRouteMeters,
                approachDistanceMeters: n.approachDistanceMeters
            )
        }
    }

    private func findNearestPointIndex(to target: MKMapPoint, startingAt startIdx: Int) -> Int {
        guard !routeMapPoints.isEmpty else { return 0 }
        let clampedStart = max(0, min(startIdx, routeMapPoints.count - 1))
        var bestIdx = clampedStart
        var bestDist = CLLocationDistance.greatestFiniteMagnitude
        for i in clampedStart..<routeMapPoints.count {
            let d = routeMapPoints[i].distance(to: target)
            if d < bestDist {
                bestDist = d
                bestIdx = i
                if d < 6 { break }
            }
        }
        return bestIdx
    }

    private func projectAlongRoute(coordinate: CLLocationCoordinate2D) -> (traveledMeters: CLLocationDistance, distanceToRoute: CLLocationDistance) {
        let target = MKMapPoint(coordinate)
        let count = routeMapPoints.count
        guard count > 0 else { return (0, 0) }

        // Local monotonic window first for O(1) fast tracking & no backwards jump on loops
        let lo = max(0, lastMatchedPolylineIndex - 4)
        let hi = min(count - 1, lastMatchedPolylineIndex + 90)
        var bestIdx = lo
        var bestDist = CLLocationDistance.greatestFiniteMagnitude
        for i in lo...hi {
            let d = routeMapPoints[i].distance(to: target)
            if d < bestDist {
                bestDist = d
                bestIdx = i
            }
        }

        // Fallback to full scan if vehicle jumped far (e.g. simulator teleport or GPS gap)
        if bestDist > 85 {
            for i in 0..<count {
                let d = routeMapPoints[i].distance(to: target)
                if d < bestDist {
                    bestDist = d
                    bestIdx = i
                }
            }
        }

        lastMatchedPolylineIndex = bestIdx
        return (routeCumulativeMeters[bestIdx], bestDist)
    }

    private func publishCurrentStepToState(
        traveledMeters: CLLocationDistance,
        location: CLLocation,
        destinationName: String,
        allowSpeech: Bool
    ) {
        let state = AppState.shared
        guard !indexedSteps.isEmpty else {
            state.nextStepInstruction = "沿路線前往 \(destinationName)"
            state.secondaryStepInstruction = "隨後抵達 \(destinationName)"
            state.currentStepDistanceMeters = state.remainingDistanceMeters
            return
        }

        // Advance activeStepIndex as driver passes each maneuver intersection
        while activeStepIndex < indexedSteps.count - 1 {
            let cur = indexedSteps[activeStepIndex]
            let alongRemaining = cur.maneuverRouteMeters - traveledMeters
            let directToTurn = location.distance(
                from: CLLocation(latitude: cur.coordinate.latitude, longitude: cur.coordinate.longitude)
            )
            if alongRemaining < -15 || (!state.isSimulatingDrive && alongRemaining < 22 && directToTurn < 20) {
                activeStepIndex += 1
            } else {
                break
            }
        }

        let current = indexedSteps[activeStepIndex]
        let nextStep = (activeStepIndex + 1 < indexedSteps.count) ? indexedSteps[activeStepIndex + 1] : nil

        let alongRemaining = max(0, current.maneuverRouteMeters - traveledMeters)
        let directToTurn = location.distance(
            from: CLLocation(latitude: current.coordinate.latitude, longitude: current.coordinate.longitude)
        )
        let distanceToTurn: CLLocationDistance
        if !state.isSimulatingDrive && alongRemaining < 90 {
            distanceToTurn = max(0, min(alongRemaining, directToTurn))
        } else {
            distanceToTurn = alongRemaining
        }

        state.nextStepInstruction = current.instruction
        state.currentStepDistanceMeters = distanceToTurn
        if let next = nextStep {
            state.secondaryStepInstruction = "隨後 \(next.instruction)"
        } else {
            state.secondaryStepInstruction = "隨後抵達 \(destinationName)"
        }

        if activeStepIndex != lastNotifiedStepIndex {
            lastNotifiedStepIndex = activeStepIndex
            onActiveStepChanged?(current, nextStep, distanceToTurn)
        }

        if allowSpeech && state.voiceAlertsEnabled && state.turnVoiceAlertsEnabled {
            evaluateTurnVoicePreAnnouncement(current: current, nextStep: nextStep, distanceToTurn: distanceToTurn)
        }
    }

    private func evaluateTurnVoicePreAnnouncement(
        current: IndexedRouteStep,
        nextStep: IndexedRouteStep?,
        distanceToTurn: CLLocationDistance
    ) {
        let pack = AppState.shared.voicePackStyle
        var spoken = announcedStagesByStep[current.index] ?? []
        let spokenAction = cleanSpokenInstruction(current.instruction)

        // Arrival pre-announcement at 150m
        if current.direction == .arrive {
            if distanceToTurn <= 160 && distanceToTurn >= 55 && !spoken.contains(.arrive150) {
                spoken.insert(.arrive150)
                announcedStagesByStep[current.index] = spoken
                let d = roundMetersForSpeech(distanceToTurn)
                let destName = AppState.shared.selectedDestination?.name ?? spokenAction
                SpeedAlertEngine.shared.speak(
                    text: pack.arriveSoonScript(meters: d, destination: destName),
                    interrupt: false,
                    category: .roadAlert
                )
            }
            return
        }

        // Stage 3: Imminent Turn (~50m) — highest priority, chains immediate following turn if <= 160m away
        if distanceToTurn <= 68 && distanceToTurn >= 8 {
            if !spoken.contains(.now50) {
                spoken.formUnion([.far500, .mid200, .now50])
                announcedStagesByStep[current.index] = spoken
                let immediateNext: String?
                if let next = nextStep,
                   next.direction != .arrive,
                   (next.maneuverRouteMeters - current.maneuverRouteMeters) <= 160 {
                    immediateNext = cleanSpokenInstruction(next.instruction)
                } else {
                    immediateNext = nil
                }
                let msg = pack.turnNowScript(instruction: spokenAction, immediateNext: immediateNext)
                SpeedAlertEngine.shared.speak(
                    text: msg,
                    interrupt: true,
                    category: .turnGuidance,
                    playChime: AppState.shared.chimeBeforeAlert,
                    customCueSlot: .turn50
                )
            }
            return
        }

        // Stage 2: Lane Preparation (~200m)
        if distanceToTurn <= 220 && distanceToTurn > 68 {
            if !spoken.contains(.mid200) {
                spoken.formUnion([.far500, .mid200])
                announcedStagesByStep[current.index] = spoken
                let d = roundMetersForSpeech(distanceToTurn)
                SpeedAlertEngine.shared.speak(
                    text: pack.turnMidScript(meters: d, instruction: spokenAction),
                    interrupt: false,
                    category: .turnGuidance,
                    customCueSlot: .turn200
                )
            }
            return
        }

        // Stage 1: Early Warning (~500m) for long approaches, ramps, or faster driving speeds
        if distanceToTurn <= 530 && distanceToTurn > 260 {
            let shouldAnnounceFar = current.approachDistanceMeters >= 340
                || AppState.shared.currentSpeedKmh >= 48
                || current.direction == .ramp
            if shouldAnnounceFar && !spoken.contains(.far500) {
                spoken.insert(.far500)
                announcedStagesByStep[current.index] = spoken
                let d = roundMetersForSpeech(distanceToTurn)
                SpeedAlertEngine.shared.speak(
                    text: pack.turnFarScript(meters: d, instruction: spokenAction),
                    interrupt: false,
                    category: .turnGuidance,
                    customCueSlot: .turn500
                )
            }
        }
    }

    private func roundMetersForSpeech(_ meters: CLLocationDistance) -> Int {
        if meters >= 430 { return 500 }
        if meters >= 340 { return 400 }
        if meters >= 250 { return 300 }
        if meters >= 170 { return 200 }
        if meters >= 120 { return 150 }
        if meters >= 75 { return 100 }
        return 50
    }

    private func cleanSpokenInstruction(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "沿路線行駛" : trimmed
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
            prepareRouteGeometry(for: newBest, destinationName: destination.name)
            publishCurrentStepToState(traveledMeters: 0, location: state.currentLocation, destinationName: destination.name, allowSpeech: false)
            onRouteUpdated?(newBest, destination)

            if state.voiceAlertsEnabled {
                SpeedAlertEngine.shared.speak(text: state.voicePackStyle.rerouteScript(), interrupt: true, category: .roadAlert, customCueSlot: .reroute)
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
                SpeedAlertEngine.shared.speak(text: state.voicePackStyle.fasterRouteScript(savedMinutes: savedMins), interrupt: false)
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
