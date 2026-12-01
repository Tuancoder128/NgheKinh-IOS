import Foundation

/**
 Chia lời một bài tụng thành dòng. Lời là chữ thường (không phải JSON), để dán nguyên lời kinh chép từ sách hay file
 PDF mà ít phải sửa:
 - Dòng bắt đầu bằng "#", dòng viết hoa hết như "1. NGUYỆN HƯƠNG", và dòng như "Phẩm 1", "Quyển thượng" là tiêu đề;
   không tụng.
 - Sách xuống dòng theo khổ giấy, nên dòng bắt đầu bằng chữ thường được nối vào dòng trên. Dòng bắt đầu bằng chữ hoa
   thì chỉ nối khi dòng trên chưa hết câu và là văn xuôi; còn lại mỗi dòng đứng riêng như một câu thơ. Văn xuôi nối
   xong thì mỗi câu một dòng, để dòng đang tụng không quá dài.
 - Dòng trống ngắt đoạn: hai dòng ở hai bên không bao giờ bị nối.
 - Chữ "O" đứng riêng ở cuối dòng là dấu chuông ("OOO" là ba tiếng), không tụng; sau tiếng chuông luôn xuống dòng.
 - Phần trong ngoặc như "(3 lần)", "(1 lạy)" là ghi chú, không tụng. Câu có ghi chú "(3 lần)" thì tụng đủ ba lần.
 - Dòng bắt đầu bằng "Nam mô" là câu niệm, luôn đứng riêng một dòng.
 - Số trang và dòng đầu trang có dấu "•" khi chép từ PDF, như "2 • KINH DƯỢC SƯ", được bỏ qua.
 */
func parseChantText(_ text: String) -> [ReadingLine] {
    var result: [ReadingLine] = []
    var pending: PendingLine?

    func flush() {
        if let pending { result.append(contentsOf: pending.toLines()) }
        pending = nil
    }

    // File lưu bằng Notepad có thể có dấu BOM ở đầu.
    var body = text
    while body.hasPrefix("\u{FEFF}") { body.removeFirst() }
    let rawLines = body
        .replacingOccurrences(of: "\r\n", with: "\n")
        .replacingOccurrences(of: "\r", with: "\n")
        .components(separatedBy: "\n")

    for raw in rawLines {
        let (content, bells) = splitBells(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        let current = pending
        if content.isEmpty && bells > 0 {
            // Dòng chỉ có dấu chuông: chuông thuộc dòng trên.
        } else if !content.utf16.contains(where: CharClass.isLetterOrDigit) {
            // Dòng trống hay dòng chỉ có ký hiệu như "***": ngắt đoạn.
            flush()
        } else if isPageHeader(content) {
            // Câu có thể còn tiếp ở trang sau, nên bỏ qua dòng đầu trang mà không ngắt đoạn.
        } else if isHeading(content) {
            // Mỗi dòng tiêu đề đứng riêng.
            flush()
            var heading = content
            if heading.hasPrefix("#") { heading.removeFirst() }
            pending = PendingLine(heading.trimmingCharacters(in: .whitespacesAndNewlines), heading: true)
        } else if let current, !current.heading, current.continuesWith(content) {
            current.append(content)
        } else {
            flush()
            pending = PendingLine(content)
        }
        if bells > 0 {
            if let last = pending {
                last.bells += bells
                flush()
            } else if !result.isEmpty {
                result[result.count - 1].bells += bells
            }
        }
    }
    flush()
    // Ghi chú "(3 lần)" đứng riêng một dòng thì là số lần tụng câu ngay trên.
    for index in result.indices where index > 0 {
        let line = result[index]
        let previous = result[index - 1]
        if line.kind == .note && previous.repeats == 1 && previous.isChanted, let count = repeatCount(line.text) {
            result[index - 1].repeats = count
        }
    }
    return result
}

extension ReadingLine {
    var isChanted: Bool { kind != .heading && kind != .note }

    /// Các chữ cần tụng thành tiếng của một dòng: tiêu đề, ghi chú và phần trong ngoặc thì không tụng.
    func chantedWords() -> [SpokenWord] {
        switch kind {
        case .heading, .note:
            return []
        default:
            return spokenWords(units).filter { word in !notes.contains { $0.contains(word.end - 1) } }
        }
    }
}

extension Array where Element == ReadingLine {
    /**
     Chỗ thỉnh chuông cho bài mà sách không ghi dấu chuông nào: mỗi câu niệm "Nam mô…" một tiếng, câu tụng cuối của mỗi
     phần (ngay trước tiêu đề phần sau) một tiếng, và câu tụng cuối bài ba tiếng. Chỉ đổi số tiếng chuông.
     */
    func withDefaultBells() -> [ReadingLine] {
        var bells = self.map { $0.kind == .invocation ? 1 : 0 }
        var lastChanted = -1
        for (index, line) in self.enumerated() {
            if line.kind == .heading {
                // Ghi chú xen giữa câu cuối phần và tiêu đề phần sau không tính.
                if lastChanted >= 0 { bells[lastChanted] = Swift.max(bells[lastChanted], 1) }
            } else if line.isChanted {
                lastChanted = index
            }
        }
        if lastChanted >= 0 { bells[lastChanted] = endBells }
        return self.enumerated().map { index, line in
            guard bells[index] != line.bells else { return line }
            var changed = line
            changed.bells = bells[index]
            return changed
        }
    }

    /**
     Tên phần chứa từng dòng, để ghi trên thanh tiến độ khi tụng: quyển và phẩm gần nhất phía trên, như "QUYỂN THỨ BA ·
     CHƯƠNG THỨ BẢY"; bài không chia quyển, phẩm thì là tiêu đề gần nhất. nil khi phía trên chưa có tiêu đề nào.
     */
    func partTitles() -> [String?] {
        let levels: [PartLevel?] = self.map { $0.kind == .heading ? partLevel($0.text) : nil }
        let hasParts = levels.contains { $0 != nil }
        var volume: String?
        var chapter: String?
        var nearest: String?
        var titles: [String?] = []
        titles.reserveCapacity(count)
        for (index, line) in self.enumerated() {
            if line.kind == .heading {
                switch levels[index] {
                case .volume?:
                    volume = line.text
                    chapter = nil
                case .chapter?:
                    chapter = line.text
                case nil:
                    nearest = line.text
                }
            }
            if hasParts {
                let parts = [volume, chapter].compactMap { $0 }
                titles.append(parts.isEmpty ? nil : parts.joined(separator: " · "))
            } else {
                titles.append(nearest)
            }
        }
        return titles
    }
}

enum PartLevel { case volume, chapter }

/// "Quyển thứ ba" là một quyển; "Phẩm 1", "Chương thứ bảy" là một phẩm. Dòng báo hết quyển thì không.
func partLevel(_ heading: String) -> PartLevel? {
    let folded = heading.foldVietnamese()
    if folded.hasSuffix(" het") { return nil }
    if folded.hasPrefix("quyen ") { return .volume }
    if folded.hasPrefix("pham ") || folded.hasPrefix("chuong ") || folded.hasPrefix("phan ") { return .chapter }
    return nil
}

/// Dòng đang gom: các dòng sách bị xuống dòng giữa câu được nối lại rồi mới chia câu.
private final class PendingLine {
    private var builder: String
    var bells = 0
    let heading: Bool
    private let invocation: Bool
    /// Dòng sách cuối cùng đã gom vào, để xét dòng kế tiếp có viết tiếp câu này không.
    private var lastLine: String
    /// Đã nối từ hai dòng sách trở lên, tức là văn xuôi.
    private var prose = false

    init(_ text: String, heading: Bool = false) {
        builder = text
        self.heading = heading
        invocation = !heading && isInvocation(text)
        lastLine = text
    }

    func continuesWith(_ next: String) -> Bool {
        continues(lastLine, next, invocation: invocation, prose: prose)
    }

    func append(_ more: String) {
        // Chữ bị ngắt bằng gạch nối ở cuối dòng ("Bồ-" + "tát") thì nối liền.
        if !builder.hasSuffix("-") { builder += " " }
        builder += more
        lastLine = more
        prose = true
    }

    func toLines() -> [ReadingLine] {
        let text = tidySpaces(builder)
        if heading { return [ReadingLine(text, .heading, bells: bells)] }
        // Đoạn phải tụng nhiều lần (ghi chú "(3 lần)" ở cuối) giữ nguyên một dòng để lặp lại cả đoạn.
        let sentences: [String]
        if text.hasSuffix(")") && repeatCount(text.substringAfterLast("(")) != nil {
            sentences = [text]
        } else {
            sentences = joinAfterBlanks(sentenceBreak.split(text))
        }
        return sentences.enumerated().map { index, sentence in
            lineOf(sentence, bells: index == sentences.count - 1 ? bells : 0)
        }
    }
}

extension String {
    /// Phần sau [delimiter] cuối cùng; không có thì cả chuỗi, như `substringAfterLast` của Kotlin.
    func substringAfterLast(_ delimiter: String) -> String {
        guard let range = range(of: delimiter, options: .backwards) else { return self }
        return String(self[range.upperBound...])
    }
}

/// Chỗ trống để điền thông tin người tụng ("tên...", "Pháp danh...") không phải chỗ hết câu: nối câu sau vào.
private func joinAfterBlanks(_ sentences: [String]) -> [String] {
    if sentences.count < 2 { return sentences }
    var result: [String] = []
    for sentence in sentences {
        if let last = result.last, last.hasSuffix("..."), blankEnd.containsMatch(in: last) {
            result[result.count - 1] = last + " " + sentence
        } else {
            result.append(sentence)
        }
    }
    return result
}

private func lineOf(_ text: String, bells: Int) -> ReadingLine {
    let kind: ReadingLineKind = isNote(text) ? .note : (isInvocation(text) ? .invocation : .body)
    let notes = noteRanges(text, kind)
    let repeats = notes.lazy.compactMap { repeatCount(text.utf16Substring($0.lowerBound, $0.upperBound)) }.first ?? 1
    return ReadingLine(text, kind, bells: bells, notes: notes, repeats: repeats)
}

/// Vị trí các ghi chú trong ngoặc của một dòng, như "(3 lần)"; dòng chỉ có ghi chú thì không tính riêng.
func noteRanges(_ text: String, _ kind: ReadingLineKind) -> [Range<Int>] {
    if kind == .note || !text.contains("(") { return [] }
    return notePattern.findAll(in: text).map(\.range)
}

/// Số lần tụng ghi trong ghi chú như "(3 lần)", "(108 lần)"; nil khi ghi chú không nói số lần.
func repeatCount(_ note: String) -> Int? {
    guard let value = repeatPattern.find(in: note.foldVietnamese())?.groupValue(1), let count = Int(value),
          (2...maxRepeat).contains(count) else { return nil }
    return count
}

/// Cả dòng là một ghi chú trong ngoặc, như "(3 lần)".
private func isNote(_ line: String) -> Bool {
    line.hasPrefix("(") && line.hasSuffix(")") && noteFullPattern.containsMatch(in: line)
}

/// Số trang, hay dòng đầu trang có dấu "•" kèm số trang.
private func isPageHeader(_ line: String) -> Bool {
    line.utf16.allSatisfy(CharClass.isDigit) || (line.contains("•") && pageHeaderPattern.containsMatch(in: line))
}

/// Tách các dấu chuông ở cuối dòng: "Phật. O" -> ("Phật.", 1), "(1 lạy) OOO" -> ("(1 lạy)", 3).
private func splitBells(_ line: String) -> (String, Int) {
    let units = Array(line.utf16)
    let letterO = UInt16.of("O")
    var end = units.count
    var bells = 0
    while true {
        var start = end
        while start > 0 && units[start - 1] == letterO { start -= 1 }
        if start == end { break }
        // Chữ O phải đứng riêng: ngay trước là đầu dòng, khoảng trắng hay dấu câu, không phải chữ ("THẢO").
        if start > 0 && CharClass.isLetterOrDigit(units[start - 1]) { break }
        bells += end - start
        end = start
        while end > 0 && CharClass.isWhitespace(units[end - 1]) { end -= 1 }
    }
    return (end == units.count ? line : String(units: units[0..<end]), bells)
}

/**
 Dòng sách [next] viết tiếp câu đang dở ở dòng sách [previous] (sách xuống dòng theo khổ giấy).
 - invocation: dòng đang gom là một câu niệm "Nam mô…"
 - prose: dòng đang gom đã nối từ hai dòng sách trở lên, tức là văn xuôi
 */
private func continues(_ previous: String, _ next: String, invocation: Bool, prose: Bool) -> Bool {
    // Ghi chú đứng riêng, câu niệm luôn mở đầu một dòng mới.
    if isNote(next) || isInvocation(next) { return false }
    if previous.hasSuffix("-") { return true }
    guard let firstLetter = next.utf16.first(where: CharClass.isLetter) else { return false }
    if CharClass.isLowerCase(firstLetter) { return true }
    // Câu niệm chỉ nối khi bị xuống dòng giữa danh hiệu; danh hiệu đã trọn tới chữ Phật, Bồ-tát, Như Lai thì thôi.
    if invocation {
        let lastWord = previous.substringAfterLast(" ").foldVietnamese().substringAfterLast("-")
        return !endsPhrase(previous) && !titleEndings.contains(lastWord)
    }
    // "…cầu sám đệ tử đẳng..." (chỗ điền tên người tụng) ở cuối dòng sách: câu chữ Hán còn tiếp ở dòng sau.
    if previous.hasSuffix("...") && disciplesBlankEnd.containsMatch(in: previous) { return true }
    if endsSentence(previous) { return false }
    // Văn xuôi chưa hết câu (kể cả sau dấu phẩy): dòng sau viết hoa vì mở đầu bằng tên riêng.
    if prose { return true }
    if endsPhrase(previous) { return false }
    // Sách khổ hẹp thì văn xuôi cũng chỉ bảy, tám chữ một dòng như câu thơ, nên xét thêm dấu hiệu ngắt giữa câu.
    if startsWithTitleEnd(next) || isTailFragment(previous, next) || startsWithHyphenatedName(next) { return true }
    if hasSentenceInside(next) || hasSentenceInside(previous) { return true }
    // Câu thơ không quá tám chữ một dòng; văn xuôi kín khổ sách thì dài hơn.
    return max(countWords(previous), countWords(next)) > maxVerseSyllables
}

private let closingQuotes: Set<UInt16> = [.of("\""), .of("”"), .of("’"), .of("»")]
private let phraseMarks: Set<UInt16> = Set(",.;:!?…)".utf16)
private let sentenceMarks: Set<UInt16> = Set(".;:!?…)".utf16)
private let clauseMarks: Set<UInt16> = Set(",.;:!?…".utf16)
private let tailMarks: Set<UInt16> = Set(".!?…".utf16)

/// Dấu cuối dòng, không kể dấu đóng ngoặc kép; nil khi dòng trống.
private func lastMark(_ line: String) -> UInt16? {
    var units = Array(line.utf16)
    while let last = units.last, closingQuotes.contains(last) { units.removeLast() }
    return units.last
}

/// Cuối dòng có dấu câu (không kể dấu đóng ngoặc kép), hoặc là một ghi chú trong ngoặc.
private func endsPhrase(_ line: String) -> Bool {
    guard let mark = lastMark(line) else { return true }
    return phraseMarks.contains(mark)
}

/// Cuối dòng hết câu, hết ý: như [endsPhrase] nhưng không kể dấu phẩy.
private func endsSentence(_ line: String) -> Bool {
    guard let mark = lastMark(line) else { return true }
    return sentenceMarks.contains(mark)
}

/// Các chữ của vế đầu dòng (tới dấu câu đầu tiên), và dấu câu đó; nil khi cả dòng không có dấu câu.
private func firstClause(_ line: String) -> (words: [String], mark: UInt16)? {
    let units = Array(line.utf16)
    guard let end = units.firstIndex(where: { clauseMarks.contains($0) }), end > 0 else { return nil }
    let words = String(units: units[0..<end]).split(separator: " ").map(String.init).filter { !$0.isEmpty }
    return (words, units[end])
}

/// Dòng mở đầu bằng phần cuối của một danh hiệu bị xuống dòng: "Phật, …", "Kiên Phật, …", "Lai, …".
private func startsWithTitleEnd(_ line: String) -> Bool {
    guard let clause = firstClause(line), let last = clause.words.last else { return false }
    let lastWord = last.foldVietnamese().substringAfterLast("-")
    return clause.words.count <= maxTitleTailWords && titleEndings.contains(lastWord)
}

/// Dòng chỉ là mẩu cuối câu, một hai chữ, như "Cực Lạc?", "Địa Tạng.", ngay sau một dòng dài hơn.
private func isTailFragment(_ previous: String, _ next: String) -> Bool {
    guard countWords(next) <= maxTailWords, let mark = lastMark(next), tailMarks.contains(mark) else { return false }
    return countWords(previous) >= minWordsBeforeTail
}

/// Dòng mở đầu bằng một tên có gạch nối rồi dấu phẩy, như "A-di-đà, thì ở phương Đông…".
private func startsWithHyphenatedName(_ line: String) -> Bool {
    guard let clause = firstClause(line) else { return false }
    return clause.mark == UInt16.of(",") && clause.words.count == 1 && clause.words[0].contains("-")
}

/// Giữa dòng có chỗ hết câu rồi còn chữ: văn xuôi, vì câu thơ không hết câu giữa dòng.
private func hasSentenceInside(_ line: String) -> Bool {
    sentenceInside.containsMatch(in: line.replacingOccurrences(of: ". . .", with: "…"))
}

private func isHeading(_ line: String) -> Bool {
    if line.hasPrefix("#") { return true }
    // Dòng "Phẩm 1", "Quyển thượng" ngắn: chỉ bỏ dấu dòng ngắn cho nhanh.
    if line.utf16.count <= maxChapterLine && chapterPattern.containsMatch(in: line.foldVietnamese()) { return true }
    // Câu niệm viết hoa như "NAM MÔ A DI ĐÀ PHẬT" vẫn để tụng.
    let units = line.utf16
    return !isInvocation(line) && units.filter(CharClass.isLetter).count >= 2 && !units.contains(where: CharClass.isLowerCase)
}

/// Dòng mở đầu bằng "Nam mô" (hay "Nam-mô"); chỉ cần xét vài ký tự đầu.
func isInvocation(_ line: String) -> Bool {
    let head = String(units: Array(line.utf16.prefix(7))).foldVietnamese().replacingOccurrences(of: "-", with: " ")
    return head == "nam mo" || head.hasPrefix("nam mo ")
}

/// Gộp khoảng trắng thừa và bỏ khoảng trắng trước dấu câu, sau dấu mở ngoặc (thường gặp khi chép từ PDF).
private func tidySpaces(_ text: String) -> String {
    var result = spaces.replace(in: text, with: " ")
    result = spaceBeforePunctuation.replace(in: result, with: "$1")
    result = spaceAfterOpening.replace(in: result, with: "$1")
    return result.trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Số chữ nhiều nhất của một câu thơ (lục bát có câu tám chữ).
private let maxVerseSyllables = 8
/// Vế đầu dòng dài nhất còn coi là phần cuối của danh hiệu: "Tịnh Nguyệt Như Lai,".
private let maxTitleTailWords = 4
/// Mẩu cuối câu bị xuống dòng: nhiều nhất hai chữ, sau một dòng ít nhất bốn chữ.
private let maxTailWords = 2
private let minWordsBeforeTail = 4
/// Lặp nhiều nhất chừng này lần (như niệm 108 lần); số lớn hơn có lẽ là chép sai.
private let maxRepeat = 1080
/// Số tiếng chuông tự thỉnh ở cuối bài, với bài mà sách không ghi dấu chuông.
private let endBells = 3
private let maxChapterLine = 30

/// Chữ cuối của một danh hiệu đã trọn (đã bỏ dấu): Phật, Bồ-tát, Ma-ha-tát, Như Lai, Tam Bảo.
private let titleEndings: Set<String> = ["phat", "tat", "lai", "bao"]

/// Chỗ hết câu giữa dòng: dấu chấm, chấm than, chấm hỏi hay hai chấm, rồi một chữ.
private let sentenceInside = Pattern(#"[.!?:]["”’»]?\s+["“‘«]?[\p{L}\p{N}]"#)
/// Ghi chú trong ngoặc, như "(3 lần)".
private let notePattern = Pattern(#"\([^()]*\)"#)
private let noteFullPattern = Pattern(#"^\([^()]*\)$"#)
/// Số lần trong ghi chú đã bỏ dấu: "(3 lan)", "(niem 108 lan)".
private let repeatPattern = Pattern(#"(\d+)\s*lan\b"#)
/// Dòng mở đầu một phẩm, một quyển (đã bỏ dấu): "Phẩm 1", "Phẩm thứ mười ba", "Quyển thượng".
private let chapterPattern = Pattern(#"^(?:(pham|quyen|chuong|phan)\s+(\d+|[ivxlc]+|thu(\s+\S+){1,3}|thuong|trung|ha))$"#)
/// Số trang ("7"), dòng đầu trang như "2 • KINH DƯỢC SƯ" hay "NGHI THỨC DẪN NHẬP • 1".
private let pageHeaderPattern = Pattern(#"^\d+$|^[0-9ivxlc]+\s*•|•\s*[0-9ivxlc]+$"#, ignoreCase: true)
/// Chỗ hết câu: sau dấu chấm, chấm than, chấm hỏi (có thể kèm dấu đóng ngoặc kép) là một chữ viết hoa.
private let sentenceBreak = Pattern(#"(?<=[.!?…]["”’»]?)\s+(?=["“‘«\-–]*\p{Lu})"#)
/// Câu kết thúc bằng một chỗ trống để điền thông tin người tụng, không phải hết câu.
private let blankEnd = Pattern(#"(\btên|Pháp danh|\btuổi|hiện trú|đệ tử(\s+đẳng)?)\s*\.\.\.$"#)
/// Dòng sách kết thúc bằng chỗ điền tên trong câu chữ Hán "…cầu sám đệ tử đẳng...": câu còn tiếp ở dòng sau.
private let disciplesBlankEnd = Pattern(#"đệ tử(\s+đẳng)?\s*\.\.\.$"#)
/// Mọi khoảng trắng, kể cả khoảng trắng không ngắt hay gặp khi chép từ PDF.
private let spaces = Pattern(#"[\s\p{Zs}]+"#)
private let spaceBeforePunctuation = Pattern(#"\s+([,.;:!?…)”’»])"#)
private let spaceAfterOpening = Pattern(#"([(“‘«])\s+"#)
