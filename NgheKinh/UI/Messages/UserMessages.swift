import Foundation

/// Thông báo ngắn ở đáy màn hình. [id] tăng dần, để hiện lần lượt rồi xoá đúng thông báo đã hiện.
enum UserMessage: Identifiable, Equatable {
    /// - long: hiện lâu hơn, cho lời dài (như báo mất mạng) để người lớn tuổi kịp đọc
    case text(id: Int, text: String, long: Bool)
    /// "Nghe tiếp từ 12:34" khi mở bài [trackId] đang nghe dở, kèm nút "Nghe từ đầu".
    case resumed(id: Int, positionMs: Int64, trackId: String)
    /**
     Vừa bỏ lưu bài [trackId] ở tab Của tôi (bài biến mất khỏi "Bài nghe đã lưu"), kèm nút "Lấy lại" phòng khi chạm nhầm
     vào hình trái tim.
     */
    case unfavorited(id: Int, trackId: String, title: String)

    var id: Int {
        switch self {
        case .text(let id, _, _), .resumed(let id, _, _), .unfavorited(let id, _, _):
            return id
        }
    }

    var displayText: String {
        switch self {
        case .text(_, let text, _): return text
        case .resumed(_, let positionMs, _): return "Nghe tiếp từ \(formatClock(positionMs))"
        case .unfavorited(_, _, let title): return "Đã bỏ lưu bài “\(title)”"
        }
    }

    var actionLabel: String? {
        switch self {
        case .text: return nil
        case .resumed: return "Nghe từ đầu"
        case .unfavorited: return "Lấy lại"
        }
    }

    var isResumed: Bool {
        if case .resumed = self { return true }
        return false
    }

    /// Hiện lâu hơn: "Lấy lại" bài vừa bỏ lưu, và lời dài như báo mất mạng, để người lớn tuổi kịp đọc và bấm.
    var showsLong: Bool {
        switch self {
        case .text(_, _, let long): return long
        case .unfavorited: return true
        case .resumed: return false
        }
    }
}

/**
 Hàng đợi thông báo dùng chung toàn app: màn hình thêm thông báo vào đây, RootView hiện lần lượt rồi báo lại là đã hiện.
 */
@MainActor
final class UserMessageQueue: ObservableObject {
    @Published private(set) var messages: [UserMessage] = []
    private var nextId = 0

    func showText(_ text: String, long: Bool = false) {
        add { .text(id: $0, text: text, long: long) }
    }

    func showResumed(positionMs: Int64, trackId: String) {
        add { .resumed(id: $0, positionMs: positionMs, trackId: trackId) }
    }

    func showUnfavorited(trackId: String, title: String) {
        add { .unfavorited(id: $0, trackId: trackId, title: title) }
    }

    func markShown(_ id: Int) {
        messages.removeAll { $0.id == id }
    }

    /// Đã sang bài [trackId]: bỏ các thông báo "Nghe tiếp từ…" của bài khác, không còn đúng nữa.
    func dropResumed(except trackId: String) {
        messages.removeAll { message in
            if case .resumed(_, _, let id) = message { return id != trackId }
            return false
        }
    }

    private func add(_ create: (Int) -> UserMessage) {
        nextId += 1
        messages.append(create(nextId))
    }
}
