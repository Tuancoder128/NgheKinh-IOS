import SwiftUI

/**
 Nút "Aa" trên thanh tiêu đề màn hình đọc, cùng cỡ với nút A−/A+: mở bảng chọn nền, kiểu chữ, cách hiện. Chữ "Aa" là
 biểu tượng trong nút tròn cỡ cố định, không to theo cỡ chữ, kẻo tràn ra mép nút.
 */
struct ReadingAppearanceButton: View {
    var size: CGFloat = 48
    var background: Color?
    var foreground: Color?
    let action: () -> Void

    var body: some View {
        CircleIconButton(size: size, background: background, foreground: foreground, action: action) {
            Text("Aa").font(.system(size: 18, weight: .bold, design: .serif))
        }
        .accessibilityLabel("Đổi nền, kiểu chữ và cách hiện")
    }
}

/**
 Bảng chọn cách hiện (cả bài hay từng câu), nền (như app, giấy kem, rõ nét, nền đen) và kiểu chữ (đậm, có chân, giãn
 dòng rộng) của màn hình đọc. Có nút "Đóng" ở góc trên như mọi bảng kéo lên, và nút "Xong" to ở cuối. Gắn ở ngoài phần
 đã đổi màu theo nền đang chọn, để ô "Thường" hiện đúng màu của app.

 - layout: cách hiện đang dùng; không lưu như nền và kiểu chữ (xem ReadingLayout)
 */
struct ReadingAppearanceSheet: View {
    let appearance: ReadingAppearance
    let layout: ReadingLayout
    let onChange: (ReadingAppearance) -> Void
    let onLayoutChange: (ReadingLayout) -> Void
    let onDismiss: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Cách hiện chữ", onClose: onDismiss)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        ForEach(ReadingLayout.allCases, id: \.self) { choice in
                            LayoutChoice(layout: choice, selected: choice == layout) { onLayoutChange(choice) }
                        }
                    }
                    .padding(.top, 4)
                    Text("Nền và kiểu chữ").appFont(.titleLarge).foregroundColor(colors.onSurface).padding(.top, 20)
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(ReadingTheme.allCases, id: \.self) { theme in
                            ThemeChoice(theme: theme, themeColors: theme.colors(colors),
                                        selected: theme == appearance.theme) {
                                var changed = appearance
                                changed.theme = theme
                                onChange(changed)
                            }
                        }
                    }
                    .padding(.top, 16)
                    VStack(spacing: 0) {
                        SwitchRow(title: "Chữ đậm", description: "Nét chữ dày hơn, dễ đọc khi mắt kém",
                                  isOn: binding(\.bold))
                        SwitchRow(title: "Chữ có chân", description: "Kiểu chữ như sách kinh in", isOn: binding(\.serif))
                        SwitchRow(title: "Giãn dòng rộng", description: "Các hàng chữ cách xa nhau hơn, đỡ nhìn nhầm hàng",
                                  isOn: binding(\.wideSpacing))
                    }
                    .padding(.top, 12)
                    Button(action: onDismiss) { Text("Xong").appFont(.titleMedium) }
                        .appStyle(.filled, minHeight: 52, fullWidth: true)
                        .padding(.top, 12)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .appSheetBackground(colors.surfaceContainerLow)
        .presentationDetents([.medium, .large])
    }

    private func binding(_ keyPath: WritableKeyPath<ReadingAppearance, Bool>) -> Binding<Bool> {
        Binding(
            get: { appearance[keyPath: keyPath] },
            set: { value in
                var changed = appearance
                changed[keyPath: keyPath] = value
                onChange(changed)
            }
        )
    }
}

/// Một ô chọn cách hiện chữ: tên to, lời giải thích ngắn bên dưới; ô đang chọn có viền đậm.
private struct LayoutChoice: View {
    let layout: ReadingLayout
    let selected: Bool
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(layout.label)
                    .appFont(.titleMedium, weight: selected ? .bold : nil)
                    .foregroundColor(selected ? colors.onPrimaryContainer : colors.onSurface)
                Text(layout.description)
                    .appFont(.bodyMedium)
                    .foregroundColor(selected ? colors.onPrimaryContainer : colors.onSurfaceVariant)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(shape.fill(selected ? colors.primaryContainer : colors.surfaceContainerHigh))
            .overlay(shape.strokeBorder(selected ? colors.primary : colors.outlineVariant, lineWidth: selected ? 3 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/**
 Một ô chọn nền, như một trang nhỏ của nền đó: chữ "Aa" đúng màu chữ, dưới là mẫu câu đang tụng (thẻ màu, vạch màu
 nhấn bên trái). Tên nền ở dưới, chữ to, rõ; nền đang chọn có viền đậm và tên màu nhấn.
 */
private struct ThemeChoice: View {
    let theme: ReadingTheme
    let themeColors: AppColors
    let selected: Bool
    let action: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            VStack(spacing: 6) {
                VStack(spacing: 4) {
                    Text("Aa").font(.system(size: 22, weight: .bold)).foregroundColor(themeColors.onSurface)
                    HStack(spacing: 0) {
                        Rectangle().fill(themeColors.primary).frame(width: 12)
                        Rectangle().fill(themeColors.primaryContainer)
                    }
                    .frame(width: 40, height: 9)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(shape.fill(themeColors.background))
                .overlay(shape.strokeBorder(selected ? colors.primary : colors.outline, lineWidth: selected ? 3 : 1))
                Text(theme.label)
                    .appFont(.bodyLarge, weight: selected ? .bold : .semibold)
                    .foregroundColor(selected ? colors.primary : colors.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/**
 Một dòng bật tắt: tên to, lời giải thích nhỏ, công tắc bên phải; chạm cả dòng cũng được.

 - titleStyle: cỡ chữ của tên (bảng "Cách hiện chữ" dùng chữ tiêu đề, thẻ "Nhắc tụng kinh" dùng chữ thường như bản Android)
 */
struct SwitchRow: View {
    let title: String
    let description: String?
    let titleStyle: AppTextStyle
    let verticalPadding: CGFloat
    @Binding var isOn: Bool
    @Environment(\.appColors) private var colors

    init(title: String, description: String? = nil, titleStyle: AppTextStyle = .titleMedium,
         verticalPadding: CGFloat = 10, isOn: Binding<Bool>) {
        self.title = title
        self.description = description
        self.titleStyle = titleStyle
        self.verticalPadding = verticalPadding
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appFont(titleStyle).foregroundColor(colors.onSurface)
                if let description {
                    Text(description).appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
                }
            }
        }
        .tint(colors.primary)
        .padding(.vertical, verticalPadding)
    }
}
