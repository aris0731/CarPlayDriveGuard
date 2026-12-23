import AudioToolbox
import AVFoundation
import CoreLocation
import Foundation

/// Categorizes speech prompts so verbosity modes (Detailed / Alerts Only / Muted) filter like Google Maps / Amap.
enum GuidanceSpeechCategory {
    case turnGuidance
    case roadAlert
    case systemPreview
}

/// Monitors proximity to speed cameras and road incidents, and manages mainstream navigation audio playback:
/// - 3-level verbosity (Detailed / Alerts Only / Muted)
/// - Proper AVAudioSession ducking / pause-spoken / mix-only with automatic deactivation so car music resumes cleanly
/// - Output routing (CarPlay/A2DP Media, Bluetooth HFP Call Channel for FM radio interrupt, or Forced Phone Speaker)
/// - Independent volume preset, pre-alert chime, phone-call auto-mute, and 7 character voice packs
@MainActor
final class SpeedAlertEngine: NSObject {
    static let shared = SpeedAlertEngine()

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var lastSpokenAlertTime: [String: Date] = [:]
    private let cooldownSeconds: TimeInterval = 25
    private var isAudioSessionActive = false

    var onAlertChanged: ((ActiveRoadAlert?) -> Void)?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func applyCurrentAudioSessionConfiguration() {
        let state = AppState.shared
        let session = AVAudioSession.sharedInstance()

        var options: AVAudioSession.CategoryOptions = [.mixWithOthers]
        switch state.audioMixingMode {
        case .duckMusic:
            options.insert(.duckOthers)
        case .pauseSpoken:
            options.insert(.interruptSpokenAudioAndMixWithOthers)
            options.insert(.duckOthers)
        case .mixOnly:
            break
        }

        do {
            switch state.audioOutputRouteMode {
            case .carMedia:
                try session.setCategory(.playback, mode: .voicePrompt, options: options)
                try? session.overrideOutputAudioPort(.none)
            case .bluetoothHFP:
                options.insert(.allowBluetooth)
                try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
                try? session.overrideOutputAudioPort(.none)
            case .phoneSpeaker:
                options.insert(.defaultToSpeaker)
                try session.setCategory(.playAndRecord, mode: .voicePrompt, options: options)
                try? session.overrideOutputAudioPort(.speaker)
            }
        } catch {
            try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers])
        }
    }

    private func activateAudioSessionForPrompt() {
        applyCurrentAudioSessionConfiguration()
        if !isAudioSessionActive {
            try? AVAudioSession.sharedInstance().setActive(true)
            isAudioSessionActive = true
        }
    }

    private func releaseAudioSessionIfIdle() {
        let playerBusy = audioPlayer?.isPlaying == true
        guard !synthesizer.isSpeaking, !playerBusy else { return }
        AppState.shared.isVoicePreviewPlaying = false
        guard isAudioSessionActive else { return }
        isAudioSessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Immediately stops any ongoing voice preview, TTS speech, or custom audio clip and restores car music.
    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        if let player = audioPlayer, player.isPlaying {
            player.stop()
        }
        audioPlayer = nil
        AppState.shared.isVoicePreviewPlaying = false
        if isAudioSessionActive {
            isAudioSessionActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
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

        if state.guidanceVerbosityMode != .muted {
            speakIfNeeded(alert: alert)
        }
    }

    private func speakIfNeeded(alert: ActiveRoadAlert) {
        let now = Date()
        if let lastTime = lastSpokenAlertTime[alert.id], now.timeIntervalSince(lastTime) < cooldownSeconds {
            return
        }
        lastSpokenAlertTime[alert.id] = now

        let pack = AppState.shared.voicePackStyle
        let message: String
        if alert.poi.category == .speedCamera {
            let limit = alert.poi.speedLimitKmh ?? 50
            let badge = alert.poi.badgeText ?? "測速拍照"
            let isSection = badge.contains("區間")
            message = pack.speedCameraScript(
                distanceMeters: alert.distanceMeters,
                limit: limit,
                badge: badge,
                isOverspeed: alert.isOverspeeding,
                isSection: isSection
            )
        } else {
            message = "前方 \(alert.distanceMeters) 公尺路況提醒，\(alert.poi.name)，請注意行車安全。"
        }

        let cueSlot: VoiceAudioCueSlot = alert.poi.category == .speedCamera
            ? (alert.isOverspeeding ? .overspeed : .speedCamera)
            : .speedCamera
        speak(
            text: message,
            interrupt: true,
            category: .roadAlert,
            playChime: AppState.shared.chimeBeforeAlert,
            customCueSlot: cueSlot
        )
    }

    func previewVoicePack(_ pack: VoicePackStyle) {
        AppState.shared.isVoicePreviewPlaying = true
        if pack == .customAudio, let clipURL = CustomVoicePackManager.shared.bestPreviewAudioURL() {
            playCustomAudioClip(url: clipURL, playChime: AppState.shared.chimeBeforeAlert)
            return
        }
        speak(
            text: pack.previewSentence,
            interrupt: true,
            overridePack: pack,
            category: .systemPreview,
            playChime: AppState.shared.chimeBeforeAlert
        )
    }

    func previewCustomCueSlot(_ slot: VoiceAudioCueSlot) {
        guard let url = CustomVoicePackManager.shared.audioURL(for: slot) else { return }
        AppState.shared.isVoicePreviewPlaying = true
        playCustomAudioClip(url: url, playChime: false)
    }

    private func playCustomAudioClip(url: URL, playChime: Bool) {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        audioPlayer?.stop()
        activateAudioSessionForPrompt()
        if playChime {
            AudioServicesPlaySystemSound(1057)
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = AppState.shared.guidanceVolumePreset.utteranceVolume
            player.prepareToPlay()
            self.audioPlayer = player
            player.play()
        } catch {
            AppState.shared.isVoicePreviewPlaying = false
            releaseAudioSessionIfIdle()
        }
    }

    func speak(
        text: String,
        interrupt: Bool = true,
        overridePack: VoicePackStyle? = nil,
        category: GuidanceSpeechCategory = .roadAlert,
        playChime: Bool = false,
        customCueSlot: VoiceAudioCueSlot? = nil
    ) {
        let state = AppState.shared

        // Respect standard 3-level verbosity (Detailed / Alerts Only / Muted)
        switch category {
        case .systemPreview:
            break
        case .turnGuidance:
            guard state.guidanceVerbosityMode == .detailed && state.turnVoiceAlertsEnabled else { return }
        case .roadAlert:
            guard state.guidanceVerbosityMode != .muted else { return }
        }

        // Respect Mute-During-Phone-Call setting (except explicit user preview taps)
        if category != .systemPreview && state.muteDuringPhoneCall {
            if AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint {
                return
            }
        }

        let pack = overridePack ?? state.voicePackStyle

        // If user selected Custom Audio Pack and imported a real MP3/M4A for this slot, play it directly!
        if pack == .customAudio,
           let slot = customCueSlot,
           let clipURL = CustomVoicePackManager.shared.audioURL(for: slot) {
            playCustomAudioClip(url: clipURL, playChime: playChime)
            return
        }

        if interrupt {
            audioPlayer?.stop()
            audioPlayer = nil
        }

        activateAudioSessionForPrompt()

        if playChime {
            // Subtle crisp iOS navigation ding before urgent alerts/turns
            AudioServicesPlaySystemSound(1057)
        }

        let (voice, matchedNativeMale) = resolveVoice(for: pack)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.volume = state.guidanceVolumePreset.utteranceVolume
        utterance.rate = min(
            AVSpeechUtteranceMaximumSpeechRate,
            max(AVSpeechUtteranceMinimumSpeechRate, AVSpeechUtteranceDefaultSpeechRate * pack.rateMultiplier)
        )
        utterance.pitchMultiplier = min(2.0, max(0.5, pack.pitchMultiplier(matchedNativeMale: matchedNativeMale)))
        utterance.preUtteranceDelay = playChime ? 0.16 : 0.0

        if interrupt {
            synthesizer.stopSpeaking(at: .word)
        }
        synthesizer.speak(utterance)
    }

    private func resolveVoice(for pack: VoicePackStyle) -> (AVSpeechSynthesisVoice?, Bool) {
        let allVoices = AVSpeechSynthesisVoice.speechVoices()
        let twVoices = allVoices.filter { $0.language.lowercased().hasPrefix("zh-tw") }
        let pool = twVoices.isEmpty ? allVoices.filter { $0.language.lowercased().hasPrefix("zh") } : twVoices

        let desiredGender: AVSpeechSynthesisVoiceGender = pack.prefersMaleVoice ? .male : .female
        let genderMatched = pool
            .filter { $0.gender == desiredGender }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }

        if let bestGenderVoice = genderMatched.first {
            return (bestGenderVoice, pack.prefersMaleVoice)
        }
        if let bestTW = pool.sorted(by: { $0.quality.rawValue > $1.quality.rawValue }).first {
            return (bestTW, false)
        }
        return (AVSpeechSynthesisVoice(language: "zh-TW"), false)
    }
}

extension SpeedAlertEngine: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.releaseAudioSessionIfIdle()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.releaseAudioSessionIfIdle()
        }
    }
}

extension SpeedAlertEngine: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.audioPlayer = nil
            self.releaseAudioSessionIfIdle()
        }
    }
}
