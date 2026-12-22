import MapKit
import SwiftUI

struct PhoneRootView: View {
    @ObservedObject private var state = AppState.shared
    @State private var selectedTab: POICategory = .parking
    @State private var showSettings = false
    @State private var searchText = ""
    @State private var searchResults: [POIItem] = []
    @State private var isSearching = false
    @State private var isCalculatingRoute = false
    @State private var previewPOI: POIItem?
    @State private var previewRoute: MKRoute?
    @State private var isOverviewMode = false

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 25.0410, longitude: 121.5550),
            latitudinalMeters: 3500,
            longitudinalMeters: 3500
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
        }
        .onChange(of: state.currentLocation) { _, newLoc in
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
    }

    // MARK: - Browse & Search Mode

    private var browseAndSearchView: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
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
            .navigationTitle("DriveGuard TW")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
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

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜尋目的地（如：台北 101、台中高鐵、停車場）", text: $searchText)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await performPlaceSearch() }
                    }
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        searchResults = []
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

                if let route = previewRoute ?? state.activeRoute {
                    MapPolyline(route.polyline)
                        .stroke(Color(red: 0.0, green: 0.80, blue: 0.42), lineWidth: 6)
                }
            }
            .frame(height: 255)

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
                    cameraPosition = .region(
                        MKCoordinateRegion(center: state.currentLocation.coordinate, latitudinalMeters: 1800, longitudinalMeters: 1800)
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

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(poi.name)
                    .font(.headline)
                    .lineLimit(1)
                Text("高德模式推薦路線 · \(mins) 分鐘 · \(kmStr)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("取消") {
                previewPOI = nil
                previewRoute = nil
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
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - Full-Screen Amap (高德地圖) 3D Navigation Mode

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
            .ignoresSafeArea()

            VStack(spacing: 10) {
                amapEmeraldManeuverCard
                Spacer()
                if let alert = state.activeAlert {
                    amapSpeedCameraCard(alert: alert)
                }
                amapBottomControlBar
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)

            // Right-side Amap Vertical Traffic Lightbar (路況光柱條) + Speedometer
            HStack {
                Spacer()
                VStack(spacing: 12) {
                    amapTrafficLightbar
                    VStack(spacing: 2) {
                        Text("\(state.currentSpeedKmh)")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundStyle(state.activeAlert?.isOverspeeding == true ? .red : .white)
                        Text("km/h")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
                }
                .padding(.trailing, 10)
            }
        }
    }

    private var amapEmeraldManeuverCard: some View {
        let turnIcon = inferTurnSymbol(from: state.nextStepInstruction)
        let distText = state.currentStepDistanceMeters >= 1000
            ? String(format: "%.1f 公里", state.currentStepDistanceMeters / 1000)
            : "\(max(20, Int(state.currentStepDistanceMeters.rounded()))) 公尺"

        return VStack(spacing: 0) {
            HStack(spacing: 14) {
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
                Spacer()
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
        let isLeft = instruction.contains("左")
        let isRight = instruction.contains("右")
        let activeFlags: [Bool] = isLeft ? [true, true, false, false] : (isRight ? [false, false, true, true] : [false, true, true, false])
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

    private func amapSpeedCameraCard(alert: ActiveRoadAlert) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(.white)
                    .frame(width: 44, height: 44)
                Circle()
                    .stroke(alert.poi.category == .speedCamera ? Color.red : Color.orange, lineWidth: 5)
                    .frame(width: 44, height: 44)
                if let limit = alert.poi.speedLimitKmh {
                    Text("\(limit)")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                } else {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(alert.subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(12)
        .background(
            (alert.isOverspeeding ? Color.red : Color.orange).opacity(0.95),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
    }

    private var amapBottomControlBar: some View {
        let mins = max(1, Int((state.remainingTimeSeconds / 60).rounded()))
        let remDist = state.remainingDistanceMeters >= 1000
            ? String(format: "%.1f 公里", state.remainingDistanceMeters / 1000)
            : "\(Int(state.remainingDistanceMeters.rounded())) 公尺"
        let eta = Date().addingTimeInterval(max(60, state.remainingTimeSeconds))
        let etaText = eta.formatted(date: .omitted, time: .shortened)

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("\(mins) 分鐘")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color(red: 0.25, green: 0.92, blue: 0.55))
                    Text("· \(remDist)")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
                Text("預計 \(etaText) 抵達 · \(state.selectedDestination?.name ?? "")")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }

            Spacer()

            Button(state.isSimulatingDrive ? "停模擬" : "模擬") {
                LocationManager.shared.toggleSimulatedDrive()
            }
            .buttonStyle(.bordered)
            .tint(.cyan)
            .controlSize(.small)

            Button(isOverviewMode ? "3D" : "全覽") {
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
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .controlSize(.small)

            Button("結束") {
                LocationManager.shared.stopSimulatedDrive()
                RouteManager.shared.stopNavigation()
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(red: 0.08, green: 0.10, blue: 0.15).opacity(0.95), in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
    }

    private var amapCarMarker: some View {
        ZStack {
            Circle()
                .fill(Color.blue.opacity(0.25))
                .frame(width: 34, height: 34)
            Circle()
                .fill(Color.blue)
                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                .frame(width: 24, height: 24)
            Image(systemName: "location.north.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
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
            Section("搜尋結果（點擊開始高德 3D 導航）") {
                ForEach(searchResults) { poi in
                    poiRow(poi)
                }
            }
        }
        .listStyle(.plain)
    }

    private var poiList: some View {
        List(Array(state.pois(for: selectedTab).prefix(50))) { poi in
            poiRow(poi)
        }
        .listStyle(.plain)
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
        }.prefix(8)

        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = query
        req.region = MKCoordinateRegion(
            center: state.currentLocation.coordinate,
            latitudinalMeters: 60000,
            longitudinalMeters: 60000
        )

        var merged = Array(localMatches)
        if let resp = try? await MKLocalSearch(request: req).start() {
            let remote = resp.mapItems.prefix(12).enumerated().map { idx, item in
                POIItem(
                    id: "phone-search-\(idx)-\(item.name ?? "p")",
                    name: item.name ?? query,
                    subtitle: item.placemark.title ?? "Apple 地圖搜尋結果",
                    category: .parking,
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude,
                    availableCount: nil,
                    totalCount: nil,
                    rateInfo: nil,
                    speedLimitKmh: nil,
                    badgeText: "目的地"
                )
            }
            merged.append(contentsOf: remote)
        }
        searchResults = merged
    }

    private func planAndPreviewRoute(to poi: POIItem) async {
        isCalculatingRoute = true
        defer { isCalculatingRoute = false }
        do {
            let route = try await RouteManager.shared.calculateRoute(to: poi)
            previewPOI = poi
            previewRoute = route
            searchResults = []
            cameraPosition = .rect(route.polyline.boundingMapRect)
        } catch {
            state.lastRouteError = "路線規劃失敗：\(error.localizedDescription)"
        }
    }

    private func inferTurnSymbol(from instruction: String) -> String {
        if instruction.contains("左") { return "arrow.turn.up.left" }
        if instruction.contains("右") { return "arrow.turn.up.right" }
        if instruction.contains("抵達") { return "flag.checkered" }
        return "arrow.up"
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
