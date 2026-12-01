import Foundation
import SwiftUI

/// Chữ đã bỏ dấu của từng ký tự từ U+0080 tới U+1FFF (có cả bảng chữ Việt U+1E00…U+1EFF), dựng một lần.
private let foldedTable: [String] = (0x80..<0x2000).map { foldUnit(UInt16($0)) }

private func foldUnit(_ unit: UInt16) -> String {
    switch unit {
    case 0x0111, 0x0110, 0x00D0: return "d" // đ, Đ, Ð
    default:
        guard let scalar = Unicode.Scalar(unit) else { return "" }
        let decomposed = String(Character(scalar)).decomposedStringWithCanonicalMapping
        let kept = decomposed.unicodeScalars.filter { $0.properties.generalCategory != .nonspacingMark }
        var result = ""
        result.unicodeScalars.append(contentsOf: kept)
        return result.lowercased()
    }
}

extension String {
    /**
     Bỏ dấu tiếng Việt để tìm kiếm: "Kinh A Di Đà" -> "kinh a di da". Bỏ dấu từng ký tự theo bảng dựng sẵn: chuẩn hoá
     Unicode cả chuỗi mỗi lần gọi rất chậm, mà chia dòng một bộ kinh dài gọi hàm này hàng chục nghìn lần.
     */
    func foldVietnamese() -> String {
        var folded = ""
        folded.reserveCapacity(utf8.count)
        for unit in utf16 {
            if unit < 0x80 {
                let lower = (unit >= 0x41 && unit <= 0x5A) ? unit + 32 : unit
                folded.unicodeScalars.append(Unicode.Scalar(UInt8(lower)))
            } else if unit < 0x2000 {
                folded += foldedTable[Int(unit) - 0x80]
            } else {
                folded += foldUnit(unit)
            }
        }
        return folded
    }

    /**
     Tiêu đề viết hoa toàn bộ như trong sách đổi thành viết hoa chữ đầu mỗi tiếng cho dễ đọc: "CHƯƠNG THỨ NHẤT · QUY Y
     TAM BẢO" -> "Chương Thứ Nhất · Quy Y Tam Bảo". Phần nào (ngăn bằng " · ") đã có chữ thường thì giữ nguyên.
     */
    func readableTitle() -> String {
        components(separatedBy: " · ").map { part -> String in
            guard !part.contains(where: { $0.isLowercase }) else { return part }
            var result = ""
            var startOfWord = true
            for character in part {
                result += startOfWord ? character.uppercased() : character.lowercased()
                startOfWord = !character.isLetter
            }
            return result
        }.joined(separator: " · ")
    }

    /// Viết hoa chữ đầu, như `replaceFirstChar { it.uppercase() }` của Kotlin.
    func capitalizedFirst() -> String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }

    /// Mã băm như `String.hashCode()` của Java: cố định qua các lần mở, để so lời đã lưu với lời hiện tại.
    var javaHashCode: Int32 {
        var hash: Int32 = 0
        for unit in utf16 {
            hash = hash &* 31 &+ Int32(unit)
        }
        return hash
    }

    /// Chuỗi rỗng thì là nil, như `ifEmpty { null }`.
    var nonEmpty: String? { isEmpty ? nil : self }

    /// Cắt còn tối đa [count] ký tự, như `take` của Kotlin.
    func prefixString(_ count: Int) -> String { String(prefix(count)) }
}

/// 0.423 -> "42%".
func percentLabel(_ fraction: Double) -> String {
    "\(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
}

/// "#C58A4E" -> màu; chuỗi sai định dạng thì nil.
func parseHexColor(_ hex: String?) -> Color? {
    guard var digits = hex else { return nil }
    if digits.hasPrefix("#") { digits.removeFirst() }
    guard let value = UInt32(digits, radix: 16) else { return nil }
    switch digits.count {
    case 6: return Color(argb: 0xFF00_0000 | value)
    case 8: return Color(argb: value)
    default: return nil
    }
}

/// 125_000 -> "2:05", 3_725_000 -> "1:02:05".
func formatClock(_ ms: Int64) -> String {
    let totalSec = max(ms, 0) / 1000
    let h = totalSec / 3600
    let m = (totalSec % 3600) / 60
    let s = totalSec % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

/// 2801 giây -> "47 phút", 10807 -> "3 giờ 0 phút".
func formatLength(_ sec: Int?) -> String? {
    guard let sec, sec > 0 else { return nil }
    let h = sec / 3600
    let m = (sec % 3600 + 30) / 60
    if h > 0 { return "\(h) giờ \(m) phút" }
    if m > 0 { return "\(m) phút" }
    return "\(sec) giây"
}

extension Color {
    /// Màu từ mã ARGB như 0xFFB8352A.
    init(argb: UInt32) {
        self.init(
            .sRGB,
            red: Double((argb >> 16) & 0xFF) / 255,
            green: Double((argb >> 8) & 0xFF) / 255,
            blue: Double(argb & 0xFF) / 255,
            opacity: Double((argb >> 24) & 0xFF) / 255
        )
    }
}

extension Comparable {
    func clamped(_ low: Self, _ high: Self) -> Self { min(max(self, low), high) }
}

extension Array {
    /// Phần tử ở [index], nil khi ngoài mảng, như `getOrNull` của Kotlin.
    func at(_ index: Int) -> Element? {
        index >= 0 && index < count ? self[index] : nil
    }
}
