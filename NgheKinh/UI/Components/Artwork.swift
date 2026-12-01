import SwiftUI

/**
 Tên hình của icon chủ đề theo key `icon` trong danh mục: mỗi chủ đề một hình đúng ý nghĩa. Key lạ hay không ghi thì
 dùng lá Bồ-đề có vân (mặt nạ một màu nên tô màu như icon).
 */
func topicIconName(_ key: String?) -> String {
    switch key {
    case "praying-hands": return "TopicPrayingHands"
    case "incense": return "TopicIncense"
    case "loving-heart": return "TopicLovingHeart"
    case "rose": return "TopicRose"
    case "monk-staff": return "TopicMonkStaff"
    case "wooden-fish": return "TopicWoodenFish"
    case "lotus": return "TopicLotus"
    case "sutra": return "TopicSutra"
    case "dharma-wheel": return "TopicDharmaWheel"
    case "pagoda": return "TopicPagoda"
    case "three-realms": return "TopicThreeRealms"
    default: return "LeafMask"
    }
}

/// Icon của chủ đề hay bài văn khấn, tô một màu.
struct TopicIcon: View {
    let key: String?
    let tint: Color

    var body: some View {
        Image(topicIconName(key))
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundColor(tint)
    }
}

/// Lá Bồ-đề có vân, tô một màu như icon.
struct LeafMark: View {
    let tint: Color

    var body: some View {
        Image("LeafMask")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundColor(tint)
    }
}

/// Lá Bồ-đề một màu (hình vẽ), dùng làm hình mờ trang trí.
struct LeafOutline: View {
    let tint: Color

    var body: some View {
        Image("LeafIcon")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundColor(tint)
    }
}

/// Ảnh bìa: nền gradient theo chủ đề, vầng sáng và lá Bồ-đề có vân màu kem ở giữa.
struct TrackArtwork: View {
    let category: Category?
    var size: CGFloat = 56
    var corner: CGFloat = 14
    var leafFraction: CGFloat = 0.58

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous).fill(gradientFill(category?.colors ?? []))
            Circle().fill(Color(argb: 0x22FF_E9B8)).frame(width: size * 0.74, height: size * 0.74)
            LeafMark(tint: Color(argb: 0xFFFF_F3D6)).frame(width: size * leafFraction, height: size * leafFraction)
        }
        .frame(width: size, height: size)
    }
}

/**
 Ba vạch nhấp nhô báo hiệu bài đang phát, chân vạch thẳng hàng ở đáy. Tạm dừng thì vạch đứng yên và hiệu ứng thôi chạy.
 */
struct PlayingBars: View {
    let isPlaying: Bool
    let color: Color
    var height: CGFloat = 18

    private static let delays: [Double] = [0, 0.18, 0.36]
    private static let barWidth: CGFloat = 3
    private static let gap: CGFloat = 2

    var body: some View {
        Group {
            if isPlaying {
                TimelineView(.animation) { timeline in
                    bars(at: timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                bars(at: nil)
            }
        }
        .frame(width: Self.barWidth * 3 + Self.gap * 2, height: height)
    }

    private func bars(at time: Double?) -> some View {
        HStack(alignment: .bottom, spacing: Self.gap) {
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(color)
                    .frame(width: Self.barWidth, height: height * fraction(index, time))
            }
        }
        .frame(height: height, alignment: .bottom)
    }

    /// Cao từ 0,3 tới 1 rồi thấp lại, mỗi chiều 0,52 giây; vạch sau chậm hơn vạch trước.
    private func fraction(_ index: Int, _ time: Double?) -> CGFloat {
        guard let time else { return 0.35 }
        let phase = (time - Self.delays[index]).truncatingRemainder(dividingBy: 1.04) / 0.52
        let wave = phase < 1 ? phase : 2 - phase
        return CGFloat(0.3 + 0.7 * max(0, min(1, wave)))
    }
}

/// Thanh tiến độ mảnh.
struct ThinProgress: View {
    let progress: Double
    let color: Color
    let track: Color
    var height: CGFloat = 2

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(track)
                Rectangle().fill(color).frame(width: geometry.size.width * CGFloat(progress.clamped(0, 1)))
            }
        }
        .frame(height: height)
    }
}

/// Thanh tiến độ bo tròn, dày hơn, như LinearProgressIndicator.
struct RoundProgress: View {
    let progress: Double
    @Environment(\.appColors) private var colors
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(colors.primary.opacity(0.22))
                Capsule().fill(colors.primary).frame(width: geometry.size.width * CGFloat(progress.clamped(0, 1)))
            }
        }
        .frame(height: height)
    }
}

/// Số thứ tự trong vòng tròn, ví dụ đời thứ 1, 2, 3…
struct OrdinalBadge: View {
    let number: Int
    let size: CGFloat
    let container: Color
    let content: Color

    var body: some View {
        Text("\(number)")
            .appFont(.titleSmall)
            .foregroundColor(content)
            .frame(width: size, height: size)
            .background(Circle().fill(container))
    }
}

/// Lá Bồ-đề mờ trang trí ở góc phải thẻ gradient; không làm thẻ cao thêm.
struct LeafWatermark: View {
    var size: CGFloat = 150

    var body: some View {
        GeometryReader { geometry in
            LeafMark(tint: Color.white.opacity(0.12))
                .frame(width: size, height: size)
                .position(x: geometry.size.width - size / 2 + 40, y: geometry.size.height / 2)
        }
        .allowsHitTesting(false)
    }
}
