import SwiftUI
import UIKit

/**
 Xếp các phần tử thành hàng, hết chỗ thì xuống hàng: chữ to quá thì nút sau xuống hàng dưới, không bị bóp hay cắt chữ.
 */
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    /// Căn giữa mỗi hàng (không thì căn trái).
    var centered = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = arrange(maxWidth: maxWidth, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        // Có chỗ thì chiếm hết bề ngang được dành (như FlowRow hết bề ngang); không thì vừa đủ hàng dài nhất.
        let fullWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: fullWidth ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + (centered ? max(0, (bounds.width - row.width) / 2) : 0)
            for (index, size) in zip(row.indices, row.sizes) {
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var sizes: [CGSize] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > maxWidth {
                size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            let extra = current.indices.isEmpty ? size.width : spacing + size.width
            if !current.indices.isEmpty && current.width + extra > maxWidth {
                rows.append(current)
                current = Row()
                current.indices = [index]
                current.sizes = [size]
                current.width = size.width
                current.height = size.height
            } else {
                current.indices.append(index)
                current.sizes.append(size)
                current.width += extra
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

/**
 Vuốt từ mép trái để quay lại vẫn dùng được khi các màn hình tự vẽ thanh tiêu đề (thanh tiêu đề của hệ thống ẩn đi).
 */
extension UINavigationController: UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

extension View {
    /// Bo góc và viền cùng một hình.
    func roundedBorder(_ color: Color, width: CGFloat = 1, radius: CGFloat) -> some View {
        overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(color, lineWidth: width))
    }

    /// Ẩn thanh tiêu đề của hệ thống: các màn hình tự vẽ phần đầu, nút quay lại to cho người lớn tuổi.
    func hideSystemNavigationBar() -> some View {
        toolbar(.hidden, for: .navigationBar)
    }
}
