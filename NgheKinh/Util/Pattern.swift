import Foundation

/// Một chỗ khớp của [Pattern]: vị trí tính theo đơn vị UTF-16, như vị trí ký tự trong String của Kotlin.
struct PatternMatch {
    let range: Range<Int>
    let value: String
    private let groups: [Range<Int>?]
    private let source: NSString

    init(result: NSTextCheckingResult, source: NSString) {
        self.source = source
        range = result.range.location..<(result.range.location + result.range.length)
        value = source.substring(with: result.range)
        groups = (0..<result.numberOfRanges).map { index in
            let r = result.range(at: index)
            return r.location == NSNotFound ? nil : r.location..<(r.location + r.length)
        }
    }

    /// Vị trí nhóm thứ [index] (0 là cả chỗ khớp); nil khi nhóm không khớp gì.
    func group(_ index: Int) -> Range<Int>? {
        index < groups.count ? groups[index] : nil
    }

    func groupValue(_ index: Int) -> String? {
        guard let r = group(index) else { return nil }
        return source.substring(with: NSRange(location: r.lowerBound, length: r.count))
    }
}

/**
 Biểu thức chính quy dùng chung cho phần xử lý lời kinh: viết theo cú pháp ICU, cùng bộ máy với Regex của Android, nên
 các mẫu chép từ bản Android chạy y như cũ.
 */
struct Pattern {
    let regex: NSRegularExpression

    init(_ pattern: String, ignoreCase: Bool = false) {
        var options: NSRegularExpression.Options = []
        if ignoreCase { options.insert(.caseInsensitive) }
        // Mẫu viết sẵn trong mã nguồn: sai cú pháp là lỗi lập trình, phải thấy ngay khi chạy thử.
        do {
            regex = try NSRegularExpression(pattern: pattern, options: options)
        } catch {
            fatalError("Mẫu không hợp lệ: \(pattern)")
        }
    }

    func findAll(in text: String) -> [PatternMatch] {
        let source = text as NSString
        let all = NSRange(location: 0, length: source.length)
        return regex.matches(in: text, options: [], range: all).map { PatternMatch(result: $0, source: source) }
    }

    func find(in text: String) -> PatternMatch? {
        let source = text as NSString
        let all = NSRange(location: 0, length: source.length)
        return regex.firstMatch(in: text, options: [], range: all).map { PatternMatch(result: $0, source: source) }
    }

    func containsMatch(in text: String) -> Bool {
        let length = (text as NSString).length
        return regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: length)) != nil
    }

    /// Thay mọi chỗ khớp bằng [template] (có thể dùng "$1").
    func replace(in text: String, with template: String) -> String {
        let length = (text as NSString).length
        return regex.stringByReplacingMatches(
            in: text, options: [], range: NSRange(location: 0, length: length), withTemplate: template
        )
    }

    /// Tách chuỗi ở các chỗ khớp, như `split(regex)` của Kotlin (giữ cả đoạn rỗng).
    func split(_ text: String) -> [String] {
        let source = text as NSString
        var pieces: [String] = []
        var from = 0
        for match in findAll(in: text) {
            pieces.append(source.substring(with: NSRange(location: from, length: match.range.lowerBound - from)))
            from = match.range.upperBound
        }
        pieces.append(source.substring(from: from))
        return pieces
    }
}
