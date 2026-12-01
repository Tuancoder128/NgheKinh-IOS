import Foundation

/// Giao diện sáng hay tối, chọn ở thẻ "Giao diện" trong Cài đặt. Chưa chọn bao giờ thì là [dark].
enum ThemeMode: String, CaseIterable, Codable {
    case system = "SYSTEM"
    case light = "LIGHT"
    case dark = "DARK"

    var label: String {
        switch self {
        case .system: return "Theo máy"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }
}

/// Cỡ chữ của mọi trang, chọn ở thẻ "Cỡ chữ" đầu tab Cài đặt: [scale] nhân thêm vào cỡ chữ đã đặt trong máy.
enum AppTextSize: String, CaseIterable, Codable {
    case small = "SMALL"
    case normal = "NORMAL"
    case large = "LARGE"
    case larger = "LARGER"
    case largest = "LARGEST"

    var scale: Double {
        switch self {
        case .small: return 0.9
        case .normal: return 1
        case .large: return 1.15
        case .larger: return 1.3
        case .largest: return 1.5
        }
    }

    var label: String {
        switch self {
        case .small: return "Nhỏ"
        case .normal: return "Vừa"
        case .large: return "To"
        case .larger: return "Rất to"
        case .largest: return "To nhất"
        }
    }

    var index: Int { AppTextSize.allCases.firstIndex(of: self) ?? 1 }
}

/// Video YouTube đã xem: lưu kèm tên và kênh để hiện lại trong "Nghe gần đây".
struct RecentVideo: Codable, Hashable {
    let id: String
    let title: String
    /// Kênh đăng video, hoặc tên vị thầy với playlist tự chọn.
    var channel: String?
    var durationSec: Int64?
}

/// Cỡ chữ (pt) mặc định khi đọc văn khấn: to hơn chữ thường để người lớn tuổi dễ đọc.
let defaultReadingTextSize: Double = 22

/// Nền của màn hình đọc (văn khấn, bài tụng).
enum ReadingTheme: String, CaseIterable, Codable {
    /// Theo giao diện sáng, tối.
    case app = "APP"
    /// Giấy kem, chữ nâu đậm như sách kinh in.
    case paper = "PAPER"
    /// Nền trắng, chữ đen đậm nét cho mắt kém.
    case highContrast = "HIGH_CONTRAST"
    /// Nền đen, chữ vàng ấm để tụng ban đêm không chói mắt.
    case night = "NIGHT"

    var label: String {
        switch self {
        case .app: return "Thường"
        case .paper: return "Giấy kem"
        case .highContrast: return "Rõ nét"
        case .night: return "Nền đen"
        }
    }
}

/// Cách hiện bài trên màn hình đọc, chọn bằng nút "Aa". Không lưu lại: mở bài nào cũng hiện [all] trước.
enum ReadingLayout: CaseIterable {
    /// Cả bài, cuộn theo câu đang tụng.
    case all
    /// Chỉ câu đang tụng thật to giữa màn hình: hợp khi đặt máy xa.
    case line

    var label: String {
        switch self {
        case .all: return "Cả bài"
        case .line: return "Từng câu"
        }
    }

    var description: String {
        switch self {
        case .all: return "Cuộn theo câu đang tụng"
        case .line: return "Câu đang tụng thật to, hợp khi đặt máy xa"
        }
    }
}

/// Nền và kiểu chữ người đọc chọn bằng nút "Aa", dùng chung cho văn khấn và bài tụng, lưu lại cho các lần sau.
struct ReadingAppearance: Codable, Equatable {
    var theme: ReadingTheme = .app
    var bold = false
    /// Chữ có chân (serif) như sách in.
    var serif = false
    /// Các hàng chữ cách xa nhau hơn, mắt kém đỡ nhìn nhầm hàng.
    var wideSpacing = false
}

/**
 Nhịp chữ tự chạy khi tụng, tính bằng số chữ mỗi giây; [breath] nhân với chỗ nghỉ ở dấu câu, cuối dòng: nhịp chậm thì
 nghỉ lấy hơi lâu hơn, hợp người lớn tuổi.
 */
enum PaceSpeed: String, CaseIterable, Codable {
    case slow = "SLOW"
    case medium = "MEDIUM"
    case fast = "FAST"
    /// Cho người đã thuộc bài: mỗi chữ chưa tới một phần ba giây.
    case veryFast = "VERY_FAST"

    var wordsPerSecond: Double {
        switch self {
        case .slow: return 1.4
        case .medium: return 1.9
        case .fast: return 2.6
        case .veryFast: return 3.5
        }
    }

    var breath: Double { self == .slow ? 1.5 : 1 }

    var label: String {
        switch self {
        case .slow: return "Chậm"
        case .medium: return "Vừa"
        case .fast: return "Nhanh"
        case .veryFast: return "Rất nhanh"
        }
    }
}

/// Cách chữ tự chạy theo nhịp: nhanh chậm, và có thỉnh chuông ở dấu chuông không.
struct ChantPace: Codable, Equatable {
    var speed: PaceSpeed = .slow
    var bell = true
}

/**
 Nhắc tụng kinh bằng thông báo, lúc [hour]:[minute] mỗi ngày. Mới cài là đã bật sẵn nhắc mỗi ngày và nhắc ngày rằm,
 mùng 1; người dùng tắt được ở thẻ "Nhắc tụng kinh".
 */
struct ReminderSettings: Codable, Equatable {
    var daily = true
    var specialDays = true
    var hour = 19
    var minute = 0

    var enabled: Bool { daily || specialDays }
}

/**
 Người tụng, người khấn: thông tin tự điền vào văn khấn và các chỗ trống trong lời kinh, chỉ lưu trên máy. Chuỗi rỗng
 là chưa ghi: bài để lời nhắc người đọc tự nói.
 */
struct PrayerProfile: Codable, Equatable {
    var name = ""
    var birthYear = ""
    var address = ""
    var dharmaName = ""
    var master = ""
    var shrine = ""
    var wishes: [String] = []
    var askDismissed = false
}

/// Chỗ đang tụng dở một bài tụng: dòng đang tụng, trên tổng số dòng của bài lúc lưu.
struct ReadingProgress: Codable, Equatable {
    let line: Int
    let lineCount: Int

    /// Phần đã tụng, từ 0 đến 1.
    var fraction: Double {
        lineCount <= 1 ? 0 : (Double(line) / Double(lineCount - 1)).clamped(0, 1)
    }
}

/// Danh sách theo thứ tự (mới nhất trước), tra được theo khoá.
struct OrderedMap<Value: Equatable>: Equatable {
    private(set) var keys: [String] = []
    private var storage: [String: Value] = [:]

    init() {}

    init(_ entries: [(String, Value)]) {
        for (key, value) in entries where storage[key] == nil {
            keys.append(key)
            storage[key] = value
        }
    }

    subscript(key: String) -> Value? { storage[key] }

    var entries: [(key: String, value: Value)] { keys.compactMap { key in storage[key].map { (key, $0) } } }
    var isEmpty: Bool { keys.isEmpty }
    var count: Int { keys.count }
    func contains(_ key: String) -> Bool { storage[key] != nil }
}
