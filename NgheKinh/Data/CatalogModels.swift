import Foundation

private extension KeyedDecodingContainer {
    /// Giá trị của [key]; thiếu, null hay sai kiểu thì là [fallback] (như giá trị mặc định của data class Kotlin).
    func value<T: Decodable>(_ key: Key, default fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }

    func optional<T: Decodable>(_ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }
}

/// Toàn bộ danh mục kinh, đọc từ catalog.json đóng gói sẵn hoặc tải về.
struct Catalog: Decodable {
    var version: Int = 1
    var updatedAt: String?
    var sources: [Source] = []
    var categories: [Category] = []
    var tracks: [Track] = []
    var youtubeChannels: [YouTubeChannel] = []
    /// Các bậc thầy có bài giảng, hiện ở trang của vị đó trong chuyên đề (Biography.teacherId).
    var teachers: [Teacher] = []
    /// Chuyên đề đọc có bìa nổi bật ở Trang chủ, ví dụ "Các đời Đức Pháp chủ".
    var spotlights: [Spotlight] = []
    /// Video nổi bật có thẻ riêng ở Trang chủ, ví dụ phim cuộc đời Đức Phật.
    var highlights: [Highlight] = []
    /// Bài văn khấn, hiện ở Trang chủ ngay dưới bài tụng.
    var prayers: [Prayer] = []
    /// Bài tụng có lời để tụng theo.
    var chants: [Chant] = []

    private(set) var trackById: [String: Track] = [:]
    private(set) var categoryById: [String: Category] = [:]
    private(set) var sourceById: [String: Source] = [:]
    private(set) var youtubeChannelById: [String: YouTubeChannel] = [:]
    private(set) var spotlightById: [String: Spotlight] = [:]
    private(set) var prayerById: [String: Prayer] = [:]
    private(set) var chantById: [String: Chant] = [:]

    init() {}

    private enum CodingKeys: String, CodingKey {
        case version, updatedAt, sources, categories, tracks, youtubeChannels, teachers, spotlights, highlights, prayers,
             chants
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = c.value(.version, default: 1)
        updatedAt = c.optional(.updatedAt)
        sources = try c.decodeIfPresent([Source].self, forKey: .sources) ?? []
        categories = try c.decodeIfPresent([Category].self, forKey: .categories) ?? []
        tracks = try c.decodeIfPresent([Track].self, forKey: .tracks) ?? []
        youtubeChannels = try c.decodeIfPresent([YouTubeChannel].self, forKey: .youtubeChannels) ?? []
        teachers = try c.decodeIfPresent([Teacher].self, forKey: .teachers) ?? []
        spotlights = try c.decodeIfPresent([Spotlight].self, forKey: .spotlights) ?? []
        highlights = try c.decodeIfPresent([Highlight].self, forKey: .highlights) ?? []
        prayers = try c.decodeIfPresent([Prayer].self, forKey: .prayers) ?? []
        chants = try c.decodeIfPresent([Chant].self, forKey: .chants) ?? []
        buildIndices()
    }

    private mutating func buildIndices() {
        trackById = Dictionary(tracks.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        categoryById = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        sourceById = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        youtubeChannelById = Dictionary(youtubeChannels.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        spotlightById = Dictionary(spotlights.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        prayerById = Dictionary(prayers.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        chantById = Dictionary(chants.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    func tracksIn(_ categoryId: String) -> [Track] { tracks.filter { $0.categoryId == categoryId } }

    /// Bài tụng thành bài riêng: lời gắn với audio thì hiện ở màn hình đang phát của bài đó.
    var standaloneChants: [Chant] { chants.filter { $0.trackIds.isEmpty } }

    /**
     Playlist YouTube theo id (của một kênh, playlist tự chọn của một vị thầy, chủ đề gồm video tự chọn, hay video nổi
     bật ở Trang chủ), kèm tên kênh hay tên vị thầy.
     */
    func youtubePlaylist(_ id: String) -> (owner: String, playlist: YouTubePlaylist)? {
        for channel in youtubeChannels {
            if let playlist = channel.playlists.first(where: { $0.id == id }) { return (channel.name, playlist) }
        }
        for teacher in teachers {
            if let playlist = teacher.playlists.first(where: { $0.id == id }) { return (teacher.name, playlist) }
        }
        if let category = categories.first(where: { $0.id == id && !$0.videos.isEmpty }) {
            // Ghi nguồn bằng tên kênh đăng video.
            let owner = category.videos.compactMap(\.channel).first ?? category.title
            return (owner, YouTubePlaylist(id: category.id, title: category.title, videos: category.videos))
        }
        if let highlight = highlights.first(where: { $0.id == id }) {
            return (highlight.video.channel ?? highlight.title,
                    YouTubePlaylist(id: highlight.id, title: highlight.title, videos: [highlight.video]))
        }
        return nil
    }

    /// Tiểu sử theo id, kèm chuyên đề chứa nó.
    func biography(_ id: String) -> (spotlight: Spotlight, person: Biography)? {
        for spotlight in spotlights {
            if let person = spotlight.people.first(where: { $0.id == id }) { return (spotlight, person) }
        }
        return nil
    }
}

/// Bài văn khấn: chỉ có lời để đọc, không có audio.
struct Prayer: Decodable, Identifiable, Hashable {
    let id: String
    /// Tên ngắn, dễ nhìn trên thẻ ở Trang chủ, ví dụ "Văn khấn Gia tiên".
    let title: String
    /// Dịp khấn, ví dụ "Mùng 1, ngày rằm, ngày giỗ, Tết".
    var occasion: String?
    /// Tên đầy đủ ở đầu bài khi đọc; không có thì dùng [title].
    var heading: String?
    /// Nơi khấn, ví dụ "Cúng tại nhà".
    var place: String?
    /// Ý nghĩa bài khấn trong một câu: khấn ai, cầu gì.
    var meaning: String?
    /// Icon trên thẻ, cùng bộ key với Category.icon.
    var icon: String?
    /// Hai mã màu hex cho ô icon trên thẻ.
    var colors: [String] = []
    /// Các đoạn theo đúng thứ tự; đoạn bắt đầu bằng "–" hoặc "-" là một ý liệt kê.
    var paragraphs: [String] = []

    private enum CodingKeys: String, CodingKey { case id, title, occasion, heading, place, meaning, icon, colors, paragraphs }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        occasion = c.optional(.occasion)
        heading = c.optional(.heading)
        place = c.optional(.place)
        meaning = c.optional(.meaning)
        icon = c.optional(.icon)
        colors = c.value(.colors, default: [])
        paragraphs = c.value(.paragraphs, default: [])
    }
}

/**
 Bài tụng có lời (kinh, danh hiệu Phật): chữ to và chữ tự chạy theo nhịp, không cần audio. Lời viết thẳng trong
 [text], hoặc trong file [textAsset].
 */
struct Chant: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    var subtitle: String?
    var heading: String?
    var text: String?
    /// File lời bài tụng (UTF-8), ví dụ "chants/kinh-duoc-su.txt".
    var textAsset: String?
    /// Nguồn bản dịch (Source.id).
    var sourceId: String?
    /// Các bài audio tụng đúng lời này, theo thứ tự: màn hình đang phát của các bài đó hiện lời chạy theo tiếng tụng.
    var trackIds: [String] = []

    private enum CodingKeys: String, CodingKey { case id, title, subtitle, heading, text, textAsset, sourceId, trackIds }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subtitle = c.optional(.subtitle)
        heading = c.optional(.heading)
        text = c.optional(.text)
        textAsset = c.optional(.textAsset)
        sourceId = c.optional(.sourceId)
        trackIds = c.value(.trackIds, default: [])
    }

    /// Lời bài, để biết số đã lưu còn đúng không: file lời, hay mã băm lời viết thẳng.
    var textKey: String? {
        if let text { return "text:\(text.length):\(text.javaHashCode)" }
        if let textAsset { return "asset:\(textAsset)" }
        return nil
    }

    /// Khoá nhớ lời đã chia dòng: mã bài kèm lời bài.
    var cacheKey: String { "\(id)|\(textKey ?? "")" }
}

/// Chuyên đề đọc: bìa nổi bật ở Trang chủ, bấm vào là các trang trượt, mỗi trang một vị theo thứ tự.
struct Spotlight: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    var subtitle: String?
    var intro: String?
    var colors: [String] = []
    /// Nhãn đứng trước thời gian giữ ngôi vị, ví dụ "Pháp chủ".
    var tenureLabel: String = "Ngôi vị"
    var people: [Biography] = []

    private enum CodingKeys: String, CodingKey { case id, title, subtitle, intro, colors, tenureLabel, people }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subtitle = c.optional(.subtitle)
        intro = c.optional(.intro)
        colors = c.value(.colors, default: [])
        tenureLabel = c.value(.tenureLabel, default: "Ngôi vị")
        people = try c.decodeIfPresent([Biography].self, forKey: .people) ?? []
    }
}

/// Video nổi bật ở Trang chủ: thẻ màu có ảnh video, tên chữ to và nút to.
struct Highlight: Decodable, Identifiable, Hashable {
    let id: String
    var label: String?
    let title: String
    var subtitle: String?
    /// Chữ trên nút, ví dụ "Xem phim".
    var action: String = "Xem ngay"
    var colors: [String] = []
    let video: PlaylistVideo

    private enum CodingKeys: String, CodingKey { case id, label, title, subtitle, action, colors, video }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = c.optional(.label)
        title = try c.decode(String.self, forKey: .title)
        subtitle = c.optional(.subtitle)
        action = c.value(.action, default: "Xem ngay")
        colors = c.value(.colors, default: [])
        video = try c.decode(PlaylistVideo.self, forKey: .video)
    }
}

/// Tiểu sử một vị, viết ngắn gọn, chia đoạn để dễ đọc.
struct Biography: Decodable, Identifiable, Hashable {
    let id: String
    let rank: String
    let name: String
    let lifespan: String
    let tenure: String
    var photo: Photo?
    let summary: String
    var facts: [BioFact] = []
    var sections: [BioSection] = []
    var teacherId: String?
    var references: [Reference] = []

    private enum CodingKeys: String, CodingKey {
        case id, rank, name, lifespan, tenure, photo, summary, facts, sections, teacherId, references
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        rank = try c.decode(String.self, forKey: .rank)
        name = try c.decode(String.self, forKey: .name)
        lifespan = try c.decode(String.self, forKey: .lifespan)
        tenure = try c.decode(String.self, forKey: .tenure)
        photo = c.optional(.photo)
        summary = try c.decode(String.self, forKey: .summary)
        facts = c.value(.facts, default: [])
        sections = c.value(.sections, default: [])
        teacherId = c.optional(.teacherId)
        references = c.value(.references, default: [])
    }
}

/// Ảnh có giấy phép dùng tự do (như Wikimedia Commons): phải ghi tác giả, giấy phép và nguồn.
struct Photo: Decodable, Hashable {
    let url: String
    let author: String
    let license: String
    let sourceUrl: String
}

struct BioFact: Decodable, Hashable {
    let label: String
    let value: String
}

/// Một đoạn tiểu sử có tiêu đề; [text] có thể gồm nhiều đoạn, cách nhau bằng một dòng trống.
struct BioSection: Decodable, Hashable {
    let title: String
    let text: String
}

struct Reference: Decodable, Hashable {
    let title: String
    let url: String
}

/// Bậc thầy có bài giảng: gom các mục audio, kênh YouTube và playlist tự chọn của vị đó.
struct Teacher: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    var subtitle: String?
    var categoryIds: [String] = []
    var youtubeChannelIds: [String] = []
    var playlists: [YouTubePlaylist] = []

    private enum CodingKeys: String, CodingKey { case id, name, subtitle, categoryIds, youtubeChannelIds, playlists }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        subtitle = c.optional(.subtitle)
        categoryIds = c.value(.categoryIds, default: [])
        youtubeChannelIds = c.value(.youtubeChannelIds, default: [])
        playlists = try c.decodeIfPresent([YouTubePlaylist].self, forKey: .playlists) ?? []
    }
}

/// Kênh YouTube: phát bằng trình phát chính thức của YouTube, chỉ phát khi đang hiện trên màn hình.
struct YouTubeChannel: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let url: String
    var playlists: [YouTubePlaylist] = []

    private enum CodingKeys: String, CodingKey { case id, name, url, playlists }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        url = try c.decode(String.self, forKey: .url)
        playlists = try c.decodeIfPresent([YouTubePlaylist].self, forKey: .playlists) ?? []
    }
}

struct YouTubePlaylist: Decodable, Identifiable, Hashable {
    /// Mã playlist (PL…); "Tất cả video" của kênh dùng playlist tải lên (UU…).
    let id: String
    let title: String
    var videoCount: Int?
    var thumbnailUrl: String?
    /// Playlist tự chọn: các video lẻ, phát theo danh sách này thay vì playlist [id] trên YouTube.
    var videos: [PlaylistVideo] = []

    init(id: String, title: String, videoCount: Int? = nil, thumbnailUrl: String? = nil, videos: [PlaylistVideo] = []) {
        self.id = id
        self.title = title
        self.videoCount = videoCount
        self.thumbnailUrl = thumbnailUrl
        self.videos = videos
    }

    private enum CodingKeys: String, CodingKey { case id, title, videoCount, thumbnailUrl, videos }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        videoCount = c.optional(.videoCount)
        thumbnailUrl = c.optional(.thumbnailUrl)
        videos = c.value(.videos, default: [])
    }

    var isCurated: Bool { !videos.isEmpty }

    /// Số video hiện trên thẻ: số ghi trong danh mục, hoặc số video tự chọn.
    var displayCount: Int? { videoCount ?? (isCurated ? videos.count : nil) }
}

/// Một video trong playlist tự chọn.
struct PlaylistVideo: Decodable, Hashable {
    /// Mã video YouTube.
    let id: String
    let title: String
    /// Kênh đăng video, để ghi nguồn.
    var channel: String?
    var durationSec: Int?

    private enum CodingKeys: String, CodingKey { case id, title, channel, durationSec }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        channel = c.optional(.channel)
        durationSec = c.optional(.durationSec)
    }
}

/// Nơi cung cấp audio (chùa, tu viện, thư viện) kèm giấy phép sử dụng.
struct Source: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    var description: String?
    var url: String?
    var license: String?
    var licenseUrl: String?
    var note: String?

    private enum CodingKeys: String, CodingKey { case id, name, description, url, license, licenseUrl, note }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        description = c.optional(.description)
        url = c.optional(.url)
        license = c.optional(.license)
        licenseUrl = c.optional(.licenseUrl)
        note = c.optional(.note)
    }
}

struct Category: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    var subtitle: String?
    /// Icon của chủ đề ("praying-hands", "incense", "lotus"…); không ghi hay key lạ thì dùng lá Bồ-đề.
    var icon: String?
    /// Hai mã màu hex cho nền gradient, ví dụ ["#C58A4E", "#6B3F1F"].
    var colors: [String] = []
    /// Chủ đề gồm video YouTube tự chọn thay cho bài audio.
    var videos: [PlaylistVideo] = []

    private enum CodingKeys: String, CodingKey { case id, title, subtitle, icon, colors, videos }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subtitle = c.optional(.subtitle)
        icon = c.optional(.icon)
        colors = c.value(.colors, default: [])
        videos = c.value(.videos, default: [])
    }
}

struct Track: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let categoryId: String
    let sourceId: String
    var reciter: String?
    var durationSec: Int?
    let audioUrl: String
    /// Trang gốc của bài kinh, dùng để ghi nguồn.
    var pageUrl: String?
    var featured: Bool = false
    var description: String?
    /// Lời kinh hiển thị khi nghe (không bắt buộc).
    var text: String?

    private enum CodingKeys: String, CodingKey {
        case id, title, categoryId, sourceId, reciter, durationSec, audioUrl, pageUrl, featured, description, text
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        categoryId = try c.decode(String.self, forKey: .categoryId)
        sourceId = try c.decode(String.self, forKey: .sourceId)
        reciter = c.optional(.reciter)
        durationSec = c.optional(.durationSec)
        audioUrl = try c.decode(String.self, forKey: .audioUrl)
        pageUrl = c.optional(.pageUrl)
        featured = c.value(.featured, default: false)
        description = c.optional(.description)
        text = c.optional(.text)
    }
}
