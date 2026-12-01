import Foundation

/**
 Bộ nhớ đệm audio: bài đã nghe khi có Wi-Fi được tải trọn về máy, lần sau phát thẳng từ máy nên nghe được cả lúc mất
 mạng. Giữ tối đa chừng 800 MB, đầy thì bỏ bài lâu không nghe nhất. Không tải khi đang dùng 4G, để khỏi tốn dung lượng.
 */
final class AudioCache {
    private static let maxBytes: Int64 = 800 * 1024 * 1024
    private static let userAgent = "NgheKinh/1.0 (iOS)"

    private let folder: URL
    private let queue = DispatchQueue(label: "vn.nghekinh.audio-cache")
    /// Mã các bài đang tải; chỉ đọc, ghi trên [queue].
    private var downloading: Set<String> = []
    private let session: URLSession

    init() {
        folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 3 * 60 * 60
        configuration.httpAdditionalHeaders = ["User-Agent": Self.userAgent]
        configuration.allowsExpensiveNetworkAccess = false
        session = URLSession(configuration: configuration)
    }

    /// File đã tải về của bài [track]; nil khi chưa có. Có thì đánh dấu vừa dùng, để không bị bỏ trước.
    func cachedURL(for track: Track) -> URL? {
        let url = fileURL(for: track)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return url
    }

    /// Tải trọn bài [track] về máy, nếu chưa có và chưa đang tải.
    func download(_ track: Track) {
        guard let remote = URL(string: track.audioUrl) else { return }
        let target = fileURL(for: track)
        queue.async { [self] in
            guard !downloading.contains(track.id), !FileManager.default.fileExists(atPath: target.path) else { return }
            downloading.insert(track.id)
            let task = session.downloadTask(with: remote) { [weak self] temp, response, error in
                guard let self else { return }
                defer { self.queue.async { self.downloading.remove(track.id) } }
                guard error == nil, let temp, let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else { return }
                try? FileManager.default.removeItem(at: target)
                do {
                    try FileManager.default.moveItem(at: temp, to: target)
                } catch {
                    return
                }
                self.queue.async { self.evictIfNeeded() }
            }
            task.resume()
        }
    }

    private func fileURL(for track: Track) -> URL {
        let ext = URL(string: track.audioUrl)?.pathExtension.lowercased() ?? ""
        let safeId = track.id.replacingOccurrences(of: "/", with: "_")
        return folder.appendingPathComponent(safeId).appendingPathExtension(ext.isEmpty ? "mp3" : ext)
    }

    /// Đầy thì bỏ bài lâu không nghe nhất.
    private func evictIfNeeded() {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
        ) else { return }
        var entries: [(url: URL, size: Int64, date: Date)] = files.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url: url, size: Int64(values.fileSize ?? 0), date: values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(Int64(0)) { $0 + $1.size }
        guard total > Self.maxBytes else { return }
        entries.sort { $0.date < $1.date }
        for entry in entries where total > Self.maxBytes {
            try? FileManager.default.removeItem(at: entry.url)
            total -= entry.size
        }
    }
}
