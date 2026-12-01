import AVFoundation

/// Cách dùng loa của cả ứng dụng: phát kinh (có điều khiển ở màn hình khoá), tiếng chuông khi tụng, hay nghe giọng nói.
enum AudioSessionManager {
    /// Phát kinh: phát cả khi khoá màn hình, tạm dừng âm thanh của chỗ khác.
    static func activateForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true)
    }

    /**
     Tiếng chuông khi chữ tự chạy: kinh đang phát thì dùng chung cách phát kinh; không thì phát xen với âm thanh khác,
     không làm dừng nhạc của chỗ khác.
     */
    static func activateForBells(mainPlaying: Bool) {
        let session = AVAudioSession.sharedInstance()
        if !mainPlaying {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        }
        try? session.setActive(true)
    }

    /// Nghe giọng nói để đổi thành chữ.
    static func activateForListening() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    /// Nghe xong: trả lại cách phát kinh (chưa bật loa cho tới khi cần).
    static func restoreAfterListening() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
    }

    static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
