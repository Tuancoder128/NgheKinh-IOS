import SwiftUI

/**
 Màn chờ lúc mở, khi danh mục kinh chưa đọc xong. Giống hệt màn mở đầu: lá Bồ-đề giữa vầng sáng trên nền nâu trầm,
 cùng hình, cùng chỗ, nên từ màn mở đầu sang đây không thấy giật. Thêm vòng tròn đang tải quay quanh lá, vầng sáng sau lá
 thở chậm như ánh nến, chữ "Nghe Kinh" ở đáy, và dòng "Đang mở kinh sách…" khi phải chờ quá nửa giây.
 */
struct AppLoadingScreen: View {
    /// Độ rõ của lá, vòng tròn và chữ: lúc rời màn chờ, chúng mờ đi trước rồi nền mới mờ theo.
    var contentOpacity: Double = 1

    @State private var breathing = false
    @State private var ringVisible = false
    @State private var showLabel = false
    @State private var turning = false

    private static let background = Color(argb: 0xFF17_120E)
    private static let glow = Color(argb: 0x80FF_CB7A)
    private static let ink = Color(argb: 0xFFE2_BE7A)

    var body: some View {
        GeometryReader { geometry in
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            ZStack {
                Self.background
                // Vầng sáng thở chậm, cùng tâm với vầng sáng tĩnh (hơi cao hơn giữa khung: 52/108).
                Circle()
                    .fill(RadialGradient(colors: [Self.glow.opacity(breathing ? 0.3 : 0), .clear], center: .center,
                                         startRadius: 0, endRadius: 288 * (breathing ? 0.33 : 0.28)))
                    .frame(width: 288 * 0.66, height: 288 * 0.66)
                    .position(x: center.x, y: center.y - 288 * 2 / 108)
                    .opacity(contentOpacity)
                Image("LaunchLeaf")
                    .resizable()
                    .frame(width: 288, height: 288)
                    .position(center)
                    .opacity(contentOpacity)
                LoadingRing(color: Self.ink, turning: turning)
                    .frame(width: 200, height: 200)
                    .position(center)
                    .opacity((ringVisible ? 1 : 0) * contentOpacity)
                if showLabel {
                    Text("Đang mở kinh sách…")
                        .font(.system(size: 17, weight: .medium))
                        .tracking(0.4)
                        .foregroundColor(Self.ink)
                        .position(x: center.x, y: center.y + 150)
                        .opacity(contentOpacity)
                        .transition(.opacity)
                }
                Image("Wordmark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(Self.ink)
                    .frame(width: 200, height: 80)
                    .position(x: center.x, y: geometry.size.height - geometry.safeAreaInsets.bottom - 60 - 40)
                    .opacity(contentOpacity)
                    .accessibilityLabel("Nghe Kinh")
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {}
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathing = true }
            withAnimation(.easeIn(duration: 0.4)) { ringVisible = true }
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { turning = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(.easeIn(duration: 0.6)) { showLabel = true }
            }
        }
    }
}

/// Vòng tròn đang tải quanh lá: vòng mờ làm nền, trên đó một vệt vàng quay đều, đầu vệt đậm, đuôi nhạt dần.
private struct LoadingRing: View {
    let color: Color
    let turning: Bool

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.16), lineWidth: 3)
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(stops: [
                            .init(color: color.opacity(0), location: 0),
                            .init(color: color, location: 0.75),
                            .init(color: color.opacity(0), location: 0.77),
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(turning ? 360 : 0))
        }
        .padding(1.5)
    }
}
