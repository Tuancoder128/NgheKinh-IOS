import SwiftUI

/// Các tab ở thanh điều hướng dưới cùng.
enum AppTab: CaseIterable, Hashable {
    case home, search, library, settings

    var label: String {
        switch self {
        case .home: return "Trang chủ"
        case .search: return "Tìm kiếm"
        case .library: return "Của tôi"
        case .settings: return "Cài đặt"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "person.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var index: Int { AppTab.allCases.firstIndex(of: self) ?? 0 }
}

/**
 Thanh điều hướng dưới cùng: một thanh bo tròn nổi trên ảnh nền, viền vàng mảnh, các mục ngăn nhau bằng vạch mảnh. Mục
 đang chọn có icon và chữ vàng, quầng sáng mờ phía sau và vệt sáng vàng ở mép dưới thanh; chọn mục khác thì vệt sáng
 trượt sang mục đó.
 */
struct BottomNavBar: View {
    let selected: AppTab
    let onSelect: (AppTab) -> Void
    @Environment(\.appColors) private var colors

    private var style: NavBarStyle { colors.isDark ? .dark : .light }

    var body: some View {
        let style = self.style
        let count = CGFloat(AppTab.allCases.count)
        let lit = CGFloat(selected.index)
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                if tab != .home {
                    Rectangle().fill(style.divider).frame(width: 1, height: 28)
                }
                item(tab, style: style)
            }
        }
        .background(
            GeometryReader { geometry in
                let step = geometry.size.width / count
                // Quầng sáng mờ sau mục đang chọn.
                RadialGradient(colors: [style.haze, .clear], center: .center, startRadius: 0, endRadius: step * 0.6)
                    .frame(width: step * 1.2, height: step * 1.2)
                    .position(x: step * (lit + 0.5), y: geometry.size.height * 0.45)
            }
        )
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [style.fillTop, style.fillBottom], startPoint: .top, endPoint: .bottom))
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(LinearGradient(colors: [style.borderTop, style.borderBottom], startPoint: .top, endPoint: .bottom),
                              lineWidth: 1)
        )
        // Vệt sáng nằm ngay mép dưới và toả cả ra ngoài thanh.
        .overlay(
            GeometryReader { geometry in
                let step = geometry.size.width / count
                let x = step * (lit + 0.5)
                let y = geometry.size.height - 1
                ZStack {
                    Ellipse()
                        .fill(RadialGradient(colors: [style.glow, .clear], center: .center, startRadius: 0, endRadius: 46))
                        .frame(width: 92, height: 24)
                    Capsule()
                        .fill(LinearGradient(colors: [.clear, style.glowCore, .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 56, height: 2)
                }
                .position(x: x, y: y)
            }
            .allowsHitTesting(false)
        )
        .shadow(color: .black.opacity(style.shadow), radius: 6, x: 0, y: 3)
        .animation(.easeInOut(duration: 0.3), value: selected)
    }

    private func item(_ tab: AppTab, style: NavBarStyle) -> some View {
        let isSelected = tab == selected
        return Button {
            onSelect(tab)
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.icon).font(.system(size: 22, weight: .medium)).frame(height: 26)
                Text(tab.label)
                    .appFont(.labelLarge, weight: isSelected ? .semibold : .medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 4)
            }
            .foregroundColor(isSelected ? style.selected : style.unselected)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

private struct NavBarStyle {
    let fillTop: Color
    let fillBottom: Color
    let borderTop: Color
    let borderBottom: Color
    let selected: Color
    let unselected: Color
    let divider: Color
    let haze: Color
    let glow: Color
    let glowCore: Color
    let shadow: Double

    /// Giao diện Tối: nền nâu sẫm hơi trong; chữ vàng, chữ be.
    static let dark = NavBarStyle(
        fillTop: Color(argb: 0xE64A_2F18), fillBottom: Color(argb: 0xF025_1A0E),
        borderTop: Color(argb: 0x80E9_C27A), borderBottom: Color(argb: 0x2EE9_C27A),
        selected: Color(argb: 0xFFFC_C96E), unselected: Color(argb: 0xFFD3_C4B3),
        divider: Color(argb: 0x2ED3_C4B3), haze: Color(argb: 0x24FC_C96E),
        glow: Color(argb: 0xBFF0_A23A), glowCore: Color(argb: 0xFFFF_F4DC), shadow: 0
    )

    /// Giao diện Sáng: nền kem đặc, có bóng đổ để nổi lên trên nền sáng; chữ nâu.
    static let light = NavBarStyle(
        fillTop: Color(argb: 0xFFFF_FCF6), fillBottom: Color(argb: 0xFFF4_E9DA),
        borderTop: Color(argb: 0x80C7_9A52), borderBottom: Color(argb: 0x33C7_9A52),
        selected: Color(argb: 0xFF9A_5B23), unselected: Color(argb: 0xFF6B_5A4A),
        divider: Color(argb: 0x265A_4A3C), haze: Color(argb: 0x1FE0_A040),
        glow: Color(argb: 0x99E6_A23C), glowCore: Color(argb: 0xFFB8_741E), shadow: 0.18
    )
}
