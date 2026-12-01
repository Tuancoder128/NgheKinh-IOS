import Foundation

/// Mã của video YouTube trong "Nghe gần đây" có dạng "yt:<videoId>".
let youTubeMediaPrefix = "yt:"

func youTubeMediaId(_ videoId: String) -> String { youTubeMediaPrefix + videoId }

func youTubeVideoIdOf(_ mediaId: String?) -> String? {
    guard let mediaId, mediaId.hasPrefix(youTubeMediaPrefix) else { return nil }
    return String(mediaId.dropFirst(youTubeMediaPrefix.count))
}

/// Ảnh thu nhỏ của video, suy thẳng từ mã video.
func youTubeThumbnailUrl(_ videoId: String) -> String { "https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg" }

/// Trang xem video trên YouTube.
func youTubeWatchUrl(_ videoId: String) -> String { "https://www.youtube.com/watch?v=\(videoId)" }

/// Trang playlist trên YouTube.
func youTubePlaylistUrl(_ playlistId: String) -> String { "https://www.youtube.com/playlist?list=\(playlistId)" }

struct YouTubeVideo: Equatable, Identifiable {
    let id: String
    let title: String
    let durationSec: Int64?
    let thumbnailUrl: String?
    let uploader: String?
}

extension PlaylistVideo {
    /// Video trong playlist tự chọn của danh mục; ảnh thu nhỏ suy từ mã video.
    func toYouTubeVideo() -> YouTubeVideo {
        YouTubeVideo(id: id, title: title, durationSec: durationSec.map(Int64.init), thumbnailUrl: youTubeThumbnailUrl(id),
                     uploader: channel)
    }
}

extension RecentVideo {
    func toYouTubeVideo() -> YouTubeVideo {
        YouTubeVideo(id: id, title: title, durationSec: durationSec, thumbnailUrl: youTubeThumbnailUrl(id), uploader: channel)
    }
}

/// Tên video và kênh đăng, lấy qua oEmbed của YouTube (công khai, không cần khoá API).
struct YouTubeOEmbed: Decodable {
    let title: String
    let authorName: String?

    private enum CodingKeys: String, CodingKey {
        case title
        case authorName = "author_name"
    }
}

/// Hỏi YouTube tên của video [videoId], khi trình phát chính thức chỉ báo mã video đang phát.
func fetchYouTubeOEmbed(_ videoId: String) async throws -> YouTubeOEmbed {
    var components = URLComponents(string: "https://www.youtube.com/oembed")
    components?.queryItems = [
        URLQueryItem(name: "format", value: "json"),
        URLQueryItem(name: "url", value: youTubeWatchUrl(videoId)),
    ]
    guard let url = components?.url else { throw URLError(.badURL) }
    let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }
    return try JSONDecoder().decode(YouTubeOEmbed.self, from: data)
}

/// Chỉ giữ ký tự hợp lệ của mã video, mã playlist YouTube (chữ, số, "-", "_"), để chèn vào trang trình phát.
func sanitizedYouTubeId(_ id: String) -> String {
    String(id.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "-" || $0 == "_" })
}
