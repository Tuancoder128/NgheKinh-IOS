import SwiftUI

/**
 Thẻ video nổi bật ở Trang chủ: nền màu ấm; bên trái là nhãn và tên chữ to, bên phải là ảnh video có nút phát; dưới là
 dòng giới thiệu ngắn và nút trắng to như "Xem phim · 26 phút". Bấm chỗ nào trên thẻ cũng mở video.
 */
struct HighlightCard: View {
    let highlight: Highlight
    let onTap: () -> Void

    var body: some View {
        let accent = gradientColors(highlight.colors).end
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let label = highlight.label {
                            Text(label.uppercased())
                                .appFont(.labelLarge)
                                .tracking(1.5)
                                .foregroundColor(.white.opacity(0.9))
                        }
                        Text(highlight.title).appFont(.headlineSmall).foregroundColor(.white)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VideoThumbnail(videoId: highlight.video.id, accent: accent)
                }
                if let subtitle = highlight.subtitle {
                    Text(subtitle)
                        .appFont(.bodyLarge)
                        .foregroundColor(.white.opacity(0.92))
                        .multilineTextAlignment(.leading)
                        .padding(.top, 6)
                }
                // Trông như nút cho dễ thấy chỗ bấm; cả thẻ đã bấm được. Độ dài video tính tròn phút nằm ngay trên nút.
                let minutes = highlight.video.durationSec.map { "\(($0 + 30) / 60) phút" }
                let buttonText = [highlight.action, minutes].compactMap { $0 }.joined(separator: " · ")
                HStack(spacing: 8) {
                    Image(systemName: "play.fill").font(.system(size: 20))
                    Text(buttonText).appFont(.titleMedium)
                }
                .foregroundColor(accent)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Color.white))
                .padding(.top, 12)
            }
            .padding(16)
            .background(gradientFill(highlight.colors))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .accessibilityLabel("\(highlight.title), \(highlight.action)")
    }
}

/// Ảnh thu nhỏ 16:9 của video, nút phát tròn ở giữa; chưa tải được ảnh thì chỉ có nút phát.
private struct VideoThumbnail: View {
    let videoId: String
    let accent: Color

    var body: some View {
        ZStack {
            Color.black.opacity(0.2)
            RemoteImage(url: youTubeThumbnailUrl(videoId))
            Image(systemName: "play.fill")
                .font(.system(size: 18))
                .foregroundColor(accent)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.white.opacity(0.92)))
        }
        .frame(width: 116, height: 116 * 9 / 16)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Bìa nổi bật của một chuyên đề ở Trang chủ: tiêu đề lớn, ảnh các vị gối lên nhau và lời mời xem chuyên đề.
struct SpotlightBanner: View {
    let spotlight: Spotlight
    let onTap: () -> Void

    var body: some View {
        let placeholder = gradientColors(spotlight.colors).end
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                Text("CHUYÊN ĐỀ").appFont(.labelMedium).tracking(2).foregroundColor(.white.opacity(0.8))
                Text(spotlight.title).appFont(.headlineSmall).foregroundColor(.white).padding(.top, 6)
                    .multilineTextAlignment(.leading)
                if let subtitle = spotlight.subtitle {
                    Text(subtitle).appFont(.bodyMedium).foregroundColor(.white.opacity(0.85))
                        .multilineTextAlignment(.leading)
                }
                HStack(spacing: 4) {
                    // Ảnh các vị theo thứ tự, gối lên nhau.
                    HStack(spacing: -10) {
                        ForEach(Array(spotlight.people.enumerated()), id: \.element.id) { index, person in
                            PersonAvatar(person: person, order: index + 1, size: 44, placeholder: placeholder)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("Xem chuyên đề").appFont(.labelLarge).foregroundColor(.white)
                    Image(systemName: "arrow.right").font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                }
                .padding(.top, 16)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    gradientFill(spotlight.colors)
                    LeafWatermark()
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Ảnh tròn viền trắng của một vị; khi ảnh chưa tải được (như lúc chưa có mạng) thì hiện số thứ tự.
struct PersonAvatar: View {
    let person: Biography
    let order: Int
    let size: CGFloat
    let placeholder: Color

    var body: some View {
        ZStack {
            OrdinalBadge(number: order, size: size, container: placeholder, content: .white)
            if let photo = person.photo {
                RemoteImage(url: photo.url, alignment: .top).clipShape(Circle())
            }
            Circle().strokeBorder(Color.white, lineWidth: 2)
        }
        .frame(width: size, height: size)
    }
}
