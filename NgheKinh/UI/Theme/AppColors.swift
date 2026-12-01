import SwiftUI
import UIKit

/**
 Đỏ son cho các nút "Dừng" và "Đóng": ai nhìn cũng biết là chỗ bấm để dừng, để đóng. Chữ trắng trên nền này rõ. Dùng
 chung cho cả giao diện sáng và tối.
 */
let vermilion = Color(argb: 0xFFB8_352A)

/// Bảng màu ấm: nâu sồng, vàng nghệ, kem — gợi không gian chùa. Tên các màu theo Material 3 như bản Android.
struct AppColors: Equatable {
    var primary: Color
    var onPrimary: Color
    var primaryContainer: Color
    var onPrimaryContainer: Color
    var secondary: Color
    var onSecondary: Color
    var secondaryContainer: Color
    var onSecondaryContainer: Color
    var tertiary: Color
    var onTertiary: Color
    var tertiaryContainer: Color
    var onTertiaryContainer: Color
    var background: Color
    var onBackground: Color
    var surface: Color
    var onSurface: Color
    var surfaceVariant: Color
    var onSurfaceVariant: Color
    var surfaceContainerLowest: Color
    var surfaceContainerLow: Color
    var surfaceContainer: Color
    var surfaceContainerHigh: Color
    var surfaceContainerHighest: Color
    var outline: Color
    var outlineVariant: Color
    var error: Color
    var onError: Color
    var errorContainer: Color
    var onErrorContainer: Color
    /// Nền tối (chữ sáng trên nền tối).
    var isDark: Bool

    static let light = AppColors(
        primary: Color(argb: 0xFF9A_5B23),
        onPrimary: .white,
        primaryContainer: Color(argb: 0xFFF6_DDBF),
        onPrimaryContainer: Color(argb: 0xFF3A_1E06),
        secondary: Color(argb: 0xFF7D_5A3C),
        onSecondary: .white,
        secondaryContainer: Color(argb: 0xFFF1_E0CF),
        onSecondaryContainer: Color(argb: 0xFF2E_1A09),
        tertiary: Color(argb: 0xFF5E_7B5A),
        onTertiary: .white,
        // Bản Android không đặt hai màu này nên dùng màu mặc định của Material 3 (hồng nhạt); giữ y như vậy.
        tertiaryContainer: Color(argb: 0xFFFF_D8E4),
        onTertiaryContainer: Color(argb: 0xFF31_111D),
        background: Color(argb: 0xFFFB_F6EE),
        onBackground: Color(argb: 0xFF22_1A13),
        surface: Color(argb: 0xFFFB_F6EE),
        onSurface: Color(argb: 0xFF22_1A13),
        surfaceVariant: Color(argb: 0xFFF1_E6D7),
        onSurfaceVariant: Color(argb: 0xFF5A_4A3C),
        surfaceContainerLowest: .white,
        surfaceContainerLow: Color(argb: 0xFFF8_F0E5),
        surfaceContainer: Color(argb: 0xFFF4_EADD),
        surfaceContainerHigh: Color(argb: 0xFFEF_E3D3),
        surfaceContainerHighest: Color(argb: 0xFFE9_DCCA),
        outline: Color(argb: 0xFF8C_7A69),
        outlineVariant: Color(argb: 0xFFDC_CBB6),
        error: Color(argb: 0xFFB3_261E),
        onError: .white,
        errorContainer: Color(argb: 0xFFF9_DEDC),
        onErrorContainer: Color(argb: 0xFF41_0E0B),
        isDark: false
    )

    /// Tối: nâu cà phê espresso trầm; chữ chính trắng kem, chữ phụ be xám; điểm nhấn vàng champagne.
    static let dark = AppColors(
        primary: Color(argb: 0xFFEA_C67F),
        onPrimary: Color(argb: 0xFF3B_2A0C),
        primaryContainer: Color(argb: 0xFF6B_3F12),
        onPrimaryContainer: Color(argb: 0xFFFF_DDB8),
        secondary: Color(argb: 0xFFD9_BFA4),
        onSecondary: Color(argb: 0xFF3D_2A17),
        secondaryContainer: Color(argb: 0xFF55_402C),
        onSecondaryContainer: Color(argb: 0xFFF6_DEC6),
        tertiary: Color(argb: 0xFFA9_C8A3),
        onTertiary: Color(argb: 0xFF17_3519),
        // Như giao diện Sáng: màu mặc định của Material 3, như bản Android.
        tertiaryContainer: Color(argb: 0xFF63_3B48),
        onTertiaryContainer: Color(argb: 0xFFFF_D8E4),
        background: Color(argb: 0xFF20_1A15),
        onBackground: Color(argb: 0xFFF4_ECE1),
        surface: Color(argb: 0xFF20_1A15),
        onSurface: Color(argb: 0xFFF4_ECE1),
        surfaceVariant: Color(argb: 0xFF4F_4539),
        onSurfaceVariant: Color(argb: 0xFFC8_BBAA),
        surfaceContainerLowest: Color(argb: 0xFF1A_1511),
        surfaceContainerLow: Color(argb: 0xFF27_1F19),
        surfaceContainer: Color(argb: 0xFF2D_251E),
        surfaceContainerHigh: Color(argb: 0xFF39_2C21),
        surfaceContainerHighest: Color(argb: 0xFF43_362B),
        outline: Color(argb: 0xFF9E_8E7D),
        outlineVariant: Color(argb: 0xFF4F_4539),
        error: Color(argb: 0xFFF2_B8B5),
        onError: Color(argb: 0xFF60_1410),
        errorContainer: Color(argb: 0xFF8C_1D18),
        onErrorContainer: Color(argb: 0xFFF9_DEDC),
        isDark: true
    )
}

extension ReadingTheme {
    /// Bảng màu của màn hình đọc theo nền người đọc chọn; [base] là bảng màu đang dùng.
    func colors(_ base: AppColors) -> AppColors {
        var colors = base
        switch self {
        case .app:
            return base
        case .paper:
            // Giấy kem như sách kinh in: chữ nâu sẫm; màu nhấn nâu đỏ đậm.
            colors.primary = Color(argb: 0xFF6E_3609)
            colors.onPrimary = .white
            colors.primaryContainer = Color(argb: 0xFFE9_CFA3)
            colors.onPrimaryContainer = Color(argb: 0xFF2E_1804)
            colors.secondary = Color(argb: 0xFF6E_4A2A)
            colors.secondaryContainer = Color(argb: 0xFFE5_D3B3)
            colors.onSecondaryContainer = Color(argb: 0xFF2E_1D0C)
            colors.tertiaryContainer = Color(argb: 0xFFD9_E3C7)
            colors.onTertiaryContainer = Color(argb: 0xFF1E_2B16)
            colors.background = Color(argb: 0xFFF3_E7CF)
            colors.onBackground = Color(argb: 0xFF2A_1C0F)
            colors.surface = Color(argb: 0xFFF3_E7CF)
            colors.onSurface = Color(argb: 0xFF2A_1C0F)
            colors.onSurfaceVariant = Color(argb: 0xFF5E_4830)
            colors.surfaceContainerLow = Color(argb: 0xFFEF_E1C5)
            colors.surfaceContainer = Color(argb: 0xFFEB_DCBE)
            colors.surfaceContainerHigh = Color(argb: 0xFFE6_D5B5)
            colors.surfaceContainerHighest = Color(argb: 0xFFE0_CDA9)
            colors.outlineVariant = Color(argb: 0xFFD2_BD98)
            colors.isDark = false
        case .highContrast:
            // Chữ đen trên nền trắng; câu đang đọc tô vàng như bút đánh dấu, chữ đã đọc màu xanh đậm.
            colors.primary = Color(argb: 0xFF0B_3D91)
            colors.onPrimary = .white
            colors.primaryContainer = Color(argb: 0xFFFF_E47A)
            colors.onPrimaryContainer = .black
            colors.secondary = Color(argb: 0xFF1A_1A1A)
            colors.secondaryContainer = Color(argb: 0xFFE8_E8E8)
            colors.onSecondaryContainer = .black
            colors.tertiaryContainer = Color(argb: 0xFFE3_F0DA)
            colors.onTertiaryContainer = .black
            colors.background = .white
            colors.onBackground = .black
            colors.surface = .white
            colors.onSurface = .black
            colors.onSurfaceVariant = Color(argb: 0xFF26_2626)
            colors.surfaceContainerLow = Color(argb: 0xFFF7_F7F7)
            colors.surfaceContainer = Color(argb: 0xFFF0_F0F0)
            colors.surfaceContainerHigh = Color(argb: 0xFFE8_E8E8)
            colors.surfaceContainerHighest = Color(argb: 0xFFE0_E0E0)
            colors.outlineVariant = Color(argb: 0xFF8C_8C8C)
            colors.isDark = false
        case .night:
            // Nền đen, chữ vàng ấm để tụng ban đêm không chói mắt.
            colors.primary = Color(argb: 0xFFFF_B547)
            colors.onPrimary = Color(argb: 0xFF2B_1700)
            colors.primaryContainer = Color(argb: 0xFF4A_3310)
            colors.onPrimaryContainer = Color(argb: 0xFFFF_E3A3)
            colors.secondary = Color(argb: 0xFFF0_C987)
            colors.secondaryContainer = Color(argb: 0xFF2C_2316)
            colors.onSecondaryContainer = Color(argb: 0xFFF5_DDB5)
            colors.tertiaryContainer = Color(argb: 0xFF22_301F)
            colors.onTertiaryContainer = Color(argb: 0xFFD6_E8CC)
            colors.background = .black
            colors.onBackground = Color(argb: 0xFFFF_E3A3)
            colors.surface = .black
            colors.onSurface = Color(argb: 0xFFFF_E3A3)
            colors.onSurfaceVariant = Color(argb: 0xFFCB_B487)
            colors.surfaceContainerLow = Color(argb: 0xFF0F_0C08)
            colors.surfaceContainer = Color(argb: 0xFF16_120C)
            colors.surfaceContainerHigh = Color(argb: 0xFF1E_1911)
            colors.surfaceContainerHighest = Color(argb: 0xFF26_2017)
            colors.outlineVariant = Color(argb: 0xFF4B_4030)
            colors.isDark = true
        }
        return colors
    }
}

private struct AppColorsKey: EnvironmentKey {
    static let defaultValue = AppColors.dark
}

extension EnvironmentValues {
    /// Bảng màu đang dùng (giao diện sáng, tối, hay nền đọc đang chọn).
    var appColors: AppColors {
        get { self[AppColorsKey.self] }
        set { self[AppColorsKey.self] = newValue }
    }
}

/// Màu đầu, màu cuối của nền gradient theo hai mã màu hex trong danh mục.
func gradientColors(_ hexes: [String]) -> (start: Color, end: Color) {
    (parseHexColor(hexes.at(0)) ?? Color(argb: 0xFFC9_823A), parseHexColor(hexes.at(1)) ?? Color(argb: 0xFF6E_3514))
}

/// Nền gradient chéo theo hai mã màu hex trong danh mục.
func gradientFill(_ hexes: [String]) -> LinearGradient {
    let colors = gradientColors(hexes)
    return LinearGradient(colors: [colors.start, colors.end], startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    /// Pha màu này với [other] theo tỉ lệ [fraction] (0: màu này, 1: [other]).
    func mixed(with other: Color, _ fraction: Double) -> Color {
        let a = UIColor(self).rgba
        let b = UIColor(other).rgba
        let t = CGFloat(fraction)
        return Color(.sRGB, red: Double(a.r + (b.r - a.r) * t), green: Double(a.g + (b.g - a.g) * t),
                     blue: Double(a.b + (b.b - a.b) * t), opacity: Double(a.a + (b.a - a.a) * t))
    }
}

extension UIColor {
    var rgba: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }
}
