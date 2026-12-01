import Foundation

/**
 Đếm thời gian tụng, đọc để ghi vào nhật ký công phu. Chỉ đếm khi màn hình đọc đang hiện trước mặt người dùng, và chữ
 đang chạy ([running]) hay người dùng vừa cuộn bài trong hai phút vừa qua: màn hình để sáng mà không ai đọc thì không
 đếm.
 */
@MainActor
final class PracticeTimer {
    private static let tickSeconds = 30.0
    private static let idleLimit = 120.0

    private let userData: UserDataStore
    private let running: () -> Bool
    private var job: Task<Void, Never>?
    private var lastActivity: TimeInterval = 0
    /// Lần đếm gần nhất; thời gian từ đó tới lúc rời màn hình vẫn được cộng vào.
    private var lastTick: TimeInterval = 0

    init(userData: UserDataStore, running: @escaping () -> Bool) {
        self.userData = userData
        self.running = running
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Người dùng cuộn bài, chạm dòng: đang đọc.
    func onActivity() {
        lastActivity = now
    }

    /// Màn hình đọc hiện ra (mở bài, quay lại app): bắt đầu đếm.
    func start() {
        guard job == nil else { return }
        onActivity()
        lastTick = now
        job = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Self.tickSeconds * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.record()
            }
        }
    }

    /// Màn hình đọc khuất (rời bài, tắt màn hình, sang app khác): ghi nốt phần vừa đọc rồi thôi đếm.
    func stop() {
        guard let ticking = job else { return }
        job = nil
        ticking.cancel()
        record()
    }

    private func record() {
        let current = now
        let seconds = Int(current - lastTick)
        lastTick += Double(seconds)
        if running() || current - lastActivity < Self.idleLimit {
            userData.addPractice(.today(), seconds: seconds)
        }
    }
}
