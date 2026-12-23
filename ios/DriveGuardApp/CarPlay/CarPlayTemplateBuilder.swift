import CarPlay
import Foundation
import UIKit

/// Builds Apple-compliant CarPlay templates for POI browsing, category shortcuts, search, and road alerts.
@MainActor
enum CarPlayTemplateBuilder {

    static func makeCategoryGridTemplate(
        onSelectCategory: @escaping (POICategory) -> Void,
        onSelectHome: @escaping () -> Void,
        onSelectWork: @escaping () -> Void,
        onSelectFavorites: @escaping () -> Void,
        onToggleSimDrive: @escaping () -> Void
    ) -> CPGridTemplate {
        let homeBtn = CPGridButton(
            titleVariants: [AppState.shared.homePlace != nil ? "回家" : "未設家"],
            image: symbolImage("house.fill", tint: .systemCyan)
        ) { _ in onSelectHome() }

        let workBtn = CPGridButton(
            titleVariants: [AppState.shared.workPlace != nil ? "去公司" : "未設公司"],
            image: symbolImage("building.2.fill", tint: .systemIndigo)
        ) { _ in onSelectWork() }

        let favBtn = CPGridButton(
            titleVariants: ["最愛地點"],
            image: symbolImage("star.fill", tint: .systemYellow)
        ) { _ in onSelectFavorites() }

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

        let simTitle = AppState.shared.isSimulatingDrive ? "停止模擬" : "模擬行駛"
        let simBtn = CPGridButton(
            titleVariants: [simTitle],
            image: symbolImage("car.fill", tint: .systemTeal)
        ) { _ in onToggleSimDrive() }

        return CPGridTemplate(
            title: "青鳥地圖 快捷選單",
            gridButtons: [homeBtn, workBtn, favBtn, parkingBtn, evBtn, gasBtn, camBtn, simBtn]
        )
    }

    static func makeVoicePackListTemplate(
        onSelectVerbosity: @escaping (GuidanceVerbosityMode) -> Void,
        onSelectOutputRoute: @escaping (AudioOutputRouteMode) -> Void,
        onSelectPack: @escaping (VoicePackStyle) -> Void
    ) -> CPListTemplate {
        let state = AppState.shared

        let verbosityItems: [CPListItem] = GuidanceVerbosityMode.allCases.map { mode in
            let active = (mode == state.guidanceVerbosityMode)
            let item = CPListItem(
                text: "\(active ? "✓ " : "")\(mode.displayName)",
                detailText: nil,
                image: symbolImage(mode.systemSymbolName, tint: active ? .systemGreen : .systemGray)
            )
            item.handler = { _, completion in
                onSelectVerbosity(mode)
                completion()
            }
            return item
        }

        let routeItems: [CPListItem] = AudioOutputRouteMode.allCases.map { route in
            let active = (route == state.audioOutputRouteMode)
            let item = CPListItem(
                text: "\(active ? "✓ " : "")\(route.shortTitle)",
                detailText: route.hintDescription,
                image: symbolImage(
                    route == .bluetoothHFP ? "phone.wave.2.fill" : (route == .phoneSpeaker ? "iphone.radiowaves.left.and.right" : "car.fill"),
                    tint: active ? .systemGreen : .systemBlue
                )
            )
            item.handler = { _, completion in
                onSelectOutputRoute(route)
                completion()
            }
            return item
        }

        let packItems: [CPListItem] = VoicePackStyle.allCases.map { pack in
            let active = (pack == state.voicePackStyle)
            let item = CPListItem(
                text: "\(active ? "✓ " : "")\(pack.displayName)",
                detailText: pack.shortDescription,
                image: symbolImage(
                    active ? "speaker.wave.3.fill" : "speaker.wave.2.fill",
                    tint: active ? .systemGreen : .systemCyan
                )
            )
            item.handler = { _, completion in
                onSelectPack(pack)
                completion()
            }
            return item
        }

        return CPListTemplate(
            title: "聲音模式與語音包",
            sections: [
                CPListSection(items: verbosityItems, header: "播報模式（詳細 / 僅警示 / 靜音）", sectionIndexTitle: nil),
                CPListSection(items: routeItems, header: "車載音訊輸出通道", sectionIndexTitle: nil),
                CPListSection(items: packItems, header: "導航語音角色包（點選立即試聽並套用）", sectionIndexTitle: nil)
            ]
        )
    }

    static func makeFavoritesListTemplate(
        onSelectPOI: @escaping (POIItem) -> Void
    ) -> CPListTemplate {
        let origin = AppState.shared.currentLocation
        var sections: [CPListSection] = []

        var quickItems: [CPListItem] = []
        if let home = AppState.shared.homePlace {
            let item = CPListItem(
                text: "🏠 家 · \(home.name)",
                detailText: "\(home.formattedDistance(from: origin)) · \(home.subtitle)",
                image: symbolImage("house.fill", tint: .systemCyan)
            )
            item.handler = { _, done in onSelectPOI(home); done() }
            quickItems.append(item)
        }
        if let work = AppState.shared.workPlace {
            let item = CPListItem(
                text: "🏢 公司 · \(work.name)",
                detailText: "\(work.formattedDistance(from: origin)) · \(work.subtitle)",
                image: symbolImage("building.2.fill", tint: .systemIndigo)
            )
            item.handler = { _, done in onSelectPOI(work); done() }
            quickItems.append(item)
        }
        if !quickItems.isEmpty {
            sections.append(CPListSection(items: quickItems, header: "家與公司", sectionIndexTitle: nil))
        }

        let favItems: [CPListItem] = AppState.shared.favoritePlaces.map { poi in
            let item = CPListItem(
                text: poi.name,
                detailText: "\(poi.formattedDistance(from: origin)) · \(poi.subtitle)",
                image: symbolImage("star.fill", tint: .systemYellow)
            )
            item.handler = { _, done in onSelectPOI(poi); done() }
            return item
        }
        if !favItems.isEmpty {
            sections.append(CPListSection(items: favItems, header: "我的最愛地點", sectionIndexTitle: nil))
        }

        let template = CPListTemplate(title: "最愛地點", sections: sections)
        template.emptyViewTitleVariants = ["尚未設定家、公司或最愛地點"]
        template.emptyViewSubtitleVariants = ["請先在 iPhone 青鳥地圖中搜尋並收藏常用地點"]
        return template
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
        let subtitles: [String] = alert.subtitle.isEmpty ? [] : [alert.subtitle]

        return CPNavigationAlert(
            titleVariants: [alert.title],
            subtitleVariants: subtitles,
            image: symbolImage(iconName, tint: tint),
            primaryAction: primary,
            secondaryAction: secondary,
            duration: 6.0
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
