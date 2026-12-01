import SwiftUI

/**
 Thẻ một bài văn khấn, để nhìn là biết bài nào dùng ở đâu, khi nào. Hàng đầu: ô icon màu riêng của bài, nơi khấn chữ
 cùng màu, và tên bài. Dưới là ý nghĩa bài khấn rồi các dịp khấn. Bấm vào đâu trên thẻ cũng mở bài.
 */
struct PrayerCard: View {
    let prayer: Prayer
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        let tones = gradientColors(prayer.colors)
        let start = tones.start
        let end = tones.end
        // Chữ nơi khấn cùng màu với ô icon: nền tối thì pha sáng cho rõ, nền sáng thì dùng màu đậm.
        let accent = colors.isDark ? start.mixed(with: .white, 0.45) : end
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    TopicIcon(key: prayer.icon, tint: .white)
                        .frame(width: 34, height: 34)
                        .frame(width: 56, height: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(LinearGradient(colors: [start, end], startPoint: .top, endPoint: .bottom))
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        if let place = prayer.place {
                            HStack(spacing: 4) {
                                Image(systemName: "mappin.and.ellipse").font(.system(size: 15, weight: .semibold))
                                Text(place).appFont(.titleSmall, weight: .bold)
                            }
                            .foregroundColor(accent)
                        }
                        Text(prayer.title).appFont(.titleLarge).foregroundColor(colors.onSurface)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").foregroundColor(colors.onSurfaceVariant)
                }
                if let meaning = prayer.meaning {
                    // Chữ cuối đi cùng chữ trước nó, để dòng cuối không chỉ còn một chữ lẻ như "lộc.".
                    Text(replaceLastSpace(meaning.trimmingCharacters(in: .whitespaces)))
                        .appFont(.bodyLarge)
                        .foregroundColor(colors.onSurface)
                        .multilineTextAlignment(.leading)
                        .padding(.top, 12)
                        .padding(.trailing, 8)
                }
                if let occasion = prayer.occasion {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "calendar").font(.system(size: 15)).padding(.top, 1)
                        Text(keepPhrasesTogether(occasion)).appFont(.bodyMedium).multilineTextAlignment(.leading)
                    }
                    .foregroundColor(colors.onSurfaceVariant)
                    .padding(.top, 8)
                    .padding(.trailing, 8)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.top, 14)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    colors.surfaceContainerHigh
                    // Màu của bài loang nhẹ từ ô icon sang, nhạt dần về bên phải.
                    LinearGradient(stops: [.init(color: start.opacity(0.16), location: 0), .init(color: .clear, location: 0.6)],
                                   startPoint: .leading, endPoint: .trailing)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }
}

/// "Mùng 1, ngày rằm, ngày lễ" chỉ xuống dòng sau dấu phẩy, không ngắt giữa "ngày" và "rằm".
private func keepPhrasesTogether(_ text: String) -> String {
    text.components(separatedBy: ", ")
        .map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
        .joined(separator: ", ")
}

/// Đổi khoảng trắng cuối cùng thành khoảng trắng không ngắt dòng.
private func replaceLastSpace(_ text: String) -> String {
    guard let range = text.range(of: " ", options: .backwards) else { return text }
    return text.replacingCharacters(in: range, with: "\u{00A0}")
}

/**
 Thẻ một bài tụng, người soạn dịch hay lời giới thiệu ngắn ở dòng dưới, kèm thời gian tụng ước tính; bài đang tụng dở
 thì có thêm phần đã tụng, để biết mở ra là tụng tiếp được.
 */
struct ChantCard: View {
    let item: ChantItem
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: "book.fill")
                    .font(.system(size: 22))
                    .foregroundColor(colors.onPrimaryContainer)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(colors.primaryContainer))
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.chant.title).appFont(.titleLarge).foregroundColor(colors.onSurface)
                        .multilineTextAlignment(.leading)
                    if let subtitle = item.chant.subtitle {
                        Text(subtitle).appFont(.bodyLarge).foregroundColor(colors.onSurfaceVariant)
                            .multilineTextAlignment(.leading)
                    }
                    if let minutes = item.minutes {
                        Text("Tụng \(approxDurationLabel(minutes))").appFont(.bodyMedium).foregroundColor(colors.onSurfaceVariant)
                    }
                    if let progress = item.progress {
                        Text("Đang tụng dở · \(percentLabel(progress))")
                            .appFont(.labelLarge)
                            .foregroundColor(colors.primary)
                            .padding(.top, 6)
                        RoundProgress(progress: progress).padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").foregroundColor(colors.onSurfaceVariant)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(colors.surfaceContainerHigh))
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
    }
}
