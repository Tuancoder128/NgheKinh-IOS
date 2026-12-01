import SwiftUI

/**
 Hoa sen vàng năm cánh: cánh giữa cao và sáng nhất, hai cánh vươn chéo, hai cánh dưới xòe ngang và đậm màu hơn; nét
 nâu mảnh tách các cánh. Dùng ở lịch công phu và ở đầu các bảng của màn hình đang phát. Khung vẽ 24 × 24.
 */
struct GoldenLotus: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 24, y: size.height / 24)
            let edge = Color(argb: 0xFF6E_4210)
            func petals(_ top: UInt32, _ bottom: UInt32, _ draw: (inout Path) -> Void) {
                var path = Path()
                draw(&path)
                let gradient = Gradient(colors: [Color(argb: top), Color(argb: bottom)])
                context.fill(path, with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: 4), endPoint: CGPoint(x: 0, y: 20)))
                context.stroke(path, with: .color(edge), style: StrokeStyle(lineWidth: 0.45, lineJoin: .round))
            }
            // Hai cánh dưới cùng, xòe ngang, màu đậm nhất.
            petals(0xFFE6_A23A, 0xFFAE_6E1E) { p in
                p.move(to: CGPoint(x: 11.2, y: 19.8))
                p.addCurve(to: CGPoint(x: 0.8, y: 13.8), control1: CGPoint(x: 7, y: 20.6), control2: CGPoint(x: 2.8, y: 18))
                p.addCurve(to: CGPoint(x: 10.8, y: 17.4), control1: CGPoint(x: 4.4, y: 13.4), control2: CGPoint(x: 8, y: 15))
                p.closeSubpath()
                p.move(to: CGPoint(x: 12.8, y: 19.8))
                p.addCurve(to: CGPoint(x: 23.2, y: 13.8), control1: CGPoint(x: 17, y: 20.6), control2: CGPoint(x: 21.2, y: 18))
                p.addCurve(to: CGPoint(x: 13.2, y: 17.4), control1: CGPoint(x: 19.6, y: 13.4), control2: CGPoint(x: 16, y: 15))
                p.closeSubpath()
            }
            // Hai cánh vươn chéo lên.
            petals(0xFFFF_D36E, 0xFFD9_9434) { p in
                p.move(to: CGPoint(x: 11.6, y: 19.6))
                p.addCurve(to: CGPoint(x: 4.4, y: 8.6), control1: CGPoint(x: 7.6, y: 19.2), control2: CGPoint(x: 4.6, y: 14.8))
                p.addCurve(to: CGPoint(x: 11.4, y: 15), control1: CGPoint(x: 7.6, y: 9.4), control2: CGPoint(x: 10.2, y: 11.8))
                p.closeSubpath()
                p.move(to: CGPoint(x: 12.4, y: 19.6))
                p.addCurve(to: CGPoint(x: 19.6, y: 8.6), control1: CGPoint(x: 16.4, y: 19.2), control2: CGPoint(x: 19.4, y: 14.8))
                p.addCurve(to: CGPoint(x: 12.6, y: 15), control1: CGPoint(x: 16.4, y: 9.4), control2: CGPoint(x: 13.8, y: 11.8))
                p.closeSubpath()
            }
            // Cánh giữa, cao và sáng nhất.
            petals(0xFFFF_F1C2, 0xFFF0_B648) { p in
                p.move(to: CGPoint(x: 12, y: 3.6))
                p.addCurve(to: CGPoint(x: 15.2, y: 13.8), control1: CGPoint(x: 14.9, y: 6.2), control2: CGPoint(x: 15.8, y: 10.2))
                p.addCurve(to: CGPoint(x: 12, y: 19.6), control1: CGPoint(x: 14.8, y: 16.2), control2: CGPoint(x: 13.6, y: 18.3))
                p.addCurve(to: CGPoint(x: 8.8, y: 13.8), control1: CGPoint(x: 10.4, y: 18.3), control2: CGPoint(x: 9.2, y: 16.2))
                p.addCurve(to: CGPoint(x: 12, y: 3.6), control1: CGPoint(x: 8.2, y: 10.2), control2: CGPoint(x: 9.1, y: 6.2))
                p.closeSubpath()
            }
        }
    }
}
