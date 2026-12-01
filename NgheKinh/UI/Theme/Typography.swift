import SwiftUI

/// Các cỡ chữ theo Material 3 như bản Android; tiêu đề dùng chữ có chân (serif), đậm vừa.
enum AppTextStyle {
    case displaySmall, headlineLarge, headlineMedium, headlineSmall, titleLarge, titleMedium, titleSmall
    case bodyLarge, bodyMedium, bodySmall, labelLarge, labelMedium, labelSmall

    var size: CGFloat {
        switch self {
        case .displaySmall: return 36
        case .headlineLarge: return 32
        case .headlineMedium: return 28
        case .headlineSmall: return 24
        case .titleLarge: return 22
        case .titleMedium: return 16
        case .titleSmall: return 14
        case .bodyLarge: return 16
        case .bodyMedium: return 14
        case .bodySmall: return 12
        case .labelLarge: return 14
        case .labelMedium: return 12
        case .labelSmall: return 11
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .displaySmall: return 44
        case .headlineLarge: return 40
        case .headlineMedium: return 36
        case .headlineSmall: return 32
        case .titleLarge: return 28
        case .titleMedium: return 24
        case .titleSmall: return 20
        case .bodyLarge: return 24
        case .bodyMedium: return 20
        case .bodySmall: return 16
        case .labelLarge: return 20
        case .labelMedium, .labelSmall: return 16
        }
    }

    var weight: Font.Weight {
        switch self {
        case .displaySmall, .headlineLarge, .headlineMedium, .headlineSmall, .titleLarge: return .semibold
        case .titleMedium, .titleSmall, .labelLarge, .labelMedium, .labelSmall: return .medium
        case .bodyLarge, .bodyMedium, .bodySmall: return .regular
        }
    }

    var serif: Bool {
        switch self {
        case .displaySmall, .headlineLarge, .headlineMedium, .headlineSmall, .titleLarge: return true
        default: return false
        }
    }
}

private struct TextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    /**
     Cỡ chữ của mọi trang (thẻ "Cỡ chữ" trong Cài đặt) nhân với cỡ chữ đã đặt trong máy. Chữ dùng làm biểu tượng trong
     nút cỡ cố định ("A−", "A+", "Aa") thì không nhân.
     */
    var textScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}

/// Cỡ chữ "Thân bài" của máy theo cỡ chữ đã đặt trong Cài đặt của iPhone, so với cỡ mặc định (17).
func dynamicTypeFactor(_ size: DynamicTypeSize) -> CGFloat {
    let body: CGFloat
    switch size {
    case .xSmall: body = 14
    case .small: body = 15
    case .medium: body = 16
    case .large: body = 17
    case .xLarge: body = 19
    case .xxLarge: body = 21
    case .xxxLarge: body = 23
    case .accessibility1: body = 28
    case .accessibility2: body = 33
    case .accessibility3: body = 40
    case .accessibility4: body = 47
    case .accessibility5: body = 53
    @unknown default: body = 17
    }
    return body / 17
}

/// Cỡ chữ của mọi trang: cỡ chọn trong Cài đặt nhân với cỡ của máy, không quá 2 lần (trừ khi máy đã đặt lớn hơn).
func combinedTextScale(_ appTextSize: AppTextSize, _ dynamicType: DynamicTypeSize) -> CGFloat {
    let device = dynamicTypeFactor(dynamicType)
    return min(device * CGFloat(appTextSize.scale), max(device, 2))
}

private struct AppFontModifier: ViewModifier {
    @Environment(\.textScale) private var scale
    let size: CGFloat
    let lineHeight: CGFloat?
    let weight: Font.Weight
    let serif: Bool
    let italic: Bool

    func body(content: Content) -> some View {
        content
            .font(makeFont(size: size * scale, weight: weight, serif: serif, italic: italic))
            .lineSpacing(lineHeight.map { max(0, ($0 - size * 1.2) * scale) } ?? 0)
    }
}

/// Phông chữ hệ thống theo cỡ (đã nhân tỉ lệ), độ đậm, có chân hay không.
func makeFont(size: CGFloat, weight: Font.Weight = .regular, serif: Bool = false, italic: Bool = false) -> Font {
    let font = Font.system(size: size, weight: weight, design: serif ? .serif : .default)
    return italic ? font.italic() : font
}

extension View {
    /// Chữ theo một cỡ của Material 3, to nhỏ theo cỡ chữ đã chọn.
    func appFont(_ style: AppTextStyle, weight: Font.Weight? = nil, serif: Bool? = nil, italic: Bool = false) -> some View {
        modifier(AppFontModifier(size: style.size, lineHeight: style.lineHeight, weight: weight ?? style.weight,
                                 serif: serif ?? style.serif, italic: italic))
    }

    /// Chữ cỡ [size] (pt ở cỡ chữ mặc định), to nhỏ theo cỡ chữ đã chọn.
    func appFont(size: CGFloat, weight: Font.Weight = .regular, serif: Bool = false, lineHeight: CGFloat? = nil,
                 italic: Bool = false) -> some View {
        modifier(AppFontModifier(size: size, lineHeight: lineHeight, weight: weight, serif: serif, italic: italic))
    }
}
