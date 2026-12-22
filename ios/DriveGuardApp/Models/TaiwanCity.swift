import CoreLocation
import Foundation

/// All 22 Taiwan cities/counties mapped to official TDX API city codes and map center coordinates.
enum TaiwanCity: String, CaseIterable, Identifiable, Codable {
    case taipei = "Taipei"
    case newTaipei = "NewTaipei"
    case keelung = "Keelung"
    case taoyuan = "Taoyuan"
    case hsinchu = "Hsinchu"
    case hsinchuCounty = "HsinchuCounty"
    case miaoliCounty = "MiaoliCounty"
    case taichung = "Taichung"
    case changhuaCounty = "ChanghuaCounty"
    case nantouCounty = "NantouCounty"
    case yunlinCounty = "YunlinCounty"
    case chiayi = "Chiayi"
    case chiayiCounty = "ChiayiCounty"
    case tainan = "Tainan"
    case kaohsiung = "Kaohsiung"
    case pingtungCounty = "PingtungCounty"
    case yilanCounty = "YilanCounty"
    case hualienCounty = "HualienCounty"
    case taitungCounty = "TaitungCounty"
    case penghuCounty = "PenghuCounty"
    case kinmenCounty = "KinmenCounty"
    case lienchiangCounty = "LienchiangCounty"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .taipei: return "臺北市"
        case .newTaipei: return "新北市"
        case .keelung: return "基隆市"
        case .taoyuan: return "桃園市"
        case .hsinchu: return "新竹市"
        case .hsinchuCounty: return "新竹縣"
        case .miaoliCounty: return "苗栗縣"
        case .taichung: return "臺中市"
        case .changhuaCounty: return "彰化縣"
        case .nantouCounty: return "南投縣"
        case .yunlinCounty: return "雲林縣"
        case .chiayi: return "嘉義市"
        case .chiayiCounty: return "嘉義縣"
        case .tainan: return "臺南市"
        case .kaohsiung: return "高雄市"
        case .pingtungCounty: return "屏東縣"
        case .yilanCounty: return "宜蘭縣"
        case .hualienCounty: return "花蓮縣"
        case .taitungCounty: return "臺東縣"
        case .penghuCounty: return "澎湖縣"
        case .kinmenCounty: return "金門縣"
        case .lienchiangCounty: return "連江縣"
        }
    }

    var centerCoordinate: CLLocationCoordinate2D {
        switch self {
        case .taipei: return CLLocationCoordinate2D(latitude: 25.0418, longitude: 121.5550)
        case .newTaipei: return CLLocationCoordinate2D(latitude: 25.0120, longitude: 121.4657)
        case .keelung: return CLLocationCoordinate2D(latitude: 25.1276, longitude: 121.7392)
        case .taoyuan: return CLLocationCoordinate2D(latitude: 24.9936, longitude: 121.3010)
        case .hsinchu: return CLLocationCoordinate2D(latitude: 24.8138, longitude: 120.9675)
        case .hsinchuCounty: return CLLocationCoordinate2D(latitude: 24.8387, longitude: 121.0177)
        case .miaoliCounty: return CLLocationCoordinate2D(latitude: 24.5602, longitude: 120.8214)
        case .taichung: return CLLocationCoordinate2D(latitude: 24.1477, longitude: 120.6736)
        case .changhuaCounty: return CLLocationCoordinate2D(latitude: 24.0518, longitude: 120.5161)
        case .nantouCounty: return CLLocationCoordinate2D(latitude: 23.9609, longitude: 120.9719)
        case .yunlinCounty: return CLLocationCoordinate2D(latitude: 23.7092, longitude: 120.4313)
        case .chiayi: return CLLocationCoordinate2D(latitude: 23.4801, longitude: 120.4491)
        case .chiayiCounty: return CLLocationCoordinate2D(latitude: 23.4518, longitude: 120.2555)
        case .tainan: return CLLocationCoordinate2D(latitude: 22.9997, longitude: 120.2270)
        case .kaohsiung: return CLLocationCoordinate2D(latitude: 22.6273, longitude: 120.3014)
        case .pingtungCounty: return CLLocationCoordinate2D(latitude: 22.6690, longitude: 120.4861)
        case .yilanCounty: return CLLocationCoordinate2D(latitude: 24.7570, longitude: 121.7530)
        case .hualienCounty: return CLLocationCoordinate2D(latitude: 23.9872, longitude: 121.6015)
        case .taitungCounty: return CLLocationCoordinate2D(latitude: 22.7583, longitude: 121.1444)
        case .penghuCounty: return CLLocationCoordinate2D(latitude: 23.5711, longitude: 119.5793)
        case .kinmenCounty: return CLLocationCoordinate2D(latitude: 24.4493, longitude: 118.3767)
        case .lienchiangCounty: return CLLocationCoordinate2D(latitude: 26.1505, longitude: 119.9499)
        }
    }

    static func nearest(to location: CLLocation) -> TaiwanCity {
        allCases.min { a, b in
            let locA = CLLocation(latitude: a.centerCoordinate.latitude, longitude: a.centerCoordinate.longitude)
            let locB = CLLocation(latitude: b.centerCoordinate.latitude, longitude: b.centerCoordinate.longitude)
            return location.distance(from: locA) < location.distance(from: locB)
        } ?? .taipei
    }
}
