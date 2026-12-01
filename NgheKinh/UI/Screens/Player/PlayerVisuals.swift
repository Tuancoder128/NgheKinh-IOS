import SwiftUI

/**
 Nền màn hình đang phát, như khu rừng lúc sớm, mang màu của bài: đậm dần xuống dưới, nắng rọi ở góc trên bên trái, mấy
 lá Bồ-đề mờ ở góc, vài đốm sáng nhoè, và dải lượn có chỉ vàng ở đáy.
 */
struct PlayerBackdrop: View {
    let palette: PlayerPalette

    var body: some View {
        ZStack {
            Canvas { context, size in
                let width = size.width
                let height = size.height
                let rect = CGRect(origin: .zero, size: size)
                context.fill(Path(rect), with: .linearGradient(
                    Gradient(colors: [palette.top, palette.middle, palette.bottom]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: height)
                ))
                context.fill(Path(rect), with: .radialGradient(
                    Gradient(colors: [palette.light.opacity(0.35), .clear]),
                    center: CGPoint(x: width * 0.18, y: 0), startRadius: 0, endRadius: width * 0.95
                ))
                // Đốm sáng nhoè như nắng lọt qua tán lá.
                let spots: [(CGPoint, CGFloat)] = [
                    (CGPoint(x: width * 0.86, y: height * 0.40), 30),
                    (CGPoint(x: width * 0.95, y: height * 0.50), 18),
                    (CGPoint(x: width * 0.08, y: height * 0.60), 24),
                    (CGPoint(x: width * 0.78, y: height * 0.63), 14),
                ]
                for (spot, radius) in spots {
                    let circle = Path(ellipseIn: CGRect(x: spot.x - radius, y: spot.y - radius, width: radius * 2,
                                                         height: radius * 2))
                    context.fill(circle, with: .radialGradient(
                        Gradient(colors: [palette.light.opacity(0.19), .clear]),
                        center: spot, startRadius: 0, endRadius: radius
                    ))
                }
                // Đáy màn hình: một vạt sáng mờ lượn sóng và hai đường chỉ vàng chạy theo.
                var swell = Path()
                swell.move(to: CGPoint(x: 0, y: height - 60))
                swell.addCurve(to: CGPoint(x: width, y: height - 130),
                               control1: CGPoint(x: width * 0.35, y: height - 20),
                               control2: CGPoint(x: width * 0.6, y: height - 120))
                swell.addLine(to: CGPoint(x: width, y: height))
                swell.addLine(to: CGPoint(x: 0, y: height))
                swell.closeSubpath()
                context.fill(swell, with: .linearGradient(
                    Gradient(colors: [palette.light.opacity(0.12), .clear]),
                    startPoint: CGPoint(x: 0, y: height - 130), endPoint: CGPoint(x: 0, y: height)
                ))
                let thread = Gradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: playerGold.opacity(0.45), location: 0.45),
                    .init(color: playerGold.opacity(0.15), location: 1),
                ])
                for line in 0..<2 {
                    let drop = CGFloat(line) * 22
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: height - 48 + drop))
                    path.addCurve(to: CGPoint(x: width, y: height - 122 + drop),
                                  control1: CGPoint(x: width * 0.35, y: height - 8 + drop),
                                  control2: CGPoint(x: width * 0.62, y: height - 112 + drop))
                    context.opacity = 1 - Double(line) * 0.4
                    context.stroke(path, with: .linearGradient(thread, startPoint: .zero, endPoint: CGPoint(x: width, y: 0)),
                                   lineWidth: 1.2)
                }
            }
            GeometryReader { geometry in
                let size = geometry.size
                BackdropLeaf(color: palette.leaf.opacity(0.5))
                    .frame(width: 230, height: 230)
                    .rotationEffect(.degrees(205))
                    .position(x: size.width - 115 + 70, y: 115 - 50)
                BackdropLeaf(color: palette.leaf.opacity(0.32))
                    .frame(width: 150, height: 150)
                    .rotationEffect(.degrees(240))
                    .position(x: size.width - 75 + 60, y: 75 + 170)
                BackdropLeaf(color: palette.leaf.opacity(0.4))
                    .frame(width: 170, height: 170)
                    .rotationEffect(.degrees(55))
                    .position(x: 85 - 72, y: size.height / 2 + 30)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Lá Bồ-đề mờ trang trí ở góc nền, cùng sắc màu với nền.
private struct BackdropLeaf: View {
    let color: Color

    var body: some View {
        LeafOutline(tint: color)
    }
}

/**
 Ảnh bìa: lá Bồ-đề thật với vân lá rõ, trong vòng sáng vàng mảnh; sau lá có quầng sáng, và một dải lụa mờ vắt ngang
 chân vòng rồi chạy ra hai bên.

 - ringSize: đường kính vòng sáng, đặt giữa vùng vẽ; vùng vẽ rộng hơn vòng để dải lụa chạy ra hai bên
 */
struct LeafArtwork: View {
    let ringSize: CGFloat

    var body: some View {
        ZStack {
            Canvas { context, size in
                let radius = ringSize / 2
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                let circle = Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2,
                                                     height: radius * 2))
                context.fill(circle, with: .radialGradient(
                    Gradient(colors: [Color(argb: 0x47F2_D68A), .clear]),
                    center: middle, startRadius: 0, endRadius: radius
                ))
                // Vòng sáng không đều: sáng ở góc trên bên trái và dưới bên phải, mờ dần ở hai góc kia.
                let ring = Gradient(stops: [
                    .init(color: playerGold.opacity(0.35), location: 0),
                    .init(color: playerGold.opacity(0.95), location: 0.125),
                    .init(color: playerGold.opacity(0.55), location: 0.25),
                    .init(color: playerGold.opacity(0.12), location: 0.375),
                    .init(color: playerGold.opacity(0.45), location: 0.5),
                    .init(color: playerGold, location: 0.625),
                    .init(color: playerGold.opacity(0.8), location: 0.75),
                    .init(color: playerGold.opacity(0.3), location: 0.875),
                    .init(color: playerGold.opacity(0.35), location: 1),
                ])
                let sweep = GraphicsContext.Shading.conicGradient(ring, center: middle)
                var halo = context
                halo.opacity = 0.18
                halo.stroke(circle, with: sweep, lineWidth: 8)
                context.stroke(circle, with: sweep, lineWidth: 1.6)
                // Dải lụa vắt ngang chân vòng sáng.
                let x = middle.x
                let y = middle.y
                var edge = Path()
                edge.move(to: CGPoint(x: 0, y: y + 0.12 * radius))
                edge.addCurve(to: CGPoint(x: size.width, y: y + 0.55 * radius),
                              control1: CGPoint(x: x - 0.55 * radius, y: y + 0.02 * radius),
                              control2: CGPoint(x: x + 0.15 * radius, y: y + radius))
                var ribbon = edge
                ribbon.addLine(to: CGPoint(x: size.width, y: y + 0.66 * radius))
                ribbon.addCurve(to: CGPoint(x: 0, y: y + 0.27 * radius),
                                control1: CGPoint(x: x + 0.15 * radius, y: y + 1.12 * radius),
                                control2: CGPoint(x: x - 0.55 * radius, y: y + 0.18 * radius))
                ribbon.closeSubpath()
                context.fill(ribbon, with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: playerCream.opacity(0.10), location: 0.4),
                        .init(color: playerGold.opacity(0.14), location: 0.75),
                        .init(color: .clear, location: 1),
                    ]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)
                ))
                context.stroke(edge, with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: playerGold.opacity(0.55), location: 0.35),
                        .init(color: playerGold.opacity(0.7), location: 0.7),
                        .init(color: .clear, location: 1),
                    ]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)
                ), lineWidth: 1.4)
            }
            // Lá Bồ-đề thật: ảnh chụp giữ nguyên màu và vân lá, không tô màu.
            Image("LeafReal")
                .resizable()
                .scaledToFit()
                .frame(width: ringSize * 0.72, height: ringSize * 0.72)
        }
        .accessibilityHidden(true)
    }
}

/**
 Thanh tua mảnh màu kem, nút kéo tròn có quầng sáng; dưới là thời gian đã nghe và độ dài bài. Kéo xong mới tua. Vị trí
 phát đọc ở đây (đổi mỗi nửa giây), nên chỉ thanh tua vẽ lại, không phải cả màn hình đang phát.
 */
struct GoldenSeekBar: View {
    @ObservedObject var clock: PlaybackClock
    let durationMs: Int64
    let onSeekTo: (Int64) -> Void
    @State private var seekFraction: Double? = nil

    var body: some View {
        let progress = durationMs > 0 ? (Double(clock.positionMs) / Double(durationMs)).clamped(0, 1) : 0
        let value = seekFraction ?? progress
        VStack(spacing: 2) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(playerCream.opacity(0.25)).frame(height: 4)
                    Capsule().fill(playerCream).frame(width: max(0, width * value), height: 4)
                    Circle()
                        .fill(playerCream)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(playerCream.opacity(0.22)).frame(width: 40, height: 40))
                        .offset(x: width * value - 10)
                        .opacity(durationMs > 0 ? 1 : 0.4)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard durationMs > 0, width > 0 else { return }
                            seekFraction = Double(drag.location.x / width).clamped(0, 1)
                        }
                        .onEnded { _ in
                            if let fraction = seekFraction { onSeekTo(Int64(fraction * Double(durationMs))) }
                            seekFraction = nil
                        }
                )
            }
            .frame(height: 44)
            HStack {
                Text(formatClock(seekFraction.map { Int64($0 * Double(durationMs)) } ?? clock.positionMs))
                Spacer()
                Text(durationMs > 0 ? formatClock(durationMs) : "--:--")
            }
            .appFont(size: 15)
            .monospacedDigit()
            .foregroundColor(playerCream.opacity(0.85))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Thanh tua")
        .accessibilityValue("\(formatClock(clock.positionMs)) trên \(durationMs > 0 ? formatClock(durationMs) : "chưa rõ")")
        .accessibilityAdjustableAction { direction in
            guard durationMs > 0 else { return }
            switch direction {
            case .increment: onSeekTo(min(clock.positionMs + 10_000, durationMs))
            case .decrement: onSeekTo(max(clock.positionMs - 10_000, 0))
            @unknown default: break
            }
        }
    }
}

/// Nút lùi, tới, bài trước, bài kế: icon màu kem, vùng bấm rộng hơn icon.
struct PlayerControlButton: View {
    let systemImage: String
    let description: String
    let iconSize: CGFloat
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize * 0.8, weight: .semibold))
                .foregroundColor(playerCream.opacity(enabled ? 1 : 0.35))
                .frame(width: iconSize + 16, height: iconSize + 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(description)
    }
}

/// Nút phát / tạm dừng: tròn lớn màu kem, có quầng sáng quanh nút; đang tải thì hiện vòng xoay.
struct PlayPauseButton: View {
    let isPlaying: Bool
    let isBuffering: Bool
    let onCream: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [playerCream.opacity(0.3), .clear], center: .center, startRadius: 0,
                                         endRadius: 61))
                    .frame(width: 122, height: 122)
                Circle().fill(playerCream).frame(width: 78, height: 78)
                if isBuffering {
                    ProgressView().tint(onCream).scaleEffect(1.4)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 36))
                        .foregroundColor(onCream)
                }
            }
            .frame(width: 78, height: 78)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(isPlaying ? "Tạm dừng" : "Phát")
    }
}

/// Một nút trên thanh công cụ ở đáy màn hình đang phát.
struct ToolbarAction: Identifiable {
    let systemImage: String
    let label: String
    /// Đang bật (đang lặp, đã đổi tốc độ, đang hẹn giờ): tô vàng cho dễ thấy.
    let active: Bool
    let action: () -> Void

    var id: String { systemImage }
}

/// Thanh công cụ bo tròn ở đáy màn hình: mỗi nút có icon và chữ, ngăn nhau bằng vạch mảnh.
struct PlayerToolbar: View {
    let actions: [ToolbarAction]
    let background: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        HStack(spacing: 0) {
            ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                if index > 0 {
                    Rectangle().fill(playerCream.opacity(0.18)).frame(width: 1, height: 36)
                }
                ToolbarButton(action: action)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .background(shape.fill(background))
        .overlay(shape.strokeBorder(playerCream.opacity(0.16), lineWidth: 1))
    }
}

private struct ToolbarButton: View {
    let action: ToolbarAction

    var body: some View {
        let tint = action.active ? playerGold : playerCream
        Button(action: action.action) {
            VStack(spacing: 4) {
                Image(systemName: action.systemImage).font(.system(size: 24))
                Text(action.label)
                    .appFont(.bodyMedium)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(tint)
            .padding(.horizontal, 2)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Nút ẩn / hiện lời kinh chạy thay chỗ lá Bồ-đề; có chữ ghi rõ, để biết bấm vào thì sẽ ra sao.
struct LyricsToggle: View {
    let showing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "book").font(.system(size: 20)).foregroundColor(playerGold)
                Text(showing ? "Ẩn lời kinh" : "Hiện lời kinh").appFont(.titleMedium).foregroundColor(playerCream)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(playerCream.opacity(0.10)))
            .overlay(Capsule().strokeBorder(playerGold.opacity(0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Nhãn nhỏ dưới tên bài: lần tụng thứ mấy, hẹn giờ tắt còn bao lâu.
struct StatusPill: View {
    let text: String

    var body: some View {
        Text(text)
            .appFont(.labelLarge)
            .monospacedDigit()
            .foregroundColor(playerCream)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(playerCream.opacity(0.12)))
            .overlay(Capsule().strokeBorder(playerGold.opacity(0.35), lineWidth: 1))
    }
}
