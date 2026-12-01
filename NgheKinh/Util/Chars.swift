import Foundation

/**
 Phân loại một đơn vị UTF-16 như Char của Kotlin: chữ cái, chữ số, chữ thường, chữ hoa, khoảng trắng. Bảng tra dựng
 một lần cho cả 65 536 ký tự, vì phần chia dòng lời kinh hỏi hàng trăm nghìn lần.
 */
enum CharClass {
    private static let letterFlag: UInt8 = 1
    private static let digitFlag: UInt8 = 2
    private static let lowerFlag: UInt8 = 4
    private static let upperFlag: UInt8 = 8
    private static let spaceFlag: UInt8 = 16

    private static let table: [UInt8] = {
        var flags = [UInt8](repeating: 0, count: 0x10000)
        for unit in 0..<0x10000 {
            guard let scalar = Unicode.Scalar(UInt16(unit)) else { continue }
            let properties = scalar.properties
            var value: UInt8 = 0
            switch properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter:
                value |= letterFlag
            case .decimalNumber:
                value |= digitFlag
            default:
                break
            }
            if properties.isLowercase { value |= lowerFlag }
            if properties.isUppercase { value |= upperFlag }
            if properties.isWhitespace { value |= spaceFlag }
            flags[unit] = value
        }
        return flags
    }()

    static func isLetter(_ unit: UInt16) -> Bool { table[Int(unit)] & letterFlag != 0 }
    static func isDigit(_ unit: UInt16) -> Bool { table[Int(unit)] & digitFlag != 0 }
    static func isLetterOrDigit(_ unit: UInt16) -> Bool { table[Int(unit)] & (letterFlag | digitFlag) != 0 }
    static func isLowerCase(_ unit: UInt16) -> Bool { table[Int(unit)] & lowerFlag != 0 }
    static func isUpperCase(_ unit: UInt16) -> Bool { table[Int(unit)] & upperFlag != 0 }
    static func isWhitespace(_ unit: UInt16) -> Bool { table[Int(unit)] & spaceFlag != 0 }
}

extension UInt16 {
    /// Mã UTF-16 của một ký tự viết trong mã nguồn, như `UInt16(ascii: "O")` cho cả ký tự ngoài ASCII.
    static func of(_ character: Unicode.Scalar) -> UInt16 { UInt16(truncatingIfNeeded: character.value) }
}

extension String {
    /// Các đơn vị UTF-16, để xét từng ký tự theo vị trí như Kotlin.
    var units: [UInt16] { Array(utf16) }

    /// Độ dài tính theo UTF-16, như `length` của Kotlin.
    var length: Int { utf16.count }

    init(units: ArraySlice<UInt16>) {
        self = String(decoding: units, as: UTF16.self)
    }

    init(units: [UInt16]) {
        self = String(decoding: units, as: UTF16.self)
    }

    /// Đoạn từ vị trí UTF-16 [from] tới trước [to].
    func utf16Substring(_ from: Int, _ to: Int) -> String {
        let source = self as NSString
        let start = Swift.max(0, Swift.min(from, source.length))
        let end = Swift.max(start, Swift.min(to, source.length))
        return source.substring(with: NSRange(location: start, length: end - start))
    }
}
