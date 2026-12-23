import MapKit
import SwiftUI
import UIKit

struct PhoneRootView: View {
    @ObservedObject private var state = AppState.shared
    @FocusState private var isSearchFocused: Bool
    @State private var selectedTab: POICategory = .parking
    @State private var showSettings = false
    @State private var showFavorites = false
    @State private var searchText = ""
    @State private var searchResults: [POIItem] = []
    @State private var isSearching = false
    @State private var isCalculatingRoute = false
    @State private var previewPOI: POIItem?
    @State private var previewRoute: MKRoute?
    @State private var isOverviewMode = false

    @State private var hasCenteredOnRealGPS = false
    @State private var isLoadingNearbyPOIs = false

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 23.85, longitude: 120.95),
            span: MKCoordinateSpan(latitudeDelta: 3.6, longitudeDelta: 2.6)
        )
    )

    var body: some View {
        Group {
            if state.isNavigating {
                amapFullScreenNavigationView
            } else {
                browseAndSearchView
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .onDisappear {
                    SpeedAlertEngine.shared.stopSpeaking()
                }
        }
        .onChange(of: showSettings) { _, isOpen in
            if !isOpen {
                SpeedAlertEngine.shared.stopSpeaking()
            }
        }
        .sheet(isPresented: $showFavorites) {
            favoritesSheetView
        }
        .onChange(of: state.currentLocation) { _, newLoc in
            if !hasCenteredOnRealGPS && !state.isSimulatingDrive {
                hasCenteredOnRealGPS = true
                cameraPosition = .region(
                    MKCoordinateRegion(center: newLoc.coordinate, latitudinalMeters: 3000, longitudinalMeters: 3000)
                )
                Task { await refreshNearbyTaiwanPOIs(category: selectedTab) }
            }
            if state.isNavigating && !isOverviewMode {
                withAnimation(.easeInOut(duration: 0.45)) {
                    cameraPosition = .camera(
                        MapCamera(
                            centerCoordinate: newLoc.coordinate,
                            distance: 420,
                            heading: state.currentHeading,
                            pitch: 62
                        )
                    )
                }
            }
        }
        .onChange(of: selectedTab) { _, newCat in
            if newCat != .speedCamera && newCat != .trafficIncident {
                Task { await refreshNearbyTaiwanPOIs(category: newCat) }
            }
        }
    }

    // MARK: - Browse & Search Mode

    private var browseAndSearchView: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                quickSavedPlacesBar
                browseMapHeader
                if let errorMsg = state.lastRouteError {
                    Text(errorMsg)
                        .font(.caption)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.9))
                }
                if let pPOI = previewPOI, let pRoute = previewRoute {
                    tripPreviewBar(poi: pPOI, route: pRoute)
                } else {
                    alertBannerIfNeeded
                }
                if !searchResults.isEmpty {
                    searchResultList
                } else {
                    categoryPicker
                    poiList
                }
            }
            .navigationTitle("青鳥地圖")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "bird.fill")
                            .foregroundStyle(.cyan)
                        Text("青鳥地圖")
                            .font(.headline.weight(.bold))
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button(state.isSimulatingDrive ? "停止模擬" : "模擬行駛") {
                        LocationManager.shared.toggleSimulatedDrive()
                    }
                    .fontWeight(.semibold)
                    .tint(state.isSimulatingDrive ? .red : .green)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
        }
    }

    private func dismissKeyboard() {
        isSearchFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜尋目的地（如：台北 101、台中高鐵、停車場）", text: $searchText)
                    .focused($isSearchFocused)
                    .submitLabel(.search)
                    .onSubmit {
                        dismissKeyboard()
                        Task { await performPlaceSearch() }
                    }
                if !searchText.isEmpty || isSearchFocused {
                    Button {
                        searchText = ""
                        searchResults = []
                        dismissKeyboard()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            Button(isSearching ? "搜尋中" : "搜尋") {
                dismissKeyboard()
                Task { await performPlaceSearch() }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.0, green: 0.62, blue: 0.34))
            .controlSize(.small)
            .disabled(searchText.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var quickSavedPlacesBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    if let home = state.homePlace {
                        Task { await planAndPreviewRoute(to: home) }
                    } else {
                        showFavorites = true
                    }
                } label: {
                    Label(state.homePlace != nil ? "回家" : "設定家", systemImage: "house.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.cyan)
                .controlSize(.small)

                Button {
                    if let work = state.workPlace {
                        Task { await planAndPreviewRoute(to: work) }
                    } else {
                        showFavorites = true
                    }
                } label: {
                    Label(state.workPlace != nil ? "去公司" : "設定公司", systemImage: "building.2.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.indigo)
                .controlSize(.small)

                Button {
                    showFavorites = true
                } label: {
                    Label("最愛 (\(state.favoritePlaces.count))", systemImage: "star.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.orange)
                .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }

    private var favoritesSheetView: some View {
        NavigationStack {
            List {
                Section("常用地點（點選直接導航）") {
                    if let home = state.homePlace {
                        Button {
                            showFavorites = false
                            Task { await planAndPreviewRoute(to: home) }
                        } label: {
                            Label("🏠 家：\(home.name)", systemImage: "house.fill")
                        }
                    } else {
                        Text("🏠 尚未設定「家」— 搜尋地址後點「設為家」即可儲存")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let work = state.workPlace {
                        Button {
                            showFavorites = false
                            Task { await planAndPreviewRoute(to: work) }
                        } label: {
                            Label("🏢 公司：\(work.name)", systemImage: "building.2.fill")
                        }
                    } else {
                        Text("🏢 尚未設定「公司」— 搜尋地址後點「設為公司」即可儲存")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("我的最愛地點 (\(state.favoritePlaces.count))") {
                    if state.favoritePlaces.isEmpty {
                        Text("尚未收藏地點。搜尋任何地點或選擇停車場後點「⭐ 收藏」即可加入。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(state.favoritePlaces) { poi in
                            Button {
                                showFavorites = false
                                Task { await planAndPreviewRoute(to: poi) }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(poi.name).font(.headline)
                                    Text("\(poi.formattedDistance(from: state.currentLocation)) · \(poi.subtitle)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            state.favoritePlaces.remove(atOffsets: offsets)
                        }
                    }
                }
            }
            .navigationTitle("家・公司・最愛地點")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showFavorites = false }
                }
            }
        }
    }

    private var browseMapHeader: some View {
        ZStack(alignment: .topTrailing) {
            Map(position: $cameraPosition) {
                Annotation("車輛", coordinate: state.currentLocation.coordinate) {
                    amapCarMarker
                }

                ForEach(state.nearbyVisiblePOIs(radiusMeters: 18000, maxCount: 150)) { poi in
                    Marker(poi.name, systemImage: poi.category.systemImageName, coordinate: poi.coordinate)
                        .tint(markerColor(for: poi.category))
                }

                ForEach(Array(state.candidateRoutes.enumerated()), id: \.offset) { idx, cand in
                    if idx != state.selectedRouteIndex {
                        MapPolyline(cand.polyline)
                            .stroke(Color.blue.opacity(0.45), lineWidth: 5)
                    }
                }

                if let route = previewRoute ?? state.activeRoute {
                    MapPolyline(route.polyline)
                        .stroke(Color(red: 0.0, green: 0.80, blue: 0.42), lineWidth: 6.5)
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .including([.parking, .evCharger, .gasStation]), showsTraffic: true))
            .frame(height: 255)
            .onTapGesture {
                dismissKeyboard()
            }

            VStack(alignment: .trailing, spacing: 6) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(state.currentSpeedKmh)")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(state.activeAlert?.isOverspeeding == true ? .red : .primary)
                    Text("km/h")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                Button {
                    LocationManager.shared.requestImmediateGPSFix()
                    cameraPosition = .camera(
                        MapCamera(
                            centerCoordinate: state.currentLocation.coordinate,
                            distance: 1400,
                            heading: state.currentHeading,
                            pitch: 52
                        )
                    )
                } label: {
                    Image(systemName: "location.fill")
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }
            .padding(10)

            if isCalculatingRoute {
                ProgressView("規劃路線中...")
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func tripPreviewBar(poi: POIItem, route: MKRoute) -> some View {
        let mins = max(1, Int((route.expectedTravelTime / 60).rounded()))
        let kmStr = route.distance >= 1000
            ? String(format: "%.1f 公里", route.distance / 1000)
            : "\(Int(route.distance.rounded())) 公尺"

        return VStack(spacing: 8) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(poi.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text("青鳥 3D 推薦路線 · \(mins) 分鐘 · \(kmStr)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("取消") {
                    SpeedAlertEngine.shared.stopSpeaking()
                    previewPOI = nil
                    previewRoute = nil
                    state.candidateRoutes = []
                    state.activeRoute = nil
                    state.selectedDestination = nil
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("開始導航") {
                    isOverviewMode = false
                    RouteManager.shared.startNavigation(to: poi, route: route)
                    previewPOI = nil
                    previewRoute = nil
                    cameraPosition = .camera(
                        MapCamera(
                            centerCoordinate: state.currentLocation.coordinate,
                            distance: 420,
                            heading: state.currentHeading,
                            pitch: 62
                        )
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.0, green: 0.65, blue: 0.35))
                .controlSize(.small)
            }

            // Alternative route selector (up to 3 traffic-aware routes)
            if state.candidateRoutes.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(state.candidateRoutes.enumerated()), id: \.offset) { idx, cand in
                            let cMins = max(1, Int((cand.expectedTravelTime / 60).rounded()))
                            let cKm = String(format: "%.1f km", cand.distance / 1000)
                            let isSelected = idx == state.selectedRouteIndex
                            Button {
                                RouteManager.shared.selectCandidateRoute(at: idx)
                                previewRoute = cand
                                cameraPosition = .rect(cand.polyline.boundingMapRect)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(idx == 0 ? "最快 · \(cMins) 分" : "方案 \(idx + 1) · \(cMins) 分")
                                        .font(.caption.weight(.bold))
                                    Text(cKm)
                                        .font(.caption2)
                                        .opacity(0.85)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? Color(red: 0.0, green: 0.62, blue: 0.34) : Color(.tertiarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .foregroundStyle(isSelected ? .white : .primary)
                            }
                        }
                    }
                }
            }

            // Quick route avoidance & favorite pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        state.avoidHighways.toggle()
                        Task { await planAndPreviewRoute(to: poi) }
                    } label: {
                        Label("避開國道", systemImage: state.avoidHighways ? "checkmark.circle.fill" : "road.lanes")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(state.avoidHighways ? .green : .secondary)
                    .controlSize(.mini)

                    Button {
                        state.avoidTolls.toggle()
                        Task { await planAndPreviewRoute(to: poi) }
                    } label: {
                        Label("避開收費", systemImage: state.avoidTolls ? "checkmark.circle.fill" : "dollarsign.circle")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(state.avoidTolls ? .green : .secondary)
                    .controlSize(.mini)

                    Button {
                        state.homePlace = poi
                    } label: {
                        Label(state.homePlace?.name == poi.name ? "已設為家" : "設為家", systemImage: "house.fill")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.cyan)
                    .controlSize(.mini)

                    Button {
                        state.workPlace = poi
                    } label: {
                        Label(state.workPlace?.name == poi.name ? "已設公司" : "設為公司", systemImage: "building.2.fill")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.indigo)
                    .controlSize(.mini)

                    Button {
                        state.toggleFavorite(poi)
                    } label: {
                        Label(state.isFavorite(poi) ? "已收藏" : "收藏最愛", systemImage: state.isFavorite(poi) ? "star.fill" : "star")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .controlSize(.mini)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - Full-Screen Amap (高德地圖) 3D Navigation Mode

    private func exitNavigationCompletely() {
        isOverviewMode = false
        previewPOI = nil
        previewRoute = nil
        LocationManager.shared.stopSimulatedDrive(preserveSpeech: false)
        RouteManager.shared.stopNavigation()
        SpeedAlertEngine.shared.stopSpeaking()
        cameraPosition = .region(
            MKCoordinateRegion(
                center: state.currentLocation.coordinate,
                latitudinalMeters: 2200,
                longitudinalMeters: 2200
            )
        )
    }

    private var amapFullScreenNavigationView: some View {
        ZStack {
            Map(position: $cameraPosition) {
                Annotation("車輛", coordinate: state.currentLocation.coordinate) {
                    amapCarMarker
                }

                if let dest = state.selectedDestination {
                    Marker(dest.name, systemImage: "flag.checkered", coordinate: dest.coordinate)
                        .tint(.green)
                }

                ForEach(state.nearbyVisiblePOIs(radiusMeters: 8000, maxCount: 60).filter {
                    $0.category == .speedCamera || $0.category == .trafficIncident
                }) { poi in
                    Marker(poi.name, systemImage: poi.category.systemImageName, coordinate: poi.coordinate)
                        .tint(markerColor(for: poi.category))
                }

                if let route = state.activeRoute {
                    MapPolyline(route.polyline)
                        .stroke(Color(red: 0.0, green: 0.82, blue: 0.44), lineWidth: 8)
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll, showsTraffic: true))
            .ignoresSafeArea()

            VStack(spacing: 10) {
                amapEmeraldManeuverCard
                if state.isRerouting {
                    HStack(spacing: 8) {
                        ProgressView().tint(.white)
                        Text("已偏離路線，重新規劃最佳路線中...")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.92), in: Capsule())
                }

                // Middle row holds right-side telemetry so it NEVER overlaps top card or bottom exit buttons
                HStack(alignment: .center) {
                    Spacer()
                    VStack(spacing: 10) {
                        Button {
                            state.guidanceVerbosityMode = state.guidanceVerbosityMode.nextCycledMode
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: state.guidanceVerbosityMode.systemSymbolName)
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(
                                        state.guidanceVerbosityMode == .muted
                                            ? Color.red
                                            : (state.guidanceVerbosityMode == .alertsOnly ? Color.yellow : Color.green)
                                    )
                                Text(state.guidanceVerbosityMode.shortTitle)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .frame(width: 48, height: 46)
                            .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
                        }

                        amapTrafficLightbar

                        VStack(spacing: 2) {
                            Text("\(state.currentSpeedKmh)")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundStyle(state.activeAlert?.isOverspeeding == true ? .red : .white)
                            Text("km/h")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .frame(maxHeight: .infinity)

                if let suggestion = state.fasterRouteSuggestion {
                    fasterRouteSuggestionBanner(suggestion)
                }
                if let alert = state.activeAlert {
                    amapSpeedCameraCard(alert: alert)
                }
                amapBottomControlBar
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var amapEmeraldManeuverCard: some View {
        let turnIcon = inferTurnSymbol(from: state.nextStepInstruction)
        let distText = state.currentStepDistanceMeters >= 1000
            ? String(format: "%.1f 公里", state.currentStepDistanceMeters / 1000)
            : "\(max(20, Int(state.currentStepDistanceMeters.rounded()))) 公尺"

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: turnIcon)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text(distText)
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(state.nextStepInstruction.isEmpty ? "沿路線行駛" : state.nextStepInstruction)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(2)
                }
                Spacer(minLength: 4)

                // Always-reachable top-right Exit Navigation button
                Button {
                    exitNavigationCompletely()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.red.opacity(0.88), in: Circle())
                }
                .accessibilityLabel("結束導航")
            }
            .padding(14)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.0, green: 0.62, blue: 0.32), Color(red: 0.0, green: 0.45, blue: 0.23)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            // Secondary next-turn preview + 4-lane guidance lights
            HStack {
                Text(state.secondaryStepInstruction)
                    .font(.caption)
                    .foregroundStyle(Color(red: 0.78, green: 0.96, blue: 0.85))
                    .lineLimit(1)
                Spacer()
                amapLaneIndicators(for: state.nextStepInstruction)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 0.05, green: 0.10, blue: 0.08).opacity(0.94))
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.45), radius: 12, y: 6)
    }

    private func amapLaneIndicators(for instruction: String) -> some View {
        let dir = TurnDirectionKind.infer(from: instruction)
        let activeFlags: [Bool]
        switch dir {
        case .uTurn:
            activeFlags = [true, false, false, false]
        case .left, .slightLeft:
            activeFlags = [true, true, false, false]
        case .right, .slightRight, .ramp:
            activeFlags = [false, false, true, true]
        default:
            activeFlags = [false, true, true, false]
        }
        let icons = ["arrow.turn.up.left", "arrow.up", "arrow.up", "arrow.turn.up.right"]

        return HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { idx in
                Image(systemName: icons[idx])
                    .font(.caption.weight(.bold))
                    .frame(width: 24, height: 24)
                    .background(
                        activeFlags[idx] ? Color(red: 0.0, green: 0.78, blue: 0.39) : Color.white.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .foregroundStyle(activeFlags[idx] ? Color.black : Color.white.opacity(0.35))
            }
        }
    }

    private var amapTrafficLightbar: some View {
        VStack(spacing: 4) {
            Image(systemName: "flag.checkered")
                .font(.caption2)
                .foregroundStyle(.white)
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    VStack(spacing: 1) {
                        Color.green.frame(height: geo.size.height * 0.34)
                        Color.red.frame(height: geo.size.height * 0.16)
                        Color.orange.frame(height: geo.size.height * 0.22)
                        Color.green.frame(height: geo.size.height * 0.28)
                    }
                    .clipShape(Capsule())

                    Circle()
                        .fill(.white)
                        .overlay(Circle().stroke(Color.blue, lineWidth: 2.5))
                        .frame(width: 12, height: 12)
                        .offset(y: -CGFloat(state.routeProgressFraction) * max(1, geo.size.height - 12))
                }
            }
            .frame(width: 10, height: 145)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
    }

    private func fasterRouteSuggestionBanner(_ suggestion: FasterRouteSuggestion) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.triangle.branch")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("發現更快避塞路線 · 省 \(suggestion.savedMinutes) 分鐘")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(suggestion.routeName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
            }
            Spacer()
            Button("切換") {
                RouteManager.shared.acceptFasterRouteSuggestion()
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(Color(red: 0.0, green: 0.55, blue: 0.28))
            .controlSize(.small)

            Button("略過") {
                RouteManager.shared.dismissFasterRouteSuggestion()
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color(red: 0.0, green: 0.62, blue: 0.34).opacity(0.96), in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
    }

    private func amapSpeedCameraCard(alert: ActiveRoadAlert) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(.white)
                    .frame(width: 42, height: 42)
                Circle()
                    .stroke(alert.poi.category == .speedCamera ? Color.red : Color.orange, lineWidth: 5)
                    .frame(width: 42, height: 42)
                if let limit = alert.poi.speedLimitKmh {
                    Text("\(limit)")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                } else {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }

            Text(alert.title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
        }
        .padding(.vertical, 6)
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .background(
            (alert.isOverspeeding ? Color.red : Color.black.opacity(0.84)),
            in: Capsule()
        )
        .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var amapBottomControlBar: some View {
        let mins = max(1, Int((state.remainingTimeSeconds / 60).rounded()))
        let remDist = state.remainingDistanceMeters >= 1000
            ? String(format: "%.1f 公里", state.remainingDistanceMeters / 1000)
            : "\(Int(state.remainingDistanceMeters.rounded())) 公尺"
        let eta = Date().addingTimeInterval(max(60, state.remainingTimeSeconds))
        let etaText = eta.formatted(date: .omitted, time: .shortened)

        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("\(mins) 分鐘")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color(red: 0.25, green: 0.92, blue: 0.55))
                Text("· \(remDist)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("預計 \(etaText) 抵達")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
            }

            if let destName = state.selectedDestination?.name, !destName.isEmpty {
                Text(destName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Button {
                    LocationManager.shared.toggleSimulatedDrive()
                } label: {
                    Label(state.isSimulatingDrive ? "停止模擬" : "模擬行駛", systemImage: state.isSimulatingDrive ? "stop.fill" : "play.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(state.isSimulatingDrive ? .orange : .cyan)

                Button {
                    isOverviewMode.toggle()
                    if isOverviewMode, let rect = state.activeRoute?.polyline.boundingMapRect {
                        cameraPosition = .rect(rect)
                    } else {
                        cameraPosition = .camera(
                            MapCamera(
                                centerCoordinate: state.currentLocation.coordinate,
                                distance: 420,
                                heading: state.currentHeading,
                                pitch: 62
                            )
                        )
                    }
                } label: {
                    Label(isOverviewMode ? "3D跟車" : "全覽", systemImage: isOverviewMode ? "location.north.fill" : "map.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .tint(.white)

                Button {
                    exitNavigationCompletely()
                } label: {
                    Label("結束導航", systemImage: "xmark.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(red: 0.08, green: 0.10, blue: 0.15).opacity(0.96), in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
    }

    @ViewBuilder
    private var amapCarMarker: some View {
        let style = state.vehicleIconStyle
        if style == .shinchan {
            shinchanChibiMarker
        } else {
            let accent: Color = {
                switch style {
                case .xc60: return Color(red: 0.16, green: 0.40, blue: 0.72)
                case .bluebird: return Color(red: 0.05, green: 0.65, blue: 0.91)
                case .shinchan: return Color(red: 0.94, green: 0.24, blue: 0.20)
                case .waterdrop: return Color.cyan
                case .sport: return Color.red
                case .arrow: return Color.blue
                case .cyber: return Color.green
                }
            }()
            ZStack {
                Circle()
                    .fill(accent.opacity(0.28))
                    .frame(width: 40, height: 40)
                Circle()
                    .fill(accent)
                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                    .frame(width: 28, height: 28)
                Image(systemName: style.systemSymbolName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
        }
    }

    /// 3D Pixar-style chibi Shin-chan sitting on a fluffy volumetric cloud with floating shadow aura.
    private var shinchanChibiMarker: some View {
        ZStack {
            // Soft cloud ground shadow & sky glow
            Ellipse()
                .fill(Color.cyan.opacity(0.32))
                .frame(width: 44, height: 14)
                .blur(radius: 3)
                .offset(y: 22)

            // Forward golden directional chevron ahead of the cloud
            Image(systemName: "chevron.up")
                .font(.system(size: 11, weight: .black))
                .foregroundStyle(Color.yellow)
                .shadow(color: .black.opacity(0.6), radius: 2)
                .offset(y: -30)

            Image("ShinchanCloudMarker")
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 58)
                .shadow(color: Color.cyan.opacity(0.45), radius: 6, y: 3)
        }
    }

    // MARK: - Shared Lists & Helpers

    @ViewBuilder
    private var alertBannerIfNeeded: some View {
        if let alert = state.activeAlert {
            HStack(spacing: 12) {
                Image(systemName: alert.poi.category.systemImageName)
                    .font(.title2)
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text(alert.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(alert.subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(alert.isOverspeeding ? Color.red : Color.orange)
        }
    }

    private var categoryPicker: some View {
        Picker("分類", selection: $selectedTab) {
            Text("停車場").tag(POICategory.parking)
            Text("充電站").tag(POICategory.evCharging)
            Text("加油站").tag(POICategory.gasStation)
            Text("測速照相").tag(POICategory.speedCamera)
        }
        .pickerStyle(.segmented)
        .padding(10)
    }

    private var searchResultList: some View {
        List {
            Section {
                ForEach(searchResults) { poi in
                    poiRow(poi)
                }
            } header: {
                HStack {
                    Text("搜尋結果（點擊開始高德 3D 導航）")
                    Spacer()
                    Button("關閉") {
                        searchResults = []
                        dismissKeyboard()
                    }
                    .font(.caption.weight(.semibold))
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
    }

    private var poiList: some View {
        List(Array(state.pois(for: selectedTab).prefix(50))) { poi in
            poiRow(poi)
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
    }

    private func poiRow(_ poi: POIItem) -> some View {
        HStack {
            Image(systemName: poi.category.systemImageName)
                .foregroundStyle(markerColor(for: poi.category))
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(poi.name)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(poi.formattedDistance(from: state.currentLocation)) · \(poi.detailLine)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            if poi.category != .speedCamera && poi.category != .trafficIncident {
                Button("導航") {
                    Task { await planAndPreviewRoute(to: poi) }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.0, green: 0.62, blue: 0.34))
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }

    private func performPlaceSearch() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        isSearching = true
        defer { isSearching = false }

        let localMatches = state.allPOIs.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.subtitle.localizedCaseInsensitiveContains(query)
        }.prefix(6)

        // Full Taiwan search region (covers all 22 cities/counties + islands)
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = query
        req.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 23.75, longitude: 120.95),
            span: MKCoordinateSpan(latitudeDelta: 4.8, longitudeDelta: 3.8)
        )

        var merged: [POIItem] = []
        if let resp = try? await MKLocalSearch(request: req).start() {
            let remote = resp.mapItems.prefix(12).enumerated().map { idx, item in
                POIItem(
                    id: "phone-search-\(idx)-\(item.name ?? "p")",
                    name: item.name ?? query,
                    subtitle: item.placemark.title ?? "全台灣地圖搜尋結果",
                    category: .parking,
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: nil,
                    badgeText: "全台目的地"
                )
            }
            merged.append(contentsOf: remote)
        }

        // Exact street-address fallback (e.g. 台北市忠孝東路四段553巷) via CLGeocoder
        if merged.isEmpty,
           let placemarks = try? await CLGeocoder().geocodeAddressString("台灣 \(query)") {
            let geoItems = placemarks.prefix(5).enumerated().compactMap { idx, pm -> POIItem? in
                guard let coord = pm.location?.coordinate else { return nil }
                return POIItem(
                    id: "phone-geo-\(idx)-\(query)",
                    name: pm.name ?? query,
                    subtitle: [pm.administrativeArea, pm.locality, pm.thoroughfare, pm.subThoroughfare].compactMap { $0 }.joined(),
                    category: .parking,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: nil,
                    badgeText: "全台門牌"
                )
            }
            merged.append(contentsOf: geoItems)
        }

        merged.append(contentsOf: localMatches)
        searchResults = merged
    }

    /// Searches real nearby parking / EV charging / gas stations anywhere in Taiwan using Apple MapKit (no API key needed).
    private func refreshNearbyTaiwanPOIs(category: POICategory) async {
        guard !isLoadingNearbyPOIs else { return }
        let keyword: String
        switch category {
        case .parking: keyword = "停車場"
        case .evCharging: keyword = "電動車充電站"
        case .gasStation: keyword = "加油站"
        default: return
        }

        isLoadingNearbyPOIs = true
        defer { isLoadingNearbyPOIs = false }

        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = keyword
        req.region = MKCoordinateRegion(
            center: state.currentLocation.coordinate,
            latitudinalMeters: 12000,
            longitudinalMeters: 12000
        )

        guard let resp = try? await MKLocalSearch(request: req).start(), !resp.mapItems.isEmpty else { return }
        let fetched = resp.mapItems.prefix(20).enumerated().map { idx, item in
            POIItem(
                id: "mk-nearby-\(category.rawValue)-\(idx)-\(item.name ?? "poi")",
                name: item.name ?? keyword,
                subtitle: item.placemark.title ?? "附近\(category.displayName)",
                category: category,
                latitude: item.placemark.coordinate.latitude,
                longitude: item.placemark.coordinate.longitude,
                availableCount: nil,
                totalCount: nil,
                rateInfo: nil,
                speedLimitKmh: nil,
                badgeText: "全台即時附近"
            )
        }
        // Keep existing TDX live items if any, and merge MapKit nearby items
        let existingIds = Set(state.allPOIs.map(\.id))
        let fresh = fetched.filter { !existingIds.contains($0.id) }
        if !fresh.isEmpty {
            state.allPOIs.append(contentsOf: fresh)
        }
    }

    private func planAndPreviewRoute(to poi: POIItem) async {
        dismissKeyboard()
        isCalculatingRoute = true
        defer { isCalculatingRoute = false }
        do {
            let routes = try await RouteManager.shared.calculateRoutes(to: poi)
            previewPOI = poi
            previewRoute = routes.first
            searchResults = []
            searchText = ""
            if let first = routes.first {
                cameraPosition = .rect(first.polyline.boundingMapRect)
            }
        } catch {
            state.lastRouteError = "路線規劃失敗：\(error.localizedDescription)"
        }
    }

    private func inferTurnSymbol(from instruction: String) -> String {
        TurnDirectionKind.infer(from: instruction).sfSymbolName
    }

    private func markerColor(for category: POICategory) -> Color {
        switch category {
        case .parking: return .blue
        case .evCharging: return .green
        case .gasStation: return .orange
        case .speedCamera: return .red
        case .trafficIncident: return .yellow
        }
    }
}
