import AVFoundation

/**
 Tiếng chuông khi chữ tự chạy theo nhịp. Tiếng chuông được tạo một lần, lưu thành file WAV rồi nạp sẵn vào vài trình
 phát nhỏ, để mỗi lần thỉnh là kêu ngay, không trễ nhịp; ba tiếng liền nhau ("OOO") vẫn cùng ngân.
 */
@MainActor
final class ChantSounds {
    /// Đổi số này khi sửa cách tạo tiếng chuông, để máy tạo lại file thay cho file cũ.
    private static let version = 4
    /// Đủ cho ba tiếng chuông thỉnh liền nhau cùng ngân, thêm một tiếng của câu kế.
    private static let maxStreams = 4
    private static let bellVolume: Float = 0.9

    private var players: [AVAudioPlayer] = []
    private var preparing = false
    /// Kinh có đang phát không (để tiếng chuông không đổi cách dùng loa của trình phát kinh).
    var isMainPlaying: () -> Bool = { false }

    /// Tạo và nạp tiếng chuông nếu chưa có. Gọi khi mở bài, để lúc bắt đầu tụng là đã có tiếng.
    func prepare() {
        guard players.isEmpty, !preparing else { return }
        preparing = true
        Task.detached(priority: .utility) { [weak self] in
            let data = Self.loadOrCreateBell()
            await MainActor.run {
                guard let self else { return }
                self.players = (0..<Self.maxStreams).compactMap { _ in
                    guard let player = try? AVAudioPlayer(data: data) else { return nil }
                    player.volume = Self.bellVolume
                    player.prepareToPlay()
                    return player
                }
                self.preparing = false
            }
        }
    }

    /// Một tiếng chuông, ngân khoảng tám giây.
    func bell() {
        guard !players.isEmpty else { return }
        AudioSessionManager.activateForBells(mainPlaying: isMainPlaying())
        // Trình phát đang rảnh, không thì trình phát đã kêu lâu nhất (tiếng đã nhỏ dần).
        let player = players.first { !$0.isPlaying } ?? players.max { $0.currentTime < $1.currentTime } ?? players[0]
        player.currentTime = 0
        player.play()
    }

    private nonisolated static func loadOrCreateBell() -> Data {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("chant-sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("chuong-\(version).wav")
        // Bỏ các file âm cũ của lần tạo trước.
        if let old = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for url in old where url.lastPathComponent != file.lastPathComponent {
                try? FileManager.default.removeItem(at: url)
            }
        }
        if let data = try? Data(contentsOf: file) { return data }
        let data = ChantSoundSynthesis.wav(ChantSoundSynthesis.bell())
        try? data.write(to: file, options: .atomic)
        return data
    }
}
