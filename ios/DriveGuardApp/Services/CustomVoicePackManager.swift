import Foundation

/// Slots for real user-imported audio clips (.mp3 / .m4a / .wav / .aac).
/// Allows drivers to load authentic voice packs (e.g. personal recordings or AI voice clips)
/// while falling back seamlessly to built-in TTS for any unconfigured slot.
enum VoiceAudioCueSlot: String, CaseIterable, Identifiable, Codable {
    case start = "start"
    case turn500 = "turn_500"
    case turn200 = "turn_200"
    case turn50 = "turn_50"
    case speedCamera = "speed_cam"
    case overspeed = "overspeed"
    case reroute = "reroute"
    case arrived = "arrived"
    case preview = "preview"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .start: return "開始導航"
        case .turn500: return "前方 500m 轉彎預報"
        case .turn200: return "前方 200m 轉彎預報"
        case .turn50: return "50m 臨近轉彎"
        case .speedCamera: return "前方測速照相"
        case .overspeed: return "超速警告"
        case .reroute: return "偏離路線重算"
        case .arrived: return "抵達目的地"
        case .preview: return "語音試聽示範"
        }
    }

    var filenameKeywords: [String] {
        switch self {
        case .start: return ["start", "出發", "開始", "導航開始"]
        case .turn500: return ["500", "turn_500", "turn500", "提前轉彎"]
        case .turn200: return ["200", "turn_200", "turn200", "準備轉彎"]
        case .turn50: return ["50", "turn_50", "turn50", "轉彎", "左轉", "右轉", "臨近"]
        case .speedCamera: return ["speed_cam", "camera", "cam", "測速", "照相"]
        case .overspeed: return ["overspeed", "over", "超速", "減速"]
        case .reroute: return ["reroute", "偏離", "重算"]
        case .arrived: return ["arrived", "arrive", "抵達", "到達", "結束"]
        case .preview: return ["preview", "demo", "試聽"]
        }
    }

    static func inferSlot(fromFileName name: String) -> VoiceAudioCueSlot? {
        let lower = name.lowercased()
        // Check more specific slots first (overspeed before speedCamera, 500/200 before 50)
        let ordered: [VoiceAudioCueSlot] = [.overspeed, .speedCamera, .turn500, .turn200, .turn50, .reroute, .arrived, .start, .preview]
        for slot in ordered {
            if slot.filenameKeywords.contains(where: { lower.contains($0) }) {
                return slot
            }
        }
        return nil
    }
}

/// Persists imported user audio files inside Documents/CustomVoicePack so they survive app restarts.
@MainActor
final class CustomVoicePackManager {
    static let shared = CustomVoicePackManager()

    private let fm = FileManager.default
    private let mapKey = "bluebird.customVoicePack.slotFiles"
    private var slotFileNames: [String: String] = [:]

    private init() {
        if let saved = UserDefaults.standard.dictionary(forKey: mapKey) as? [String: String] {
            slotFileNames = saved
        }
    }

    private var packDirectory: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = docs.appendingPathComponent("CustomVoicePack", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    var importedCount: Int {
        VoiceAudioCueSlot.allCases.filter { audioURL(for: $0) != nil }.count
    }

    func audioURL(for slot: VoiceAudioCueSlot) -> URL? {
        guard let fileName = slotFileNames[slot.rawValue] else { return nil }
        let url = packDirectory.appendingPathComponent(fileName)
        return fm.fileExists(atPath: url.path) ? url : nil
    }

    /// Returns any imported audio URL for previewing (prefers `.preview`, falls back to `.start` or first imported clip).
    func bestPreviewAudioURL() -> URL? {
        if let u = audioURL(for: .preview) { return u }
        if let u = audioURL(for: .start) { return u }
        for slot in VoiceAudioCueSlot.allCases {
            if let u = audioURL(for: slot) { return u }
        }
        return nil
    }

    @discardableResult
    func importAudio(from sourceURL: URL, into slot: VoiceAudioCueSlot) throws -> URL {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let ext = sourceURL.pathExtension.isEmpty ? "mp3" : sourceURL.pathExtension.lowercased()
        let destName = "\(slot.rawValue).\(ext)"
        let destURL = packDirectory.appendingPathComponent(destName)

        if let oldName = slotFileNames[slot.rawValue] {
            let oldURL = packDirectory.appendingPathComponent(oldName)
            try? fm.removeItem(at: oldURL)
        }
        if fm.fileExists(atPath: destURL.path) {
            try? fm.removeItem(at: destURL)
        }

        try fm.copyItem(at: sourceURL, to: destURL)
        slotFileNames[slot.rawValue] = destName
        persist()
        return destURL
    }

    /// Batch-imports multiple selected audio files by matching filename keywords (e.g. `overspeed.mp3`, `小新_測速.m4a`).
    /// If only 1 file is selected without a matching keyword, assigns it to `.preview` (or `.start`).
    func batchImport(urls: [URL]) -> (imported: Int, unmatched: [String]) {
        var imported = 0
        var unmatched: [String] = []

        for url in urls {
            let baseName = url.deletingPathExtension().lastPathComponent
            if let slot = VoiceAudioCueSlot.inferSlot(fromFileName: baseName) {
                if (try? importAudio(from: url, into: slot)) != nil {
                    imported += 1
                }
            } else if urls.count == 1 {
                if (try? importAudio(from: url, into: .preview)) != nil {
                    imported += 1
                }
            } else {
                unmatched.append(url.lastPathComponent)
            }
        }
        return (imported, unmatched)
    }

    func removeAudio(for slot: VoiceAudioCueSlot) {
        if let oldName = slotFileNames.removeValue(forKey: slot.rawValue) {
            try? fm.removeItem(at: packDirectory.appendingPathComponent(oldName))
            persist()
        }
    }

    func clearAll() {
        for slot in VoiceAudioCueSlot.allCases {
            removeAudio(for: slot)
        }
    }

    private func persist() {
        UserDefaults.standard.set(slotFileNames, forKey: mapKey)
    }
}
