import Foundation

/**
 Dữ liệu riêng của người nghe: yêu thích, nghe gần đây, vị trí nghe dở, cài đặt, nhật ký công phu… Lưu trong
 UserDefaults của máy, không gửi đi đâu.
 */
@MainActor
final class UserDataStore: ObservableObject {
    @Published private(set) var favorites: Set<String>
    /// "Nghe gần đây", mới nhất trước: mã bài kinh, hoặc "yt:<mã video>" với video YouTube.
    @Published private(set) var recents: [String]
    /// Tên, kênh của các video YouTube trong [recents], theo mã video.
    @Published private(set) var recentVideos: [String: RecentVideo]
    /// trackId -> vị trí đang nghe dở (ms), mới nghe nhất trước.
    @Published private(set) var positions: OrderedMap<Int64>
    @Published private(set) var themeMode: ThemeMode
    @Published private(set) var appTextSize: AppTextSize
    /// Cỡ chữ (pt) người dùng chọn khi đọc văn khấn, bài tụng.
    @Published private(set) var readingTextSize: Double
    /// Mốc khớp lời với audio người nghe đã chỉnh, theo khoá của lời (mã bài tụng kèm số chữ).
    @Published private(set) var lyricsAnchors: [String: [LyricsAnchor]]
    /// Bài tụng đã lưu vào "Của tôi" (Chant.id).
    @Published private(set) var favoriteChants: Set<String>
    /// chantId -> chỗ đang tụng dở, mới tụng nhất trước.
    @Published private(set) var chantProgress: OrderedMap<ReadingProgress>
    @Published private(set) var readingAppearance: ReadingAppearance
    /// Nhịp chữ tự chạy và tiếng chuông khi tụng.
    @Published private(set) var chantPace: ChantPace
    /// Số phút tụng mỗi ngày; 0 là không giới hạn.
    @Published private(set) var dailyChantMinutes: Int
    @Published private(set) var reminder: ReminderSettings
    /// Nhật ký công phu: ngày -> số giây đã tụng, đọc trong ngày.
    @Published private(set) var practiceLog: [LocalDate: Int]
    /// Người được hồi hướng công đức khi tụng xong; rỗng khi chưa ghi.
    @Published private(set) var dedication: String
    /// Người khấn: họ tên, nơi ở… để tự điền vào văn khấn.
    @Published private(set) var prayerProfile: PrayerProfile
    /// Tốc độ phát lần trước.
    private(set) var speed: Double

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        favorites = Set(defaults.stringArray(forKey: Keys.favorites) ?? [])
        recents = defaults.stringArray(forKey: Keys.recents) ?? []
        let videos: [RecentVideo] = Self.decode(defaults, Keys.recentVideos) ?? []
        recentVideos = Dictionary(videos.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        let savedPositions: [PositionEntry] = Self.decode(defaults, Keys.positions) ?? []
        positions = OrderedMap(savedPositions.map { ($0.id, $0.ms) })
        themeMode = ThemeMode(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .dark
        appTextSize = AppTextSize(rawValue: defaults.string(forKey: Keys.appTextSize) ?? "") ?? .normal
        readingTextSize = defaults.object(forKey: Keys.readingTextSize) as? Double ?? defaultReadingTextSize
        lyricsAnchors = Self.decode(defaults, Keys.lyricsAnchors) ?? [:]
        favoriteChants = Set(defaults.stringArray(forKey: Keys.favoriteChants) ?? [])
        let savedProgress: [ProgressEntry] = Self.decode(defaults, Keys.chantProgress) ?? []
        chantProgress = OrderedMap(savedProgress.map { ($0.id, ReadingProgress(line: $0.line, lineCount: $0.lineCount)) })
        readingAppearance = Self.decode(defaults, Keys.readingAppearance) ?? ReadingAppearance()
        chantPace = Self.decode(defaults, Keys.chantPace) ?? ChantPace()
        dailyChantMinutes = defaults.object(forKey: Keys.dailyChantMinutes) as? Int ?? 0
        reminder = Self.decode(defaults, Keys.reminder) ?? ReminderSettings()
        let log: [String: Int] = Self.decode(defaults, Keys.practiceLog) ?? [:]
        var practice: [LocalDate: Int] = [:]
        for (key, seconds) in log {
            if let date = LocalDate.parse(key) { practice[date] = seconds }
        }
        practiceLog = practice
        dedication = defaults.string(forKey: Keys.dedication) ?? ""
        prayerProfile = Self.decode(defaults, Keys.prayerProfile) ?? PrayerProfile()
        speed = defaults.object(forKey: Keys.speed) as? Double ?? 1
    }

    // MARK: - Yêu thích

    func toggleFavorite(_ trackId: String) {
        if favorites.contains(trackId) { favorites.remove(trackId) } else { favorites.insert(trackId) }
        defaults.set(Array(favorites), forKey: Keys.favorites)
    }

    func toggleFavoriteChant(_ chantId: String) {
        if favoriteChants.contains(chantId) { favoriteChants.remove(chantId) } else { favoriteChants.insert(chantId) }
        defaults.set(Array(favoriteChants), forKey: Keys.favoriteChants)
    }

    // MARK: - Tụng dở, công phu

    /// Lưu chỗ đang tụng dở; bỏ lưu khi mới ở vài dòng đầu bài hoặc đã tụng tới dòng cuối.
    func saveChantProgress(_ chantId: String, line: Int, lineCount: Int) {
        var entries: [(String, ReadingProgress)] = []
        if line >= Limits.minResumeLine && line < lineCount - 1 {
            entries.append((chantId, ReadingProgress(line: line, lineCount: lineCount)))
        }
        for entry in chantProgress.entries where entry.key != chantId {
            entries.append((entry.key, entry.value))
        }
        let updated = OrderedMap(Array(entries.prefix(Limits.maxChantProgress)))
        guard updated != chantProgress else { return }
        chantProgress = updated
        Self.encode(defaults, Keys.chantProgress, updated.entries.map {
            ProgressEntry(id: $0.key, line: $0.value.line, lineCount: $0.value.lineCount)
        })
    }

    /// Cộng thêm [seconds] giây tụng, đọc vào ngày [date] của nhật ký công phu.
    func addPractice(_ date: LocalDate, seconds: Int) {
        guard seconds > 0 else { return }
        var log = practiceLog
        log[date, default: 0] += seconds
        // Giữ hơn một năm gần nhất, đủ xem lại công phu từng tháng.
        let kept = log.sorted { $0.key > $1.key }.prefix(Limits.maxPracticeDays)
        practiceLog = Dictionary(kept.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
        let stored = Dictionary(kept.map { ($0.key.description, $0.value) }, uniquingKeysWith: { first, _ in first })
        Self.encode(defaults, Keys.practiceLog, stored)
    }

    func setDedication(_ names: String) {
        dedication = names.prefixString(Limits.maxDedicationLength)
        defaults.set(dedication, forKey: Keys.dedication)
    }

    // MARK: - Cách đọc, tụng

    func setReadingAppearance(_ appearance: ReadingAppearance) {
        readingAppearance = appearance
        Self.encode(defaults, Keys.readingAppearance, appearance)
    }

    func setChantPace(_ pace: ChantPace) {
        chantPace = pace
        Self.encode(defaults, Keys.chantPace, pace)
    }

    func setDailyChantMinutes(_ minutes: Int) {
        dailyChantMinutes = minutes
        defaults.set(minutes, forKey: Keys.dailyChantMinutes)
    }

    func setReminder(_ settings: ReminderSettings) {
        reminder = settings
        Self.encode(defaults, Keys.reminder, settings)
    }

    func setReadingTextSize(_ size: Double) {
        readingTextSize = size
        defaults.set(size, forKey: Keys.readingTextSize)
    }

    /// Đổi các mốc khớp lời theo khoá [key].
    func updateLyricsAnchors(_ key: String, transform: ([LyricsAnchor]) -> [LyricsAnchor]) {
        var all = lyricsAnchors
        let updated = transform(all[key] ?? [])
        if updated.isEmpty { all.removeValue(forKey: key) } else { all[key] = updated }
        lyricsAnchors = all
        Self.encode(defaults, Keys.lyricsAnchors, all)
    }

    // MARK: - Người khấn

    /// Đổi thông tin người khấn; mỗi ô tối đa 150 chữ.
    func updatePrayerProfile(_ transform: (PrayerProfile) -> PrayerProfile) {
        var profile = transform(prayerProfile)
        profile.name = profile.name.prefixString(Limits.maxPrayerFieldLength)
        profile.birthYear = profile.birthYear.prefixString(Limits.maxPrayerFieldLength)
        profile.address = profile.address.prefixString(Limits.maxPrayerFieldLength)
        profile.dharmaName = profile.dharmaName.prefixString(Limits.maxPrayerFieldLength)
        profile.master = profile.master.prefixString(Limits.maxPrayerFieldLength)
        profile.shrine = profile.shrine.prefixString(Limits.maxPrayerFieldLength)
        profile.wishes = profile.wishes.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        prayerProfile = profile
        Self.encode(defaults, Keys.prayerProfile, profile)
    }

    // MARK: - Nghe gần đây, nghe dở

    func addRecent(_ trackId: String) {
        pushRecent(trackId)
    }

    /// Đưa video YouTube lên đầu "Nghe gần đây".
    func addRecentVideo(_ video: RecentVideo) {
        recentVideos[video.id] = video
        pushRecent(youTubeMediaId(video.id))
    }

    func clearRecents() {
        recents = []
        recentVideos = [:]
        defaults.removeObject(forKey: Keys.recents)
        defaults.removeObject(forKey: Keys.recentVideos)
    }

    /// Đưa [id] lên đầu "Nghe gần đây" và bỏ bớt mục cũ, kể cả tên, kênh của video vừa rơi khỏi danh sách.
    private func pushRecent(_ id: String) {
        let list = Array(([id] + recents.filter { $0 != id }).prefix(Limits.maxRecents))
        recents = list
        defaults.set(list, forKey: Keys.recents)
        let listed = Set(list)
        let kept = recentVideos.filter { listed.contains(youTubeMediaId($0.key)) }
        recentVideos = kept
        Self.encode(defaults, Keys.recentVideos, Array(kept.values))
    }

    /// Lưu vị trí nghe dở; bỏ lưu nếu mới nghe vài giây hoặc đã nghe gần hết.
    func savePosition(_ trackId: String, positionMs: Int64, durationMs: Int64) {
        var entries: [(String, Int64)] = []
        let finished = durationMs > 0 && positionMs >= durationMs - Limits.endMarginMs
        if positionMs >= Limits.minResumeMs && !finished { entries.append((trackId, positionMs)) }
        for entry in positions.entries where entry.key != trackId {
            entries.append((entry.key, entry.value))
        }
        let updated = OrderedMap(Array(entries.prefix(Limits.maxPositions)))
        guard updated != positions else { return }
        positions = updated
        Self.encode(defaults, Keys.positions, updated.entries.map { PositionEntry(id: $0.key, ms: $0.value) })
    }

    func positionOf(_ trackId: String) -> Int64 { positions[trackId] ?? 0 }

    func setSpeed(_ value: Double) {
        speed = value
        defaults.set(value, forKey: Keys.speed)
    }

    // MARK: - Giao diện

    func setThemeMode(_ mode: ThemeMode) {
        themeMode = mode
        defaults.set(mode.rawValue, forKey: Keys.theme)
    }

    func setAppTextSize(_ size: AppTextSize) {
        appTextSize = size
        defaults.set(size.rawValue, forKey: Keys.appTextSize)
    }

    // MARK: - Lưu trữ

    private struct PositionEntry: Codable {
        let id: String
        let ms: Int64
    }

    private struct ProgressEntry: Codable {
        let id: String
        let line: Int
        let lineCount: Int
    }

    private static func decode<T: Decodable>(_ defaults: UserDefaults, _ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func encode<T: Encodable>(_ defaults: UserDefaults, _ key: String, _ value: T) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    private enum Keys {
        static let favorites = "favorites"
        static let recents = "recents"
        static let recentVideos = "recent_videos"
        static let positions = "positions"
        static let speed = "speed"
        static let theme = "theme"
        static let appTextSize = "app_text_size"
        static let readingTextSize = "reading_text_size"
        static let lyricsAnchors = "lyrics_anchors"
        static let favoriteChants = "favorite_chants"
        static let chantProgress = "chant_progress"
        static let readingAppearance = "reading_appearance"
        static let chantPace = "chant_pace"
        static let dailyChantMinutes = "daily_chant_minutes"
        static let reminder = "reminder"
        static let practiceLog = "practice_log"
        static let dedication = "dedication"
        static let prayerProfile = "prayer_profile"
    }

    private enum Limits {
        static let maxRecents = 30
        static let maxPositions = 200
        static let minResumeMs: Int64 = 15_000
        static let endMarginMs: Int64 = 20_000
        /// Mới ở vài dòng đầu bài thì chưa cần nhớ chỗ tụng dở.
        static let minResumeLine = 3
        static let maxChantProgress = 50
        static let maxPracticeDays = 400
        static let maxDedicationLength = 200
        static let maxPrayerFieldLength = 150
    }
}
