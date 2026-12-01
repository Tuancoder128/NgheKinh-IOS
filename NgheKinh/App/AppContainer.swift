import Combine
import Foundation

/// Đang tụng (chữ tự chạy hay đi từng câu) ở màn tụng hoặc văn khấn: lúc đó ẩn trình phát nhỏ cho khỏi bấm nhầm.
@MainActor
final class ChantingState: ObservableObject {
    @Published var active = false
}

/**
 Nơi tạo và giữ các đối tượng dùng chung toàn app (như AppContainer của bản Android). Tạo một lần lúc mở app, ở
 AppDelegate, để bấm vào thông báo nhắc tụng lúc app chưa mở vẫn mở được đúng bài. Là ObservableObject chỉ để các màn
 hình lấy được qua @EnvironmentObject; bản thân nó không đổi.
 */
@MainActor
final class AppContainer: ObservableObject {
    let catalog: CatalogStore
    let userData: UserDataStore
    let network: NetworkMonitor
    let audioCache: AudioCache
    let player: PlayerController
    let messages: UserMessageQueue
    /// Lời bài tụng đã chia dòng, nhớ vài bài gần nhất: dùng chung cho màn tụng, lời chạy theo audio và [chantLengths].
    let chantLines: ChantLines
    /// Độ dài từng bài tụng, để ghi thời gian tụng ước tính trên thẻ bài.
    let chantLengths: ChantLengths
    /// Nhắc giờ tụng kinh mỗi ngày, ngày rằm, mùng 1, ngày vía.
    let reminders: ChantReminders
    let router: Router
    let chanting = ChantingState()

    /// Tiếng chuông khi chữ tự chạy theo nhịp; chỉ tạo khi mở bài tụng hay văn khấn.
    private(set) lazy var chantSounds: ChantSounds = {
        let sounds = ChantSounds()
        sounds.isMainPlaying = { [weak self] in self?.player.nowPlaying.isPlaying ?? false }
        return sounds
    }()

    init() {
        let address = (Bundle.main.object(forInfoDictionaryKey: "CatalogURL") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        catalog = CatalogStore(remoteURL: address.flatMap { $0.isEmpty ? nil : URL(string: $0) })
        userData = UserDataStore()
        network = NetworkMonitor()
        audioCache = AudioCache()
        player = PlayerController(userData: userData, catalog: catalog, network: network, audioCache: audioCache)
        messages = UserMessageQueue()
        chantLines = ChantLines()
        chantLengths = ChantLengths(chantLines: chantLines)
        reminders = ChantReminders(userData: userData, catalog: catalog)
        router = Router()
        chantLengths.start(catalog: catalog)
    }

    /**
     Phát danh sách [tracks] từ bài [index]; bài đó đang nghe dở thì nghe tiếp và báo "Nghe tiếp từ…". Bài đó đang phát
     sẵn thì để yên, không phát lại từ đầu.
     */
    func play(_ tracks: [Track], index: Int) {
        guard tracks.indices.contains(index) else { return }
        let track = tracks[index]
        if player.nowPlaying.trackId == track.id { return }
        let resumeMs = userData.positionOf(track.id)
        player.play(tracks, startIndex: index, startPositionMs: resumeMs, speed: userData.speed)
        if resumeMs > 0 { messages.showResumed(positionMs: resumeMs, trackId: track.id) }
    }

    /// Phát bài [index] rồi mở màn hình đang phát.
    func playAndOpen(_ tracks: [Track], index: Int) {
        play(tracks, index: index)
        router.openPlayer()
    }

    /// Bỏ lưu (hay lưu) bài nghe; bỏ lưu thì báo kèm nút "Lấy lại" phòng khi chạm nhầm.
    func toggleFavorite(_ trackId: String, announceRemoval: Bool = false) {
        let removing = userData.favorites.contains(trackId)
        userData.toggleFavorite(trackId)
        if removing && announceRemoval, let track = catalog.catalog.trackById[trackId] {
            messages.showUnfavorited(trackId: trackId, title: track.title)
        }
    }
}
