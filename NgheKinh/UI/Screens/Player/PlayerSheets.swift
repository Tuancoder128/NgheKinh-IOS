import SwiftUI

// Các bảng kéo lên từ thanh công cụ của màn hình đang phát (Lặp lại, Tốc độ, Hẹn giờ tắt, Danh sách bài): cùng màu nền
// với màn hình (màu của bài, xem PlayerPalette), chữ màu kem, điểm nhấn vàng kim, ở cả giao diện Sáng lẫn Tối.

/// Nền thẻ của mỗi dòng: sáng hơn nền bảng một chút.
private let cardFill = Color(argb: 0x0FFF_FFFF)
/// Thẻ vàng của cách đang chọn hay bài đang phát: đủ đậm để chữ màu kem vẫn rõ.
private let highlightFill = LinearGradient(colors: [Color(argb: 0xFF8A_6C2D), Color(argb: 0xFF5F_4719)],
                                           startPoint: .top, endPoint: .bottom)
private let cardCorner: CGFloat = 18

/**
 Bảng chọn một trong vài cách (lặp lại, tốc độ, hẹn giờ tắt): mỗi cách một thẻ, cách đang chọn là thẻ vàng có dấu
 tích. Chọn xong thì bảng tự đóng.

 - highlightSubtitle: dòng dưới tên bảng là trạng thái người dùng cần thấy ngay (như "Sẽ tắt sau 27:08"), không phải
   lời gợi ý: hiện chữ vàng kim in đậm, to hơn
 */
struct OptionSheet: View {
    let title: String
    let subtitle: String?
    let options: [(label: String, selected: Bool)]
    let palette: PlayerPalette
    var highlightSubtitle = false
    let onSelect: (Int) -> Void
    let onDismiss: () -> Void

    var body: some View {
        PlayerSheetContainer(title: title, subtitle: subtitle, highlightSubtitle: highlightSubtitle, palette: palette,
                             onDismiss: onDismiss) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                        OptionRow(label: option.label, selected: option.selected, onCream: palette.onCream) {
                            onSelect(index)
                            onDismiss()
                        }
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/**
 "Danh sách bài": các bài trong hàng đợi đang phát, theo thứ tự. Bài đang phát là thẻ vàng, có vạch nhấp nhô và nhãn
 "Đang phát"; chạm vào bài khác thì phát bài đó từ đầu.
 */
struct QueueSheet: View {
    let queue: [QueueEntry]
    let currentIndex: Int
    let isPlaying: Bool
    let palette: PlayerPalette
    let onSelect: (Int) -> Void
    let onDismiss: () -> Void

    var body: some View {
        let subtitle: String?
        if queue.count > 1 {
            subtitle = "\(queue.count) bài • Chạm vào bài để nghe"
        } else if queue.count == 1 {
            subtitle = "1 bài"
        } else {
            subtitle = nil
        }
        return PlayerSheetContainer(title: "Danh sách bài", subtitle: subtitle, palette: palette, onDismiss: onDismiss) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(queue.enumerated()), id: \.offset) { index, entry in
                            let current = index == currentIndex
                            QueueRow(number: index + 1, entry: entry, current: current, isPlaying: isPlaying,
                                     badge: palette.badge) {
                                if !current { onSelect(index) }
                                onDismiss()
                            }
                            .id(index)
                        }
                    }
                    .padding(.bottom, 20)
                }
                // Mở ra là thấy ngay bài đang phát, kể cả khi danh sách dài.
                .onAppear {
                    if currentIndex > 0 { proxy.scrollTo(max(currentIndex - 1, 0), anchor: .top) }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/**
 Khung chung của các bảng: nền cùng màu với màn hình, góc trên bên phải có lá Bồ-đề mờ rủ xuống; đầu bảng có hoa sen
 vàng, tên bảng chữ có chân, dòng gợi ý, và nút "✕ Đóng" đỏ như mọi bảng khác.
 */
private struct PlayerSheetContainer<Content: View>: View {
    let title: String
    let subtitle: String?
    var highlightSubtitle = false
    let palette: PlayerPalette
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            SheetTitle(title: title, subtitle: subtitle, highlight: highlightSubtitle, onClose: onDismiss)
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                // Ánh sáng ấm sau hoa sen ở góc trên bên trái.
                Circle()
                    .fill(RadialGradient(colors: [playerGold.opacity(0.12), .clear], center: .center, startRadius: 0,
                                         endRadius: 160))
                    .frame(width: 320, height: 320)
                    .offset(x: 40 - 160, y: 28 - 160)
                // Lá Bồ-đề mờ ở góc trên bên phải, chồm qua mép bảng như cành lá rủ xuống.
                GeometryReader { geometry in
                    LeafOutline(tint: palette.leaf.opacity(0.5))
                        .frame(width: 150, height: 150)
                        .rotationEffect(.degrees(215))
                        .position(x: geometry.size.width - 150 * 0.62 + 75, y: -75 + 75)
                }
            }
            .allowsHitTesting(false)
        }
        .clipped()
        .foregroundColor(playerCream)
        .appSheetBackground(palette.middle)
        .environment(\.colorScheme, .dark)
    }
}

/**
 Đầu bảng: hoa sen vàng, tên bảng chữ có chân và dòng gợi ý; nút "✕ Đóng" đỏ ở bên phải. Dòng gợi ý là trạng thái
 ([highlight]) thì chữ vàng kim, in đậm và to hơn cho dễ thấy.
 */
private struct SheetTitle: View {
    let title: String
    let subtitle: String?
    let highlight: Bool
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            GoldenLotus().frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).appFont(.headlineSmall).foregroundColor(playerCream)
                if let subtitle, highlight {
                    // Chữ số đều bề ngang: dòng đếm ngược không xô qua lại theo từng giây.
                    Text(subtitle).appFont(size: 19, weight: .bold, lineHeight: 26).monospacedDigit()
                        .foregroundColor(playerGold)
                } else if let subtitle {
                    Text(subtitle).appFont(.bodyLarge).foregroundColor(playerCream.opacity(0.8))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Viền kem: bài màu đỏ, màu cam thì nền bảng cũng ngả đỏ, có viền thì nút "Đóng" vẫn tách hẳn khỏi nền.
            SheetCloseButton(action: onClose, border: playerCream.opacity(0.75))
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }
}

/**
 Một dòng của bảng: thẻ bo tròn viền mảnh. Dòng đang chọn (hay bài đang phát) là thẻ vàng có quầng sáng; chữ màu kem
 trên thẻ vàng vẫn rõ.
 */
private struct SheetCard<Content: View>: View {
    let highlighted: Bool
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cardCorner, style: .continuous)
        Button(action: action) {
            HStack(spacing: 0) { content() }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .background {
                    if highlighted {
                        shape.fill(highlightFill)
                    } else {
                        shape.fill(cardFill)
                    }
                }
                .overlay(shape.strokeBorder(highlighted ? playerGold.opacity(0.9) : playerCream.opacity(0.14),
                                            lineWidth: highlighted ? 1.5 : 1))
                .shadow(color: playerGold.opacity(highlighted ? 0.3 : 0), radius: 6)
                .contentShape(shape)
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
    }
}

/// Một cách để chọn: vòng tròn bên trái (có dấu tích khi đang chọn), rồi tên cách chữ to.
private struct OptionRow: View {
    let label: String
    let selected: Bool
    let onCream: Color
    let action: () -> Void

    var body: some View {
        SheetCard(highlighted: selected, action: action) {
            Group {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(onCream)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(playerGold))
                        .accessibilityLabel("Đang chọn")
                } else {
                    Circle().strokeBorder(playerCream.opacity(0.45), lineWidth: 2).frame(width: 28, height: 28)
                }
            }
            Spacer().frame(width: 14)
            Text(label)
                .appFont(size: 18, weight: selected ? .semibold : .regular, lineHeight: 24)
                .foregroundColor(playerCream)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Một bài trong danh sách: số thứ tự (hay vạch nhấp nhô nếu đang phát), tên bài, rồi người tụng • thời lượng.
private struct QueueRow: View {
    let number: Int
    let entry: QueueEntry
    let current: Bool
    let isPlaying: Bool
    let badge: Color
    let action: () -> Void

    var body: some View {
        SheetCard(highlighted: current, action: action) {
            ZStack {
                if current {
                    PlayingBars(isPlaying: isPlaying, color: playerCream, height: 22)
                } else {
                    Text("\(number)")
                        .appFont(.titleMedium)
                        .foregroundColor(playerCream)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(badge))
                        .overlay(Circle().strokeBorder(playerGold.opacity(0.45), lineWidth: 1))
                }
            }
            .frame(width: 40, height: 40)
            Spacer().frame(width: 14)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .appFont(size: 18, weight: .semibold, lineHeight: 24)
                    .foregroundColor(playerCream)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                let detail = [entry.reciter, entry.duration].compactMap { $0 }.joined(separator: "  •  ")
                if !detail.isEmpty {
                    HStack(spacing: 6) {
                        if entry.reciter != nil {
                            Image(systemName: "person.fill").font(.system(size: 14))
                                .foregroundColor(playerCream.opacity(0.75))
                        }
                        Text(detail).appFont(size: 15).foregroundColor(playerCream.opacity(0.85))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if current {
                Spacer().frame(width: 8)
                HStack(spacing: 4) {
                    Image(systemName: "play.fill").font(.system(size: 12)).foregroundColor(playerGold)
                    Text("Đang phát").appFont(.labelLarge).foregroundColor(playerCream)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.25)))
                .overlay(Capsule().strokeBorder(playerGold.opacity(0.8), lineWidth: 1))
            }
        }
    }
}
