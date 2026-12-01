import Combine
import Foundation

/**
 Thẻ "Nghe tiếp từ…" của bài vừa mở: thông báo trong hàng đợi, kèm tên bài, người tụng và chủ đề (ảnh bìa, màu thẻ)
 lấy theo đúng bài đó trong danh mục.
 */
struct ResumeNotice: Equatable {
    let messageId: Int
    let positionMs: Int64
    let trackId: String
    let title: String
    let reciter: String?
    let category: Category?
}

/// State của khung app: thẻ báo mạng, thông báo, thanh phát nhỏ.
@MainActor
final class AppModel: ObservableObject {
    /// Thẻ báo mạng; nil là không báo gì.
    @Published private(set) var networkNotice: NetworkNotice?

    private let container: AppContainer
    private var offlineShown = false
    /// Người dùng đã đóng thẻ báo mất mạng lần này: lần mất mạng sau mới báo lại.
    private var offlineClosed = false
    private var pendingNotice: Task<Void, Never>?
    private var subscriptions = Set<AnyCancellable>()
    private var started = false

    /// Mất mạng bao lâu (giây) mới báo: máy chuyển từ Wi-Fi sang 4G thường mất mạng chốc lát, không cần báo.
    private static let offlineNoticeDelay: UInt64 = 2_000_000_000
    /// Báo "đã có mạng trở lại" trong bao lâu rồi ẩn thẻ.
    private static let backOnlineNoticeTime: UInt64 = 4_000_000_000

    init(container: AppContainer) {
        self.container = container
        container.network.$isOnline
            .removeDuplicates()
            .sink { [weak self] online in self?.networkChanged(online) }
            .store(in: &subscriptions)
        // Lời báo lỗi phát bài dài hai câu: để lâu hơn cho kịp đọc.
        container.player.errors
            .sink { [weak container] message in container?.messages.showText(message, long: true) }
            .store(in: &subscriptions)
        // Sang bài khác thì thôi báo "Nghe tiếp từ…" của bài trước, kẻo bấm "Từ đầu" lại tua bài mới.
        container.player.$nowPlaying
            .map(\.trackId)
            .removeDuplicates()
            .sink { [weak container] trackId in
                if let trackId { container?.messages.dropResumed(except: trackId) }
            }
            .store(in: &subscriptions)
    }

    /// Đọc danh mục (lần đầu), rồi tải bản mới nếu có link; xin quyền nhắc tụng và hẹn lại giờ nhắc.
    func start() async {
        guard !started else { return }
        started = true
        await container.catalog.ensureLoaded()
        // Nhắc tụng kinh bật sẵn: xin quyền hiện thông báo ngay khi mở app, để tới giờ thì lời nhắc hiện ra được.
        if container.userData.reminder.enabled { _ = await container.reminders.requestPermission() }
        container.reminders.reschedule()
        _ = await container.catalog.refresh()
    }

    // MARK: - Thông báo

    func onMessageAction(_ message: UserMessage) {
        switch message {
        case .resumed(_, _, let trackId):
            // "Nghe từ đầu": chỉ tua khi vẫn đang phát đúng bài vừa nghe tiếp.
            if container.player.nowPlaying.trackId == trackId { container.player.seekTo(0) }
        case .unfavorited(_, let trackId, _):
            // "Lấy lại": lưu lại bài vừa bỏ lưu, trừ khi người dùng đã tự lưu lại rồi.
            if !container.userData.favorites.contains(trackId) { container.userData.toggleFavorite(trackId) }
        case .text:
            break
        }
    }

    func onMessageShown(_ id: Int) {
        container.messages.markShown(id)
    }

    /// Thẻ "Nghe tiếp từ…" khi thông báo đang tới lượt hiện là "Nghe tiếp từ…".
    func resumeNotice(_ messages: [UserMessage], catalog: Catalog, nowPlaying: NowPlaying) -> ResumeNotice? {
        guard case .resumed(let id, let positionMs, let trackId)? = messages.first else { return nil }
        let track = catalog.trackById[trackId]
        return ResumeNotice(
            messageId: id,
            positionMs: positionMs,
            trackId: trackId,
            title: track?.title ?? nowPlaying.title,
            reciter: track?.reciter,
            category: track.flatMap { catalog.categoryById[$0.categoryId] }
        )
    }

    // MARK: - Mạng

    /// Bấm ✕ ở thẻ báo mất mạng.
    func closeOfflineNotice() {
        offlineClosed = true
        if networkNotice == .offline { networkNotice = nil }
    }

    /**
     Mất mạng quá 2 giây mới báo, để lúc máy chuyển từ Wi-Fi sang 4G không báo nhầm; có mạng lại thì báo 4 giây rồi ẩn.
     */
    private func networkChanged(_ online: Bool) {
        pendingNotice?.cancel()
        pendingNotice = Task { [weak self] in
            if !online {
                try? await Task.sleep(nanoseconds: Self.offlineNoticeDelay)
                guard !Task.isCancelled, let self else { return }
                // Lần mất mạng mới: báo lại, dù lần trước đã đóng thẻ.
                self.offlineClosed = false
                self.offlineShown = true
                self.networkNotice = .offline
                return
            }
            guard let self else { return }
            if self.offlineShown {
                self.offlineShown = false
                self.networkNotice = .backOnline
                try? await Task.sleep(nanoseconds: Self.backOnlineNoticeTime)
                guard !Task.isCancelled else { return }
            }
            self.networkNotice = nil
        }
    }
}

extension NowPlaying {
    /// Thanh phát nhỏ của bài đang phát; nil khi chưa có bài nào được phát.
    func miniPlayerState(_ catalog: Catalog) -> MiniPlayerState? {
        guard hasMedia else { return nil }
        let track = trackId.flatMap { catalog.trackById[$0] }
        let catalogMs = Int64(track?.durationSec ?? 0) * 1000
        return MiniPlayerState(
            title: title,
            subtitle: subtitle,
            category: track.flatMap { catalog.categoryById[$0.categoryId] },
            isPlaying: isPlaying,
            isBuffering: isBuffering,
            hasNext: hasNext,
            durationMs: durationMs > 0 ? durationMs : catalogMs
        )
    }
}
