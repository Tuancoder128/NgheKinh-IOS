import SwiftUI
import UIKit

/**
 Tải ảnh trên mạng (ảnh video YouTube, ảnh chân dung), nhớ lại trong máy. Gửi User-Agent riêng: Wikimedia (nơi lấy ảnh
 các vị Pháp chủ) chặn User-Agent mặc định của thư viện tải ảnh.
 */
final class ImageLoader {
    static let shared = ImageLoader()
    private static let userAgent = "NgheKinh/1.0 (iOS; https://github.com/Tuancoder128/NgheKinh)"

    private let session: URLSession
    private let memory = NSCache<NSURL, UIImage>()

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 16 * 1024 * 1024, diskCapacity: 200 * 1024 * 1024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.httpAdditionalHeaders = ["User-Agent": Self.userAgent]
        configuration.timeoutIntervalForRequest = 20
        session = URLSession(configuration: configuration)
        memory.countLimit = 150
    }

    func cached(_ url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> UIImage? {
        if let image = cached(url) { return image }
        guard let result = try? await session.data(from: url) else { return nil }
        let (data, response) = result
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) { return nil }
        guard let image = UIImage(data: data) else { return nil }
        memory.setObject(image, forKey: url as NSURL)
        return image
    }
}

/// Ảnh trên mạng, phủ kín khung; chưa tải được (như lúc chưa có mạng) thì để trống, phần nền phía sau hiện ra.
struct RemoteImage: View {
    let url: String?
    var contentMode: ContentMode = .fill
    /// Phần ảnh giữ lại khi cắt cho vừa khung, như phần đầu của ảnh chân dung.
    var alignment: Alignment = .center

    @State private var image: UIImage?

    init(url: String?, contentMode: ContentMode = .fill, alignment: Alignment = .center) {
        self.url = url
        self.contentMode = contentMode
        self.alignment = alignment
        _image = State(initialValue: url.flatMap(URL.init(string:)).flatMap { ImageLoader.shared.cached($0) })
    }

    var body: some View {
        GeometryReader { geometry in
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: alignment)
                    .clipped()
                    .transition(.opacity)
            }
        }
        .task(id: url) {
            guard let url, let address = URL(string: url) else {
                image = nil
                return
            }
            if let cached = ImageLoader.shared.cached(address) {
                image = cached
                return
            }
            let loaded = await ImageLoader.shared.load(address)
            withAnimation(.easeOut(duration: 0.25)) { image = loaded }
        }
    }
}
