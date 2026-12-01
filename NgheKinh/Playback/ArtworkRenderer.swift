import MediaPlayer
import UIKit

/// Vẽ ảnh bìa (nền gradient theo chủ đề + lá Bồ-đề) cho màn hình khoá và Trung tâm điều khiển.
enum ArtworkRenderer {
    private static let defaultStart: UInt32 = 0xFFC9_823A
    private static let defaultEnd: UInt32 = 0xFF6E_3514
    @MainActor private static var cache: [String: UIImage] = [:]

    @MainActor
    static func image(for category: Category?) -> UIImage {
        let key = category?.id ?? "default"
        if let cached = cache[key] { return cached }
        let image = render(category)
        cache[key] = image
        return image
    }

    /// Ảnh bìa cho thông tin "Đang phát". Tạo ngoài luồng chính được: hệ thống có thể hỏi ảnh ở luồng khác.
    @MainActor
    static func artwork(for category: Category?) -> MPMediaItemArtwork {
        makeArtwork(image(for: category))
    }

    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private static func render(_ category: Category?) -> UIImage {
        let size: CGFloat = 512
        let start = UIColor(argb: hexValue(category?.colors.at(0)) ?? defaultStart)
        let end = UIColor(argb: hexValue(category?.colors.at(1)) ?? defaultEnd)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { context in
            let cg = context.cgContext
            let colors = [start.cgColor, end.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size, y: size), options: [])
            }
            UIColor(argb: 0x2EFF_E9B8).setFill()
            let radius = size * 0.34
            cg.fillEllipse(in: CGRect(x: size / 2 - radius, y: size / 2 - radius, width: radius * 2, height: radius * 2))
            if let leaf = UIImage(named: "LeafIcon")?.withTintColor(UIColor(argb: 0xFFFF_F3D6), renderingMode: .alwaysOriginal) {
                let inset = size * 0.2
                leaf.draw(in: CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2))
            }
        }
    }

    private static func hexValue(_ hex: String?) -> UInt32? {
        guard var digits = hex else { return nil }
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard let value = UInt32(digits, radix: 16) else { return nil }
        switch digits.count {
        case 6: return 0xFF00_0000 | value
        case 8: return value
        default: return nil
        }
    }
}

extension UIColor {
    convenience init(argb: UInt32) {
        self.init(
            red: CGFloat((argb >> 16) & 0xFF) / 255,
            green: CGFloat((argb >> 8) & 0xFF) / 255,
            blue: CGFloat(argb & 0xFF) / 255,
            alpha: CGFloat((argb >> 24) & 0xFF) / 255
        )
    }
}
