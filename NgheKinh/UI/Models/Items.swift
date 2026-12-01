import Foundation

/// Một dòng bài kinh đã sẵn sàng để hiển thị.
struct TrackItem: Identifiable, Equatable {
    let track: Track
    let category: Category?
    let isFavorite: Bool
    let resumeMs: Int64?
    let isCurrent: Bool
    let isPlaying: Bool

    var id: String { track.id }
}

extension Track {
    func toTrackItem(_ catalog: Catalog, favorites: Set<String>, positions: OrderedMap<Int64>,
                     nowPlaying: NowPlaying) -> TrackItem {
        let isCurrent = nowPlaying.trackId == id
        return TrackItem(
            track: self,
            category: catalog.categoryById[categoryId],
            isFavorite: favorites.contains(id),
            resumeMs: positions[id],
            isCurrent: isCurrent,
            isPlaying: isCurrent && nowPlaying.isPlaying
        )
    }
}

extension Array where Element == Track {
    func toTrackItems(_ catalog: Catalog, favorites: Set<String>, positions: OrderedMap<Int64>,
                      nowPlaying: NowPlaying) -> [TrackItem] {
        map { $0.toTrackItem(catalog, favorites: favorites, positions: positions, nowPlaying: nowPlaying) }
    }
}

/// Một bài tụng trong danh sách (Trang chủ, tìm kiếm, Của tôi), kèm phần đã tụng nếu đang tụng dở.
struct ChantItem: Identifiable, Equatable {
    let chant: Chant
    /// Phần đã tụng, từ 0 đến 1; nil khi không tụng dở.
    var progress: Double?
    /// Số phút tụng cả bài theo nhịp đang chọn; nil khi chưa đếm xong.
    var minutes: Double?

    var id: String { chant.id }
}

extension Array where Element == Chant {
    /// - minutes: mã bài -> số phút tụng cả bài (xem ChantLengths.minutes)
    func toChantItems(_ progress: OrderedMap<ReadingProgress>, minutes: [String: Double]) -> [ChantItem] {
        map { ChantItem(chant: $0, progress: progress[$0.id]?.fraction, minutes: minutes[$0.id]) }
    }
}

/// Một mục trong "Nghe gần đây": bài kinh, hoặc video YouTube đã xem.
enum RecentItem: Identifiable, Equatable {
    case track(TrackItem)
    case video(YouTubeVideo, isCurrent: Bool, isPlaying: Bool)

    /// Khoá ổn định trong danh sách: mã bài kinh, hoặc "yt:<mã video>".
    var id: String {
        switch self {
        case .track(let item): return item.track.id
        case .video(let video, _, _): return youTubeMediaId(video.id)
        }
    }
}

/// "Nghe gần đây" đúng thứ tự đã nghe; bài không còn trong danh mục, video không còn tên thì bỏ qua.
func recentItems(_ ids: [String], catalog: Catalog, videos: [String: RecentVideo], favorites: Set<String>,
                 positions: OrderedMap<Int64>, nowPlaying: NowPlaying) -> [RecentItem] {
    ids.compactMap { id in
        if let track = catalog.trackById[id] {
            return .track(track.toTrackItem(catalog, favorites: favorites, positions: positions, nowPlaying: nowPlaying))
        }
        if let videoId = youTubeVideoIdOf(id), let video = videos[videoId] {
            return .video(video.toYouTubeVideo(), isCurrent: false, isPlaying: false)
        }
        return nil
    }
}

/// Thẻ một chủ đề: [trackCount] là số bài audio, hay số video với chủ đề gồm video tự chọn.
struct CategoryItem: Identifiable, Equatable {
    let category: Category
    let trackCount: Int

    var id: String { category.id }
}

/// Một hàng video trong mục của vị thầy: playlist của một kênh ([channelName]), hoặc playlist tự chọn (nil).
struct VideoRowItem: Equatable {
    let channelName: String?
    let playlists: [YouTubePlaylist]
}

/// Bài giảng của một vị thầy: hàng các mục audio, rồi các hàng video.
struct TeacherItem: Equatable {
    let teacher: Teacher
    let categories: [CategoryItem]
    let videoRows: [VideoRowItem]
}

extension Catalog {
    func categoryItem(_ category: Category) -> CategoryItem {
        CategoryItem(category: category,
                     trackCount: category.videos.isEmpty ? tracksIn(category.id).count : category.videos.count)
    }

    func teacherItem(_ teacher: Teacher) -> TeacherItem {
        let curated = teacher.playlists.isEmpty ? nil : VideoRowItem(channelName: nil, playlists: teacher.playlists)
        let channels = teacher.youtubeChannelIds.compactMap { youtubeChannelById[$0] }
            .map { VideoRowItem(channelName: $0.name, playlists: $0.playlists) }
        return TeacherItem(
            teacher: teacher,
            categories: teacher.categoryIds.compactMap { categoryById[$0] }.map { categoryItem($0) },
            videoRows: [curated].compactMap { $0 } + channels
        )
    }
}
