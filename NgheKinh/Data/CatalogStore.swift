import Foundation

/**
 Nguồn dữ liệu duy nhất cho danh mục kinh. Bản đóng gói (catalog.json) luôn có sẵn để chạy không cần mạng; nếu cấu
 hình [remoteURL], bản mới tải về được lưu lại để lần sau dùng.
 */
@MainActor
final class CatalogStore: ObservableObject {
    @Published private(set) var catalog = Catalog()

    /// true khi đã đọc xong danh mục lần đầu; trước đó [catalog] còn rỗng và màn chờ hiện ra.
    @Published private(set) var isLoaded = false

    /// Link tới catalog.json đặt trên mạng; nil thì chỉ dùng danh mục đóng gói sẵn.
    let remoteURL: URL?

    private var loading: Task<Catalog, Never>?

    init(remoteURL: URL? = nil) {
        self.remoteURL = remoteURL
    }

    /// Có cấu hình link để tải danh mục mới.
    var canRefresh: Bool { remoteURL != nil }

    @discardableResult
    func ensureLoaded() async -> Catalog {
        if isLoaded { return catalog }
        let task: Task<Catalog, Never>
        if let loading {
            task = loading
        } else {
            task = Task.detached(priority: .userInitiated) {
                // Chọn bản mới hơn giữa bản đã tải về và bản đóng gói (khi cập nhật bản mới).
                let candidates = [CatalogStore.readCached(), CatalogStore.readBundled()].compactMap { $0 }
                return candidates.max { ($0.updatedAt ?? "") < ($1.updatedAt ?? "") } ?? Catalog()
            }
            loading = task
        }
        let loaded = await task.value
        if !isLoaded {
            catalog = loaded
            isLoaded = true
        }
        return catalog
    }

    /// Tải danh mục từ mạng. Trả về true nếu cập nhật thành công.
    func refresh() async -> Bool {
        guard let remoteURL else { return false }
        await ensureLoaded()
        do {
            var request = URLRequest(url: remoteURL, timeoutInterval: 15)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return false }
            let fresh = try JSONDecoder().decode(Catalog.self, from: data)
            guard !fresh.tracks.isEmpty else { return false }
            try data.write(to: CatalogStore.cacheURL, options: .atomic)
            catalog = fresh
            return true
        } catch {
            return false
        }
    }

    /// Lời một bài tụng: viết thẳng trong danh mục, hoặc đọc từ file đóng gói; nil khi không có hay không đọc được.
    nonisolated static func loadChantText(_ chant: Chant) -> String? {
        if let text = chant.text { return text }
        guard let path = chant.textAsset, let url = bundledFileURL(path) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// File đóng gói theo đường dẫn như "chants/kinh-duoc-su.txt": tìm trong thư mục con, rồi ở gốc gói.
    nonisolated static func bundledFileURL(_ path: String) -> URL? {
        let name = (path as NSString).lastPathComponent
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        let folder = (path as NSString).deletingLastPathComponent
        if !folder.isEmpty, let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: folder) {
            return url
        }
        return Bundle.main.url(forResource: base, withExtension: ext)
    }

    private nonisolated static var cacheURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("catalog.json")
    }

    private nonisolated static func readBundled() -> Catalog? {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Catalog.self, from: data)
    }

    private nonisolated static func readCached() -> Catalog? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(Catalog.self, from: data)
    }
}
