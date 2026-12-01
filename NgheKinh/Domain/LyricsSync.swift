import Foundation

/**
 Mốc khớp lời với audio: lúc [timeMs] (tính trên cả bộ audio nối liền, như 6 phần Kinh Địa Tạng) thì đã tụng xong
 [word] chữ đầu. Người nghe đặt mốc bằng cách chạm vào câu ngay khi câu đó bắt đầu được tụng.
 */
struct LyricsAnchor: Codable, Equatable {
    let timeMs: Int64
    let word: Int
}

/**
 Số chữ đã tụng tới lúc [timeMs]. Giữa hai mốc liền nhau coi như tụng đều (tụng theo mõ khá đều nhịp); chưa có mốc nào
 thì coi như tụng đều từ đầu tới cuối cả bộ.
 */
func estimateWordsSung(timeMs: Int64, totalMs: Int64, totalWords: Int, anchors: [LyricsAnchor]) -> Int {
    guard totalWords > 0 && totalMs > 0 else { return 0 }
    var points = [LyricsAnchor(timeMs: 0, word: 0)]
    points += anchors
        .filter { $0.timeMs >= 1 && $0.timeMs < totalMs && $0.word >= 1 && $0.word < totalWords }
        .sorted { $0.timeMs < $1.timeMs }
    points.append(LyricsAnchor(timeMs: totalMs, word: totalWords))
    let time = timeMs.clamped(0, totalMs)
    let next = points.firstIndex { $0.timeMs > time } ?? (points.count - 1)
    let from = points[max(next - 1, 0)]
    let to = points[next]
    if to.timeMs <= from.timeMs { return to.word }
    let word = Int64(from.word) + Int64(to.word - from.word) * (time - from.timeMs) / (to.timeMs - from.timeMs)
    return Int(word).clamped(0, totalWords)
}

extension Array where Element == LyricsAnchor {
    /// Thêm mốc mới; mốc cũ mâu thuẫn với nó (sớm hơn mà chữ sau hơn, hay ngược lại) bị thay bằng mốc mới.
    func withAnchor(_ anchor: LyricsAnchor) -> [LyricsAnchor] {
        let kept = filter {
            ($0.timeMs < anchor.timeMs && $0.word < anchor.word) || ($0.timeMs > anchor.timeMs && $0.word > anchor.word)
        }
        return (kept + [anchor]).sorted { $0.timeMs < $1.timeMs }
    }
}
