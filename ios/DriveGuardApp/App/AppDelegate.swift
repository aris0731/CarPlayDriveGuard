import CarPlay
import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        Task { @MainActor in
            if AppState.shared.allPOIs.isEmpty {
                AppState.shared.allPOIs = POIRepository.shared.loadDefaultTaiwanData()
                let cachedNPA = NPASpeedCameraService.shared.loadCachedCameras()
                if !cachedNPA.isEmpty {
                    AppState.shared.replacePOIs(for: .speedCamera, with: cachedNPA)
                    AppState.shared.npaCameraCount = cachedNPA.count
                }
                AppState.shared.publishWidgetSnapshot()
            }
            // Background auto-refresh Taiwan NPA speed cameras (free open data, no API key needed)
            if let liveCameras = try? await NPASpeedCameraService.shared.fetchTaiwanSpeedCameras(), !liveCameras.isEmpty {
                AppState.shared.replacePOIs(for: .speedCamera, with: liveCameras)
                AppState.shared.npaCameraCount = liveCameras.count
                AppState.shared.lastSyncDescription = "已自動同步警政署 \(liveCameras.count) 支測速"
                AppState.shared.publishWidgetSnapshot()
            }
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if connectingSceneSession.role == .carTemplateApplication {
            let config = UISceneConfiguration(name: "CarPlay Configuration", sessionRole: connectingSceneSession.role)
            config.delegateClass = CarPlaySceneDelegate.self
            return config
        }

        let config = UISceneConfiguration(name: "Phone Configuration", sessionRole: connectingSceneSession.role)
        config.delegateClass = PhoneSceneDelegate.self
        return config
    }
}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: PhoneRootView())
        self.window = window
        window.makeKeyAndVisible()

        Task { @MainActor in
            LocationManager.shared.requestPermissionAndStart()
        }
    }
}
