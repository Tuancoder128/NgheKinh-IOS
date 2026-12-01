import SwiftUI

/// Thẻ "Nghe tiếp từ…" hiện bao lâu rồi tự tắt (nano giây).
private let resumeToastVisibleTime: UInt64 = 10_000_000_000

/**
 Thẻ báo khi mở một bài đang nghe dở, thay cho thông báo thường: nhãn "▶ Nghe tiếp từ 18:57", ảnh bìa, tên bài, người
 tụng, nút tròn vàng "Từ đầu" để nghe lại từ đầu, và nút ✕. Nền mang màu của bài, viền vàng sáng. Hiện 10 giây rồi tự
 tắt; bấm ✕ thì tắt ngay.

 - notice: thẻ cần hiện; nil thì thẻ trượt đi
 - fromTop: thẻ nằm ở đầu màn hình (trên màn đang phát, để không che các nút ở dưới): trượt từ trên xuống
 */
struct ResumeToast: View {
    let notice: ResumeNotice?
    let fromTop: Bool
    let onRestart: (ResumeNotice) -> Void
    let onDismiss: (ResumeNotice) -> Void

    var body: some View {
        ZStack {
            if let shown = notice {
                ResumeCard(notice: shown, onRestart: { onRestart(shown) }, onClose: { onDismiss(shown) })
                    .transition(.move(edge: fromTop ? .top : .bottom).combined(with: .opacity))
                    .task(id: shown.messageId) {
                        try? await Task.sleep(nanoseconds: resumeToastVisibleTime)
                        if !Task.isCancelled { onDismiss(shown) }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: notice?.messageId)
    }
}

private struct ResumeCard: View {
    let notice: ResumeNotice
    let onRestart: () -> Void
    let onClose: () -> Void

    var body: some View {
        let palette = PlayerPalette.of(notice.category)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        HStack(spacing: 0) {
            TrackArtwork(category: notice.category, size: 56, corner: 16)
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                ResumedFromLabel(positionMs: notice.positionMs)
                Spacer().frame(height: 6)
                // Tên bài dài (như "Kinh Pháp Hoa – bài 1/35") xuống hai dòng, không cắt mất số bài.
                Text(notice.title)
                    .appFont(size: 18, weight: .semibold, serif: true, lineHeight: 23)
                    .foregroundColor(playerCream)
                    .lineLimit(2)
                if let reciter = notice.reciter {
                    Text(reciter)
                        .appFont(.bodyMedium)
                        .foregroundColor(playerCream.opacity(0.72))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            divider
            RestartButton(iconTint: palette.onCream, action: onRestart)
            divider
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(playerCream.opacity(0.85))
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .padding(.vertical, 10)
        .background(
            ZStack {
                // Nền đặc, để chữ, nút của màn hình phía sau không lộ qua thẻ.
                palette.top
                // Như mặt kính: sáng ở mép trái, nhạt dần sang phải.
                LinearGradient(stops: [.init(color: palette.light.opacity(0.2), location: 0),
                                       .init(color: .clear, location: 0.5)],
                               startPoint: .leading, endPoint: .trailing)
            }
        )
        .clipShape(shape)
        // Viền vàng sáng ở mép dưới và mép trái, nhạt dần lên góc trên bên phải như ánh đèn hắt từ dưới.
        .overlay(
            shape.strokeBorder(
                LinearGradient(stops: [.init(color: Color(argb: 0xFFFD_EAB6), location: 0),
                                       .init(color: playerGold.opacity(0.75), location: 0.45),
                                       .init(color: playerCream.opacity(0.18), location: 1)],
                               startPoint: .bottomLeading, endPoint: .topTrailing),
                lineWidth: 1.5
            )
        )
        // Quầng vàng mờ toả ra dưới thẻ.
        .shadow(color: playerGold.opacity(0.45), radius: 12, x: 0, y: 4)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
    }

    /// Vạch dọc mảnh ngăn các phần của thẻ.
    private var divider: some View {
        Rectangle()
            .fill(playerCream.opacity(0.22))
            .frame(width: 1, height: 44)
            .padding(.horizontal, 2)
    }
}

/// Nhãn "▶ Nghe tiếp từ 18:57" trong viên thuốc mờ; một dòng, không xuống dòng kẻo mất giờ nghe tiếp.
private struct ResumedFromLabel: View {
    let positionMs: Int64

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "play.fill").font(.system(size: 11)).foregroundColor(playerCream)
            Text("Nghe tiếp từ \(formatClock(positionMs))")
                .appFont(.labelMedium)
                .foregroundColor(playerCream.opacity(0.92))
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .padding(.vertical, 2)
        .background(Capsule().fill(playerCream.opacity(0.12)))
    }
}

/// Nút tròn vàng "Nghe từ đầu", có chữ nhỏ bên dưới cho rõ.
private struct RestartButton: View {
    let iconTint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(iconTint)
                    .frame(width: 46, height: 46)
                    .background(
                        Circle().fill(LinearGradient(colors: [Color(argb: 0xFFF8_E8C4), Color(argb: 0xFFE6_C47F)],
                                                     startPoint: .top, endPoint: .bottom))
                    )
                    .shadow(color: playerGold.opacity(0.5), radius: 6)
                Text("Từ đầu").appFont(.labelSmall).foregroundColor(playerCream.opacity(0.8))
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Nghe từ đầu")
    }
}
