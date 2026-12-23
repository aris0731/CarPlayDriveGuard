import CarPlay
import MapKit
import UIKit

final class POIAnnotation: NSObject, MKAnnotation {
    let poi: POIItem
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String?
    var subtitle: String?

    init(poi: POIItem) {
        self.poi = poi
        self.coordinate = poi.coordinate
        self.title = poi.name
        self.subtitle = poi.availabilitySummary
        super.init()
    }
}

final class TrafficSegmentPolyline: MKPolyline {
    var trafficColor: UIColor = UIColor(red: 0.0, green: 0.78, blue: 0.42, alpha: 1.0)
}

/// Renders an Amap (高德地圖) style 3D heading-up MapKit canvas inside CarPlay's CPWindow,
/// complete with traffic-colored route segments, vertical traffic progress lightbar (光柱條), and lane guidance pill.
final class CarPlayMapViewController: UIViewController {
    let mapView = MKMapView()
    private var routeOverlays: [MKOverlay] = []
    private var currentVehicleAnnotation = MKPointAnnotation()
    private var lastRenderedVehicleStyle: VehicleIconStyle?
    private var isFollowingVehicle = true
    private var isOverviewMode = false

    // Amap-style vertical traffic lightbar (路況光柱條)
    private let lightbarContainer = UIView()
    private let lightbarCarDot = UIView()
    private var lightbarDotBottomConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()

        mapView.translatesAutoresizingMaskIntoConstraints = false
        mapView.delegate = self
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.showsTraffic = true
        mapView.showsUserLocation = false
        let config = MKStandardMapConfiguration(elevationStyle: .realistic)
        config.showsTraffic = true
        config.pointOfInterestFilter = .excludingAll
        mapView.preferredConfiguration = config

        view.addSubview(mapView)
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        setupAmapTrafficLightbar()

        currentVehicleAnnotation.title = "目前車輛"
        mapView.addAnnotation(currentVehicleAnnotation)

        let initialCenter = AppState.shared.currentLocation.coordinate
        let region = MKCoordinateRegion(center: initialCenter, latitudinalMeters: 1600, longitudinalMeters: 1600)
        mapView.setRegion(region, animated: false)
        reloadPOIs()
    }

    private func setupAmapTrafficLightbar() {
        lightbarContainer.translatesAutoresizingMaskIntoConstraints = false
        lightbarContainer.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        lightbarContainer.layer.cornerRadius = 6
        lightbarContainer.clipsToBounds = true
        lightbarContainer.isHidden = true

        let segColors: [(UIColor, CGFloat)] = [
            (UIColor(red: 0.0, green: 0.82, blue: 0.42, alpha: 1), 0.38),
            (UIColor(red: 1.0, green: 0.70, blue: 0.0, alpha: 1), 0.24),
            (UIColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 1), 0.14),
            (UIColor(red: 0.0, green: 0.82, blue: 0.42, alpha: 1), 0.24)
        ]

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 1
        stack.translatesAutoresizingMaskIntoConstraints = false
        lightbarContainer.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: lightbarContainer.topAnchor, constant: 2),
            stack.bottomAnchor.constraint(equalTo: lightbarContainer.bottomAnchor, constant: -2),
            stack.leadingAnchor.constraint(equalTo: lightbarContainer.leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: lightbarContainer.trailingAnchor, constant: -2)
        ])

        for (color, ratio) in segColors {
            let v = UIView()
            v.backgroundColor = color
            v.translatesAutoresizingMaskIntoConstraints = false
            stack.addArrangedSubview(v)
            v.heightAnchor.constraint(equalTo: stack.heightAnchor, multiplier: ratio).isActive = true
        }

        lightbarCarDot.translatesAutoresizingMaskIntoConstraints = false
        lightbarCarDot.backgroundColor = .white
        lightbarCarDot.layer.cornerRadius = 5
        lightbarCarDot.layer.borderWidth = 2
        lightbarCarDot.layer.borderColor = UIColor.systemBlue.cgColor
        lightbarContainer.addSubview(lightbarCarDot)

        view.addSubview(lightbarContainer)
        let dotBottom = lightbarCarDot.bottomAnchor.constraint(equalTo: lightbarContainer.bottomAnchor, constant: -4)
        self.lightbarDotBottomConstraint = dotBottom

        NSLayoutConstraint.activate([
            lightbarContainer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -58),
            lightbarContainer.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            lightbarContainer.widthAnchor.constraint(equalToConstant: 12),
            lightbarContainer.heightAnchor.constraint(equalToConstant: 148),
            lightbarCarDot.centerXAnchor.constraint(equalTo: lightbarContainer.centerXAnchor),
            lightbarCarDot.widthAnchor.constraint(equalToConstant: 10),
            lightbarCarDot.heightAnchor.constraint(equalToConstant: 10),
            dotBottom
        ])
    }

    func reloadPOIs() {
        let existing = mapView.annotations.compactMap { $0 as? POIAnnotation }
        mapView.removeAnnotations(existing)

        let annotations = AppState.shared.nearbyVisiblePOIs(radiusMeters: 15000, maxCount: 160).map { POIAnnotation(poi: $0) }
        mapView.addAnnotations(annotations)
    }

    func updateVehicleLocation(_ location: CLLocation) {
        currentVehicleAnnotation.coordinate = location.coordinate
        if lastRenderedVehicleStyle != AppState.shared.vehicleIconStyle {
            lastRenderedVehicleStyle = AppState.shared.vehicleIconStyle
            mapView.removeAnnotation(currentVehicleAnnotation)
            mapView.addAnnotation(currentVehicleAnnotation)
        }

        let navigating = AppState.shared.isNavigating
        lightbarContainer.isHidden = !navigating
        if navigating, let total = AppState.shared.activeRoute?.distance, total > 0 {
            let progress = max(0, min(1, 1.0 - (AppState.shared.remainingDistanceMeters / total)))
            lightbarDotBottomConstraint?.constant = -4 - CGFloat(progress) * 130.0
        }

        if isFollowingVehicle && !isOverviewMode {
            // Amap-style 3D high-pitch heading-up camera during navigation
            let camera = MKMapCamera(
                lookingAtCenter: location.coordinate,
                fromDistance: navigating ? 380 : 1200,
                pitch: navigating ? 62 : 20,
                heading: navigating ? AppState.shared.currentHeading : 0
            )
            mapView.setCamera(camera, animated: true)
        }
    }

    func recenterOnVehicle() {
        isOverviewMode = false
        isFollowingVehicle = true
        updateVehicleLocation(AppState.shared.currentLocation)
    }

    func toggleRouteOverview() {
        guard let route = AppState.shared.activeRoute else {
            recenterOnVehicle()
            return
        }
        isOverviewMode.toggle()
        if isOverviewMode {
            isFollowingVehicle = false
            fitRouteInSafeArea(route)
        } else {
            recenterOnVehicle()
        }
    }

    func focus(on poi: POIItem) {
        isFollowingVehicle = false
        let region = MKCoordinateRegion(center: poi.coordinate, latitudinalMeters: 900, longitudinalMeters: 900)
        mapView.setRegion(region, animated: true)
    }

    func displayRoute(_ route: MKRoute?) {
        if !routeOverlays.isEmpty {
            mapView.removeOverlays(routeOverlays)
            routeOverlays.removeAll()
        }
        lightbarContainer.isHidden = (route == nil || !AppState.shared.isNavigating)
        guard let route else { return }

        // Split polyline into Amap-style traffic-colored segments (Green / Amber / Red / Green)
        let pts = route.polyline.points()
        let count = route.polyline.pointCount
        if count >= 4 {
            let splits: [(Double, Double, UIColor)] = [
                (0.0, 0.42, UIColor(red: 0.0, green: 0.80, blue: 0.42, alpha: 1.0)),
                (0.40, 0.68, UIColor(red: 1.0, green: 0.70, blue: 0.0, alpha: 1.0)),
                (0.66, 0.82, UIColor(red: 1.0, green: 0.25, blue: 0.20, alpha: 1.0)),
                (0.80, 1.0, UIColor(red: 0.0, green: 0.80, blue: 0.42, alpha: 1.0))
            ]
            for (startRatio, endRatio, color) in splits {
                let sIdx = max(0, min(count - 2, Int(Double(count - 1) * startRatio)))
                let eIdx = max(sIdx + 1, min(count - 1, Int(Double(count - 1) * endRatio)))
                let sliceLen = eIdx - sIdx + 1
                var slice: [MKMapPoint] = []
                slice.reserveCapacity(sliceLen)
                for i in sIdx...eIdx {
                    slice.append(pts[i])
                }
                let seg = TrafficSegmentPolyline(points: &slice, count: slice.count)
                seg.trafficColor = color
                routeOverlays.append(seg)
            }
        } else {
            let seg = TrafficSegmentPolyline(points: pts, count: count)
            routeOverlays.append(seg)
        }

        mapView.addOverlays(routeOverlays)
        isFollowingVehicle = false
        fitRouteInSafeArea(route)
    }

    private func fitRouteInSafeArea(_ route: MKRoute) {
        let safe = view.safeAreaInsets
        let padding = UIEdgeInsets(
            top: max(48, safe.top + 24),
            left: max(48, safe.left + 24),
            bottom: max(56, safe.bottom + 24),
            right: max(68, safe.right + 32)
        )
        mapView.setVisibleMapRect(route.polyline.boundingMapRect, edgePadding: padding, animated: true)
    }

    func zoom(by factor: Double) {
        isFollowingVehicle = false
        var region = mapView.region
        region.span.latitudeDelta = max(0.002, min(0.5, region.span.latitudeDelta * factor))
        region.span.longitudeDelta = max(0.002, min(0.5, region.span.longitudeDelta * factor))
        mapView.setRegion(region, animated: true)
    }

    func pan(direction: CPMapTemplate.PanDirection) {
        isFollowingVehicle = false
        var center = mapView.region.center
        let stepLat = mapView.region.span.latitudeDelta * 0.25
        let stepLon = mapView.region.span.longitudeDelta * 0.25

        if direction.contains(.up) { center.latitude += stepLat }
        if direction.contains(.down) { center.latitude -= stepLat }
        if direction.contains(.left) { center.longitude -= stepLon }
        if direction.contains(.right) { center.longitude += stepLon }

        mapView.setCenter(center, animated: true)
    }

    func pan(translation: CGPoint) {
        isFollowingVehicle = false
        let currentPoint = mapView.convert(mapView.centerCoordinate, toPointTo: mapView)
        let newPoint = CGPoint(x: currentPoint.x - translation.x, y: currentPoint.y - translation.y)
        let newCoord = mapView.convert(newPoint, toCoordinateFrom: mapView)
        mapView.setCenter(newCoord, animated: false)
    }
}

extension CarPlayMapViewController: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        if annotation is MKUserLocation { return nil }

        if let poiAnn = annotation as? POIAnnotation {
            let identifier = "POIAnnotationView"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: poiAnn, reuseIdentifier: identifier)

            view.annotation = poiAnn
            view.canShowCallout = true
            view.glyphText = nil
            view.glyphImage = UIImage(systemName: poiAnn.poi.category.systemImageName)
            view.displayPriority = poiAnn.poi.category == .speedCamera ? .required : .defaultHigh

            switch poiAnn.poi.category {
            case .parking:
                view.markerTintColor = .systemBlue
                if let count = poiAnn.poi.availableCount {
                    view.glyphImage = nil
                    view.glyphText = "\(count)"
                }
            case .evCharging:
                view.markerTintColor = .systemGreen
            case .gasStation:
                view.markerTintColor = .systemOrange
            case .speedCamera:
                view.markerTintColor = .systemRed
                if let limit = poiAnn.poi.speedLimitKmh {
                    view.glyphImage = nil
                    view.glyphText = "\(limit)"
                }
            case .trafficIncident:
                view.markerTintColor = .systemYellow
            }
            return view
        }

        // Customizable Waterdrop / Volvo XC60 / Shin-chan / Bluebird / Sport / Arrow / Cyber vehicle marker
        let style = AppState.shared.vehicleIconStyle
        if style == .shinchan {
            let shinID = "ShinchanVehicleMarker"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: shinID)
                ?? MKAnnotationView(annotation: annotation, reuseIdentifier: shinID)
            view.annotation = annotation
            view.image = Self.makeShinchanMarkerImage()
            view.centerOffset = CGPoint(x: 0, y: -4)
            view.displayPriority = .required
            return view
        }

        let vehicleID = "WaterdropVehicleMarker"
        let view = (mapView.dequeueReusableAnnotationView(withIdentifier: vehicleID) as? MKMarkerAnnotationView)
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: vehicleID)
        view.annotation = annotation
        switch style {
        case .xc60:
            view.markerTintColor = UIColor(red: 0.16, green: 0.34, blue: 0.58, alpha: 1.0)
        case .bluebird:
            view.markerTintColor = UIColor(red: 0.05, green: 0.65, blue: 0.91, alpha: 1.0)
        case .shinchan:
            view.markerTintColor = UIColor(red: 0.94, green: 0.22, blue: 0.20, alpha: 1.0)
        case .waterdrop:
            view.markerTintColor = UIColor(red: 0.08, green: 0.72, blue: 0.96, alpha: 1.0)
        case .sport:
            view.markerTintColor = UIColor.systemRed
        case .arrow:
            view.markerTintColor = UIColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 1.0)
        case .cyber:
            view.markerTintColor = UIColor(red: 0.0, green: 0.75, blue: 0.45, alpha: 1.0)
        }
        view.glyphImage = UIImage(systemName: style.systemSymbolName)
        view.glyphTintColor = .white
        view.displayPriority = .required
        return view
    }

    private static func makeShinchanMarkerImage() -> UIImage {
        let size = CGSize(width: 46, height: 50)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            // Forward red-yellow pointer tip at top
            cg.setFillColor(UIColor.systemYellow.cgColor)
            cg.move(to: CGPoint(x: 23, y: 1))
            cg.addLine(to: CGPoint(x: 31, y: 12))
            cg.addLine(to: CGPoint(x: 15, y: 12))
            cg.closePath()
            cg.fillPath()

            // Red badge circle with yellow border
            let badgeRect = CGRect(x: 5, y: 8, width: 36, height: 36)
            cg.setFillColor(UIColor(red: 0.94, green: 0.22, blue: 0.20, alpha: 1).cgColor)
            cg.fillEllipse(in: badgeRect)
            cg.setStrokeColor(UIColor.systemYellow.cgColor)
            cg.setLineWidth(3)
            cg.strokeEllipse(in: badgeRect)

            // Face
            let faceRect = CGRect(x: 11, y: 15, width: 24, height: 21)
            cg.setFillColor(UIColor(red: 1.0, green: 0.85, blue: 0.72, alpha: 1).cgColor)
            cg.fillEllipse(in: faceRect)

            // Hair cap
            cg.setFillColor(UIColor.black.cgColor)
            cg.fillEllipse(in: CGRect(x: 13, y: 12, width: 20, height: 7))

            // Iconic thick black eyebrows
            cg.setLineWidth(3.5)
            cg.setLineCap(.round)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.move(to: CGPoint(x: 14, y: 21))
            cg.addLine(to: CGPoint(x: 21, y: 20))
            cg.move(to: CGPoint(x: 25, y: 20))
            cg.addLine(to: CGPoint(x: 32, y: 21))
            cg.strokePath()

            // Eyes
            cg.setFillColor(UIColor.black.cgColor)
            cg.fillEllipse(in: CGRect(x: 16, y: 23.5, width: 4, height: 4))
            cg.fillEllipse(in: CGRect(x: 26, y: 23.5, width: 4, height: 4))

            // Rosy cheeks + cute O-mouth
            cg.setFillColor(UIColor.systemPink.withAlphaComponent(0.55).cgColor)
            cg.fillEllipse(in: CGRect(x: 12.5, y: 28, width: 4.5, height: 3.5))
            cg.fillEllipse(in: CGRect(x: 29, y: 28, width: 4.5, height: 3.5))

            cg.setFillColor(UIColor(red: 0.88, green: 0.22, blue: 0.25, alpha: 1).cgColor)
            cg.fillEllipse(in: CGRect(x: 20.5, y: 29.5, width: 5, height: 4.5))
        }
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let seg = overlay as? TrafficSegmentPolyline {
            let renderer = MKPolylineRenderer(polyline: seg)
            renderer.strokeColor = seg.trafficColor
            renderer.lineWidth = 8.5
            renderer.lineCap = .round
            renderer.lineJoin = .round
            return renderer
        }
        if let polyline = overlay as? MKPolyline {
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = UIColor(red: 0.0, green: 0.80, blue: 0.42, alpha: 1.0)
            renderer.lineWidth = 8.5
            renderer.lineCap = .round
            return renderer
        }
        return MKOverlayRenderer(overlay: overlay)
    }
}
