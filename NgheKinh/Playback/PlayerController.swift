import AVFoundation
import Combine
import MediaPlayer
import UIKit

/// Vị trí đang phát (ms). Để riêng: giá trị đổi mỗi nửa giây, chỉ thanh tua và lời chạy theo cần đọc.
@MainActor
final class PlaybackClock: ObservableObject {
    @Published var positionMs: Int64 = 0
}

/**
 Trình phát kinh: phát cả khi khoá màn hình hay đang ở màn hình khác, điều khiển được ở màn hình khoá và tai nghe; lặp
 bài, hẹn giờ tắt (giảm dần âm lượng trong 15 giây cuối), lưu chỗ nghe dở và "Nghe gần đây".
 */
@MainActor
final class PlayerController: ObservableObject {
    @Published private(set) var nowPlaying = NowPlaying()
    /// Các bài trong hàng đợi đang phát, theo thứ tự phát.
    @Published private(set) var queue: [QueueItem] = []
    @Published private(set) var loopMode: LoopMode = .off
    /// Lần tụng hiện tại (bắt đầu từ 1) khi lặp mỗi bài nhiều lần.
    @Published private(set) var loopIndex = 1
    @Published private(set) var sleepTimer: SleepTimerState = .off

    let clock = PlaybackClock()
    /// Lời báo lỗi phát bài, cho dễ hiểu.
    let errors = PassthroughSubject<String, Never>()

    private static let seekStepMs: Int64 = 10_000
    /// Mỗi lần lưu là ghi lại dữ liệu người nghe, nên không lưu dày hơn mức này.
    private static let saveIntervalNs: UInt64 = 10_000_000_000
    private static let fadeSeconds = 15.0
    private static let fadeSteps = 30
    /// Nghe chừng này giây (khi có Wi-Fi) thì tải trọn bài về máy để lần sau nghe không cần mạng.
    private static let cacheAfterSeconds = 30.0
    /// Quá chừng này thì "bài trước" chỉ về đầu bài đang phát.
    private static let previousThresholdMs: Int64 = 3_000

    private static let offlineMessage =
        "Điện thoại đang không có mạng nên chưa mở được bài này. Bác bật Wi-Fi hoặc 4G rồi bấm phát lại nhé."
    private static let weakNetworkMessage =
        "Mạng đang yếu nên chưa tải được bài này. Bác đợi một lát rồi bấm phát lại nhé."
    private static let sourceMessage = "Nguồn audio tạm thời không truy cập được."

    private let userData: UserDataStore
    private let catalogStore: CatalogStore
    private let network: NetworkMonitor
    private let audioCache: AudioCache
    private let player = AVPlayer()

    private var tracks: [Track] = []
    private var index = -1
    private var speed: Double = 1
    /// Đã phát hết bài cuối (hay dừng ở cuối bài vì hẹn giờ).
    private var ended = false
    /// Người nghe đang muốn phát (để phát tiếp sau cuộc gọi).
    private var intendsToPlay = false
    private var resumeAfterInterruption = false
    /// Vị trí bắt đầu của bài vừa mở, chờ bài sẵn sàng mới tua tới; [play] thì tua xong là phát.
    private var pendingStart: (ms: Int64, play: Bool)?
    /// Hẹn giờ "khi hết bài này" vừa dừng ở cuối bài: bấm phát là sang bài này.
    private var advanceOnResume: Int?
    private var playedSeconds = 0.0
    private var cacheRequested = false
    private var wasPlaying = false
    private var itemSubscriptions = Set<AnyCancellable>()
    private var subscriptions = Set<AnyCancellable>()
    private var timeObserver: Any?
    private var savingTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?

    init(userData: UserDataStore, catalog: CatalogStore, network: NetworkMonitor, audioCache: AudioCache) {
        self.userData = userData
        catalogStore = catalog
        self.network = network
        self.audioCache = audioCache
        player.actionAtItemEnd = .pause
        player.automaticallyWaitsToMinimizeStalling = true
        observePlayer()
        setUpRemoteCommands()
    }

    var currentTrack: Track? { tracks.at(index) }

    var currentPositionMs: Int64 {
        if let pendingStart { return pendingStart.ms }
        let time = player.currentTime()
        guard time.isNumeric, time.seconds.isFinite else { return 0 }
        return Int64(max(0, time.seconds) * 1000)
    }

    /// Độ dài bài đang phát theo trình phát; 0 khi chưa biết.
    private var itemDurationMs: Int64 {
        guard let duration = player.currentItem?.duration, duration.isNumeric, duration.seconds.isFinite,
              duration.seconds > 0 else { return 0 }
        return Int64(duration.seconds * 1000)
    }

    /// Độ dài bài đang phát, theo trình phát hay ghi trong danh mục.
    private var durationMs: Int64 {
        let measured = itemDurationMs
        if measured > 0 { return measured }
        return Int64(currentTrack?.durationSec ?? 0) * 1000
    }

    // MARK: - Lệnh từ giao diện

    /// Phát danh sách [tracks] từ bài [startIndex], bắt đầu ở [startPositionMs].
    func play(_ tracks: [Track], startIndex: Int, startPositionMs: Int64 = 0, speed: Double = 1) {
        guard tracks.indices.contains(startIndex) else { return }
        saveCurrentPosition()
        self.tracks = tracks
        self.speed = speed
        player.defaultRate = Float(speed)
        queue = tracks.map { QueueItem(mediaId: $0.id, title: $0.title, subtitle: $0.reciter ?? "", durationMs: nil) }
        load(startIndex, startMs: startPositionMs, autoplay: true, finishedPrevious: false)
    }

    func togglePlayPause() {
        guard currentTrack != nil else { return }
        if player.timeControlStatus != .paused || pendingStart?.play == true {
            pause()
        } else {
            resume()
        }
    }

    func resume() {
        guard currentTrack != nil else { return }
        if let next = advanceOnResume {
            advanceOnResume = nil
            load(next, startMs: 0, autoplay: true, finishedPrevious: true)
            return
        }
        intendsToPlay = true
        if pendingStart != nil {
            pendingStart?.play = true
            sync()
            return
        }
        if ended {
            ended = false
            player.seek(to: .zero)
        }
        AudioSessionManager.activateForPlayback()
        player.play()
        sync()
    }

    func pause() {
        intendsToPlay = false
        pendingStart?.play = false
        player.pause()
        sync()
    }

    /// Tắt bài đang phát: dừng phát, xoá hàng đợi và thông tin ở màn hình khoá; chỗ nghe dở vẫn được lưu.
    func close() {
        saveCurrentPosition()
        cancelSleepTimer()
        intendsToPlay = false
        pendingStart = nil
        advanceOnResume = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        itemSubscriptions.removeAll()
        savingTask?.cancel()
        savingTask = nil
        tracks = []
        index = -1
        queue = []
        ended = false
        nowPlaying = NowPlaying()
        clock.positionMs = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        updateRemoteCommands()
        AudioSessionManager.deactivate()
    }

    func seekTo(_ ms: Int64) {
        guard currentTrack != nil else { return }
        let target = max(0, ms)
        ended = false
        advanceOnResume = nil
        if pendingStart != nil {
            pendingStart?.ms = target
        } else {
            player.seek(to: CMTime(value: target, timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        clock.positionMs = target
        updateNowPlayingInfo()
    }

    func seekBack() { seekTo(currentPositionMs - Self.seekStepMs) }

    func seekForward() {
        let target = currentPositionMs + Self.seekStepMs
        let duration = durationMs
        seekTo(duration > 0 ? min(target, duration) : target)
    }

    func skipNext() {
        guard !tracks.isEmpty else { return }
        let next: Int
        if index + 1 < tracks.count {
            next = index + 1
        } else if loopMode == .all {
            next = 0
        } else {
            return
        }
        saveCurrentPosition()
        load(next, startMs: 0, autoplay: wantsPlayback, finishedPrevious: false)
    }

    /// Quá 3 giây thì về đầu bài, ngược lại sang bài trước.
    func skipPrevious() {
        guard currentTrack != nil else { return }
        let hasPrevious = index > 0 || (loopMode == .all && tracks.count > 1)
        if currentPositionMs > Self.previousThresholdMs || !hasPrevious {
            seekTo(0)
            return
        }
        saveCurrentPosition()
        load(index > 0 ? index - 1 : tracks.count - 1, startMs: 0, autoplay: wantsPlayback, finishedPrevious: false)
    }

    /// Phát từ đầu bài thứ [newIndex] trong hàng đợi, như khi chọn bài trong "Danh sách".
    func skipTo(_ newIndex: Int) {
        guard tracks.indices.contains(newIndex) else { return }
        saveCurrentPosition()
        load(newIndex, startMs: 0, autoplay: true, finishedPrevious: false)
    }

    func setSpeed(_ value: Double) {
        speed = value
        player.defaultRate = Float(value)
        if player.rate > 0 { player.rate = Float(value) }
        sync()
        updateNowPlayingInfo()
    }

    func setLoopMode(_ mode: LoopMode) {
        loopMode = mode
        loopIndex = 1
        sync()
        updateRemoteCommands()
    }

    /// Hẹn giờ tắt: giảm dần âm lượng trong 15 giây cuối rồi tạm dừng.
    func setSleepTimer(minutes: Int) {
        sleepTask?.cancel()
        player.volume = 1
        let end = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTimer = .at(end)
        sleepTask = Task { [weak self] in
            let wait = end.timeIntervalSinceNow - Self.fadeSeconds
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            for step in 0..<Self.fadeSteps {
                guard !Task.isCancelled, let self else { return }
                self.player.volume = 1 - Float(step + 1) / Float(Self.fadeSteps)
                try? await Task.sleep(nanoseconds: UInt64(Self.fadeSeconds / Double(Self.fadeSteps) * 1_000_000_000))
            }
            guard !Task.isCancelled, let self else { return }
            self.pause()
            self.player.volume = 1
            self.sleepTimer = .off
            self.sleepTask = nil
        }
    }

    func sleepAtEndOfTrack() {
        sleepTask?.cancel()
        sleepTask = nil
        player.volume = 1
        sleepTimer = .endOfTrack
    }

    func cancelSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
        player.volume = 1
        sleepTimer = .off
    }

    // MARK: - Mở bài

    /// Đang phát hay đang chờ tải để phát: chuyển bài thì giữ nguyên như vậy.
    private var wantsPlayback: Bool {
        player.timeControlStatus != .paused || pendingStart?.play == true
    }

    /// Mở bài thứ [newIndex]. [finishedPrevious]: bài trước đã nghe hết, nên xoá chỗ nghe dở của nó.
    private func load(_ newIndex: Int, startMs: Int64, autoplay: Bool, finishedPrevious: Bool) {
        if finishedPrevious, let previous = currentTrack {
            userData.savePosition(previous.id, positionMs: 0, durationMs: 0)
        }
        index = newIndex
        loopIndex = 1
        ended = false
        advanceOnResume = nil
        playedSeconds = 0
        cacheRequested = false
        intendsToPlay = autoplay
        let track = tracks[newIndex]
        let item = makeItem(track)
        observe(item)
        pendingStart = startMs > 0 ? (startMs, autoplay) : nil
        player.replaceCurrentItem(with: item)
        clock.positionMs = startMs
        if autoplay {
            AudioSessionManager.activateForPlayback()
            if pendingStart == nil { player.play() }
        }
        userData.addRecent(track.id)
        sync()
        updateNowPlayingInfo()
        updateRemoteCommands()
    }

    private func makeItem(_ track: Track) -> AVPlayerItem {
        let url = audioCache.cachedURL(for: track) ?? URL(string: track.audioUrl)
        let item = AVPlayerItem(url: url ?? URL(fileURLWithPath: "/dev/null"))
        item.audioTimePitchAlgorithm = .timeDomain
        return item
    }

    private func observe(_ item: AVPlayerItem) {
        itemSubscriptions.removeAll()
        item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak item] status in
                guard let self, let item, item === self.player.currentItem else { return }
                switch status {
                case .readyToPlay:
                    self.applyPendingStart()
                    self.sync()
                    self.updateNowPlayingInfo()
                case .failed:
                    self.report(item.error)
                default:
                    break
                }
            }
            .store(in: &itemSubscriptions)
        item.publisher(for: \.duration)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.sync()
                self?.updateNowPlayingInfo()
            }
            .store(in: &itemSubscriptions)
        NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.itemDidEnd() }
            .store(in: &itemSubscriptions)
        NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.report(notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)
            }
            .store(in: &itemSubscriptions)
    }

    /// Bài vừa mở đã sẵn sàng: tua tới chỗ nghe dở rồi mới phát, để không nghe lại mấy giây đầu.
    private func applyPendingStart() {
        guard let start = pendingStart else { return }
        player.seek(to: CMTime(value: start.ms, timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let current = self.pendingStart else { return }
                self.pendingStart = nil
                if current.play {
                    AudioSessionManager.activateForPlayback()
                    self.player.play()
                }
                self.sync()
                self.updateNowPlayingInfo()
            }
        }
    }

    // MARK: - Hết bài

    private func itemDidEnd() {
        guard currentTrack != nil else { return }
        if sleepTimer == .endOfTrack {
            sleepTimer = .off
            finish()
            advanceOnResume = nextIndexAfterEnd()
            return
        }
        switch loopMode {
        case .one:
            replay()
            return
        case .times(let count) where loopIndex < count:
            loopIndex += 1
            replay()
            return
        default:
            break
        }
        if let next = nextIndexAfterEnd() {
            load(next, startMs: 0, autoplay: true, finishedPrevious: true)
        } else {
            finish()
        }
    }

    private func nextIndexAfterEnd() -> Int? {
        if index + 1 < tracks.count { return index + 1 }
        if loopMode == .all && !tracks.isEmpty { return 0 }
        return nil
    }

    private func replay() {
        player.seek(to: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in self?.player.play() }
        }
    }

    /// Hết bài (không còn bài kế, hay hẹn giờ "khi hết bài này"): dừng ở cuối bài, chỗ nghe dở được bỏ.
    private func finish() {
        ended = true
        intendsToPlay = false
        saveCurrentPosition()
        sync()
        updateNowPlayingInfo()
    }

    // MARK: - Theo dõi trình phát

    private func observePlayer() {
        player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.statusChanged() }
            .store(in: &subscriptions)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in self?.handleInterruption(notification) }
            .store(in: &subscriptions)
    }

    private func statusChanged() {
        let playing = player.timeControlStatus == .playing
        if playing {
            startSavingPosition()
        } else if wasPlaying {
            savingTask?.cancel()
            savingTask = nil
            saveCurrentPosition()
        }
        wasPlaying = playing
        sync()
        updateNowPlayingInfo()
    }

    private func tick() {
        let ms = currentPositionMs
        if clock.positionMs != ms { clock.positionMs = ms }
        guard player.timeControlStatus == .playing, let track = currentTrack else { return }
        playedSeconds += 0.5
        if !cacheRequested && playedSeconds >= Self.cacheAfterSeconds && network.isOnline && !network.isExpensive {
            cacheRequested = true
            if let url = (player.currentItem?.asset as? AVURLAsset)?.url, !url.isFileURL {
                audioCache.download(track)
            }
        }
    }

    /// Đang phát thì lưu chỗ nghe dở mỗi 10 giây, để bị tắt ngang vẫn nghe tiếp được gần đúng chỗ.
    private func startSavingPosition() {
        guard savingTask == nil else { return }
        savingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.saveIntervalNs)
                guard !Task.isCancelled, let self else { return }
                self.saveCurrentPosition()
            }
        }
    }

    private func saveCurrentPosition() {
        guard let track = currentTrack else { return }
        userData.savePosition(track.id, positionMs: currentPositionMs, durationMs: itemDurationMs)
    }

    /// Có cuộc gọi, báo thức…: trình phát tự dừng; xong thì phát tiếp nếu lúc đó đang phát.
    private func handleInterruption(_ notification: Notification) {
        guard let info = notification.userInfo, let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            resumeAfterInterruption = intendsToPlay
            sync()
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            if resumeAfterInterruption && options.contains(.shouldResume) { resume() }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }

    private func sync() {
        guard let track = currentTrack else {
            if nowPlaying != NowPlaying() { nowPlaying = NowPlaying() }
            return
        }
        let status = player.timeControlStatus
        let state = NowPlaying(
            trackId: track.id,
            title: track.title,
            subtitle: track.reciter ?? catalogStore.catalog.sourceById[track.sourceId]?.name ?? "",
            isPlaying: status == .playing,
            isBuffering: status == .waitingToPlayAtSpecifiedRate || pendingStart?.play == true,
            durationMs: itemDurationMs,
            hasPrevious: index > 0 || loopMode == .all,
            hasNext: index + 1 < tracks.count || loopMode == .all,
            speed: speed,
            queueIndex: index
        )
        if state != nowPlaying { nowPlaying = state }
        updateRemoteCommands()
    }

    private func report(_ error: Error?) {
        pendingStart = nil
        intendsToPlay = false
        errors.send(message(for: error))
        sync()
    }

    /// Lỗi lúc tải bài mà điện thoại đang không có mạng thì báo mất mạng, dù trình phát ghi lỗi gì.
    private func message(for error: Error?) -> String {
        if !network.onlineNow { return Self.offlineMessage }
        var errors: [NSError] = []
        var current = error as NSError?
        while let value = current, errors.count < 5 {
            errors.append(value)
            current = value.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        let weak = [NSURLErrorTimedOut, NSURLErrorNetworkConnectionLost, NSURLErrorCannotConnectToHost,
                    NSURLErrorCannotFindHost, NSURLErrorNotConnectedToInternet, NSURLErrorDNSLookupFailed]
        if errors.contains(where: { $0.domain == NSURLErrorDomain && weak.contains($0.code) }) {
            return Self.weakNetworkMessage
        }
        let missing = [NSURLErrorFileDoesNotExist, NSURLErrorBadServerResponse, NSURLErrorResourceUnavailable,
                       NSURLErrorNoPermissionsToReadFile]
        if errors.contains(where: { $0.domain == NSURLErrorDomain && missing.contains($0.code) }) {
            return Self.sourceMessage
        }
        if errors.contains(where: { $0.domain == AVFoundationErrorDomain && $0.code == AVError.Code.fileNotFound.rawValue }) {
            return Self.sourceMessage
        }
        return "Không phát được bài này (mã \(errors.first?.code ?? 0))."
    }

    // MARK: - Màn hình khoá

    private func setUpRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.skipNext() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.skipPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let ms = Int64(event.positionTime * 1000)
            Task { @MainActor [weak self] in self?.seekTo(ms) }
            return .success
        }
        // Màn hình khoá hiện nút bài trước, bài kế (như thông báo của bản Android), không hiện nút lùi, tới 10 giây.
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
        updateRemoteCommands()
    }

    private func updateRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        let hasMedia = currentTrack != nil
        center.playCommand.isEnabled = hasMedia
        center.pauseCommand.isEnabled = hasMedia
        center.togglePlayPauseCommand.isEnabled = hasMedia
        center.nextTrackCommand.isEnabled = hasMedia && (index + 1 < tracks.count || loopMode == .all)
        center.previousTrackCommand.isEnabled = hasMedia
        center.changePlaybackPositionCommand.isEnabled = hasMedia
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let catalog = catalogStore.catalog
        let category = catalog.categoryById[track.categoryId]
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.reciter ?? catalog.sourceById[track.sourceId]?.name ?? "",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(currentPositionMs) / 1000,
            MPNowPlayingInfoPropertyPlaybackRate: player.timeControlStatus == .playing ? speed : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPMediaItemPropertyArtwork: ArtworkRenderer.artwork(for: category),
        ]
        if let album = category?.title { info[MPMediaItemPropertyAlbumTitle] = album }
        let duration = durationMs
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = Double(duration) / 1000 }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
