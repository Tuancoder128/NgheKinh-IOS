import SwiftUI

/// Kiểu nút của bản Android (Material 3): nút đặc, nút nhạt, nút viền, nút chữ, nút đỏ son.
enum AppButtonKind {
    /// Nút đặc màu nhấn (Button).
    case filled
    /// Nút nền nhạt (FilledTonalButton).
    case tonal
    /// Nút viền (OutlinedButton).
    case outlined
    /// Nút chữ (TextButton).
    case text
    /// Nút đỏ son, chữ trắng: "Đóng", "Dừng".
    case vermilion
    /// Nút trắng, chữ theo màu riêng (trên thẻ màu).
    case white(Color)
}

struct AppButtonStyle: ButtonStyle {
    let kind: AppButtonKind
    var minHeight: CGFloat = 48
    var cornerRadius: CGFloat? = nil
    var horizontalPadding: CGFloat = 20
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        AppButtonBody(configuration: configuration, style: self)
    }
}

private struct AppButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let style: AppButtonStyle
    @Environment(\.appColors) private var colors
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let tones = palette
        let background = tones.0
        let foreground = tones.1
        let border = tones.2
        configuration.label
            .foregroundColor(isEnabled ? foreground : colors.onSurface.opacity(0.38))
            .multilineTextAlignment(.center)
            .padding(.horizontal, style.horizontalPadding)
            .padding(.vertical, 8)
            .frame(maxWidth: style.fullWidth ? .infinity : nil, minHeight: style.minHeight)
            .background(shape.fill(isEnabled ? background : disabledBackground))
            .overlay(shape.strokeBorder(isEnabled ? border : (border == .clear ? .clear : colors.onSurface.opacity(0.12)),
                                        lineWidth: style.kind.isOutlined ? 1.5 : 1))
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: style.cornerRadius ?? 100, style: .continuous)
    }

    private var disabledBackground: Color {
        switch style.kind {
        case .outlined, .text: return .clear
        default: return colors.onSurface.opacity(0.12)
        }
    }

    private var palette: (Color, Color, Color) {
        switch style.kind {
        case .filled: return (colors.primary, colors.onPrimary, .clear)
        case .tonal: return (colors.secondaryContainer, colors.onSecondaryContainer, .clear)
        case .outlined: return (.clear, colors.primary, colors.outline)
        case .text: return (.clear, colors.primary, .clear)
        case .vermilion: return (vermilion, .white, .clear)
        case .white(let accent): return (.white, accent, .clear)
        }
    }
}

private extension AppButtonKind {
    var isOutlined: Bool {
        if case .outlined = self { return true }
        return false
    }
}

extension Button {
    /// Nút theo kiểu của bản Android, cao ít nhất [minHeight] cho dễ bấm.
    func appStyle(_ kind: AppButtonKind, minHeight: CGFloat = 48, fullWidth: Bool = false, cornerRadius: CGFloat? = nil,
                  horizontalPadding: CGFloat = 20) -> some View {
        buttonStyle(AppButtonStyle(kind: kind, minHeight: minHeight, cornerRadius: cornerRadius,
                                   horizontalPadding: horizontalPadding, fullWidth: fullWidth))
    }
}

/// Nội dung nút: icon rồi chữ.
struct IconLabel: View {
    let systemImage: String
    let title: String
    var style: AppTextStyle = .labelLarge
    var iconSize: CGFloat = 18

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage).font(.system(size: iconSize, weight: .semibold))
            Text(title).appFont(style)
        }
    }
}

/**
 Nút "✕ Đóng" của bảng kéo lên: nền đỏ son như nút "Dừng", chữ trắng đậm, cao 48pt, để người lớn tuổi nhận ra ngay chỗ
 bấm để đóng. Bảng nào cũng có nút này ở cùng một chỗ.

 - border: viền quanh nút, cho bảng có nền màu đỏ hay cam, để nút đỏ không lẫn vào nền
 */
struct SheetCloseButton: View {
    let action: () -> Void
    var border: Color?
    var fullWidth = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "xmark").font(.system(size: 18, weight: .bold))
                Text("Đóng").appFont(.titleMedium, weight: .bold)
            }
        }
        .appStyle(.vermilion, fullWidth: fullWidth, horizontalPadding: 16)
        .overlay(
            Capsule().strokeBorder(border ?? .clear, lineWidth: 1.5)
        )
        .accessibilityLabel("Đóng")
    }
}

/**
 Đầu bảng kéo lên: tên bảng bên trái, nút "✕ Đóng" màu đỏ, to, rõ bên phải. Người lớn tuổi nhiều khi không biết vuốt
 xuống để đóng bảng, nên bảng nào cũng có nút này ở cùng một chỗ.
 */
struct SheetHeader: View {
    let title: String
    var subtitle: String?
    let onClose: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appFont(.titleLarge).foregroundColor(colors.onSurface)
                if let subtitle {
                    Text(subtitle).appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant)
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            SheetCloseButton(action: onClose)
        }
        .padding(.leading, 20)
        .padding(.trailing, 12)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}

/// Phần đầu các màn hình con: nút quay lại to và tên màn hình.
struct BackHeader: View {
    let title: String
    let onBack: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onBack) {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .foregroundColor(colors.onSurface)
            .accessibilityLabel("Quay lại")
            Text(title)
                .appFont(.titleLarge)
                .foregroundColor(colors.onSurface)
                .lineLimit(1)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 56)
    }
}

/// Nút tròn nền nhạt chứa một biểu tượng hay chữ cỡ cố định, như nút "A−", "A+", "Aa", "☰".
struct CircleIconButton<Label: View>: View {
    let size: CGFloat
    var enabled = true
    var background: Color?
    var foreground: Color?
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: action) {
            label()
                .frame(width: size, height: size)
                .background(Circle().fill(background ?? colors.secondaryContainer))
                .foregroundColor(foreground ?? colors.onSecondaryContainer)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/// Ô chọn (như FilterChip): nền màu khi chọn, viền khi không.
struct ChoiceChip: View {
    let label: String
    let selected: Bool
    var minHeight: CGFloat = 40
    var style: AppTextStyle = .labelLarge
    var showsCheck = false
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if showsCheck && selected {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold))
                }
                Text(label).appFont(style)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: minHeight)
            .foregroundColor(selected ? colors.onSecondaryContainer : colors.onSurfaceVariant)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? colors.secondaryContainer : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(selected ? Color.clear : colors.outline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
