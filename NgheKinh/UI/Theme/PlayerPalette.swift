import SwiftUI

/// Chữ màu kem trên nền tối của màn hình đang phát và các bảng của nó.
let playerCream = Color(argb: 0xFFF4_EAD0)
/// Vàng kim: lá Bồ-đề, thanh tua, viền các thẻ của màn hình đang phát.
let playerGold = Color(argb: 0xFFE8_C77A)

/**
 Màu của màn hình đang phát và các bảng kéo lên, theo màu của bài: mở bài nào thì màn hình mang màu ô ảnh bìa của bài
 đó trong danh sách (màu chủ đề), như Kinh A Di Đà màu tím, Kinh Địa Tạng màu xanh lá. Chữ màu kem và điểm nhấn vàng
 kim thì giống nhau cho mọi bài.

 Nền bài nào cũng tối như nhau, chỉ khác sắc màu: chữ, nút và lá vàng luôn nổi rõ trên nền, không chìm lẫn vào nền.
 */
struct PlayerPalette: Equatable {
    /// Nền màn hình, đậm dần từ trên xuống dưới. Màu giữa cũng là nền của các bảng kéo lên.
    var top: Color
    var middle: Color
    var bottom: Color
    /// Ánh sáng nhạt cùng sắc màu: nắng rọi ở góc trên, đốm sáng nhoè, vạt sáng ở đáy.
    var light: Color
    /// Lá Bồ-đề mờ trang trí ở góc nền và ở các bảng.
    var leaf: Color
    /// Vòng tròn số thứ tự bài trong "Danh sách bài".
    var badge: Color
    /// Nền thanh công cụ ở đáy, hơi trong.
    var toolbar: Color
    /// Icon trên nền màu kem: nút phát / tạm dừng, dấu tích của cách đang chọn.
    var onCream: Color

    /// Rừng xanh lúc sớm: cho bài không có màu chủ đề.
    static let forest = PlayerPalette(
        top: Color(argb: 0xFF35_512F),
        middle: Color(argb: 0xFF1E_3A21),
        bottom: Color(argb: 0xFF0F_2313),
        light: Color(argb: 0xFFDC_E8A8),
        leaf: Color(argb: 0xFF5E_8F4C),
        badge: Color(argb: 0xFF34_452A),
        toolbar: Color(argb: 0x6614_2A16),
        onCream: Color(argb: 0xFF1C_3A20)
    )

    /**
     Bảng màu theo màu chủ đề của bài. Chỉ lấy sắc màu (tím, xanh ngọc, đỏ hồng...) và độ tươi từ màu đậm của ô ảnh bìa;
     độ sáng tối thì cố định như nền rừng xanh, nên với bài nào chữ màu kem cũng rõ như nhau.
     */
    static func of(_ category: Category?) -> PlayerPalette {
        guard let category, !category.colors.isEmpty else { return .forest }
        let rgb = hexRGB(category.colors.at(1)) ?? (0x6E / 255.0, 0x35 / 255.0, 0x14 / 255.0)
        let (hue, rawSaturation, _) = toHSL(rgb.0, rgb.1, rgb.2)
        // Màu nhạt quá thì nền ngả xám, tươi quá thì chói mắt.
        let saturation = rawSaturation.clamped(0.22, 0.5)
        func tone(_ lightness: Double, _ moreSaturated: Double = 1, opacity: Double = 1) -> Color {
            hslColor(hue, min(saturation * moreSaturated, 0.6), lightness, opacity: opacity)
        }
        return PlayerPalette(
            top: tone(0.25),
            middle: tone(0.16, 1.15),
            bottom: tone(0.09, 1.3),
            light: hslColor(hue, 0.5, 0.82),
            leaf: tone(0.45, 1.2),
            badge: tone(0.22),
            toolbar: tone(0.12, 1.3, opacity: 0.4),
            onCream: tone(0.17, 1.4)
        )
    }
}

/// "#C58A4E" -> (r, g, b) từ 0 đến 1; sai định dạng thì nil.
private func hexRGB(_ hex: String?) -> (Double, Double, Double)? {
    guard var digits = hex else { return nil }
    if digits.hasPrefix("#") { digits.removeFirst() }
    guard digits.count == 6 || digits.count == 8, let value = UInt32(digits, radix: 16) else { return nil }
    return (Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
}

/// Đổi màu RGB sang (sắc độ 0..<360, độ tươi 0...1, độ sáng 0...1), như ColorUtils.colorToHSL của Android.
private func toHSL(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
    let high = max(r, g, b)
    let low = min(r, g, b)
    let delta = high - low
    let lightness = (high + low) / 2
    guard delta > 0 else { return (0, 0, lightness) }
    var hue: Double
    if high == r {
        hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
    } else if high == g {
        hue = (b - r) / delta + 2
    } else {
        hue = (r - g) / delta + 4
    }
    hue = (hue * 60).truncatingRemainder(dividingBy: 360)
    if hue < 0 { hue += 360 }
    let saturation = delta / (1 - abs(2 * lightness - 1))
    return (hue, saturation.clamped(0, 1), lightness)
}

/// Màu theo sắc độ, độ tươi, độ sáng, như Color.hsl của Compose.
private func hslColor(_ hue: Double, _ saturation: Double, _ lightness: Double, opacity: Double = 1) -> Color {
    func channel(_ n: Double) -> Double {
        let k = (n + hue / 30).truncatingRemainder(dividingBy: 12)
        let a = saturation * min(lightness, 1 - lightness)
        return lightness - a * max(-1, min(k - 3, 9 - k, 1))
    }
    return Color(.sRGB, red: channel(0), green: channel(8), blue: channel(4), opacity: opacity)
}
