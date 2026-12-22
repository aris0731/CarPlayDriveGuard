import MapKit
import SwiftUI

struct PhoneRootView: View {
    @ObservedObject private var state = AppState.shared
    @State private var selectedTab: POICategory = .parking
    @State private var showSettings = false
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 25.0410, longitude: 121.5550),
            latitudinalMeters: 3500,
            longitudinalMeters: 3500
        )
    )

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                mapHeader
                alertBannerIfNeeded
                categoryPicker
                poiList
            }
            .navigationTitle("DriveGuard TW")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(state.isSimulatingDrive ? "停止模擬" : "模擬行駛") {
                        LocationManager.shared.toggleSimulatedDrive()
                    }
                    .fontWeight(.semibold)
                    .tint(state.isSimulatingDrive ? .red : .blue)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var mapHeader: some View {
        ZStack(alignment: .topTrailing) {
            Map(position: $cameraPosition) {
                Annotation("車輛", coordinate: state.currentLocation.coordinate) {
                    Image(systemName: "location.north.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.cyan, .black)
                }

                ForEach(state.nearbyVisiblePOIs(radiusMeters: 18000, maxCount: 150)) { poi in
                    Marker(poi.name, systemImage: poi.category.systemImageName, coordinate: poi.coordinate)
                        .tint(markerColor(for: poi.category))
                }

                if let route = state.activeRoute {
                    MapPolyline(route.polyline)
                        .stroke(.cyan, lineWidth: 5)
                }
            }
            .frame(height: 270)

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(state.currentSpeedKmh)")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(state.activeAlert?.isOverspeeding == true ? .red : .white)
                Text("km/h")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(12)
        }
    }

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
        .padding(12)
    }

    private var poiList: some View {
        List(state.pois(for: selectedTab)) { poi in
            HStack {
                Image(systemName: poi.category.systemImageName)
                    .foregroundStyle(markerColor(for: poi.category))
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 4) {
                    Text(poi.name)
                        .font(.headline)
                    Text("\(poi.formattedDistance(from: state.currentLocation)) · \(poi.detailLine)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if poi.category != .speedCamera && poi.category != .trafficIncident {
                    Button("導航") {
                        Task {
                            if let route = try? await RouteManager.shared.calculateRoute(to: poi) {
                                RouteManager.shared.startNavigation(to: poi, route: route)
                                cameraPosition = .region(MKCoordinateRegion(center: poi.coordinate, latitudinalMeters: 1600, longitudinalMeters: 1600))
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
        }
        .listStyle(.plain)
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
