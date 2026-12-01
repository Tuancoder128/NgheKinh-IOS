import SwiftUI

/// Thẻ báo mạng ở cuối màn hình.
enum NetworkNotice: Equatable {
    /// Điện thoại đang không có mạng.
    case offline
    /// Vừa có mạng trở lại sau lúc mất mạng: báo vài giây rồi ẩn.
    case backOnline
}

/**
 Thẻ báo mạng, nằm ngay trên thanh phát nhỏ và thanh điều hướng, đẩy nội dung lên chứ không che. Điện thoại mất mạng thì
 báo nhẹ nhàng, nói rõ việc gì vẫn làm được và cách bật lại mạng, kèm nút ✕ để ẩn thẻ; có mạng lại thì báo vài giây rồi
 tự ẩn.
 */
struct NetworkBanner: View {
    let notice: NetworkNotice
    let onClose: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Group {
            switch notice {
            case .offline: offline
            case .backOnline: backOnline
            }
        }
        .foregroundColor(colors.onSecondaryContainer)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.secondaryContainer))
        .shadow(color: .black.opacity(0.2), radius: 6, x: 0, y: 3)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var offline: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "wifi.slash").font(.system(size: 24)).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text("Điện thoại đang không có mạng").appFont(.titleMedium, weight: .bold)
                Text("Bác vẫn tụng kinh, đọc văn khấn được. Muốn nghe kinh, xem video thì bật Wi-Fi hoặc 4G nhé.")
                    .appFont(.bodyLarge)
                Text("Cách bật: vuốt từ góc trên bên phải màn hình xuống, rồi chạm vào hình Wi-Fi hay hình cột sóng.")
                    .appFont(.bodyMedium)
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 20, weight: .semibold)).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.leading, 14)
        .padding(.trailing, 2)
        .padding(.vertical, 12)
    }

    private var backOnline: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi").font(.system(size: 24)).foregroundColor(colors.tertiary)
            Text("Điện thoại đã có mạng trở lại").appFont(.titleMedium, weight: .bold)
        }
        .padding(14)
    }
}

/// Thông báo ngắn ở đáy màn hình, có nút "Lấy lại"… khi cần; không có nút thì có ✕ để đóng.
struct SnackbarView: View {
    let text: String
    let actionLabel: String?
    let onAction: () -> Void
    let onDismiss: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
                .appFont(.bodyLarge)
                .foregroundColor(colors.isDark ? Color(argb: 0xFF22_1A13) : Color(argb: 0xFFF4_ECE1))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionLabel {
                Button(action: onAction) {
                    Text(actionLabel).appFont(.labelLarge, weight: .bold)
                        .foregroundColor(colors.isDark ? Color(argb: 0xFF9A_5B23) : Color(argb: 0xFFEA_C67F))
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .semibold))
                        .foregroundColor(colors.isDark ? Color(argb: 0xFF22_1A13) : Color(argb: 0xFFF4_ECE1))
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(colors.isDark ? Color(argb: 0xFFF4_ECE1) : Color(argb: 0xFF39_2C21))
        )
        .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
        .padding(.horizontal, 12)
    }
}
