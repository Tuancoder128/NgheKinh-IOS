import Foundation

/**
 Thông tin người tụng điền vào các chỗ trống trong lời kinh, như "Đệ tử chúng con tên..." của Lương Hoàng Sám. Chuỗi
 rỗng là chưa có: chỗ đó để lời nhắc người tụng tự nói (pháp danh thì bỏ hẳn).
 */
struct ChantFill: Equatable {
    let name: String
    let birthYear: String
    let address: String
    let dharmaName: String
    let master: String
    let currentYear: Int

    /// Tuổi mụ (năm nay − năm sinh + 1), như thường dùng khi cúng lễ; rỗng khi chưa có năm sinh.
    var age: String {
        guard let year = Int(birthYear) else { return "" }
        let age = currentYear - year + 1
        return age > 0 ? "\(age)" : ""
    }
}

/// Lời nhắc tự nói, khi chưa có tuổi (năm sinh) hay pháp hiệu thầy chủ lễ.
let agePrompt = "tự nói tuổi"
let masterPrompt = "tự nói pháp hiệu thầy chủ lễ, nếu có"

private let gap = #"(?:\.{3}|…)"#

/// "chúng con tên...", "đệ tử tên...": chỗ xưng tên.
private let nameAfterTen = Pattern(#"(\btên)\s*("# + gap + ")")
/// "cầu sám đệ tử... đẳng" hay "đệ tử đẳng...": tên đứng giữa.
private let disciplesGapBefore = Pattern(#"(đệ tử)(\s*"# + gap + #"\s*)(?=đẳng)"#)
private let disciplesGapAfter = Pattern(#"(đệ tử\s+)(đẳng\s*"# + gap + ")")
/// "kiến sám mỗ giáp (tên người lập lễ sám)...": người lập lễ, tức người tụng.
private let organizer = Pattern(#"mỗ giáp\s*\(tên người[^)]*\)\s*"# + gap + "?")
/// "Tỳ kheo mỗ giáp (tên hiệu vị Tăng chủ lễ)...": thầy chủ lễ.
private let masterBlank = Pattern(#"mỗ giáp\s*\(tên hiệu[^)]*\)\s*"# + gap + "?")
/// "tựu vu mỗ xứ... (tịnh lam hay là già xứ)": nơi làm lễ (chùa hay nhà).
private let placeBlank = Pattern(#"mỗ xứ\s*"# + gap + #"?\s*(\([^)]*\))?"#)
/// "Pháp danh...", "tuổi...", "hiện trú...": câu xưng danh đầu bài sám.
private let dharmaNameBlank = Pattern(#"(Pháp danh)\s*("# + gap + ")")
private let dharmaNameWhole = Pattern(#"Pháp danh\s*"# + gap + #"\s*"#)
private let ageBlank = Pattern(#"(\btuổi)\s*("# + gap + ")")
private let residence = Pattern(#"(hiện trú)\s*("# + gap + ")")

private let comma = BlankPiece(text: ",", kind: nil)
private let disciples = BlankPiece(text: " đẳng", kind: nil)

/// Thông tin trống, chỉ để dò xem bài có chỗ trống nào không.
let probeChantFill = ChantFill(name: "", birthYear: "", address: "", dharmaName: "", master: "", currentYear: 0)

extension ReadingLine {
    /// Dòng có chỗ trống để điền thông tin người tụng.
    var hasChantBlanks: Bool { !chantBlanks(probeChantFill).isEmpty }

    /**
     Điền các chỗ trống của một dòng kinh bằng thông tin người tụng, mỗi chỗ đánh dấu bằng một LineMark để tô màu và
     chạm vào sửa. Ghi chú trong ngoặc của chỗ trống được bỏ đi; chỗ trống giữa câu thì có dấu phẩy sau lời điền vào.
     Dòng không có chỗ trống nào thì trả lại nguyên dòng.
     */
    func fillChantBlanks(_ fill: ChantFill) -> ReadingLine {
        let blanks = chantBlanks(fill)
        if blanks.isEmpty { return self }
        var filled = withBlanksFilled(text, blanks)
        // Chữ trong dòng đổi chỗ: tính lại vị trí các ghi chú trong ngoặc còn lại.
        filled.notes = noteRanges(filled.text, kind)
        return filled
    }

    private func chantBlanks(_ fill: ChantFill) -> [Blank] {
        // Lương Hoàng Sám có hàng nghìn dòng: xét nhanh trước khi dùng regex.
        if kind == .heading || kind == .note { return [] }
        if !text.contains("...") && !text.contains("…") && !text.contains("mỗ ") { return [] }
        let name = BlankPiece(text: fill.name.isEmpty ? namePrompt : fill.name, kind: .name, prompt: fill.name.isEmpty)
        let address = BlankPiece(text: fill.address.isEmpty ? addressPrompt : fill.address, kind: .address,
                                 prompt: fill.address.isEmpty)
        let master = BlankPiece(text: fill.master.isEmpty ? masterPrompt : fill.master, kind: .master,
                                prompt: fill.master.isEmpty)
        let age = BlankPiece(text: fill.age.isEmpty ? agePrompt : fill.age, kind: .birthYear, prompt: fill.age.isEmpty)
        let dharmaName = BlankPiece(text: fill.dharmaName, kind: .dharmaName)
        let units = self.units

        // Thay nhóm [group] của [match] (0 là cả chỗ khớp) bằng [pieces]; giữa câu thì thêm dấu phẩy.
        func blank(_ match: PatternMatch, _ group: Int, _ pieces: [BlankPiece]) -> Blank {
            let range = (group == 0 ? match.range : match.group(group)) ?? match.range
            var i = match.range.upperBound
            while i < units.count && CharClass.isWhitespace(units[i]) { i += 1 }
            let midSentence = i < units.count && CharClass.isLetter(units[i])
            return Blank(range: range, pieces: pieces + (midSentence ? [comma] : []))
        }

        var blanks: [Blank] = []
        for match in nameAfterTen.findAll(in: text) { blanks.append(blank(match, 2, [name])) }
        // Ngay sau tên là "đẳng", không thêm dấu phẩy.
        for match in disciplesGapBefore.findAll(in: text) {
            if let range = match.group(2) { blanks.append(Blank(range: range, pieces: [name])) }
        }
        for match in disciplesGapAfter.findAll(in: text) { blanks.append(blank(match, 2, [name, disciples])) }
        for match in organizer.findAll(in: text) { blanks.append(blank(match, 0, [name])) }
        for match in masterBlank.findAll(in: text) { blanks.append(blank(match, 0, [master])) }
        for match in placeBlank.findAll(in: text) { blanks.append(blank(match, 0, [address])) }
        if fill.dharmaName.isEmpty {
            for match in dharmaNameWhole.findAll(in: text) { blanks.append(Blank(range: match.range, pieces: [])) }
        } else {
            for match in dharmaNameBlank.findAll(in: text) { blanks.append(blank(match, 2, [dharmaName])) }
        }
        for match in ageBlank.findAll(in: text) { blanks.append(blank(match, 2, [age])) }
        for match in residence.findAll(in: text) { blanks.append(blank(match, 2, [address])) }
        return blanks
    }
}
