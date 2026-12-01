import Foundation

/// Chữ gợi ý tìm nhanh: tên các bài kinh, chủ đề có trong danh mục. Chữ nào không ra bài thì không hiện.
private let suggestionWords = ["A Di Đà", "Địa Tạng", "Dược Sư", "Pháp Hoa", "Sám hối", "Vu Lan", "Niệm Phật", "Cầu an"]

/// Loại của một mục video hay chuyên đề trong kết quả tìm: quyết định chạm vào thì mở gì.
enum SearchLinkKind: String {
    /// Chủ đề gồm video tự chọn, như Kinh Từ Bi Sám Hối: xem như khi chạm thẻ chủ đề ở Trang chủ.
    case topicVideos
    /// Video nổi bật, như phim Cuộc đời Đức Phật Thích Ca.
    case highlight
    /// Playlist YouTube của một kênh hay của một vị thầy.
    case playlist
    /// Chuyên đề, như các đời Đức Pháp chủ.
    case spotlight
    /// Tiểu sử một vị trong chuyên đề.
    case biography
}

/**
 Một video, playlist hay chuyên đề hợp với từ khoá.

 - subtitle: dòng dưới tên, như "Video · ĐĐ. Thích Trí Thanh tụng" hay "Phim nên xem · 26 phút"
 - imageUrl: ảnh video (16:9) hay ảnh chân dung; nil thì hiện lá Bồ-đề
 */
struct SearchLink: Identifiable, Equatable {
    let kind: SearchLinkKind
    let linkId: String
    let title: String
    let subtitle: String?
    let imageUrl: String?

    var id: String { "\(kind.rawValue)-\(linkId)" }
}

/// Một nhóm bài liền nhau cùng chủ đề trong danh sách mọi bài kinh; [start] là vị trí bài đầu nhóm.
struct TrackGroup: Equatable {
    let title: String
    let start: Int
    let count: Int
}

/**
 Cách so chữ, từ chặt tới lỏng. Tìm thử lần lượt từng cách, lấy cách đầu tiên ra kết quả.

 - accents: so cả dấu. Chỉ dùng khi từ khoá có gõ dấu: "Trí Thanh" không ra bài "Thánh" của "HT. Thích Trí Quảng". Gõ
   thiếu, sai dấu thì cách so cả dấu không ra gì, tới cách bỏ dấu vẫn ra.
 - exact: chữ cuối cũng phải khớp nguyên chữ. Có kết quả thì coi như chữ cuối đã gõ xong; không có thì chữ cuối có lẽ
   đang gõ dở, khớp phần đầu chữ: "kinh a di d" vẫn ra Kinh A Di Đà.
 */
enum MatchMode: CaseIterable {
    case accentedExact, accentedPrefix, plainExact, plainPrefix

    var accents: Bool { self == .accentedExact || self == .accentedPrefix }
    var exact: Bool { self == .accentedExact || self == .plainExact }
}

/// Ký tự không thuộc chữ hay số, sau khi bỏ dấu.
private let nonWordChars = Pattern(#"[^a-z0-9]+"#)
/// Ký tự không thuộc chữ (kể cả chữ có dấu) hay số.
private let nonLetterChars = Pattern(#"[^\p{L}\p{N}]+"#)

/// Chữ của một đoạn để tìm: [plain] đã bỏ dấu, [accented] giữ dấu, viết thường.
struct SearchText {
    private let plain: [String]
    private let accented: [String]
    /// Các chữ nối bằng một khoảng trắng, thêm khoảng trắng ở hai đầu, để tìm nguyên cụm.
    private let spacedPlain: String
    private let spacedAccented: String

    init(_ text: String) {
        plain = nonWordChars.split(text.foldVietnamese()).filter { !$0.isEmpty }
        accented = nonLetterChars.split(text.lowercased().precomposedStringWithCanonicalMapping).filter { !$0.isEmpty }
        spacedPlain = " " + plain.joined(separator: " ") + " "
        spacedAccented = " " + accented.joined(separator: " ") + " "
    }

    var isEmpty: Bool { plain.isEmpty }

    /// Có gõ dấu.
    var hasAccents: Bool { accented != plain }

    func words(_ accents: Bool) -> [String] { accents ? accented : plain }

    func spaced(_ accents: Bool) -> String { accents ? spacedAccented : spacedPlain }
}

/**
 Từ khoá, tách thành chữ. Mỗi chữ phải khớp nguyên một chữ của bài, không khớp một mẩu giữa chữ khác: gõ "lang nghiem"
 không ra "Lắng Nghe". Chữ cuối có thể đang gõ dở. Chữ một ký tự như "a" trong "a di da" không bắt buộc, vì bài giảng
 về kinh này hay ghi tắt "Kinh Di Đà".
 */
struct SearchQuery {
    let text: SearchText

    init(_ raw: String) {
        text = SearchText(raw)
    }

    var isEmpty: Bool { text.isEmpty }

    /// Các cách so chữ dùng được, từ chặt tới lỏng: so cả dấu chỉ khi từ khoá có dấu.
    var modes: [MatchMode] { MatchMode.allCases.filter { text.hasAccents || !$0.accents } }

    /// Mọi chữ bắt buộc của từ khoá đều có trong [item], theo cách so [mode].
    func matchesWords(_ item: SearchText, _ mode: MatchMode) -> Bool {
        let words = text.words(mode.accents)
        guard let last = words.last else { return false }
        let itemWords = item.words(mode.accents)
        let required = words.filter { $0.count > 1 }
        return (required.isEmpty ? words : required).allSatisfy { word in
            itemWords.contains { $0 == word || (!mode.exact && word == last && $0.hasPrefix(word)) }
        }
    }

    /// [item] có nguyên cụm từ khoá, bắt đầu ở đầu một chữ; exact thì cụm cũng phải hết ở cuối một chữ.
    func inPhrase(_ item: SearchText, _ mode: MatchMode) -> Bool {
        let phrase = " " + text.words(mode.accents).joined(separator: " ") + (mode.exact ? " " : "")
        return item.spaced(mode.accents).contains(phrase)
    }
}

/**
 Một mục trong chỉ mục tìm kiếm.

 - own: chữ của chính mục (tên, người tụng…): mỗi chữ của từ khoá phải có ở đây
 - groups: tên chủ đề, tên nguồn, tên vị thầy của mục: chỉ khớp khi có nguyên cụm từ khoá
 */
struct SearchEntry<Item> {
    let item: Item
    private let title: SearchText
    private let own: SearchText
    private let groups: [SearchText]

    init(_ item: Item, title: String, own: [String?], groups: [String?] = []) {
        self.item = item
        self.title = SearchText(title)
        self.own = SearchText(own.compactMap { $0 }.joined(separator: " "))
        self.groups = groups.compactMap { $0 }.map(SearchText.init)
    }

    func matches(_ query: SearchQuery, _ mode: MatchMode) -> Bool {
        query.matchesWords(own, mode) || groups.contains { query.inPhrase($0, mode) }
    }

    /// 0 khi tên có nguyên cụm từ khoá (không kể dấu): xếp lên đầu.
    func rank(_ query: SearchQuery) -> Int { query.inPhrase(title, .plainPrefix) ? 0 : 1 }
}

/// Các mục hợp với từ khoá theo cách so [mode]: mục có nguyên cụm từ khoá trong tên lên đầu, còn lại giữ thứ tự danh mục.
func search<Item>(_ entries: [SearchEntry<Item>], _ query: SearchQuery, _ mode: MatchMode?) -> [Item] {
    guard let mode else { return [] }
    return entries.enumerated()
        .filter { $0.element.matches(query, mode) }
        .map { (offset: $0.offset, rank: $0.element.rank(query), item: $0.element.item) }
        .sorted { ($0.rank, $0.offset) < ($1.rank, $1.offset) }
        .map(\.item)
}

/// Danh mục kèm chữ đã tách sẵn (giữ dấu và bỏ dấu) của từng mục, để gõ "dia tang" cũng ra "Địa Tạng".
final class SearchIndex: @unchecked Sendable {
    let catalog: Catalog
    let tracks: [SearchEntry<Track>]
    let chants: [SearchEntry<Chant>]
    let prayers: [SearchEntry<Prayer>]
    let videos: [SearchEntry<SearchLink>]
    let spotlights: [SearchEntry<SearchLink>]
    /// Mọi bài kinh theo thứ tự danh mục, mỗi lần sang chủ đề mới là một nhóm.
    let groups: [TrackGroup]
    /// Chữ gợi ý tìm nhanh, chỉ gồm chữ tìm ra bài.
    private(set) var suggestions: [String] = []

    init(_ catalog: Catalog) {
        self.catalog = catalog
        tracks = catalog.tracks.map { track in
            SearchEntry(
                track,
                title: track.title,
                own: [track.title, track.reciter, track.description],
                groups: [catalog.categoryById[track.categoryId]?.title, catalog.sourceById[track.sourceId]?.name]
            )
        }
        chants = catalog.standaloneChants.map { chant in
            SearchEntry(
                chant,
                title: chant.title,
                own: [chant.title, chant.heading, chant.subtitle],
                groups: [chant.sourceId.flatMap { catalog.sourceById[$0]?.name }]
            )
        }
        prayers = catalog.prayers.map { prayer in
            SearchEntry(prayer, title: prayer.title,
                        own: [prayer.title, prayer.heading, prayer.place, prayer.meaning, prayer.occasion])
        }
        videos = videoEntries(catalog)
        spotlights = spotlightEntries(catalog)
        var groups: [TrackGroup] = []
        var start = 0
        for (index, track) in catalog.tracks.enumerated() where catalog.tracks.at(index + 1)?.categoryId != track.categoryId {
            groups.append(TrackGroup(title: catalog.categoryById[track.categoryId]?.title ?? "Bài kinh khác",
                                     start: start, count: index + 1 - start))
            start = index + 1
        }
        self.groups = groups
        suggestions = suggestionWords.filter { matchMode(SearchQuery($0)) != nil }
    }

    /// Cách so chữ chặt nhất mà có mục khớp, ở bất cứ mục nào; nil khi không cách nào ra kết quả.
    func matchMode(_ query: SearchQuery) -> MatchMode? {
        query.modes.first { mode in
            tracks.contains { $0.matches(query, mode) } || chants.contains { $0.matches(query, mode) } ||
                prayers.contains { $0.matches(query, mode) } || videos.contains { $0.matches(query, mode) } ||
                spotlights.contains { $0.matches(query, mode) }
        }
    }
}

/**
 Chủ đề gồm video, video nổi bật, playlist của các kênh và các vị thầy: khớp theo tên của chính mục. Người tụng, tên
 từng video chỉ khớp khi có nguyên cụm, vì bỏ dấu thì nhiều chữ trùng nhau.
 */
private func videoEntries(_ catalog: Catalog) -> [SearchEntry<SearchLink>] {
    var entries: [SearchEntry<SearchLink>] = []
    for category in catalog.categories where !category.videos.isEmpty {
        let owner = category.subtitle ?? category.videos.compactMap(\.channel).first
        let link = SearchLink(
            kind: .topicVideos,
            linkId: category.id,
            title: category.title,
            subtitle: ["Video", owner].compactMap { $0 }.joined(separator: " · "),
            imageUrl: youTubeThumbnailUrl(category.videos[0].id)
        )
        entries.append(SearchEntry(link, title: link.title, own: [category.title],
                                   groups: [category.subtitle] + category.videos.map(\.title)))
    }
    for highlight in catalog.highlights {
        let minutes = highlight.video.durationSec.map { "\(($0 + 30) / 60) phút" }
        let subtitle = [highlight.label, minutes].compactMap { $0 }.joined(separator: " · ")
        let link = SearchLink(kind: .highlight, linkId: highlight.id, title: highlight.title,
                              subtitle: subtitle.nonEmpty, imageUrl: youTubeThumbnailUrl(highlight.video.id))
        entries.append(SearchEntry(link, title: link.title, own: [highlight.label, highlight.title, highlight.subtitle],
                                   groups: [highlight.video.title]))
    }
    // Tên kênh không dùng để khớp: kênh có cả playlist hành hương, giới luật… Playlist của một vị thầy thì khớp cả
    // nguyên cụm tên vị đó.
    var playlists: [(playlist: YouTubePlaylist, owner: String, byTeacher: Bool)] = []
    for channel in catalog.youtubeChannels {
        playlists += channel.playlists.map { (playlist: $0, owner: channel.name, byTeacher: false) }
    }
    for teacher in catalog.teachers {
        playlists += teacher.playlists.map { (playlist: $0, owner: teacher.name, byTeacher: true) }
    }
    var seen = Set<String>()
    for entry in playlists {
        guard seen.insert(entry.playlist.id).inserted else { continue }
        let playlist = entry.playlist
        let link = SearchLink(
            kind: .playlist,
            linkId: playlist.id,
            title: playlist.title,
            subtitle: [playlist.displayCount.map { "\($0) video" }, entry.owner].compactMap { $0 }.joined(separator: " · "),
            imageUrl: playlist.thumbnailUrl ?? playlist.videos.first.map { youTubeThumbnailUrl($0.id) }
        )
        entries.append(SearchEntry(link, title: link.title, own: [playlist.title],
                                   groups: [entry.byTeacher ? entry.owner : nil] + playlist.videos.map(\.title)))
    }
    return entries
}

/**
 Chuyên đề (như các đời Đức Pháp chủ) và tiểu sử từng vị. Tiểu sử khớp theo chữ trong tên; thứ bậc ("Đệ nhất Pháp chủ")
 chỉ khớp khi có nguyên cụm.
 */
private func spotlightEntries(_ catalog: Catalog) -> [SearchEntry<SearchLink>] {
    var entries: [SearchEntry<SearchLink>] = []
    for spotlight in catalog.spotlights where !spotlight.people.isEmpty {
        let link = SearchLink(kind: .spotlight, linkId: spotlight.id, title: spotlight.title, subtitle: spotlight.subtitle,
                              imageUrl: nil)
        entries.append(SearchEntry(link, title: link.title, own: [spotlight.title, spotlight.subtitle]))
        for person in spotlight.people {
            let bio = SearchLink(kind: .biography, linkId: person.id, title: person.name, subtitle: person.rank,
                                 imageUrl: person.photo?.url)
            entries.append(SearchEntry(bio, title: bio.title, own: [person.name], groups: [person.rank]))
        }
    }
    return entries
}
