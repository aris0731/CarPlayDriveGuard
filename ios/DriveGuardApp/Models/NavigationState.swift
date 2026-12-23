import CoreLocation
import Foundation
import MapKit

enum VehicleIconStyle: String, CaseIterable, Identifiable, Codable {
    case xc60 = "xc60"
    case bluebird = "bluebird"
    case shinchan = "shinchan"
    case waterdrop = "waterdrop"
    case sport = "sport"
    case arrow = "arrow"
    case cyber = "cyber"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .xc60: return "🚙 Volvo XC60 休旅車"
        case .bluebird: return "🐦 飛翔青鳥車標"
        case .shinchan: return "☁️ 3D 雲朵小新（立體）"
        case .waterdrop: return "💧 晶瑩水滴車標"
        case .sport: return "🏎️ 性能超跑"
        case .arrow: return "🧭 經典 3D 箭頭"
        case .cyber: return "🛸 科技光環"
        }
    }

    var systemSymbolName: String {
        switch self {
        case .xc60: return "suv.side.fill"
        case .bluebird: return "bird.fill"
        case .shinchan: return "face.smiling.inverse"
        case .waterdrop: return "drop.fill"
        case .sport: return "car.fill"
        case .arrow: return "location.north.fill"
        case .cyber: return "sparkles"
        }
    }
}

enum VoicePackStyle: String, CaseIterable, Identifiable, Codable {
    case amapClassic = "amap_classic"
    case calmMale = "calm_male"
    case customAudio = "custom_audio"
    case shinChan = "cartoon_shinchan"
    case robotCat = "cartoon_robotcat"
    case animePixie = "cartoon_pixie"
    case pirateCaptain = "cartoon_pirate"
    case taiwanUncle = "taiwan_uncle"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .amapClassic: return "🗺️ 高德經典女聲（預設）"
        case .calmMale: return "🎙️ 沉穩男聲領航"
        case .customAudio: return "🎵 自訂原聲語音包（匯入 MP3/M4A）"
        case .shinChan: return "🖍️ 調皮小新台詞（系統語音模擬）"
        case .robotCat: return "🤖 哆啦萬能機器貓（系統語音模擬）"
        case .animePixie: return "⚡ 萌系元氣小精靈（系統語音模擬）"
        case .pirateCaptain: return "🏴‍☠️ 熱血海賊船長（系統語音模擬）"
        case .taiwanUncle: return "😎 台味熱情大叔"
        }
    }

    var shortDescription: String {
        switch self {
        case .amapClassic: return "俐落精準的高德風標準播報"
        case .calmMale: return "低沉穩重的男聲副駕駛風格"
        case .customAudio: return "播放您自行匯入的真實 MP3/M4A 角色音檔（可匯入真實小新語音檔），未設定槽位自動補播系統語音"
        case .shinChan: return "小新專屬喔呼呼台詞（註：iOS 內建系統語音調音，非原版配音員原聲；欲聽真實原聲請用「自訂原聲語音包」）"
        case .robotCat: return "活潑可愛的未來百寶袋機器貓台詞（系統語音模擬）"
        case .animePixie: return "高甜軟萌的動漫元氣加油台詞（系統語音模擬）"
        case .pirateCaptain: return "熱血冒險的少年動漫船長台詞（系統語音模擬）"
        case .taiwanUncle: return "親切接地氣的台灣老司機語氣"
        }
    }

    var prefersMaleVoice: Bool {
        switch self {
        case .calmMale, .pirateCaptain, .taiwanUncle: return true
        default: return false
        }
    }

    var rateMultiplier: Float {
        switch self {
        case .amapClassic, .customAudio: return 1.02
        case .calmMale: return 0.96
        case .shinChan: return 0.93
        case .robotCat: return 1.07
        case .animePixie: return 1.11
        case .pirateCaptain: return 1.12
        case .taiwanUncle: return 0.99
        }
    }

    /// Pitch tuned automatically depending on whether a native male zh-TW voice is installed.
    func pitchMultiplier(matchedNativeMale: Bool) -> Float {
        switch self {
        case .amapClassic, .customAudio: return 1.04
        case .calmMale: return matchedNativeMale ? 0.94 : 0.76
        case .shinChan: return 1.22
        case .robotCat: return 1.34
        case .animePixie: return 1.54
        case .pirateCaptain: return matchedNativeMale ? 1.08 : 0.88
        case .taiwanUncle: return matchedNativeMale ? 0.98 : 0.82
        }
    }

    var previewSentence: String {
        switch self {
        case .amapClassic:
            return "青鳥地圖為您領航，前方 200 公尺右轉進入忠孝東路，前方有測速拍照，請依速限行駛。"
        case .customAudio:
            return "尚未匯入自訂音檔，請點下方「匯入自訂原聲語音檔」選擇您的 MP3 或 M4A 語音即可直接播放真實原聲。"
        case .calmMale:
            return "出發囉，放心交給我領航。前方 200 公尺右轉進入忠孝東路，前方有測速照相，注意車速。"
        case .shinChan:
            return "喔呼呼～動感光波發射！前面 200 公尺右轉去買巧克比喔，小心前面有測速照相，被拍到美冴會生氣的啦！"
        case .robotCat:
            return "哆啦領航出動！從百寶袋拿出任意門路線囉，前方 200 公尺右轉，小心前面有測速照相喔！"
        case .animePixie:
            return "元氣滿滿出發啾！前方 200 公尺要右轉囉，主人開得超棒的，前面有測速別超速捏！"
        case .pirateCaptain:
            return "全速前進！朝著目的地出航啦！前方 200 公尺右轉，前方有測速埋伏，收一下油門！"
        case .taiwanUncle:
            return "少年仔出發囉！免緊張，前面 200 公尺給它右轉進去，卡緊減速喔，前面有照相機在顧啦！"
        }
    }

    func startNavigationScript(destination: String, minutes: Int, firstTurnSuffix: String?) -> String {
        let base: String
        switch self {
        case .amapClassic, .customAudio:
            base = "青鳥地圖開始導航，前往\(destination)，含即時路況預計 \(minutes) 分鐘。"
        case .calmMale:
            base = "出發囉，目的地\(destination)，預計 \(minutes) 分鐘抵達，請放心交給我領航。"
        case .shinChan:
            base = "喔呼呼～出發兜風囉！帶小白一起去\(destination)，大概 \(minutes) 分鐘就到，動感光波全開！"
        case .robotCat:
            base = "哆啦領航出動！目標\(destination)，用竹蜻蜓路線預計 \(minutes) 分鐘就到囉！"
        case .animePixie:
            base = "元氣滿滿出發啾！帶你去\(destination)，預計 \(minutes) 分鐘，一起開心兜風吧！"
        case .pirateCaptain:
            base = "全速前進！航向\(destination)出航啦，預計 \(minutes) 分鐘抵達寶藏終點！"
        case .taiwanUncle:
            base = "少年仔出發囉！要去\(destination)對吧，大概 \(minutes) 分鐘就到，順順開免緊張！"
        }
        if let suffix = firstTurnSuffix, !suffix.isEmpty {
            return base + suffix
        }
        return base
    }

    func turnFarScript(meters: Int, instruction: String) -> String {
        switch self {
        case .amapClassic, .customAudio: return "前方 \(meters) 公尺，請準備\(instruction)。"
        case .calmMale: return "前方 \(meters) 公尺，準備\(instruction)，可提前變換車道。"
        case .shinChan: return "ㄟ～前面 \(meters) 公尺要準備\(instruction)喔，順便看看路邊有沒有漂亮大姊姊～"
        case .robotCat: return "叮咚！前面 \(meters) 公尺要準備\(instruction)囉，早點靠過去比較安心喔！"
        case .animePixie: return "主人注意喔，前面 \(meters) 公尺準備\(instruction)捏，慢慢換車道就好！"
        case .pirateCaptain: return "瞭望注意！前方 \(meters) 公尺準備\(instruction)，抓穩舵盤！"
        case .taiwanUncle: return "頭家，前面 \(meters) 公尺差不多要準備\(instruction)囉，先打方向燈嘿！"
        }
    }

    func turnMidScript(meters: Int, instruction: String) -> String {
        switch self {
        case .amapClassic, .customAudio: return "前方 \(meters) 公尺，\(instruction)。"
        case .calmMale: return "前方 \(meters) 公尺，\(instruction)，留意左右來車。"
        case .shinChan: return "喔呼呼～前面 \(meters) 公尺要\(instruction)囉，方向燈給它打下去！"
        case .robotCat: return "前方 \(meters) 公尺，記得\(instruction)喔，不要走過頭啦！"
        case .animePixie: return "前面 \(meters) 公尺要\(instruction)囉，開得超穩的！"
        case .pirateCaptain: return "前方 \(meters) 公尺，準備轉舵，\(instruction)！"
        case .taiwanUncle: return "前面 \(meters) 公尺就到路口了，準備給它\(instruction)！"
        }
    }

    func turnNowScript(instruction: String, immediateNext: String?) -> String {
        let chain: String
        if let next = immediateNext, !next.isEmpty {
            switch self {
            case .shinChan: chain = "，轉過去馬上又要\(next)喔"
            case .robotCat: chain = "，轉完馬上接著\(next)喔"
            case .animePixie: chain = "，轉過去馬上要\(next)捏"
            case .pirateCaptain: chain = "，轉完立刻接著\(next)"
            case .taiwanUncle: chain = "，轉過去馬上擱要\(next)喔"
            default: chain = "，轉彎後隨即\(next)"
            }
        } else {
            chain = ""
        }

        switch self {
        case .amapClassic, .customAudio: return "即將\(instruction)\(chain)。"
        case .calmMale: return "現在路口\(instruction)\(chain)。"
        case .shinChan: return "動感光波！就是現在，給它\(instruction)\(chain)！不理不理～"
        case .robotCat: return "就是現在！\(instruction)\(chain)！"
        case .animePixie: return "到路口囉，快快\(instruction)\(chain)啾！"
        case .pirateCaptain: return "滿舵！立刻\(instruction)\(chain)！"
        case .taiwanUncle: return "到了到了，這條給它\(instruction)\(chain)！"
        }
    }

    func arriveSoonScript(meters: Int, destination: String) -> String {
        switch self {
        case .amapClassic, .customAudio: return "前方 \(meters) 公尺即將抵達目的地\(destination)。"
        case .calmMale: return "前方 \(meters) 公尺就快到\(destination)了，可留意停車位置。"
        case .shinChan: return "哇呼～前面 \(meters) 公尺就到\(destination)囉，有巧克比吃嗎？"
        case .robotCat: return "哇！前面 \(meters) 公尺就要到\(destination)囉！"
        case .animePixie: return "耶！前面 \(meters) 公尺就抵達\(destination)啦，辛苦主人囉！"
        case .pirateCaptain: return "發現終點！前方 \(meters) 公尺抵達\(destination)！"
        case .taiwanUncle: return "快到囉！前面 \(meters) 公尺就是\(destination)，慢慢靠邊找車位嘿！"
        }
    }

    func arrivedScript(destination: String) -> String {
        switch self {
        case .amapClassic, .customAudio: return "已抵達目的地\(destination)，導航結束。"
        case .calmMale: return "已抵達\(destination)，祝您一路順心，導航結束。"
        case .shinChan: return "耶～安全抵達\(destination)啦！小白我們下車去玩囉，喔呼呼～"
        case .robotCat: return "鏘鏘！安全抵達\(destination)囉，下次再一起搭任意門出發吧！"
        case .animePixie: return "抵達\(destination)任務完成啾！主人開車最棒了，拜拜囉！"
        case .pirateCaptain: return "登陸成功！抵達\(destination)，這趟航程大勝利！"
        case .taiwanUncle: return "到站囉！\(destination)安全抵達，下車記得帶東西嘿！"
        }
    }

    func speedCameraScript(distanceMeters: Int, limit: Int, badge: String, isOverspeed: Bool, isSection: Bool) -> String {
        if isOverspeed {
            switch self {
            case .amapClassic, .customAudio:
                return "前方 \(distanceMeters) 公尺有\(badge)，限速 \(limit) 公里，您已超速，請減速慢行。"
            case .calmMale:
                return "注意，前方 \(distanceMeters) 公尺有測速，限速 \(limit) 公里，目前超速了，請收油門減速。"
            case .shinChan:
                return "哇呀超速了啦！前面 \(distanceMeters) 公尺限速 \(limit)，快踩煞車，被開罰單就沒錢買動感超人玩具了啦！"
            case .robotCat:
                return "嗚哇超速了啦！前面 \(distanceMeters) 公尺有測速照相，限速 \(limit)，快踩煞車不然荷包要哭哭囉！"
            case .animePixie:
                return "呀！超速了超速了！前面 \(distanceMeters) 公尺限速 \(limit) 公里，主人快減速不要被拍醜照捏！"
            case .pirateCaptain:
                return "警告！前方 \(distanceMeters) 公尺有測速埋伏，限速 \(limit)，快降帆減速！"
            case .taiwanUncle:
                return "哎唷喂呀開太快了！前面 \(distanceMeters) 公尺限速 \(limit)，卡緊放油門，別跟政府繳學費啦！"
            }
        }
        if isSection {
            switch self {
            case .shinChan:
                return "前面 \(distanceMeters) 公尺是區間測速喔，限速 \(limit) 公里，動感超人說要慢慢穩穩開！"
            case .robotCat:
                return "叮咚！前面 \(distanceMeters) 公尺進入區間測速，限速 \(limit) 公里，穩穩開就過關喔！"
            case .animePixie:
                return "前面 \(distanceMeters) 公尺是區間測速路段，限速 \(limit) 公里，我們乖乖控速捏！"
            case .pirateCaptain:
                return "前方 \(distanceMeters) 公尺進入區間測速海域，限速 \(limit)，保持穩定航速！"
            case .taiwanUncle:
                return "注意喔，前面 \(distanceMeters) 公尺是區間測速，限速 \(limit)，照步來慢慢開就好！"
            default:
                return "前方 \(distanceMeters) 公尺進入區間測速路段，限速 \(limit) 公里，請注意控制平均車速。"
            }
        }
        switch self {
        case .amapClassic, .customAudio:
            return "前方 \(distanceMeters) 公尺有\(badge)，限速 \(limit) 公里。"
        case .calmMale:
            return "前方 \(distanceMeters) 公尺有測速照相，限速 \(limit) 公里。"
        case .shinChan:
            return "噓～前面 \(distanceMeters) 公尺有照相機在偷拍喔，限速 \(limit) 公里，乖乖開不要被美冴罵啦！"
        case .robotCat:
            return "小心喔，前面 \(distanceMeters) 公尺有測速相機，限速 \(limit) 公里！"
        case .animePixie:
            return "前面 \(distanceMeters) 公尺有照相機在看喔，限速 \(limit) 公里捏！"
        case .pirateCaptain:
            return "前方 \(distanceMeters) 公尺發現測速點，限速 \(limit) 公里，保持警戒！"
        case .taiwanUncle:
            return "前面 \(distanceMeters) 公尺有照相機喔，限速 \(limit) 公里，顧好油門嘿！"
        }
    }

    func rerouteScript() -> String {
        switch self {
        case .amapClassic, .customAudio: return "您已偏離路線，已為您重新規劃最佳路線。"
        case .calmMale: return "路線已偏離，我已幫您重新計算最佳路線。"
        case .shinChan: return "哎呀走錯路了嗎？沒關係啦～動感小新馬上幫你變出一條新路喔呼呼！"
        case .robotCat: return "咦？走錯路沒關係，哆啦馬上變出新路線囉！"
        case .animePixie: return "哎呀拐彎跑去探險了嗎？馬上幫主人重算新路線啾！"
        case .pirateCaptain: return "偏離航道！沒問題，立刻開闢全新航線！"
        case .taiwanUncle: return "走過頭沒關係啦，我馬上幫你重算一條更順的！"
        }
    }

    func fasterRouteScript(savedMinutes: Int) -> String {
        switch self {
        case .amapClassic, .customAudio: return "前方路況變化，發現更省時路線，可節省約 \(savedMinutes) 分鐘，點擊即可切換。"
        case .calmMale: return "前方有塞車狀況，找到更快的避塞路線可省 \(savedMinutes) 分鐘，點擊即可切換。"
        case .shinChan: return "喔呼呼～發現一條不會塞車的秘密捷徑，可以省 \(savedMinutes) 分鐘喔，快點切過去吧！"
        case .robotCat: return "太棒了！找到一條像任意門一樣快的捷徑，可以省下 \(savedMinutes) 分鐘喔，快點切換吧！"
        case .animePixie: return "主人主人！發現更快不塞車的路線，可以省 \(savedMinutes) 分鐘捏，點一下就能換喔！"
        case .pirateCaptain: return "發現順風捷徑！改走這條能省下 \(savedMinutes) 分鐘，點一下立刻切過去！"
        case .taiwanUncle: return "前面好像在塞車，我幫你找到一條卡緊的路線，省 \(savedMinutes) 分鐘，要不要切過去？"
        }
    }
}

/// Standard 3-level navigation announcement verbosity (mirrors Google Maps / Apple Maps / Amap).
enum GuidanceVerbosityMode: String, CaseIterable, Identifiable, Codable {
    case detailed = "detailed"
    case alertsOnly = "alerts_only"
    case muted = "muted"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .detailed: return "詳細"
        case .alertsOnly: return "僅警示"
        case .muted: return "靜音"
        }
    }

    var displayName: String {
        switch self {
        case .detailed: return "🔊 完整詳細播報（轉彎＋測速＋路況）"
        case .alertsOnly: return "🔔 僅警示模式（只報測速、路況與重算）"
        case .muted: return "🔇 完全靜音（僅畫面提示）"
        }
    }

    var systemSymbolName: String {
        switch self {
        case .detailed: return "speaker.wave.3.fill"
        case .alertsOnly: return "bell.badge.fill"
        case .muted: return "speaker.slash.fill"
        }
    }

    var nextCycledMode: GuidanceVerbosityMode {
        switch self {
        case .detailed: return .alertsOnly
        case .alertsOnly: return .muted
        case .muted: return .detailed
        }
    }
}

/// How navigation prompts mix with car music / Spotify / Apple Music / Podcasts.
enum AudioMixingMode: String, CaseIterable, Identifiable, Codable {
    case duckMusic = "duck_music"
    case pauseSpoken = "pause_spoken"
    case mixOnly = "mix_only"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .duckMusic: return "🎵 壓低背景音樂（預設，講完自動還原）"
        case .pauseSpoken: return "⏸️ 播報時暫停有聲書／Podcast"
        case .mixOnly: return "🔀 與音樂同步混音（不壓低音量）"
        }
    }
}

/// Output routing channel matching Amap / Google Maps / ShenDun speed camera settings.
enum AudioOutputRouteMode: String, CaseIterable, Identifiable, Codable {
    case carMedia = "car_media"
    case bluetoothHFP = "bluetooth_hfp"
    case phoneSpeaker = "phone_speaker"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .carMedia: return "車機媒體 / CarPlay"
        case .bluetoothHFP: return "藍牙電話通道 (HFP)"
        case .phoneSpeaker: return "手機本機喇叭"
        }
    }

    var displayName: String {
        switch self {
        case .carMedia: return "🚗 跟著車機媒體／CarPlay（高音質預設）"
        case .bluetoothHFP: return "📞 強制藍牙電話通道 HFP（聽廣播也能中斷播報）"
        case .phoneSpeaker: return "📱 強制手機本機喇叭（不干擾車內音響）"
        }
    }

    var hintDescription: String {
        switch self {
        case .carMedia: return "連接 CarPlay 或藍牙播手機音樂時音質最清晰，播報完自動恢復音樂音量。"
        case .bluetoothHFP: return "收聽 Volvo 原廠 FM 廣播時也能以通話模式插播測速與轉彎，講完自動切回廣播。"
        case .phoneSpeaker: return "即使手機已連車機藍牙，語音仍由 iPhone 喇叭獨立播出，適合車內乘客休息時使用。"
        }
    }
}

/// 3-step independent navigation volume level (mirrors Google Maps Softer / Normal / Louder).
enum GuidanceVolumePreset: String, CaseIterable, Identifiable, Codable {
    case softer = "softer"
    case normal = "normal"
    case louder = "louder"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .softer: return "較小聲"
        case .normal: return "標準"
        case .louder: return "較大聲"
        }
    }

    var utteranceVolume: Float {
        switch self {
        case .softer: return 0.58
        case .normal: return 0.84
        case .louder: return 1.0
        }
    }
}

struct FasterRouteSuggestion: Equatable {
    let route: MKRoute
    let savedMinutes: Int
    let routeName: String

    static func == (lhs: FasterRouteSuggestion, rhs: FasterRouteSuggestion) -> Bool {
        lhs.savedMinutes == rhs.savedMinutes && lhs.routeName == rhs.routeName
    }
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: - Location & Driving Telemetry
    @Published var currentLocation: CLLocation = CLLocation(latitude: 25.0365, longitude: 121.5645)
    @Published var hasRealGPSFix: Bool = false
    @Published var currentSpeedKmh: Int = 0
    @Published var currentHeading: CLLocationDirection = 0
    @Published var isSimulatingDrive: Bool = false
    @Published var vehicleIconStyle: VehicleIconStyle = VehicleIconStyle(
        rawValue: UserDefaults.standard.string(forKey: "waterdrop.vehicleIcon") ?? "xc60"
    ) ?? .xc60 {
        didSet { UserDefaults.standard.set(vehicleIconStyle.rawValue, forKey: "waterdrop.vehicleIcon") }
    }

    // MARK: - POI & Layers
    @Published var allPOIs: [POIItem] = []
    @Published var enabledCategories: Set<POICategory> = Set(POICategory.allCases)
    @Published var selectedCity: TaiwanCity = .taipei
    @Published var npaCameraCount: Int = 0
    @Published var tdxTrafficCount: Int = 0
    @Published var tdxEVCount: Int = 0
    @Published var lastSyncDescription: String = "內建台灣範例資料"

    // MARK: - Speed Camera, Traffic Alert & Mainstream Navigation Audio Modes
    @Published var activeAlert: ActiveRoadAlert?
    @Published var guidanceVerbosityMode: GuidanceVerbosityMode = GuidanceVerbosityMode(
        rawValue: UserDefaults.standard.string(forKey: "bluebird.audio.verbosity") ?? "detailed"
    ) ?? .detailed {
        didSet {
            UserDefaults.standard.set(guidanceVerbosityMode.rawValue, forKey: "bluebird.audio.verbosity")
            let shouldEnable = (guidanceVerbosityMode != .muted)
            if voiceAlertsEnabled != shouldEnable {
                voiceAlertsEnabled = shouldEnable
            }
        }
    }
    @Published var voiceAlertsEnabled: Bool = (UserDefaults.standard.string(forKey: "bluebird.audio.verbosity") ?? "detailed") != "muted" {
        didSet {
            if !voiceAlertsEnabled && guidanceVerbosityMode != .muted {
                guidanceVerbosityMode = .muted
            } else if voiceAlertsEnabled && guidanceVerbosityMode == .muted {
                guidanceVerbosityMode = .detailed
            }
        }
    }
    @Published var audioMixingMode: AudioMixingMode = AudioMixingMode(
        rawValue: UserDefaults.standard.string(forKey: "bluebird.audio.mixing") ?? "duck_music"
    ) ?? .duckMusic {
        didSet { UserDefaults.standard.set(audioMixingMode.rawValue, forKey: "bluebird.audio.mixing") }
    }
    @Published var audioOutputRouteMode: AudioOutputRouteMode = AudioOutputRouteMode(
        rawValue: UserDefaults.standard.string(forKey: "bluebird.audio.outputRoute") ?? "car_media"
    ) ?? .carMedia {
        didSet { UserDefaults.standard.set(audioOutputRouteMode.rawValue, forKey: "bluebird.audio.outputRoute") }
    }
    @Published var guidanceVolumePreset: GuidanceVolumePreset = GuidanceVolumePreset(
        rawValue: UserDefaults.standard.string(forKey: "bluebird.audio.volume") ?? "louder"
    ) ?? .louder {
        didSet { UserDefaults.standard.set(guidanceVolumePreset.rawValue, forKey: "bluebird.audio.volume") }
    }
    @Published var chimeBeforeAlert: Bool = (UserDefaults.standard.object(forKey: "bluebird.audio.chime") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(chimeBeforeAlert, forKey: "bluebird.audio.chime") }
    }
    @Published var muteDuringPhoneCall: Bool = (UserDefaults.standard.object(forKey: "bluebird.audio.muteInCall") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(muteDuringPhoneCall, forKey: "bluebird.audio.muteInCall") }
    }
    @Published var voicePackStyle: VoicePackStyle = VoicePackStyle(
        rawValue: UserDefaults.standard.string(forKey: "bluebird.voice.pack") ?? "amap_classic"
    ) ?? .amapClassic {
        didSet { UserDefaults.standard.set(voicePackStyle.rawValue, forKey: "bluebird.voice.pack") }
    }
    @Published var turnVoiceAlertsEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.voice.turnPreAlert") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(turnVoiceAlertsEnabled, forKey: "bluebird.voice.turnPreAlert") }
    }
    @Published var alertDistanceMeters: Double = 450
    @Published var isVoicePreviewPlaying: Bool = false

    // MARK: - Navigation State
    @Published var selectedDestination: POIItem?
    @Published var candidateRoutes: [MKRoute] = []
    @Published var selectedRouteIndex: Int = 0
    @Published var activeRoute: MKRoute?
    @Published var isNavigating: Bool = false
    @Published var isRerouting: Bool = false
    @Published var fasterRouteSuggestion: FasterRouteSuggestion?
    @Published var nextStepInstruction: String = ""
    @Published var secondaryStepInstruction: String = ""
    @Published var currentStepDistanceMeters: Double = 0
    @Published var remainingDistanceMeters: Double = 0
    @Published var remainingTimeSeconds: TimeInterval = 0
    @Published var routeProgressFraction: Double = 0
    @Published var lastRouteError: String?

    // MARK: - Route Preferences (Persisted)
    @Published var avoidHighways: Bool = UserDefaults.standard.bool(forKey: "bluebird.route.avoidHighways") {
        didSet { UserDefaults.standard.set(avoidHighways, forKey: "bluebird.route.avoidHighways") }
    }
    @Published var avoidTolls: Bool = UserDefaults.standard.bool(forKey: "bluebird.route.avoidTolls") {
        didSet { UserDefaults.standard.set(avoidTolls, forKey: "bluebird.route.avoidTolls") }
    }
    @Published var autoRerouteEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.route.autoReroute") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(autoRerouteEnabled, forKey: "bluebird.route.autoReroute") }
    }
    @Published var dynamicTrafficCheckEnabled: Bool = (UserDefaults.standard.object(forKey: "bluebird.route.dynamicTraffic") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(dynamicTrafficCheckEnabled, forKey: "bluebird.route.dynamicTraffic") }
    }

    // MARK: - Saved Places (Home, Work, Favorites)
    @Published var homePlace: POIItem? = AppState.loadSavedPOI(forKey: "bluebird.saved.home") {
        didSet { AppState.savePOI(homePlace, forKey: "bluebird.saved.home") }
    }
    @Published var workPlace: POIItem? = AppState.loadSavedPOI(forKey: "bluebird.saved.work") {
        didSet { AppState.savePOI(workPlace, forKey: "bluebird.saved.work") }
    }
    @Published var favoritePlaces: [POIItem] = AppState.loadSavedPOIs(forKey: "bluebird.saved.favorites") {
        didSet { AppState.savePOIs(favoritePlaces, forKey: "bluebird.saved.favorites") }
    }

    // MARK: - TDX API Settings (Optional Live Taiwan Open Data)
    @Published var tdxClientId: String = UserDefaults.standard.string(forKey: "tdx.clientId") ?? "" {
        didSet { UserDefaults.standard.set(tdxClientId, forKey: "tdx.clientId") }
    }
    @Published var tdxClientSecret: String = UserDefaults.standard.string(forKey: "tdx.clientSecret") ?? "" {
        didSet { UserDefaults.standard.set(tdxClientSecret, forKey: "tdx.clientSecret") }
    }

    var visiblePOIs: [POIItem] {
        allPOIs.filter { enabledCategories.contains($0.category) }
    }

    /// Returns nearby POIs within radiusMeters (keeps CarPlay MapKit smooth even with 1,900+ Taiwan-wide NPA speed cameras).
    func nearbyVisiblePOIs(radiusMeters: CLLocationDistance = 15000, maxCount: Int = 180) -> [POIItem] {
        let origin = currentLocation
        let latDelta = radiusMeters / 111_000.0
        let lonDelta = radiusMeters / 100_000.0
        let lat0 = origin.coordinate.latitude
        let lon0 = origin.coordinate.longitude

        return visiblePOIs
            .filter {
                abs($0.latitude - lat0) <= latDelta && abs($0.longitude - lon0) <= lonDelta
            }
            .sorted { $0.distance(from: origin) < $1.distance(from: origin) }
            .prefix(maxCount)
            .map { $0 }
    }

    func replacePOIs(for category: POICategory, with newItems: [POIItem]) {
        guard !newItems.isEmpty else { return }
        allPOIs.removeAll { $0.category == category }
        allPOIs.append(contentsOf: newItems)
    }

    func pois(for category: POICategory) -> [POIItem] {
        allPOIs
            .filter { $0.category == category }
            .sorted { $0.distance(from: currentLocation) < $1.distance(from: currentLocation) }
    }

    func isFavorite(_ poi: POIItem) -> Bool {
        favoritePlaces.contains { $0.id == poi.id || ($0.name == poi.name && abs($0.latitude - poi.latitude) < 0.0002) }
    }

    func toggleFavorite(_ poi: POIItem) {
        if isFavorite(poi) {
            favoritePlaces.removeAll { $0.id == poi.id || ($0.name == poi.name && abs($0.latitude - poi.latitude) < 0.0002) }
        } else {
            favoritePlaces.insert(poi, at: 0)
        }
    }

    private static func savePOI(_ poi: POIItem?, forKey key: String) {
        if let poi, let data = try? JSONEncoder().encode(poi) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private static func loadSavedPOI(forKey key: String) -> POIItem? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(POIItem.self, from: data)
    }

    private static func savePOIs(_ pois: [POIItem], forKey key: String) {
        if let data = try? JSONEncoder().encode(pois) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func loadSavedPOIs(forKey key: String) -> [POIItem] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([POIItem].self, from: data)) ?? []
    }

    func toggleCategory(_ category: POICategory) {
        if enabledCategories.contains(category) {
            enabledCategories.remove(category)
        } else {
            enabledCategories.insert(category)
        }
    }

    func publishWidgetSnapshot() {
        let nearestCam = pois(for: .speedCamera).first
        let nearestParking = pois(for: .parking).first
        let nearestEV = pois(for: .evCharging).first

        let camDistance = nearestCam.map { Int($0.distance(from: currentLocation).rounded()) }
        let camLimit = nearestCam?.speedLimitKmh
        let overspeed = camLimit.map { currentSpeedKmh > $0 } ?? false

        let snapshot = DriveGuardSnapshot(
            updatedAt: Date(),
            currentSpeedKmh: currentSpeedKmh,
            nearestCameraName: nearestCam?.name ?? "附近無測速點",
            nearestCameraDistanceMeters: camDistance,
            nearestCameraLimitKmh: camLimit,
            isOverspeeding: overspeed,
            nearestParkingName: nearestParking?.name ?? "搜尋中",
            nearestParkingSpaces: nearestParking?.availableCount,
            nearestEVName: nearestEV?.name ?? "搜尋中",
            nearestEVAvailable: nearestEV?.availableCount,
            activeRouteDestination: isNavigating ? selectedDestination?.name : nil,
            remainingMinutes: isNavigating ? max(1, Int((remainingTimeSeconds / 60.0).rounded())) : nil
        )
        snapshot.saveToAppGroup()
    }
}
