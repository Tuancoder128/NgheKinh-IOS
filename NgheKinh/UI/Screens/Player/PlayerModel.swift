import Combine
import Foundation

/// Lời đã chia dòng của bài đang phát, kèm chỗ bắt đầu của từng bài audio trên cả bộ (kinh dài chia nhiều file).
final class LyricsDocument: @unchecked Sendable {
    let chant: Chant
    let reading: ReadAlongText
    let trackStartMs: [String: Int64]
    let totalMs: Int64

    init(chant: Chant, reading: ReadAlongText, trackStartMs: [String: Int64], totalMs: Int64) {
        self.chant = chant
        self.reading = reading
        self.trackStartMs = trackStartMs
        self.totalMs = totalMs
    }

    /// Khoá lưu mốc khớp lời: kèm số chữ, để khi sửa hay dán lại lời thì mốc của lời cũ tự bỏ.
    var anchorKey: String { "\(chant.id)#\(reading.words.count)" }
}

/// Một bài trong "Danh sách bài" ở màn hình đang phát: tên bài, người tụng và thời lượng (nếu biết).
struct QueueEntry: Equatable {
    let title: String
    let reciter: String?
    let duration: String?
}

/// Màn hình đang phát: lời chạy theo tiếng tụng, cỡ chữ của lời, và các lệnh cần lưu vào máy.
@MainActor
final class PlayerModel: ObservableObject {
    /// Lời của bài đang phát; nil với bài không gắn lời.
    @Published private(set) var lyrics: LyricsDocument?
    let textSize: ReadingTextSize

    private let container: AppContainer
    private var loadedChant: Chant?
    private var loadTask: Task<Void, Never>?
    private var subscriptions = Set<AnyCancellable>()

    init(container: AppContainer) {
        self.container = container
        textSize = ReadingTextSize(userData: container.userData)
        textSize.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        Publishers.CombineLatest(container.player.$nowPlaying.map(\.trackId).removeDuplicates(), container.catalog.$catalog)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] trackId, catalog in self?.update(trackId: trackId, catalog: catalog) }
            .store(in: &subscriptions)
    }

    private func update(trackId: String?, catalog: Catalog) {
        guard let trackId, let chant = catalog.chants.first(where: { $0.trackIds.contains(trackId) }) else {
            loadTask?.cancel()
            loadedChant = nil
            if lyrics != nil { lyrics = nil }
            return
        }
        // Sang phần kế của cùng bộ kinh thì không phải đọc lại lời.
        if loadedChant == chant { return }
        loadedChant = chant
        // Các bài audio nối tiếp nhau thành một dòng thời gian, theo thời lượng ghi trong danh mục.
        var start: Int64 = 0
        var trackStartMs: [String: Int64] = [:]
        for id in chant.trackIds {
            trackStartMs[id] = start
            start += Int64(catalog.trackById[id]?.durationSec ?? 0) * 1000
        }
        let totalMs = start
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            let lines = await self.container.chantLines.lines(of: chant) ?? []
            let document = await Task.detached(priority: .userInitiated) {
                // Không lặp câu "(3 lần)": không chắc người tụng trong audio lặp đủ, mà lời đã khớp theo audio như vậy.
                LyricsDocument(
                    chant: chant,
                    reading: ReadAlongText(lines: lines, spokenWordsOf: { $0.chantedWords() }),
                    trackStartMs: trackStartMs,
                    totalMs: totalMs
                )
            }.value
            guard !Task.isCancelled else { return }
            self.lyrics = document
        }
    }

    /// Hàng đợi kèm người tụng và thời lượng tra trong danh mục.
    func queueEntries() -> [QueueEntry] {
        let catalog = container.catalog.catalog
        return container.player.queue.map { item in
            let track = catalog.trackById[item.mediaId]
            let durationSec = track?.durationSec ?? item.durationMs.map { Int($0 / 1000) }
            let reciter = track?.reciter ?? item.subtitle
            return QueueEntry(
                title: track?.title ?? item.title,
                reciter: reciter.trimmingCharacters(in: .whitespaces).isEmpty ? nil : reciter,
                duration: formatLength(durationSec)
            )
        }
    }

    /**
     Người nghe chạm vào câu [line] ngay khi câu đó bắt đầu được tụng: đặt mốc để lời chạy khớp tiếng tụng. Mốc lưu trên
     máy nên lần nghe sau vẫn khớp; chạm thêm ở các đoạn khác thì càng khớp.
     */
    func syncLyrics(to line: Int) {
        guard let document = lyrics, let trackId = container.player.nowPlaying.trackId,
              let trackStart = document.trackStartMs[trackId] else { return }
        let anchor = LyricsAnchor(timeMs: trackStart + container.player.clock.positionMs,
                                  word: document.reading.firstWordOf(line))
        container.userData.updateLyricsAnchors(document.anchorKey) { $0.withAnchor(anchor) }
    }

    /// Bỏ hết các mốc đã chỉnh của lời đang hiện, quay về ước lượng tụng đều.
    func resetLyricsSync() {
        guard let document = lyrics else { return }
        container.userData.updateLyricsAnchors(document.anchorKey) { _ in [] }
    }

    func setSpeed(_ speed: Double) {
        container.player.setSpeed(speed)
        container.userData.setSpeed(speed)
    }

    func toggleFavorite(_ trackId: String) {
        container.userData.toggleFavorite(trackId)
    }

    func setLyricsTextSize(_ size: Double) { textSize.set(size) }
}
