import CarPlay
import Foundation
import UIKit

/// Builds Apple-compliant CarPlay templates for POI browsing, category shortcuts, search, and road alerts.
@MainActor
enum CarPlayTemplateBuilder {

    static func makeCategoryGridTemplate(
        onSelectCategory: @escaping (POICategory) -> Void,
        onToggleSimDrive: @escaping () -> Void
    ) -> CPGridTemplate {
        let parkingBtn = CPGridButton(
            titleVariants: ["停車場"],
            image: symbolImage("parkingsign.circle.fill", tint: .systemBlue)
        ) { _ in onSelectCategory(.parking) }

        let evBtn = CPGridButton(
            titleVariants: ["充電站"],
            image: symbolImage("bolt.car.fill", tint: .systemGreen)
        ) { _ in onSelectCategory(.evCharging) }

        let gasBtn = CPGridButton(
            titleVariants: ["加油站"],
            image: symbolImage("fuelpump.fill", tint: .systemOrange)
        ) { _ in onSelectCategory(.gasStation) }

        let camBtn = CPGridButton(
            titleVariants: ["測速與路況"],
            image: symbolImage("camera.metering.spot", tint: .systemRed)
        ) { _ in onSelectCategory(.speedCamera) }

        let simTitle = AppState.shared.isSimulatingDrive ? "停止模擬行駛" : "模擬行駛測試"
        let simBtn = CPGridButton(
            titleVariants: [simTitle],
            image: symbolImage("car.fill", tint: .systemTeal)
        ) { _ in onToggleSimDrive() }

        return CPGridTemplate(
            title: "DriveGuard 快捷選單",
            gridButtons: [parkingBtn, evBtn, gasBtn, camBtn, simBtn]
        )
    }

    static func makePOIListTemplate(
        for category: POICategory,
        onSelectPOI: @escaping (POIItem) -> Void
    ) -> CPListTemplate {
        let origin = AppState.shared.currentLocation
        let items: [POIItem]
        if category == .speedCamera {
            items = (AppState.shared.pois(for: .speedCamera) + AppState.shared.pois(for: .trafficIncident))
                .sorted { $0.distance(from: origin) < $1.distance(from: origin) }
        } else {
            items = AppState.shared.pois(for: category)
        }

        let listItems: [CPListItem] = items.map { poi in
            let dist = poi.formattedDistance(from: origin)
            let listItem = CPListItem(
                text: poi.name,
                detailText: "\(dist) · \(poi.detailLine)",
                image: symbolImage(poi.category.systemImageName, tint: tintColor(for: poi.category))
            )
            listItem.accessoryType = .disclosureIndicator
            listItem.handler = { _, completion in
                onSelectPOI(poi)
                completion()
            }
            return listItem
        }

        let sectionHeader = category == .speedCamera ? "附近測速照相與路況" : "附近\(category.displayName)（依距離排序）"
        let section = CPListSection(items: listItems, header: sectionHeader, sectionIndexTitle: nil)
        let template = CPListTemplate(title: category.displayName, sections: [section])
        template.emptyViewTitleVariants = ["附近沒有\(category.displayName)資料"]
        return template
    }

    static func makeNavigationAlert(
        for alert: ActiveRoadAlert,
        onDismiss: @escaping () -> Void,
        onMuteToggle: @escaping () -> Void
    ) -> CPNavigationAlert {
        let primary = CPAlertAction(title: "知道了", style: .default) { _ in
            onDismiss()
        }
        let secondaryTitle = AppState.shared.voiceAlertsEnabled ? "靜音" : "開啟語音"
        let secondary = CPAlertAction(title: secondaryTitle, style: .cancel) { _ in
            onMuteToggle()
        }

        let iconName = alert.poi.category == .speedCamera ? "camera.metering.spot" : "exclamationmark.triangle.fill"
        let tint: UIColor = alert.isOverspeeding ? .systemRed : .systemYellow
        let compactTitle: String = {
            if alert.poi.category == .speedCamera, let limit = alert.poi.speedLimitKmh {
                return alert.isOverspeeding ? "超速！限 \(limit)" : "測速 限 \(limit)"
            }
            return alert.poi.badgeText ?? "前方路況"
        }()
        let compactSub = "\(alert.distanceMeters)m · \(alert.poi.name)"

        return CPNavigationAlert(
            titleVariants: [alert.title, compactTitle],
            subtitleVariants: [alert.subtitle, compactSub],
            image: symbolImage(iconName, tint: tint),
            primaryAction: primary,
            secondaryAction: secondary,
            duration: 8.0
        )
    }

    private static func tintColor(for category: POICategory) -> UIColor {
        switch category {
        case .parking: return .systemBlue
        case .evCharging: return .systemGreen
        case .gasStation: return .systemOrange
        case .speedCamera: return .systemRed
        case .trafficIncident: return .systemYellow
        }
    }

    static func symbolImage(_ systemName: String, tint: UIColor) -> UIImage {
        let config = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        let img = UIImage(systemName: systemName, withConfiguration: config) ?? UIImage()
        return img.withTintColor(tint, renderingMode: .alwaysOriginal)
    }
}
