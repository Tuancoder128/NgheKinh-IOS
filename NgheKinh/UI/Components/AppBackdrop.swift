import SwiftUI

/**
 Nền sau các màn hình chính, giản dị cho dịu mắt: màu nền trơn, ánh sáng ấm rất nhẹ toả từ giữa mép trên, và một đoá
 sen nét mảnh trên mặt nước, màu vàng đồng mờ, nằm giữa ngay trên các thanh ở đáy. [bottomInset] là phần đáy bị thanh
 điều hướng và thanh phát nhỏ đè lên; không ghi thì lấy phần đáy ngoài vùng an toàn (RootView thêm các thanh ở đáy
 vào vùng an toàn của màn hình). Nền nằm yên, danh sách cuộn bên trên.
 */
struct AppBackdrop: View {
    var bottomInset: CGFloat?
    @Environment(\.appColors) private var colors

    var body: some View {
        let light = colors.isDark ? Color(argb: 0x12E8_C27A) : Color(argb: 0x59F0_D6A6)
        let lotus = colors.isDark ? Color(argb: 0x47D9_B26E) : Color(argb: 0x52A9_773A)
        GeometryReader { geometry in
            let bottomInset = self.bottomInset ?? geometry.safeAreaInsets.bottom
            let width = min(geometry.size.width * 0.6, 280)
            let height = width * 76 / 120
            ZStack(alignment: .topLeading) {
                colors.background
                RadialGradient(colors: [light, .clear], center: .top, startRadius: 0,
                               endRadius: geometry.size.width * 0.95)
                LineLotus(color: lotus)
                    .frame(width: width, height: height)
                    .position(x: geometry.size.width / 2,
                              y: max(height / 2, geometry.size.height - bottomInset - 12 - height / 2))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/**
 Hoa sen nét mảnh trên mặt nước, vẽ một màu: năm cánh, gân giữa mỗi cánh nhạt hơn nét viền, ba gợn nước mờ dần về hai
 đầu. Khung vẽ 120 × 76.
 */
struct LineLotus: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 120, y: size.height / 76)
            let outline = StrokeStyle(lineWidth: 0.55, lineCap: .round, lineJoin: .round)
            let petals = Path { p in
                // Cánh giữa, cao nhất.
                p.move(to: CGPoint(x: 60, y: 62))
                p.addCurve(to: CGPoint(x: 49, y: 24), control1: CGPoint(x: 49, y: 54), control2: CGPoint(x: 45, y: 36))
                p.addCurve(to: CGPoint(x: 60, y: 8), control1: CGPoint(x: 52, y: 16), control2: CGPoint(x: 56, y: 11))
                p.addCurve(to: CGPoint(x: 71, y: 24), control1: CGPoint(x: 64, y: 11), control2: CGPoint(x: 68, y: 16))
                p.addCurve(to: CGPoint(x: 60, y: 62), control1: CGPoint(x: 75, y: 36), control2: CGPoint(x: 71, y: 54))
                p.closeSubpath()
                // Hai cánh vươn lên hai bên, nét dừng ở chỗ khuất sau cánh giữa.
                p.move(to: CGPoint(x: 57, y: 62))
                p.addCurve(to: CGPoint(x: 30, y: 20), control1: CGPoint(x: 42, y: 60), control2: CGPoint(x: 32, y: 46))
                p.addCurve(to: CGPoint(x: 47.6, y: 37), control1: CGPoint(x: 38, y: 23), control2: CGPoint(x: 44, y: 29))
                p.move(to: CGPoint(x: 63, y: 62))
                p.addCurve(to: CGPoint(x: 90, y: 20), control1: CGPoint(x: 78, y: 60), control2: CGPoint(x: 88, y: 46))
                p.addCurve(to: CGPoint(x: 72.4, y: 37), control1: CGPoint(x: 82, y: 23), control2: CGPoint(x: 76, y: 29))
                // Hai cánh dưới xoè ngang.
                p.move(to: CGPoint(x: 56, y: 63))
                p.addCurve(to: CGPoint(x: 10, y: 40), control1: CGPoint(x: 38, y: 66), control2: CGPoint(x: 20, y: 58))
                p.addCurve(to: CGPoint(x: 41.6, y: 53.8), control1: CGPoint(x: 20, y: 42), control2: CGPoint(x: 32, y: 46))
                p.move(to: CGPoint(x: 64, y: 63))
                p.addCurve(to: CGPoint(x: 110, y: 40), control1: CGPoint(x: 82, y: 66), control2: CGPoint(x: 100, y: 58))
                p.addCurve(to: CGPoint(x: 78.4, y: 53.8), control1: CGPoint(x: 100, y: 42), control2: CGPoint(x: 88, y: 46))
            }
            context.stroke(petals, with: .color(color), style: outline)
            // Gân giữa các cánh.
            let veins = Path { p in
                p.move(to: CGPoint(x: 60, y: 56))
                p.addCurve(to: CGPoint(x: 60, y: 16), control1: CGPoint(x: 59, y: 44), control2: CGPoint(x: 59, y: 28))
                p.move(to: CGPoint(x: 50, y: 57))
                p.addCurve(to: CGPoint(x: 33, y: 27), control1: CGPoint(x: 42, y: 52), control2: CGPoint(x: 36, y: 40))
                p.move(to: CGPoint(x: 70, y: 57))
                p.addCurve(to: CGPoint(x: 87, y: 27), control1: CGPoint(x: 78, y: 52), control2: CGPoint(x: 84, y: 40))
                p.move(to: CGPoint(x: 47, y: 60))
                p.addCurve(to: CGPoint(x: 16, y: 44), control1: CGPoint(x: 36, y: 58), control2: CGPoint(x: 25, y: 52))
                p.move(to: CGPoint(x: 73, y: 60))
                p.addCurve(to: CGPoint(x: 104, y: 44), control1: CGPoint(x: 84, y: 58), control2: CGPoint(x: 95, y: 52))
            }
            context.stroke(veins, with: .color(color.opacity(0.57)),
                           style: StrokeStyle(lineWidth: 0.45, lineCap: .round, lineJoin: .round))
            // Mặt nước: ba gợn ngắn dần, mờ dần về hai đầu.
            for (y, from, to, alpha) in [(66.0, 8.0, 112.0, 0.85), (70.0, 28.0, 92.0, 0.6), (74.0, 44.0, 76.0, 0.38)] {
                var ripple = Path()
                ripple.move(to: CGPoint(x: from, y: y))
                ripple.addLine(to: CGPoint(x: to, y: y))
                let gradient = Gradient(stops: [
                    .init(color: color.opacity(0), location: 0),
                    .init(color: color.opacity(alpha), location: 0.5),
                    .init(color: color.opacity(0), location: 1),
                ])
                context.stroke(ripple,
                               with: .linearGradient(gradient, startPoint: CGPoint(x: from, y: y), endPoint: CGPoint(x: to, y: y)),
                               style: StrokeStyle(lineWidth: 0.55, lineCap: .round))
            }
        }
    }
}
