import Foundation

/// Bài đang phát, như trình phát báo lên giao diện.
struct NowPlaying: Equatable {
    var trackId: String?
    var title = ""
    var subtitle = ""
    var isPlaying = false
    var isBuffering = false
    var durationMs: Int64 = 0
    var hasPrevious = false
    var hasNext = false
    var speed: Double = 1
    /// Vị trí của bài đang phát trong hàng đợi; -1 khi chưa phát gì.
    var queueIndex = -1

    var hasMedia: Bool { trackId != nil }
}

/// Một bài trong hàng đợi đang phát, theo thông tin đã gắn lúc phát.
struct QueueItem: Equatable {
    let mediaId: String
    let title: String
    let subtitle: String
    /// Thời lượng ghi sẵn; nil với bài kinh, tra trong danh mục.
    let durationMs: Int64?
}

enum LoopMode: Equatable {
    case off
    case all
    case one
    /// Mỗi bài được tụng lại [count] lần rồi mới sang bài kế.
    case times(Int)
}

enum SleepTimerState: Equatable {
    case off
    case endOfTrack
    /// Tắt vào lúc [end].
    case at(Date)
}
