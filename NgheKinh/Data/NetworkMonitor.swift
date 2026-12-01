import Foundation
import Network

/**
 Điện thoại có mạng hay không, báo lại mỗi khi đổi (bật, tắt Wi-Fi, 4G, đi vào chỗ mất sóng…). Không hỏi được thì
 coi như có mạng, để khỏi báo nhầm là mất mạng.
 */
@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isOnline = true
    /// Mạng tính tiền theo dung lượng (4G, điểm phát Wi-Fi từ điện thoại): không tải sẵn audio để dành.
    @Published private(set) var isExpensive = false

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            let expensive = path.isExpensive
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isOnline != online { self.isOnline = online }
                if self.isExpensive != expensive { self.isExpensive = expensive }
            }
        }
        monitor.start(queue: DispatchQueue(label: "vn.nghekinh.network"))
    }

    /// Có mạng ngay lúc này (hỏi lại hệ thống, không chờ lần báo kế).
    var onlineNow: Bool {
        monitor.currentPath.status == .satisfied
    }
}
