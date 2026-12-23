import AVFoundation
import CoreLocation
import Foundation

/// Monitors proximity to speed cameras and road incidents, triggering CarPlay banners and Traditional Chinese TTS.
@MainActor
final class SpeedAlertEngine {
    static let shared = SpeedAlertEngine()

    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenAlertTime: [String: Date] = [:]
    private let cooldownSeconds: TimeInterval = 25

    var onAlertChanged: ((ActiveRoadAlert?) -> Void)?

    private init() {
        configureAudioSession()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playback,
            mode: .voicePrompt,
            options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]
        )
    }

    func evaluate(location: CLLocation, speedKmh: Int) {
        let state = AppState.shared
        let threshold = state.alertDistanceMeters

        let lat0 = location.coordinate.latitude
        let lon0 = location.coordinate.longitude
        let degMargin = (threshold / 100_000.0) + 0.002

        let candidates = state.allPOIs.filter {
            ($0.category == .speedCamera || $0.category == .trafficIncident)
                && state.enabledCategories.contains($0.category)
                && abs($0.latitude - lat0) <= degMargin
                && abs($0.longitude - lon0) <= degMargin
        }

        let closest = candidates
            .map { (poi: $0, distance: $0.distance(from: location)) }
            .filter { $0.distance <= threshold }
            .sorted { $0.distance < $1.distance }
            .first

        guard let match = closest else {
            if state.activeAlert != nil {
                state.activeAlert = nil
                onAlertChanged?(nil)
            }
            return
        }

        let limit = match.poi.speedLimitKmh ?? 0
        let overspeed = match.poi.category == .speedCamera && limit > 0 && speedKmh > limit
        let roundedMeters = max(10, Int((match.distance / 10.0).rounded()) * 10)

        let alert = ActiveRoadAlert(
            id: match.poi.id,
            poi: match.poi,
            distanceMeters: roundedMeters,
            isOverspeeding: overspeed
        )

        let previousId = state.activeAlert?.id
        state.activeAlert = alert

        if previousId != alert.id || overspeed {
            onAlertChanged?(alert)
        }

        if state.voiceAlertsEnabled {
            speakIfNeeded(alert: alert)
        }
    }

    private func speakIfNeeded(alert: ActiveRoadAlert) {
        let now = Date()
        if let lastTime = lastSpokenAlertTime[alert.id], now.timeIntervalSince(lastTime) < cooldownSeconds {
            return
        }
        lastSpokenAlertTime[alert.id] = now

        let message: String
        if alert.poi.category == .speedCamera {
            let limit = alert.poi.speedLimitKmh ?? 50
            let isSection = (alert.poi.badgeText ?? "").contains("區間")
            if alert.isOverspeeding {
                message = "前方 \(alert.distanceMeters) 公尺有\(alert.poi.badgeText ?? "測速拍照")，限速 \(limit) 公里，您已超速，請減速慢行。"
            } else if isSection {
                message = "前方 \(alert.distanceMeters) 公尺進入區間測速路段，限速 \(limit) 公里，請注意控制平均車速。"
            } else {
                message = "前方 \(alert.distanceMeters) 公尺有\(alert.poi.badgeText ?? "測速拍照")，限速 \(limit) 公里。"
            }
        } else {
            message = "前方 \(alert.distanceMeters) 公尺路況提醒，\(alert.poi.name)，請注意行車安全。"
        }

        speak(text: message)
    }

    func speak(text: String, interrupt: Bool = true) {
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-TW")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.02
        if interrupt {
            synthesizer.stopSpeaking(at: .word)
        }
        synthesizer.speak(utterance)
    }
}
