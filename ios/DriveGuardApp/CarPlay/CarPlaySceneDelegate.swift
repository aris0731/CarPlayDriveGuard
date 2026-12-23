import CarPlay
import MapKit
import UIKit

/// Main CarPlay entry point for Navigation (`com.apple.developer.carplay-maps`).
@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var carWindow: CPWindow?
    private var mapViewController: CarPlayMapViewController?
    private var rootMapTemplate: CPMapTemplate?
    private var navigationSession: CPNavigationSession?
    private var activeTrip: CPTrip?
    private var activeManeuver: CPManeuver?
    private var searchResults: [POIItem] = []

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController,
        to window: CPWindow
    ) {
        self.interfaceController = interfaceController
        self.carWindow = window

        if AppState.shared.allPOIs.isEmpty {
            AppState.shared.allPOIs = POIRepository.shared.loadDefaultTaiwanData()
        }

        // Attach MapKit canvas to CarPlay's CPWindow
        let mapVC = CarPlayMapViewController()
        self.mapViewController = mapVC
        window.rootViewController = mapVC

        // Configure Root CPMapTemplate (mandatory root for Navigation entitlement)
        // Amap-style emerald guidance banner + auto-hide navbar for compact screens (e.g. 2019 Volvo XC60 Sensus)
        let mapTemplate = CPMapTemplate()
        mapTemplate.mapDelegate = self
        mapTemplate.guidanceBackgroundColor = UIColor(red: 0.0, green: 0.55, blue: 0.30, alpha: 1.0)
        mapTemplate.automaticallyHidesNavigationBar = true
        mapTemplate.hidesButtonsWithNavigationBar = false
        self.rootMapTemplate = mapTemplate

        configureMapTemplateButtons(mapTemplate)
        bindServices()

        interfaceController.setRootTemplate(mapTemplate, animated: true, completion: nil)
        LocationManager.shared.requestPermissionAndStart()
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnect interfaceController: CPInterfaceController,
        from window: CPWindow
    ) {
        SpeedAlertEngine.shared.stopSpeaking()
        navigationSession?.cancelTrip()
        navigationSession = nil
        self.interfaceController = nil
        self.carWindow = nil
        self.mapViewController = nil
        self.rootMapTemplate = nil
    }

    // MARK: - Buttons & Overlays

    private func configureMapTemplateButtons(_ mapTemplate: CPMapTemplate) {
        let menuButton = CPBarButton(title: "順路搜") { [weak self] _ in
            self?.presentCategoryGrid()
        }

        let searchButton = CPBarButton(title: "搜尋") { [weak self] _ in
            self?.presentSearchTemplate()
        }

        let voiceTitle: String
        switch AppState.shared.guidanceVerbosityMode {
        case .detailed: voiceTitle = "🔊 聲音"
        case .alertsOnly: voiceTitle = "🔔 僅警示"
        case .muted: voiceTitle = "🔇 靜音"
        }
        let voiceButton = CPBarButton(title: voiceTitle) { [weak self] _ in
            self?.presentVoicePackList()
        }

        let simButton = CPBarButton(title: AppState.shared.isSimulatingDrive ? "停模擬" : "模擬行駛") { [weak self] _ in
            LocationManager.shared.toggleSimulatedDrive()
            if let template = self?.rootMapTemplate {
                self?.configureMapTemplateButtons(template)
            }
        }

        mapTemplate.leadingNavigationBarButtons = [menuButton, searchButton]
        mapTemplate.trailingNavigationBarButtons = [voiceButton, simButton]

        let overviewBtn = CPMapButton { [weak self] _ in
            self?.mapViewController?.toggleRouteOverview()
        }
        overviewBtn.image = CarPlayTemplateBuilder.symbolImage("map.fill", tint: .systemGreen)

        let recenterBtn = CPMapButton { [weak self] _ in
            self?.mapViewController?.recenterOnVehicle()
        }
        recenterBtn.image = CarPlayTemplateBuilder.symbolImage("location.north.fill", tint: .systemCyan)

        let zoomInBtn = CPMapButton { [weak self] _ in
            self?.mapViewController?.zoom(by: 0.6)
        }
        zoomInBtn.image = CarPlayTemplateBuilder.symbolImage("plus.magnifyingglass", tint: .white)

        let zoomOutBtn = CPMapButton { [weak self] _ in
            self?.mapViewController?.zoom(by: 1.6)
        }
        zoomOutBtn.image = CarPlayTemplateBuilder.symbolImage("minus.magnifyingglass", tint: .white)

        mapTemplate.mapButtons = [recenterBtn, overviewBtn, zoomInBtn, zoomOutBtn]
    }

    private func bindServices() {
        LocationManager.shared.onLocationUpdate = { [weak self] location, _ in
            self?.mapViewController?.updateVehicleLocation(location)
            self?.mapViewController?.reloadPOIs()
            self?.updateLiveNavigationEstimates()
        }

        SpeedAlertEngine.shared.onAlertChanged = { [weak self] alert in
            guard let self, let mapTemplate = self.rootMapTemplate else { return }
            if let alert {
                let cpAlert = CarPlayTemplateBuilder.makeNavigationAlert(
                    for: alert,
                    onDismiss: { mapTemplate.dismissNavigationAlert(animated: true) { _ in } },
                    onMuteToggle: {
                        AppState.shared.voiceAlertsEnabled.toggle()
                        mapTemplate.dismissNavigationAlert(animated: true) { _ in }
                    }
                )
                mapTemplate.present(navigationAlert: cpAlert, animated: true)
            } else {
                mapTemplate.dismissNavigationAlert(animated: true) { _ in }
            }
        }

        RouteManager.shared.onRouteUpdated = { [weak self] route, _ in
            self?.mapViewController?.displayRoute(route)
        }

        RouteManager.shared.onActiveStepChanged = { [weak self] currentStep, nextStep, distanceToTurn in
            self?.applyActiveManeuver(currentStep: currentStep, nextStep: nextStep, distanceToTurn: distanceToTurn)
        }

        RouteManager.shared.onFasterRouteSuggested = { [weak self] suggestion in
            guard let self, let mapTemplate = self.rootMapTemplate else { return }
            let switchAction = CPAlertAction(title: "切換路線", style: .default) { _ in
                RouteManager.shared.acceptFasterRouteSuggestion()
                mapTemplate.dismissNavigationAlert(animated: true) { _ in }
            }
            let keepAction = CPAlertAction(title: "維持原線", style: .cancel) { _ in
                RouteManager.shared.dismissFasterRouteSuggestion()
                mapTemplate.dismissNavigationAlert(animated: true) { _ in }
            }
            let cpAlert = CPNavigationAlert(
                titleVariants: ["發現更快路線！省 \(suggestion.savedMinutes) 分鐘", "省 \(suggestion.savedMinutes) 分鐘"],
                subtitleVariants: [suggestion.routeName],
                image: CarPlayTemplateBuilder.symbolImage("arrow.triangle.branch", tint: .systemGreen),
                primaryAction: switchAction,
                secondaryAction: keepAction,
                duration: 12.0
            )
            mapTemplate.present(navigationAlert: cpAlert, animated: true)
        }
    }

    // MARK: - Template Navigation

    private func presentCategoryGrid() {
        let grid = CarPlayTemplateBuilder.makeCategoryGridTemplate(
            onSelectCategory: { [weak self] category in
                self?.presentPOIList(for: category)
            },
            onSelectHome: { [weak self] in
                if let home = AppState.shared.homePlace {
                    self?.handleSelectedPOI(home)
                } else {
                    self?.presentFavoritesList()
                }
            },
            onSelectWork: { [weak self] in
                if let work = AppState.shared.workPlace {
                    self?.handleSelectedPOI(work)
                } else {
                    self?.presentFavoritesList()
                }
            },
            onSelectFavorites: { [weak self] in
                self?.presentFavoritesList()
            },
            onToggleSimDrive: { [weak self] in
                LocationManager.shared.toggleSimulatedDrive()
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
                if let template = self?.rootMapTemplate {
                    self?.configureMapTemplateButtons(template)
                }
            }
        )
        interfaceController?.pushTemplate(grid, animated: true, completion: nil)
    }

    private func presentFavoritesList() {
        let list = CarPlayTemplateBuilder.makeFavoritesListTemplate { [weak self] poi in
            self?.handleSelectedPOI(poi)
        }
        interfaceController?.pushTemplate(list, animated: true, completion: nil)
    }

    private func presentVoicePackList() {
        let list = CarPlayTemplateBuilder.makeVoicePackListTemplate(
            onSelectVerbosity: { [weak self] mode in
                AppState.shared.guidanceVerbosityMode = mode
                if let template = self?.rootMapTemplate {
                    self?.configureMapTemplateButtons(template)
                }
                if mode != .muted {
                    SpeedAlertEngine.shared.speak(
                        text: "已切換為\(mode == .detailed ? "完整詳細播報" : "僅警示模式")。",
                        interrupt: true,
                        category: .systemPreview
                    )
                }
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
            },
            onSelectOutputRoute: { [weak self] route in
                AppState.shared.audioOutputRouteMode = route
                SpeedAlertEngine.shared.applyCurrentAudioSessionConfiguration()
                SpeedAlertEngine.shared.speak(
                    text: "音訊已切換為\(route.shortTitle)。",
                    interrupt: true,
                    category: .systemPreview
                )
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
            },
            onSelectPack: { [weak self] pack in
                AppState.shared.voicePackStyle = pack
                if AppState.shared.guidanceVerbosityMode == .muted {
                    AppState.shared.guidanceVerbosityMode = .detailed
                }
                if let template = self?.rootMapTemplate {
                    self?.configureMapTemplateButtons(template)
                }
                SpeedAlertEngine.shared.previewVoicePack(pack)
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
            }
        )
        interfaceController?.pushTemplate(list, animated: true, completion: nil)
    }

    private func presentPOIList(for category: POICategory) {
        let listTemplate = CarPlayTemplateBuilder.makePOIListTemplate(for: category) { [weak self] poi in
            self?.handleSelectedPOI(poi)
        }
        interfaceController?.pushTemplate(listTemplate, animated: true, completion: nil)
    }

    private func presentSearchTemplate() {
        let searchTemplate = CPSearchTemplate()
        searchTemplate.delegate = self
        interfaceController?.pushTemplate(searchTemplate, animated: true, completion: nil)
    }

    private func handleSelectedPOI(_ poi: POIItem) {
        interfaceController?.popToRootTemplate(animated: true, completion: nil)
        mapViewController?.focus(on: poi)

        // For speed cameras or traffic incidents, simply focus map and display alert preview
        if poi.category == .speedCamera || poi.category == .trafficIncident {
            let meters = Int(poi.distance(from: AppState.shared.currentLocation).rounded())
            let previewAlert = ActiveRoadAlert(id: poi.id, poi: poi, distanceMeters: meters, isOverspeeding: false)
            let cpAlert = CarPlayTemplateBuilder.makeNavigationAlert(
                for: previewAlert,
                onDismiss: { [weak self] in self?.rootMapTemplate?.dismissNavigationAlert(animated: true) { _ in } },
                onMuteToggle: { AppState.shared.voiceAlertsEnabled.toggle() }
            )
            rootMapTemplate?.present(navigationAlert: cpAlert, animated: true)
            return
        }

        // For parking / EV charging / gas stations / destinations, calculate up to 3 traffic-aware routes
        Task {
            do {
                let routes = try await RouteManager.shared.calculateRoutes(to: poi)
                let trip = RouteManager.shared.makeCPTrip(for: poi, routes: routes)
                let textConfig = CPTripPreviewTextConfiguration(
                    startButtonTitle: "開始導航",
                    additionalRoutesButtonTitle: routes.count > 1 ? "其他路線 (\(routes.count))" : nil,
                    overviewButtonTitle: "路線總覽"
                )
                rootMapTemplate?.showTripPreviews([trip], textConfiguration: textConfig)
            } catch {
                let alert = CPAlertTemplate(titleVariants: ["無法規劃路線：\(error.localizedDescription)"], actions: [
                    CPAlertAction(title: "確定", style: .default) { [weak self] _ in
                        self?.interfaceController?.dismissTemplate(animated: true, completion: nil)
                    }
                ])
                interfaceController?.presentTemplate(alert, animated: true, completion: nil)
            }
        }
    }

    private func updateLiveNavigationEstimates() {
        guard let session = navigationSession,
              let trip = activeTrip,
              let maneuver = activeManeuver,
              AppState.shared.isNavigating else {
            return
        }

        let stepDist = max(10, AppState.shared.currentStepDistanceMeters)
        let speedMps = max(8.0, Double(max(AppState.shared.currentSpeedKmh, 30)) / 3.6)
        let stepEstimates = RouteManager.shared.makeTravelEstimates(
            distanceMeters: stepDist,
            timeRemaining: max(10, stepDist / speedMps)
        )
        session.updateEstimates(stepEstimates, for: maneuver)

        let tripEstimates = RouteManager.shared.makeTravelEstimates(
            distanceMeters: AppState.shared.remainingDistanceMeters,
            timeRemaining: AppState.shared.remainingTimeSeconds
        )
        rootMapTemplate?.updateEstimates(tripEstimates, for: trip)
    }

    private func applyActiveManeuver(
        currentStep: IndexedRouteStep,
        nextStep: IndexedRouteStep?,
        distanceToTurn: CLLocationDistance
    ) {
        guard let session = navigationSession else { return }

        let primaryManeuver = CPManeuver()
        primaryManeuver.instructionVariants = [
            currentStep.instruction,
            "前方 \(Int(max(10, distanceToTurn).rounded())) 公尺"
        ]
        primaryManeuver.initialTravelEstimates = RouteManager.shared.makeTravelEstimates(
            distanceMeters: max(10, distanceToTurn),
            timeRemaining: max(15, distanceToTurn / 10.0)
        )
        primaryManeuver.symbolImage = CarPlayTemplateBuilder.symbolImage(currentStep.direction.sfSymbolName, tint: .white)
        self.activeManeuver = primaryManeuver

        var upcoming: [CPManeuver] = [primaryManeuver]
        if let next = nextStep {
            let secondary = CPManeuver()
            secondary.instructionVariants = ["隨後 \(next.instruction)", next.instruction]
            secondary.initialTravelEstimates = RouteManager.shared.makeTravelEstimates(
                distanceMeters: max(20, next.approachDistanceMeters),
                timeRemaining: max(20, next.approachDistanceMeters / 10.0)
            )
            secondary.symbolImage = CarPlayTemplateBuilder.symbolImage(next.direction.sfSymbolName, tint: .white)
            upcoming.append(secondary)
        }

        if #available(iOS 18.0, *) {
            let guidance = makeDynamicLaneGuidance(for: currentStep.direction)
            session.add([guidance])
            session.currentLaneGuidance = guidance
        }

        session.upcomingManeuvers = upcoming
    }

    @available(iOS 18.0, *)
    private func makeDynamicLaneGuidance(for direction: TurnDirectionKind) -> CPLaneGuidance {
        let isLeft = (direction == .left || direction == .slightLeft || direction == .uTurn)
        let isRight = (direction == .right || direction == .slightRight || direction == .ramp)

        let leftLane = isLeft
            ? CPLane(angles: [Measurement(value: -90, unit: .degrees)], highlightedAngle: Measurement(value: -90, unit: .degrees), isPreferred: true)
            : CPLane(angles: [Measurement(value: -90, unit: .degrees)])

        let midLane = (!isLeft && !isRight)
            ? CPLane(angles: [Measurement(value: 0, unit: .degrees)], highlightedAngle: Measurement(value: 0, unit: .degrees), isPreferred: true)
            : CPLane(angles: [Measurement(value: 0, unit: .degrees)])

        let rightLane = isRight
            ? CPLane(angles: [Measurement(value: 0, unit: .degrees), Measurement(value: 90, unit: .degrees)], highlightedAngle: Measurement(value: 90, unit: .degrees), isPreferred: true)
            : CPLane(angles: [Measurement(value: 90, unit: .degrees)])

        let guidance = CPLaneGuidance()
        guidance.lanes = [leftLane, midLane, rightLane]
        if isLeft {
            guidance.instructionVariants = ["靠左側車道行駛", "靠左"]
        } else if isRight {
            guidance.instructionVariants = ["靠右側車道行駛", "靠右"]
        } else {
            guidance.instructionVariants = ["沿中間車道直行", "直行"]
        }
        return guidance
    }
}

// MARK: - CPMapTemplateDelegate

extension CarPlaySceneDelegate: CPMapTemplateDelegate {
    func mapTemplate(_ mapTemplate: CPMapTemplate, selectedPreviewFor trip: CPTrip, using routeChoice: CPRouteChoice) {
        if let route = routeChoice.userInfo as? MKRoute {
            mapViewController?.displayRoute(route)
        }
    }

    func mapTemplate(_ mapTemplate: CPMapTemplate, startedTrip trip: CPTrip, using routeChoice: CPRouteChoice) {
        mapTemplate.hideTripPreviews()

        guard let destination = trip.userInfo as? POIItem,
              let route = routeChoice.userInfo as? MKRoute else {
            return
        }

        RouteManager.shared.startNavigation(to: destination, route: route)

        let session = mapTemplate.startNavigationSession(for: trip)
        self.navigationSession = session
        self.activeTrip = trip

        let estimates = RouteManager.shared.makeTravelEstimates(
            distanceMeters: route.distance,
            timeRemaining: route.expectedTravelTime
        )

        // Amap-style Primary Maneuver + Secondary Next-Turn Preview synced with RouteManager
        let primaryText = AppState.shared.nextStepInstruction.isEmpty
            ? "前往 \(destination.name)"
            : AppState.shared.nextStepInstruction
        let primaryDir = TurnDirectionKind.infer(from: primaryText)
        let primaryDist = max(10, AppState.shared.currentStepDistanceMeters > 0 ? AppState.shared.currentStepDistanceMeters : route.distance)

        let primaryManeuver = CPManeuver()
        primaryManeuver.instructionVariants = [
            primaryText,
            "前往 \(destination.name)"
        ]
        primaryManeuver.initialTravelEstimates = RouteManager.shared.makeTravelEstimates(
            distanceMeters: primaryDist,
            timeRemaining: max(15, primaryDist / 10.0)
        )
        primaryManeuver.symbolImage = CarPlayTemplateBuilder.symbolImage(primaryDir.sfSymbolName, tint: .white)
        self.activeManeuver = primaryManeuver

        var upcoming: [CPManeuver] = [primaryManeuver]
        let secondaryText = AppState.shared.secondaryStepInstruction
        if !secondaryText.isEmpty {
            let secDir = TurnDirectionKind.infer(from: secondaryText)
            let secondary = CPManeuver()
            secondary.instructionVariants = [secondaryText]
            secondary.initialTravelEstimates = RouteManager.shared.makeTravelEstimates(
                distanceMeters: max(30, route.distance * 0.25),
                timeRemaining: max(30, route.expectedTravelTime * 0.5)
            )
            secondary.symbolImage = CarPlayTemplateBuilder.symbolImage(secDir.sfSymbolName, tint: .white)
            upcoming.append(secondary)
        }

        // Native CarPlay Lane Guidance (iOS 18.0+, feeds supported HUD / Instrument Cluster)
        if #available(iOS 18.0, *) {
            let guidance = makeDynamicLaneGuidance(for: primaryDir)
            session.add([guidance])
            session.currentLaneGuidance = guidance
        }

        session.upcomingManeuvers = upcoming
        mapTemplate.updateEstimates(estimates, for: trip)
        mapViewController?.recenterOnVehicle()
    }

    func mapTemplateShouldProvideNavigationMetadata(_ mapTemplate: CPMapTemplate) -> Bool {
        true
    }

    func mapTemplateDidCancelNavigation(_ mapTemplate: CPMapTemplate) {
        SpeedAlertEngine.shared.stopSpeaking()
        navigationSession?.cancelTrip()
        navigationSession = nil
        activeTrip = nil
        activeManeuver = nil
        RouteManager.shared.stopNavigation()
    }

    func mapTemplate(_ mapTemplate: CPMapTemplate, panWith direction: CPMapTemplate.PanDirection) {
        mapViewController?.pan(direction: direction)
    }

    func mapTemplate(_ mapTemplate: CPMapTemplate, didUpdatePanGestureWithTranslation translation: CGPoint, velocity: CGPoint) {
        mapViewController?.pan(translation: translation)
    }
}

// MARK: - CPSearchTemplateDelegate

extension CarPlaySceneDelegate: CPSearchTemplateDelegate {
    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        updatedSearchText searchText: String,
        completionHandler: @escaping ([CPListItem]) -> Void
    ) {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            completionHandler([])
            return
        }

        // First match local Taiwan POIs, then supplement with MKLocalSearch
        let localMatches = AppState.shared.allPOIs.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.subtitle.localizedCaseInsensitiveContains(query) ||
            $0.category.displayName.localizedCaseInsensitiveContains(query)
        }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 23.75, longitude: 120.95),
            span: MKCoordinateSpan(latitudeDelta: 4.8, longitudeDelta: 3.8)
        )

        MKLocalSearch(request: request).start { [weak self] response, _ in
            Task { @MainActor in
                var merged = localMatches
                if let mapItems = response?.mapItems {
                    let remotePOIs = mapItems.prefix(6).enumerated().map { idx, item in
                        POIItem(
                            id: "search-\(idx)-\(item.name ?? "place")",
                            name: item.name ?? query,
                            subtitle: item.placemark.title ?? "搜尋結果",
                            category: .parking,
                            latitude: item.placemark.coordinate.latitude,
                            longitude: item.placemark.coordinate.longitude,
                            availableCount: nil,
                            totalCount: nil,
                            rateInfo: nil,
                            speedLimitKmh: nil,
                            badgeText: "地圖搜尋"
                        )
                    }
                    merged.append(contentsOf: remotePOIs)
                }

                self?.searchResults = merged
                let origin = AppState.shared.currentLocation
                let listItems = merged.map { poi -> CPListItem in
                    let item = CPListItem(
                        text: poi.name,
                        detailText: "\(poi.formattedDistance(from: origin)) · \(poi.subtitle)"
                    )
                    item.userInfo = poi
                    return item
                }
                completionHandler(listItems)
            }
        }
    }

    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        selectedResult item: CPListItem,
        completionHandler: @escaping () -> Void
    ) {
        if let poi = item.userInfo as? POIItem {
            handleSelectedPOI(poi)
        }
        completionHandler()
    }
}
