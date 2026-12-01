import Foundation

enum ContentsLevel {
    /// Một quyển.
    case volume
    /// Một phẩm, một chương.
    case chapter
    /// Một phần của bài không chia quyển, phẩm (như "Nguyện hương", "Khai kinh").
    case section
}

/**
 Một mục trong mục lục bài tụng.

 - line: dòng đầu tiên của mục (dòng tiêu đề)
 - title: tên mục, như "QUYỂN THỨ HAI · ĐẦU QUYỂN HAI"
 - words: số chữ cần tụng từ mục này tới mục kế tiếp, tính cả các câu phải lặp như "(3 lần)"
 */
struct ContentsEntry: Equatable {
    let line: Int
    var title: String
    let level: ContentsLevel
    let words: Int
}

/// Một khối tiêu đề liền nhau làm thành một mục của mục lục.
private struct HeadingBlock {
    let line: Int
    let level: ContentsLevel
    /// Tên quyển, phẩm trong khối (như "QUYỂN THỨ NHẤT"); nil khi khối không có.
    let partName: String?
    /// Các tiêu đề của khối, đã bỏ tiêu đề lặp lại ở đầu mỗi quyển.
    let names: [String]
}

extension ReadAlongText {
    /**
     Mục lục của bài tụng. Bài có quyển, phẩm (chương) thì mỗi quyển, phẩm là một mục; bài không chia quyển, phẩm thì mỗi
     tiêu đề là một mục. Các dòng tiêu đề liền nhau gộp thành một mục, bỏ những tiêu đề lặp lại ở đầu mỗi quyển; tên mục
     là hai tiêu đề đầu của khối. Mục không có chữ nào để tụng thì bỏ. Phần có chữ tụng trước tiêu đề đầu tiên thành
     mục "Phần đầu".
     */
    func contents() -> [ContentsEntry] {
        let headings = lines.indices.filter { lines[$0].kind == .heading }
        if headings.isEmpty { return [] }
        var levels: [Int: PartLevel] = [:]
        for heading in headings {
            if let level = partLevel(lines[heading].text) { levels[heading] = level }
        }
        let hasParts = !levels.isEmpty
        // Tiêu đề gặp từ ba lần trở lên là tên bộ kinh, chữ "HẾT"… in lại ở đầu, cuối mỗi quyển.
        var counts: [String: Int] = [:]
        for heading in headings {
            counts[lines[heading].text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), default: 0] += 1
        }
        let repeated = Set(counts.filter { $0.value >= 3 }.keys)

        // Các khối tiêu đề liền nhau.
        var blocks: [[Int]] = []
        for line in headings {
            if let last = blocks.last, last.last == line - 1 {
                blocks[blocks.count - 1].append(line)
            } else {
                blocks.append([line])
            }
        }

        var entries: [HeadingBlock] = []
        for block in blocks {
            let blockLevels = block.compactMap { levels[$0] }
            let level: ContentsLevel
            if blockLevels.contains(.volume) {
                level = .volume
            } else if blockLevels.contains(.chapter) {
                level = .chapter
            } else if hasParts {
                continue
            } else {
                level = .section
            }
            let names = block.map { lines[$0].text.trimmingCharacters(in: .whitespacesAndNewlines) }
            let partName = block.first(where: { levels[$0] != nil })
                .map { lines[$0].text.trimmingCharacters(in: .whitespacesAndNewlines) }
            let kept = names.filter { !repeated.contains($0.uppercased()) }
            entries.append(HeadingBlock(line: block[0], level: level, partName: partName, names: kept.isEmpty ? names : kept))
        }
        let starts = entries.map(\.line)
        var result: [ContentsEntry] = []
        for (index, heading) in entries.enumerated() {
            let end = index + 1 < starts.count ? starts[index + 1] : lines.count
            let nextPartName = index + 1 < entries.count ? entries[index + 1].partName : nil
            let beforeSamePart = heading.partName != nil && heading.partName == nextPartName
            let title = beforeSamePart ? (heading.names.last ?? "") : heading.names.prefix(2).joined(separator: " · ")
            let words = firstWordOf(end) - firstWordOf(heading.line)
            if words > 0 { result.append(ContentsEntry(line: heading.line, title: title, level: heading.level, words: words)) }
        }
        guard let firstStart = starts.first else { return result }
        let before = firstWordOf(firstStart)
        return before > 0 ? [ContentsEntry(line: 0, title: "Phần đầu", level: .section, words: before)] + result : result
    }

    /**
     Dòng cuối của buổi tụng hôm nay khi tụng khoảng [minutes] phút theo nhịp [pace] từ dòng [fromLine]: dừng ở cuối một
     mục gần đủ thời gian. Tụng hết mục đang dở nếu chỉ dài hơn quá nửa thời gian định tụng; không thì dừng ở cuối mục
     trước đó nếu đã tụng được quá nửa thời gian; không có mục nào hợp thì dừng ở cuối câu vừa đủ thời gian.
     */
    func sessionEnd(_ contents: [ContentsEntry], fromLine: Int, minutes: Int, pace: ChantPace) -> Int {
        let start = firstWordOf(fromLine)
        let budget = Double(minutes) * 60
        if pacedSeconds(start, words.count, pace) <= budget { return lines.count - 1 }
        // Chỗ bắt đầu các mục phía sau, tính theo số giây tụng từ chỗ bắt đầu buổi tụng.
        let boundaries = contents.map(\.line).filter { $0 > fromLine }.map { ($0, pacedSeconds(start, firstWordOf($0), pace)) }
        let after = boundaries.first { $0.1 >= budget }
        let before = boundaries.last { $0.1 < budget }
        if let after, after.1 <= budget * 3 / 2 { return after.0 - 1 }
        if let before, before.1 >= budget / 2 { return before.0 - 1 }
        return words[wordAtSeconds(start, budget, pace)].line
    }

    /// Số phút tụng mục [entry] theo nhịp [pace].
    func minutesOf(_ entry: ContentsEntry, _ pace: ChantPace) -> Double {
        let start = firstWordOf(entry.line)
        return pacedSeconds(start, start + entry.words, pace) / 60
    }
}
