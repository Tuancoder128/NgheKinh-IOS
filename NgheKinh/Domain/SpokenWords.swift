import Foundation

/// Một chữ trong dòng: vị trí UTF-16 đầu chữ và ngay sau chữ.
struct SpokenWord: Equatable {
    let start: Int
    let end: Int
}

/**
 Các chữ (âm tiết) của [units] theo thứ tự: chuỗi chữ cái, chữ số liền nhau; dấu câu và chỗ để trống như "….." không
 tính. Duyệt từng ký tự thay cho regex, vì bộ kinh dài có hàng chục nghìn dòng.
 */
func spokenWords(_ units: [UInt16]) -> [SpokenWord] {
    var words: [SpokenWord] = []
    forEachWord(units) { start, end in words.append(SpokenWord(start: start, end: end)) }
    return words
}

func spokenWords(_ text: String) -> [SpokenWord] { spokenWords(Array(text.utf16)) }

/// Số chữ (âm tiết) của [text].
func countWords(_ text: String) -> Int {
    var count = 0
    forEachWord(Array(text.utf16)) { _, _ in count += 1 }
    return count
}

private func forEachWord(_ units: [UInt16], _ action: (Int, Int) -> Void) {
    var start = -1
    for i in 0...units.count {
        let inWord = i < units.count && CharClass.isLetterOrDigit(units[i])
        if inWord && start < 0 {
            start = i
        } else if !inWord && start >= 0 {
            action(start, i)
            start = -1
        }
    }
}
