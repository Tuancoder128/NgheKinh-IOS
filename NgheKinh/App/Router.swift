import SwiftUI

/// Các màn hình con, mở chồng lên tab đang chọn.
enum Route: Hashable {
    case category(String)
    case youTubePlaylist(String)
    case spotlight(String)
    case biography(String)
    case prayer(String)
    /// - resume: tụng tiếp ngay chỗ dở lần trước, không hỏi lại (mở từ thẻ "Tụng tiếp" ở Trang chủ)
    case chant(String, resume: Bool)

    /// Màn tụng, văn khấn: không có thanh điều hướng dưới, để chừa chỗ cho chữ tụng (về bằng nút quay lại).
    var isReading: Bool {
        switch self {
        case .chant, .prayer: return true
        default: return false
        }
    }
}

/**
 Điều hướng của cả app, như back stack của bản Android: một tab đang chọn và các màn hình con mở chồng lên; chọn tab
 khác thì các màn hình con đóng hết. Màn hình đang phát mở đè lên tất cả.
 */
@MainActor
final class Router: ObservableObject {
    @Published var tab: AppTab = .home
    @Published var path: [Route] = []
    /// Màn hình đang phát đang mở (chỉ hiện khi có bài đang phát).
    @Published var playerOpen = false

    /// Màn hình trên cùng là màn tụng hay văn khấn.
    var isReading: Bool { path.last?.isReading ?? false }

    func select(_ tab: AppTab) {
        path = []
        self.tab = tab
    }

    func push(_ route: Route) {
        path.append(route)
    }

    func back() {
        if !path.isEmpty { path.removeLast() }
    }

    /// Thay màn hình trên cùng (như sang vị trước, vị sau ở trang tiểu sử), để nút quay lại về thẳng danh sách.
    func replaceTop(_ route: Route) {
        if path.isEmpty {
            path.append(route)
        } else {
            path[path.count - 1] = route
        }
    }

    func openPlayer() {
        playerOpen = true
    }

    func closePlayer() {
        playerOpen = false
    }

    /// Mở bài tụng [chantId] (từ thông báo nhắc tụng): đang mở đúng bài đó thì giữ màn hình đang tụng.
    func openChant(_ chantId: String) {
        playerOpen = false
        if case .chant(let current, _)? = path.last, current == chantId { return }
        path.append(.chant(chantId, resume: false))
    }

    /// Màn hình [route] đang hiện trên cùng: không có màn hình khác hay trình phát che lên.
    func isOnTop(_ route: Route, playerVisible: Bool) -> Bool {
        path.last == route && !playerVisible
    }
}
