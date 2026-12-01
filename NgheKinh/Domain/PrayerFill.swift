import Foundation

/**
 Chỗ trống "……" trong văn khấn, lời kinh được điền giúp; tên dùng làm LineMark.key. [editable]: người dùng chạm vào
 để ghi (họ tên, năm sinh, nơi ở, pháp danh, thầy chủ lễ, nơi đến lễ); ngày âm lịch tự điền, điều cầu nguyện chọn bằng
 nút ngay dưới dòng.
 */
enum PrayerBlank: String, CaseIterable, Identifiable {
    case date = "DATE"
    case name = "NAME"
    case birthYear = "BIRTH_YEAR"
    case address = "ADDRESS"
    case dharmaName = "DHARMA_NAME"
    case master = "MASTER"
    case wish = "WISH"
    case shrine = "SHRINE"

    var id: String { rawValue }

    var editable: Bool {
        switch self {
        case .date, .wish: return false
        default: return true
        }
    }
}

/**
 Thông tin điền vào văn khấn.

 - date: ngày âm lịch hôm nay, như "ngày mùng 1 tháng 10 năm Bính Ngọ"
 - name: họ tên người khấn; rỗng thì nhắc người đọc tự xưng tên
 - address: nơi ở; rỗng thì nhắc người đọc tự nói nơi ở
 - wishes: điều cầu nguyện, như "bình an, sức khỏe"
 - shrine: nơi đến lễ (Điện, Phủ, Đền); rỗng thì đọc "Điện, Phủ này"
 - birthYear: năm sinh, như "1955"; có thì đọc ngay sau tên
 */
struct PrayerFill: Equatable {
    let date: String
    let name: String
    let address: String
    let wishes: String
    let shrine: String
    var birthYear: String = ""
}

/// Lời nhắc thay cho chỗ trống khi chưa có thông tin: người đọc tự nói.
let namePrompt = "tự xưng họ tên mình"
let addressPrompt = "tự nói nơi ở"

/// Chưa ghi nơi đến lễ thì đọc "đến nơi Điện, Phủ này", vẫn trọn ý.
let defaultShrine = "Điện, Phủ này"

private let dots = "[.…]{2,}"
private let dateBlank = Pattern(#"ngày\s*"# + dots + #"\s*tháng\s*"# + dots + #"\s*năm\s*"# + dots, ignoreCase: true)
private let nameBlank = Pattern(#"(con là:?\s*)("# + dots + ")", ignoreCase: true)
private let addressBlank = Pattern(#"(Ngụ tại:?\s*)("# + dots + ")", ignoreCase: true)
private let wishBlank = Pattern(#"(nguyện được\s*)("# + dots + #"(\s*\([^)]*\))?)"#, ignoreCase: true)
private let shrineBlank = Pattern(#"Điện \(Phủ, Đền\)\s*"# + dots, ignoreCase: true)

/// "(chúng) " trước "con là": có tên người khấn thì bỏ, đọc thẳng "Tín chủ con là: …".
private let pluralHint = Pattern(#"\(chúng\)\s*(?=con là)"#, ignoreCase: true)

/// Một đoạn chữ thay vào chỗ trống; [kind] nil là chữ thường, không đánh dấu (như dấu phẩy trước "sinh năm").
struct BlankPiece {
    let text: String
    let kind: PrayerBlank?
    var prompt = false
}

/// Chỗ cần thay (vị trí UTF-16 trong dòng) và các đoạn chữ thay vào; [pieces] rỗng là bỏ hẳn chỗ đó.
struct Blank {
    let range: Range<Int>
    let pieces: [BlankPiece]
}

extension ReadingLine {
    /**
     Điền các chỗ "……" của một dòng văn khấn: ngày âm lịch, họ tên (kèm năm sinh), nơi ở, điều cầu nguyện, nơi đến lễ.
     Chỗ chưa có thông tin thay bằng lời nhắc người đọc tự nói. Mỗi chỗ điền được đánh dấu bằng một LineMark.
     */
    func fillPrayerBlanks(_ fill: PrayerFill) -> ReadingLine {
        let source = fill.name.isEmpty ? text : pluralHint.replace(in: text, with: "")
        var blanks: [Blank] = []
        for match in dateBlank.findAll(in: source) {
            blanks.append(Blank(range: match.range, pieces: [BlankPiece(text: fill.date, kind: .date)]))
        }
        for match in nameBlank.findAll(in: source) {
            guard let range = match.group(2) else { continue }
            let name = BlankPiece(text: fill.name.isEmpty ? namePrompt : fill.name, kind: .name, prompt: fill.name.isEmpty)
            var pieces = [name]
            if !fill.birthYear.isEmpty {
                pieces.append(BlankPiece(text: ", ", kind: nil))
                pieces.append(BlankPiece(text: "sinh năm \(fill.birthYear)", kind: .birthYear))
            }
            blanks.append(Blank(range: range, pieces: pieces))
        }
        let address = BlankPiece(text: fill.address.isEmpty ? addressPrompt : fill.address, kind: .address,
                                 prompt: fill.address.isEmpty)
        for match in addressBlank.findAll(in: source) {
            if let range = match.group(2) { blanks.append(Blank(range: range, pieces: [address])) }
        }
        for match in wishBlank.findAll(in: source) {
            if let range = match.group(2) {
                blanks.append(Blank(range: range, pieces: [BlankPiece(text: fill.wishes, kind: .wish)]))
            }
        }
        for match in shrineBlank.findAll(in: source) {
            let shrine = fill.shrine.isEmpty ? defaultShrine : fill.shrine
            blanks.append(Blank(range: match.range, pieces: [BlankPiece(text: shrine, kind: .shrine)]))
        }
        return withBlanksFilled(source, blanks)
    }

    /**
     Dòng có chữ là [source] đã thay các chỗ [blanks] (chỗ nào chồng lên chỗ trước thì bỏ qua). Lời thay vào đứng cách
     chữ trước, chữ sau một khoảng trắng; mỗi đoạn có kind được đánh dấu bằng một LineMark. Không có chỗ nào thì trả
     lại nguyên dòng.
     */
    func withBlanksFilled(_ source: String, _ blanks: [Blank]) -> ReadingLine {
        if blanks.isEmpty { return self }
        let src = Array(source.utf16)
        var result: [UInt16] = []
        var marks: [LineMark] = []
        var from = 0
        let ordered = blanks.enumerated()
            .sorted { ($0.element.range.lowerBound, $0.offset) < ($1.element.range.lowerBound, $1.offset) }
            .map(\.element)
        for blank in ordered {
            if blank.range.lowerBound < from { continue }
            result.append(contentsOf: src[from..<blank.range.lowerBound])
            from = blank.range.upperBound
            if blank.pieces.isEmpty { continue }
            if let last = result.last, !CharClass.isWhitespace(last) { result.append(.of(" ")) }
            for piece in blank.pieces {
                let start = result.count
                result.append(contentsOf: piece.text.utf16)
                guard let kind = piece.kind else { continue }
                marks.append(LineMark(range: start..<result.count, prompt: piece.prompt, key: kind.rawValue,
                                      editable: kind.editable))
            }
            if from < src.count && CharClass.isLetterOrDigit(src[from]) { result.append(.of(" ")) }
        }
        if from < src.count { result.append(contentsOf: src[from...]) }
        var line = self
        line.text = String(units: result)
        line.marks = marks
        return line
    }
}
